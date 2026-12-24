class_name Codebook
extends RefCounted
## The codewords the player has heard, per commander, with what they pencilled in. Kept for good, apart from the battle.

var _words: Dictionary = {}  ## Commander to {word: meaning}, in the order they were heard. "" without a meaning.
var _path: String
var _safe: bool = true  ## Whether saving can't destroy anything.


func _init(path: String = "user://codebook.json") -> void:
	_path = path
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	var whole := json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary
	for who: String in json.data if whole else {}:
		if not json.data[who] is Dictionary:
			whole = false
			continue
		_words[who] = {}
		for word: String in json.data[who]:
			if json.data[who][word] is String:
				_words[who][word] = json.data[who][word]
			else:
				whole = false
	if not whole:
		_safe = DirAccess.rename_absolute(path, "%s.broken-%d" % [path, int(Time.get_unix_time_from_system() * 1000)]) == OK
		_save()  # What could be read must be there next time too.


## The words of this commander, each with its meaning.
func of(who: String) -> Dictionary:
	return _words.get(who, {})


func hear(who: String, word: String) -> void:
	if not of(who).has(word):
		pencil(who, word, "")


func pencil(who: String, word: String, meaning: String) -> void:
	_words.get_or_add(who, {})[word] = meaning
	_save()


func _save() -> void:
	if not _safe:
		return
	var f := FileAccess.open(_path + ".new", FileAccess.WRITE)
	if f == null:
		return
	var stored := f.store_string(JSON.stringify(_words, "", false))
	f.close()
	if stored:
		DirAccess.rename_absolute(_path + ".new", _path)
