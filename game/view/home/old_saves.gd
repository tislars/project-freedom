class_name OldSaves
extends RefCounted
## Removes what the game up to v0.8 saved: battles, forces, codewords and the long front. Nothing can read those any more (#153).
## The settings stay. So does the campaign, which has the same file name as the long front had: only what is surely a long front goes.

const FOLDER := "user://"
const NAMES := "^(battle|campaign-battle|codebook|files|forces)\\.json(\\.new|\\.broken-\\d+)?$"
const FRONT: Array[String] = ["campaign.json", "campaign.json.new", "campaign.json.old"]


## Whether there was anything. So this is true only once.
static func remove(folder: String = FOLDER) -> bool:
	var old := RegEx.create_from_string(NAMES)
	var is_any := false
	for file in DirAccess.get_files_at(folder):
		var path := folder.path_join(file)
		if old.search(file) or (file in FRONT and _is_front(path)):
			is_any = DirAccess.remove_absolute(path) == OK or is_any
	return is_any


## The long front was one object with its "front" in it. The campaign has a line before it that says what it is, so it never reads as one object.
static func _is_front(path: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.has(0):
		return false
	var json := JSON.new()
	return json.parse(bytes.get_string_from_utf8()) == OK and json.data is Dictionary and json.data.has("front")
