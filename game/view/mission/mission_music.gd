class_name MissionMusic
extends AudioStreamPlayer
## Sparse music in three layers that go round together (tools/music.py). It only follows the lamp that the player sees, so it never tells more than the lamp.

const LAYERS: Array[String] = ["quiet", "wonder", "alarm"]
const MIX := {"quiet": [1.0, 0.0, 0.0], "suspicious": [1.0, 1.0, 0.0], "alarm": [0.5, 0.7, 1.0]}  ## How loud each layer is, by what the lamp says.
const LOUD := -19.0  ## In dB. Then its loudest moment is under a footstep, and about as loud as the wind.
const FADE := 3.0  ## Seconds in which a layer comes or goes.
const RAISE := 1.5  ## The same when the alarm sounds.
const HUSH := 0.25  ## Into the silence before a shot, as the wind.
const BACK := 2.5  ## Out of it.
const REST := 6.0  ## Seconds of silence after a silent takedown, from when you are in control again.
const REST_BACK := 5.0  ## Out of that.
const END := 3.0  ## After the mission.

var levels: Array = [1.0, 0.0, 0.0]  ## How loud each layer is now, from 0 to 1.
var loud: float = 0.0  ## And all of it.

var _state: String = "quiet"
var _fade: float = FADE
var _back: float = BACK
var _rest: float = 0.0
var _hushed: bool = false
var _ended: bool = false


func _ready() -> void:
	var all := AudioStreamSynchronized.new()
	all.stream_count = LAYERS.size()
	for i in LAYERS.size():
		var one: AudioStreamOggVorbis = load("res://view/sounds/music_%s.ogg" % LAYERS[i])
		one.loop = true
		all.set_sync_stream(i, one)
	stream = all
	_mix()
	apply()


func _process(delta: float) -> void:
	set_process(step(delta))
	_mix()
	if _ended and loud == 0.0:
		stop()


func _mix() -> void:
	volume_db = LOUD + _db(loud)
	for i in LAYERS.size():
		(stream as AudioStreamSynchronized).set_sync_stream_volume(i, _db(levels[i]))


static func _db(level: float) -> float:
	return maxf(-60.0, linear_to_db(level))


## `state` as in Mission.lamp(). Without an alarm there is none, and it stays quiet.
func follow(state: String) -> void:
	if state == "":
		state = "quiet"
	if state == _state:
		return
	_state = state
	_fade = FADE
	if state == "alarm":  # It doesn't wait for a silence to end.
		_fade = RAISE
		_back = RAISE
		_rest = 0.0
		_hushed = false
	set_process(true)


## Silent before a shot, together with the wind.
func hush(on: bool) -> void:
	_hushed = on
	if on and _rest == 0.0:
		_back = BACK
	set_process(true)


## Somebody went down without a sound. The silence stays for a while.
func rest() -> void:
	_hushed = true
	_rest = REST
	_back = REST_BACK
	set_process(true)


func end() -> void:
	_ended = true
	set_process(true)


## One moment further. False when there is nothing left to change.
func step(delta: float) -> bool:
	for i in LAYERS.size():
		levels[i] = move_toward(levels[i], MIX[_state][i], delta / _fade)
	var silent := _hushed or _rest > 0.0
	if not _hushed:
		_rest = maxf(0.0, _rest - delta)
	if silent or _ended:
		loud = move_toward(loud, 0.0, delta / (HUSH if silent else END))
	else:
		loud = move_toward(loud, 1.0, delta / _back)
	return levels != MIX[_state] or _rest > 0.0 or loud != (0.0 if _hushed or _ended else 1.0)


# --- The switch ---


static func is_on() -> bool:
	return MissionSound.setting("music", true)


static func turn(on: bool) -> void:
	MissionSound.keep("music", on)


## After a change of the settings. When it is off, or all sound is, nothing plays.
func apply() -> void:
	var wanted := is_on() and MissionSound.volume() > 0.0 and not _ended
	if wanted and not playing:
		loud = 0.0
		_mix()
		play()
		set_process(true)
	elif not wanted:
		stop()
