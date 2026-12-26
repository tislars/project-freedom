class_name PackGuard
extends RefCounted
## Remembers whether this device can pack pictures, because a driver could crash on it (ADR-064).
## Before the first time it writes "trying". Whoever finds that at the next start knows that the game never came back.
## A new version of the game or of the driver tries again.

const FILE := "user://packing"

var state: String = ""  ## "" not tried yet, "trying", "works", "crashed" or "wrong": the test picture came back damaged.

var _path: String
var _about: String  ## The versions it was tried with.


static func versions() -> String:
	return "%s, %s" % [ProjectSettings.get_setting("application/config/version"), RenderingServer.get_video_adapter_api_version()]


func _init(path: String = FILE, about: String = versions()) -> void:
	_path = path
	_about = about
	var lines := FileAccess.get_file_as_string(path).split("\n") if FileAccess.file_exists(path) else PackedStringArray()
	if lines.size() >= 2 and lines[1] == about:
		state = lines[0]
	if state == "trying":
		_keep("crashed")


func may_pack() -> bool:
	return state not in ["crashed", "wrong"]


## Call this before the first picture.
func begin() -> void:
	if state == "":
		_keep("trying")


## The test picture and a real one came back.
func works() -> void:
	if state == "trying":
		_keep("works")


func went_wrong() -> void:
	_keep("wrong")


func _keep(now: String) -> void:
	state = now
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file:
		file.store_string(now + "\n" + _about + "\n")
		file.flush()
		file.close()
