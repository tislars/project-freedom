class_name Favourites
extends RefCounted
## The forces that the player keeps under a name, as lists of unit types. Kept for good, apart from the battle.

var _forces: Dictionary = {}  ## Name to a list of types.
var _path: String
var _safe: bool = true  ## Whether saving can't destroy anything.


func _init(path: String = "user://forces.json") -> void:
	_path = path
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	var whole := json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary
	var known := UnitType.all.map(func(t: UnitType) -> String: return t.id)
	for name: String in json.data if whole else {}:
		var types: Variant = json.data[name]
		if types is Array and types.all(func(t: Variant) -> bool: return t in known):
			_forces[name] = types
		else:
			whole = false
	if not whole:
		_safe = DirAccess.rename_absolute(path, "%s.broken-%d" % [path, int(Time.get_unix_time_from_system() * 1000)]) == OK
		_save()  # What could be read must be there next time too.


func names() -> Array:
	return _forces.keys()


func of(name: String) -> Array:
	return _forces.get(name, [])


## A name that is in use already gets this force instead.
func keep(name: String, types: Array) -> void:
	_forces[name] = types
	_save()


func remove(name: String) -> void:
	_forces.erase(name)
	_save()


func _save() -> void:
	if not _safe:
		return
	var f := FileAccess.open(_path + ".new", FileAccess.WRITE)
	if f == null:
		return
	var stored := f.store_string(JSON.stringify(_forces, "", false))
	f.close()
	if stored:
		DirAccess.rename_absolute(_path + ".new", _path)
