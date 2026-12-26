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


## Fills in the choice: {"start": an id, "set": a number}. Without a start it is the first one, without a set the seed decides.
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
		it.merge(routes[it.setup.set], true)
	return it


## Puts a soldier who was left behind in a filled mission that has a place for him, with a guard of his own. `who` is {"name", "type", "strength", "skill"}. Without a place it changes nothing.
static func hold(it: Dictionary, who: Dictionary) -> void:
	if not it.has("held"):
		return
	it.stray = it.get("stray", []) + [who.merged({"hex": it.held.hex, "facing": it.held.facing, "held": 1})]
	it.enemies = it.enemies + [it.guard]
