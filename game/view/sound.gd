class_name Sound
extends Node
## The sounds of a battle: weather and distant guns, paper and radio while planning, and weapons and
## engines while a turn plays. The files are listed in view/sounds/SOURCES.md.

const MIX := {  ## Name: [files, decibels, bus]. "Key" sounds push the "Field" back.
	"rifles": [3, -7.0, "Field"], "burst": [3, -10.0, "Field"], "mg": [3, -5.0, "Field"], "cannon": [3, -4.0, "Field"],
	"launch": [2, -7.0, "Field"], "shells": [3, -3.0, "Field"], "smoke": [2, -12.0, "Field"],
	"tank": [2, -11.0, "Field"], "scouts": [2, -15.0, "Field"], "drum": [2, -7.0, "Key"],
	"paper": [2, -15.0, "Master"], "pencil": [3, -19.0, "Master"], "radio": [2, -24.0, "Master"], "distant": [3, -19.0, "Field"],
	"plane": [2, -9.0, "Field"],
	"wind": [1, -27.0, "Field"], "rain": [1, -21.0, "Field"],
}
const WEAPON := {"rifles": "rifles", "engineers": "rifles", "crew": "rifles", "scouts": "burst", "mg": "mg", "tank": "cannon", "atgun": "cannon"}
const FILES := {"plane": "scouts"}  ## The same recording, played deeper.
const LOOPS := ["wind", "rain"]
const ACTION := ["rifles", "burst", "mg", "cannon", "launch", "shells", "smoke", "tank", "scouts", "drum", "plane"]  ## Stop and pause with the playback.
const BEFORE := 0.35  ## Seconds between the launch of a shell and its fall.

static var volume: float = Weather.setting("volume", 0.75)
static var muted: bool = Weather.setting("muted", false)

var look: Dictionary
var _players: Dictionary = {}
var _due: Array = []  ## [seconds on the clock of the board, name], in order.
var _far: Timer


func _ready() -> void:
	_buses()
	_apply()
	for key: String in MIX:
		var p := AudioStreamPlayer.new()
		var r := AudioStreamRandomizer.new()
		for i: int in MIX[key][0]:
			r.add_stream(-1, load("res://view/sounds/%s_%d.ogg" % [FILES.get(key, key), i + 1]))
		p.stream = r
		if key in LOOPS:
			p.stream = r.get_stream(0)
			(p.stream as AudioStreamOggVorbis).loop = true
		else:
			r.random_pitch = 1.05
			r.random_volume_offset_db = 1.5
		p.pitch_scale = 0.55 if key == "plane" else 1.0
		p.volume_db = MIX[key][1]
		p.bus = MIX[key][2]
		p.max_polyphony = 4
		add_child(p)
		_players[key] = p
	_players.wind.volume_db += linear_to_db(clampf(look.wind, 0.5, 2.0))
	_players.wind.play()
	if look.get("rain", 0.0) > 0:
		_players.rain.play()
	# Guns beyond the map. Their timing is chance, so they say nothing about the battle.
	_far = Timer.new()
	_far.one_shot = true
	_far.timeout.connect(_rumble)
	add_child(_far)
	_far.start(randf_range(6, 15))


func _rumble() -> void:
	make("distant")
	_far.start(randf_range(14, 35))


func make(key: String) -> void:
	_players[key].play()


# --- The playback of a turn ---


## Prepares the sounds of a turn. frames: what the player saw after each beat.
func follow(board: Board, battle: Battle, frames: Array[Dictionary], events: Array[Dictionary]) -> void:
	stop()
	var before := {}
	for e in events:
		for key in heard(e, battle, frames[e.beat - 1], frames[e.beat]):
			var t := when(board, e) - (BEFORE if key == "launch" else 0.0)
			# One engine per unit and beat, and one drum per moment.
			var once := [t, key, e.unit if e.t == "move" else -1] if e.t != "flight" else [key]
			if (key == "drum" or e.t in ["move", "flight"]) and before.has(once):
				continue
			before[once] = true
			_due.append([t, key])
	_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Makes the sounds up to this second on the clock of the board.
