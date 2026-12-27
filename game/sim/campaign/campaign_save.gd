class_name CampaignSave
extends RefCounted
## Keeps the campaign, with the mission that is going on, in one file on the device (ADR-061). Write it after everything you do, before it is shown.
## The app can be killed at any moment. So a new file is written beside the old one and then takes its place, and the one before stays too. Reading takes the newest of the three that is whole.

const VERSION := 1  ## One more when a saved campaign can no longer be read as it is.
const PATH := "user://campaign.json"
const NEW := ".new"
const OLD := ".old"
const ENDED := ".ended"  ## A file beside it, empty, that stays when the campaign goes: one has ended, won or lost.


## Two lines: what it is, with a sum over the second, and the campaign.
static func write(c: Campaign, path: String = PATH) -> bool:
	if c.saves == 0:
		for end: String in ["", NEW, OLD]:
			c.saves = maxi(c.saves, int(_open(path + end).get("number", 0)))
	c.saves += 1
	var body := JSON.stringify(c.to_dict())
	var file := FileAccess.open(path + NEW, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"game": "campaign", "version": VERSION, "number": c.saves, "sum": body.md5_text()}) + "\n" + body)
	file.flush()
	var is_written := file.get_error() == OK
	file.close()
	if not is_written:
		return false
	if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, path + OLD) != OK:
		return false
	if c.over != "":
		_mark(path)
	return DirAccess.rename_absolute(path + NEW, path) == OK


## Whether a campaign was ever played to its end on this device. Then a new one can begin with other people.
static func has_ended(path: String = PATH, on_road: Dictionary = Campaign.story) -> bool:
	if FileAccess.file_exists(path + ENDED):
		return true
	var c := read(path, on_road)  # It ended before there was a mark.
	return c != null and c.over != ""


static func _mark(path: String) -> void:
	var file := FileAccess.open(path + ENDED, FileAccess.WRITE)
	if file:
		file.close()


## The campaign as it was saved last, or null when there is none that can be read, see why().
static func read(path: String = PATH, on_road: Dictionary = Campaign.story) -> Campaign:
	var best := {}
	for end: String in ["", NEW, OLD]:
		var it := _open(path + end)
		if it.get("problem", "-") == "" and int(it.number) > int(best.get("number", 0)) and Campaign.fits(it.campaign, on_road):
			best = it
	if best.is_empty():
		return null
	var c := Campaign.from_dict(best.campaign, on_road)
	c.saves = int(best.number)
	return c


## Why there is nothing to go on with: "none", "broken", or "old" when another version of the game wrote it. "" when there is.
static func why(path: String = PATH, on_road: Dictionary = Campaign.story) -> String:
	if read(path, on_road):
		return ""
	var worst := "none"
	for end: String in ["", NEW, OLD]:
		var it := _open(path + end)
		if not it.is_empty():
			worst = "old" if it.problem != "broken" or worst == "old" else "broken"
	return worst


## The campaign goes. That one has ended is remembered, unless `also_ended`, for tests.
static func erase(path: String = PATH, also_ended: bool = false) -> void:
	if also_ended:
		DirAccess.remove_absolute(path + ENDED)
	elif has_ended(path):
		_mark(path)
	for end: String in ["", NEW, OLD]:
		if FileAccess.file_exists(path + end):
			DirAccess.remove_absolute(path + end)


## What is in a file: {"problem", "number", "campaign"}. Empty when there is no file. Nothing in it is trusted before the sum is right.
static func _open(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var broken := {"problem": "broken", "number": 0}
	var bytes := FileAccess.get_file_as_bytes(path)
	var cut := bytes.find(10)
	if cut < 0:
		return broken
	var head: Variant = _parse(bytes.slice(0, cut))
	if not (head is Dictionary) or head.get("game") != "campaign" or not (head.get("number") is float) or not (head.get("version") is float):
		return broken
	if int(head.version) != VERSION:
		return {"problem": "old", "number": int(head.number)}
	var body := bytes.slice(cut + 1)
	var campaign: Variant = _parse(body) if _sum(body) == head.get("sum") else null
	return {"problem": "", "number": int(head.number), "campaign": campaign} if campaign is Dictionary else broken


static func _sum(bytes: PackedByteArray) -> String:
	var it := HashingContext.new()
	it.start(HashingContext.HASH_MD5)
	if not bytes.is_empty():
		it.update(bytes)
	return it.finish().hex_encode()


## JSON that may be anything, without an error in the log.
static func _parse(bytes: PackedByteArray) -> Variant:
	if bytes.has(0):
		return null
	var it := JSON.new()
	return it.data if it.parse(bytes.get_string_from_utf8()) == OK else null
