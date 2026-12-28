class_name MissionSound
extends Node
## The sounds of the mission screen, from view/sounds.

const MIX := {"rifles": [3, -7.0], "burst": [3, -10.0], "mg": [3, -5.0], "shells": [3, -4.0], "engine": [1, -9.0], "drum": [2, -9.0], "paper": [2, -13.0], "pencil": [3, -17.0], "wind": [1, -25.0],
		"bolt": [2, -14.0], "thud": [2, -8.0], "ricochet": [3, -13.0], "step": [3, -21.0], "bark": [2, -12.0], "cackle": [2, -11.0], "bell": [1, -6.0]}
const GUNS := {"rifleman": "rifles", "old_hand": "rifles", "officer": "rifles", "engineer": "rifles", "scout": "burst", "gunner": "mg", "tank": "mg", "handler": "rifles"}

var made: PackedStringArray = []  ## What sounded, for the tour.
var music := MissionMusic.new()
var _players: Dictionary = {}
var _hush: Tween


func _ready() -> void:
	apply_volume()
	for key: String in MIX:
		var player := AudioStreamPlayer.new()
		var any := AudioStreamRandomizer.new()
		for i: int in MIX[key][0]:
			any.add_stream(-1, load("res://view/sounds/%s_%d.ogg" % [key, i + 1]))
		any.random_pitch = 1.05
		any.random_volume_offset_db = 1.5
		player.stream = any
		if key == "wind":
			player.stream = any.get_stream(0)
			(player.stream as AudioStreamOggVorbis).loop = true
		player.volume_db = MIX[key][1]
		player.max_polyphony = 3
		add_child(player)
		_players[key] = player
	(_players.wind as AudioStreamPlayer).play()
	add_child(music)


func make(key: String, pitch: float = 1.0) -> void:
	made.append(key)
	(_players[key] as AudioStreamPlayer).pitch_scale = pitch
	(_players[key] as AudioStreamPlayer).play()


## The wind and the music drop before a shot, and come back.
func hush(on: bool) -> void:
	music.hush(on)
	if _hush:
		_hush.kill()
	_hush = create_tween()
	_hush.tween_property(_players.wind, "volume_db", -45.0 if on else MIX.wind[1], 0.25 if on else 1.2)


static func setting(key: String, otherwise: Variant) -> Variant:
	var file := ConfigFile.new()
	file.load("user://settings.cfg")
	return file.get_value("view", key, otherwise)


static func keep(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load("user://settings.cfg")
	file.set_value("view", key, value)
	file.save("user://settings.cfg")


## 0 when it is off.
static func volume() -> float:
	return 0.0 if setting("muted", false) else setting("volume", 0.75)


static func set_volume(to: float) -> void:
	keep("muted", to == 0.0)
	if to > 0.0:
		keep("volume", to)
	apply_volume()


static func apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(setting("volume", 0.75)))
	AudioServer.set_bus_mute(0, setting("muted", false))
