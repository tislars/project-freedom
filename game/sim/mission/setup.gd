class_name Setup
extends RefCounted
## How a mission begins: where yours start, and which routes the enemy walks (docs/MISSION-API.md). A mission without "starts" and "sets" in its data begins in one way.


## The places to start from: {"id", "name", "text", "hexes"}, the hexes in the order of the soldiers. The first is the one to propose. Empty when there is nothing to choose.
static func starts(mission_id: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var data := read(mission_id)
	var level := Level.named(data.level)
	for d: Dictionary in data.get("starts", []):
		list.append({"id": d.id, "name": d.name, "text": d.get("text", ""), "hexes": PackedInt32Array(d.hexes.map(func(at: Array) -> int: return level.at(int(at[0]), int(at[1]))))})
	return list


## How many sets of routes the enemy has.
static func sets(mission_id: String) -> int:
	return maxi(read(mission_id).get("sets", []).size(), 1)


static func read(mission_id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s.json" % mission_id))


## The words for the screen, as they fit how this mission was reached.
static func words(m: Mission) -> Dictionary:
	var data := read(m.id)
	return data.merged(data.get("after_win", {}), true) if m.setup.get("after_win", false) else data


## Fills in the choice: {"start": an id, "set": a number, "after_win": whether you came here after a victory}. Without a start it is the first one, without a set the seed decides.
## After a victory the mission can have other words, and other names for who you free, in its "after_win". Nothing else differs.
## Returns the data of a mission with its "soldiers" and "enemies" in place, and what was chosen in "setup".
static func fill(data: Dictionary, with_seed: int, choice: Dictionary = {}) -> Dictionary:
	var it := data.duplicate(true)
	it.setup = {}
	var all: Array = data.get("starts", [])
	if not all.is_empty():
		var start: Dictionary = all[0]
		for d: Dictionary in all:
			if d.id == choice.get("start", ""):
				start = d
		it.setup.start = start.id
		for i: int in it.soldiers.size():
			it.soldiers[i].merge({"hex": start.hexes[i].slice(0, 2), "facing": start.hexes[i][2]}, true)
	var routes: Array = data.get("sets", [])
	if not routes.is_empty():
		it.setup.set = posmod(int(choice.get("set", with_seed)), routes.size())
		it.merge(routes[it.setup.set].duplicate(true), true)
	if choice.get("after_win", false) and data.has("after_win"):
		it.setup.after_win = true
		for d: Dictionary in it.win.get("soldiers", []):
			d.name = data.after_win.get("names", {}).get(d.name, d.name)
	return it


## What came before changes a filled mission, on top of what it has: a rest or an echo of campaign.json, or something you found (design, section 9).
## "signs", "early" and "late" in turns are added to its alarm. "instead" says who comes in the place of whom with the reinforcements: a type for a type.
## "told" is the role of whom you know from the start, see Talk. "more" is what yours have more of, for who can do that: {"grenades": 1}. "old_hand" makes one of the guard whom the set names in its own "old_hand".
static func change(it: Dictionary, by: Dictionary) -> void:
	if it.has("alarm"):
		it.alarm.signs = int(it.alarm.get("signs", 0)) + int(by.get("signs", 0))
		it.alarm.early = int(it.alarm.get("early", 0)) + int(by.get("early", 0)) - int(by.get("late", 0))
		for d: Dictionary in it.alarm.get("wave", []):
			d.type = by.get("instead", {}).get(d.type, d.type)
	if by.has("told"):
		it.told = by.told
	for d: Dictionary in it.soldiers if by.has("more") else []:
		d.more = by.more
	if by.get("old_hand", false):
		for d: Dictionary in it.enemies:
			if d.get("name", "") == it.get("old_hand", ""):
				d.stays = true


## Puts a soldier who was left behind in a filled mission that has a place for him, with a guard of his own. `who` is {"name", "type", "strength", "skill", "quirk"}. Without a place it changes nothing.
static func hold(it: Dictionary, who: Dictionary) -> void:
	if not it.has("held"):
		return
	it.stray = it.get("stray", []) + [who.merged({"hex": it.held.hex, "facing": it.held.facing, "held": 1})]
	it.enemies = it.enemies + [it.guard]