func reach(clock: float) -> void:
	while not _due.is_empty() and _due[0][0] <= clock:
		make(_due.pop_front()[1])


## Leaves out the sounds before this second.
func skip(clock: float) -> void:
	_due = _due.filter(func(d: Array) -> bool: return d[0] >= clock)


func pause(on: bool) -> void:
	for key: String in ACTION:
		_players[key].stream_paused = on


func stop() -> void:
	_due.clear()
	pause(false)
	for key: String in ACTION:
		_players[key].stop()


## The second on the clock of the board at which this event shows. The board gave it a start in its beat.
static func when(board: Board, e: Dictionary) -> float:
	var beat := board._beats[e.beat - 1]
	return board.lead + beat.from + e.get("start", 0.0) * beat.pace


## What the player hears of this event, and nothing the rules keep from them (ADR-006). was and now: what they
## knew before and after the beat.
static func heard(e: Dictionary, battle: Battle, was: Dictionary, now: Dictionary) -> PackedStringArray:
	if e.t in ["flight", "strike"]:
		return ["plane" if e.t == "flight" else "shells"]
	if e.t == "blast":
		return ["cannon", "shells", "drum"]
	if not e.has("unit"):
		return []
	var u := battle.unit(e.unit)
	var seen := func(frame: Dictionary) -> bool: return u.side == 0 or (frame.has(u.id) and frame[u.id].seen)
	match e.t:
		"fire":
			# After this beat it can have another gun, or none.
			var frame := was if was.has(u.id) and was[u.id].seen else now
			var kind: int = frame.get(u.id, {}).get("kind", u.kind)
			return [WEAPON[UnitType.all[kind].id]] if seen.call(now) else []
		"lane":
			return ["mg"] if seen.call(now) else []
		"barrage", "smoke":
			# Where shells and smoke fall is no secret: both sides see it on the map.
			var fall := "shells" if e.t == "barrage" else "smoke"
			return ["launch", fall] if seen.call(now) and not (e.t == "smoke" and e.from == e.to) else [fall]
		"signal":
			return ["launch"]
		"radio":
			return ["radio"]
		"stormed", "repelled":
			return ["rifles", "drum"] if e.t == "stormed" else ["rifles"]
		"state":
			return ["drum"] if e.state == "Broken" and seen.call(now) else []
		"surrender":
			return ["drum"] if seen.call(now) else []
		"destroyed":
			if not seen.call(was) and not e.get("seen", false):
				return []
			return ["cannon", "drum"] if u.type.vehicle else ["drum"]
		"move":
			if u.type.engine and (seen.call(now) or _engine_near(e, battle, now)):
				# Of an engine that nobody identified you don't hear what it is.
				var known: int = now.get(u.id, {}).get("kind", u.kind)
				return [UnitType.all[known if known >= 0 else UnitType.TANK].id]
	return []


## The rule for engines out of sight, as in Battle.look().
static func _engine_near(e: Dictionary, battle: Battle, now: Dictionary) -> bool:
	if not now.has(e.unit) or now[e.unit].hex != e.to:
		return false
	return now.values().any(func(t: Dictionary) -> bool: return t.side == 0 and battle.map.gap(t.hex, e.to) <= battle.conditions.hearing)


# --- Volume ---


static func set_volume(to: float) -> void:
	volume = to
	Weather.keep("volume", to)
	set_muted(false)


static func set_muted(on: bool) -> void:
	muted = on
	Weather.keep("muted", on)
	_apply()


static func _apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	AudioServer.set_bus_mute(0, muted)


## Two groups of sounds. The field goes quiet for a moment when something important sounds.
static func _buses() -> void:
	if AudioServer.get_bus_index("Key") >= 0:
		return
	for title: String in ["Key", "Field"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, title)
	var duck := AudioEffectCompressor.new()
	duck.sidechain = "Key"
	duck.threshold = -30.0
	duck.ratio = 4.0
	duck.attack_us = 2000.0
	duck.release_ms = 700.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Field"), duck)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			AudioServer.set_bus_mute(0, true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_EXIT_TREE:
			_apply()
