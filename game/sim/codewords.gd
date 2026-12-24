class_name Codewords
extends RefCounted
## The enemy commander's words for kinds of plans, from data/commanders.json, and who can overhear them.
## Everything follows from the battle and its seed, so a continued battle says the same.


## Can this side overhear the enemy's next plan? Only with scouts, or a unit on a hill, that stood still the whole
## turn before.
static func listens(b: Battle, side: int) -> bool:
	return b.turn > 1 and b.units.any(func(u: Unit) -> bool:
		return u.side == side and u.alive and not u.broken and (u.kind == UnitType.SCOUTS or b.map.kinds[u.hex] == "h") \
				and not b.events.any(func(e: Dictionary) -> bool: return e.t in ["move", "arrive"] and e.unit == u.id))


## The kind of plan that this plan of the AI is, or "".
static func kind(leader: Dictionary, plan: String) -> String:
	for start: String in leader.get("words", {}):
		if plan.begins_with(start):
			return start
	return ""


## The one turn on which this commander says the wrong word, or -1.
static func lie(leader: Dictionary, last_turn: int, seed_value: int) -> int:
	return _dice(seed_value).randi_range(2, last_turn) if leader.get("lies", false) else -1


## What the commander calls this plan on the radio, or "" without a plan.
static func word(leader: Dictionary, plan: String, turn: int, last_turn: int, seed_value: int) -> String:
	var true_kind := kind(leader, plan)
	if true_kind == "":
		return ""
	if turn != lie(leader, last_turn, seed_value):
		return leader.words[true_kind]
	var others: Array = leader.words.keys().filter(func(k: String) -> bool: return k != true_kind)
	return leader.words[others[_dice(seed_value + 1).randi_range(0, others.size() - 1)]]


static func _dice(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng
