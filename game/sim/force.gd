class_name Force
extends RefCounted
## A battle for which both sides choose their units: the prices and limits, the three lists of each commander, and
## where units can start. A chosen force is a list of [type, column, row], like the units in the data of a map.

static var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/forces.json"))


## In supplies.
static func price(type: String) -> int:
	return int(rules.prices.get(type, UnitType.all[UnitType.index(type)].cost))


## The types that can be in a force.
static func choices() -> Array:
	return UnitType.all.map(func(t: UnitType) -> String: return t.id).filter(func(type: String) -> bool: return price(type) > 0)


static func cost(types: Array) -> int:
	return types.reduce(func(sum: int, type: String) -> int: return sum + price(type), 0)


static func types_of(force: Array) -> Array:
	return force.map(func(e: Array) -> String: return e[0])


## Why these types can't be a force together, or "" when they can.
static func problem(types: Array) -> String:
	if types.any(func(type: String) -> bool: return not type in choices()):
		return "Not for sale"
	if cost(types) > int(rules.supplies):
		return "Not enough supplies"
	if types.size() < int(rules.least):
		return "Choose at least %d units" % int(rules.least)
	return "At most %d units" % int(rules.most) if types.size() > int(rules.most) else ""


## The places where the player can start on this map: [column, row].
static func area(scenario: Dictionary) -> Array:
	var a: Array = scenario.force.area
	var all := []
	for r in range(int(a[1]), int(a[3]) + 1):
		for c in range(int(a[0]), int(a[2]) + 1):
			all.append([c, r])
	return all


## Where one more unit of this type starts: a good place for it, or any free one in the area. The first good places
## to look at can be skipped.
static func post(scenario: Dictionary, side: int, type: String, force: Array, skip: int = 0) -> Array:
	var taken := force.map(func(e: Array) -> Array: return [int(e[1]), int(e[2])])
	var good: Array = scenario.force.posts[side].get(type, []).map(func(p: Array) -> Array: return [int(p[0]), int(p[1])])
	for i in good.size():
		var p: Array = good[(i + skip) % good.size()]
		if not p in taken:
			return p
	return area(scenario).filter(func(p: Array) -> bool: return not p in taken)[0]


## Puts these types on the map.
static func placed(scenario: Dictionary, side: int, types: Array, skip: int = 0) -> Array:
	var force := []
	for type: String in types:
		force.append([type] + post(scenario, side, type, force, skip))
	return force


## The battle with the player's force against one of the commander's three lists. Which one follows from the seed. The
## data of the battle, which every view shares, holds only what both sides know: the three lists, and the most units
## that the player can bring.
static func battle(scenario: Dictionary, seed_value: int, mine: Array) -> Battle:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var lists: Array = rules.lists[Battle.create(scenario, seed_value).commander.name]
	var theirs := placed(scenario, 1, lists[rng.randi_range(0, lists.size() - 1)], rng.randi_range(0, 5))
	var b := Battle.create(scenario.merged({"player": [mine], "enemy": [theirs], "shuffled": true}, true), seed_value)
	b.data = b.data.merged({"player": [range(int(rules.most))], "enemy": lists}, true)
	return b


## These types in words, as "3× Tanks, 2× Rifles".
static func text(types: Array) -> String:
	var parts: PackedStringArray = []
	for t in UnitType.all:
		if t.id in types:
			parts.append("%d× %s" % [types.count(t.id), t.name])
	return ", ".join(parts)
