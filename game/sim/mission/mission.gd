class_name Mission
extends RefCounted
## A mission being played: the whole state, and the only functions that change it.
## Each action returns what happened, as events that a screen plays one after another (docs/MISSION-API.md). An action that isn't allowed returns none and changes nothing.

var id: String  ## Its file in data/missions/.
var name: String
var level_id: String
var level: Level
var soldiers: Array[Squad] = []
var turn: int = 1
var side: int = Squad.OURS  ## Whose turn it is.
var seed_number: int
var drawn: int = 0  ## How many numbers of the seed are used.


## Starts a mission from data/missions/.
static func start(mission_id: String, with_seed: int) -> Mission:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s.json" % mission_id))
	var m := on(Level.named(data.level), with_seed)
	m.id = mission_id
	m.name = data.name
	m.level_id = data.level
	for d: Dictionary in data.soldiers:
		m.add(Squad.OURS, d.type, m.level.at(int(d.hex[0]), int(d.hex[1])), int(d.facing), d.name)
	for d: Dictionary in data.enemies:
		m.add(Squad.THEIRS, d.type, m.level.at(int(d.hex[0]), int(d.hex[1])), int(d.facing), d.get("name", ""))
	return m


## An empty mission on a level.
static func on(on_level: Level, with_seed: int) -> Mission:
	var m := Mission.new()
	m.level = on_level
	m.seed_number = with_seed
	return m


func add(of_side: int, type: String, hex: int, facing: int = 0, called: String = "") -> Squad:
	var s := Squad.new()
	s.id = soldiers.size()
	s.side = of_side
	s.type = SquadType.all[type]
	s.name = called if called != "" else s.type.name
	s.hex = hex
	s.facing = facing
	s.strength = s.type.strength
	soldiers.append(s)
	return s


# What you can ask. Nothing here changes the state or draws a number.


## Everyone still in the fight that a side knows of. Reach, previews, targets and the enemy see nobody else, so what a side may know is decided here and nowhere else.
## For now that is everyone. Hiding and seeing come here (#148).
func known(_to_side: int) -> Array[Squad]:
	return soldiers.filter(func(s: Squad) -> bool: return not s.is_out())


## Whether one soldier has another in view, from where they would stand.
func sees(a: int, b: int, b_is_low: bool) -> bool:
	return level.clear(a, b) and not (b_is_low and level.hides(b) and level.distance(a, b) > 1)


## Where a soldier can move to. Nobody can pass a hex where someone stands.
func reach(soldier: int) -> Reach:
	var s := soldiers[soldier]
	var taken := PackedByteArray()
	taken.resize(level.count)
	for other in known(s.side):
		taken[other.hex] = 1
	var can_move := _why_no_move(s) == ""
	return Reach.find(level, s.hex, s.type.speed if can_move else 0, s.type.sneak(), taken)


## What an action would do, worked out by the same functions as the action itself. `action` is "move", with a hex as target, or one from the soldier's type.
## With `from` it first moves there. See docs/MISSION-API.md for what comes back.
func preview(soldier: int, action: String, target: int, from: int = -1) -> Dictionary:
	var s := soldiers[soldier]
	if action == "move":
		from = target
	elif from < 0:
		from = s.hex
	var result := {"problem": "", "from": from, "pace": s.pace, "path": PackedInt32Array([s.hex]), "threats": []}
	if action == "move" or from != s.hex:
		result.merge(_plan_move(s, from), true)
		if result.problem != "":
			return result
	if action != "move":
		result.merge(_plan(s, action, target, from), true)
	var is_low: bool = result.pace != "walk" and not s.attacked and action != "shoot"
	result.threats = _threats(s, from, is_low)
	return result


## Every enemy its side knows, with what a shot from a hex would do: {"id", "problem", "chance", "why", "min", "max"}. For the tags on the enemies.
func targets(soldier: int, from: int = -1) -> Array[Dictionary]:
	var s := soldiers[soldier]
	var list: Array[Dictionary] = []
	for other in known(s.side):
		if other.side != s.side:
			var shot := _plan(s, "shoot", other.id, from if from >= 0 else s.hex)
			shot.id = other.id
			list.append(shot)
	return list


# What you can do.


func move(soldier: int, hex: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	var plan := _plan_move(s, hex)
	if plan.problem != "":
		return []
	var path: PackedInt32Array = plan.path
	s.hex = hex
	s.pace = plan.pace
	s.facing = level.direction(path[-2], path[-1])
	return [{"kind": "move", "id": s.id, "path": path, "pace": s.pace, "facing": s.facing}]


## Turning is free, before the action.
func turn_to(soldier: int, facing: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	if _why_no_action(s) != "" or facing < 0 or facing > 5 or facing == s.facing:
		return []
	return _face(s, facing)


## Does an action of the soldier's type. The target is a soldier or a hex, depending on the action.
func act(soldier: int, action: String, target: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	var plan := _plan(s, action, target, s.hex)
	if plan.problem != "":
		return []
	s.acted = true
	return _shoot(s, soldiers[target], plan)


## Ends your turn and plays the whole turn of the enemy.
func end_turn() -> Array[Dictionary]:
	if side != Squad.OURS:
		return []
	var events := _start_side(Squad.THEIRS)
	for s in soldiers:
		if s.side == Squad.THEIRS and not s.is_out():
			events.append_array(_enemy_acts(s))
	turn += 1
	events.append_array(_start_side(Squad.OURS))
	return events


# Saving.


## The whole state, fit for JSON. JSON has no large whole numbers, so the seed is text.
func to_dict() -> Dictionary:
	return {"version": 1, "id": id, "name": name, "level": level_id, "turn": turn, "side": side, "seed": str(seed_number), "drawn": drawn,
			"soldiers": soldiers.map(func(s: Squad) -> Dictionary: return s.to_dict())}


## `on_level` is only for a level that has no file.
static func from_dict(d: Dictionary, on_level: Level = null) -> Mission:
	var m := on(on_level if on_level else Level.named(d.level), (d.seed as String).to_int())
	m.id = d.id
	m.name = d.name
	m.level_id = d.level
	m.turn = int(d.turn)
	m.side = int(d.side)
	m.drawn = int(d.drawn)
	for one: Dictionary in d.soldiers:
		var s := Squad.from_dict(one)
		s.id = m.soldiers.size()
		m.soldiers.append(s)
	return m


# The rules themselves.


func _why_no_action(s: Squad) -> String:
	if s.is_out():
		return "Out of the fight"
	if s.side != side:
		return "Not its turn"
	return "Has acted" if s.acted else ""


func _why_no_move(s: Squad) -> String:
	var why := _why_no_action(s)
	return "Has moved" if why == "" and s.pace != "" else why


## {"problem", "pace", "path"}
func _plan_move(s: Squad, hex: int) -> Dictionary:
	var why := _why_no_move(s)
	if why != "":
		return {"problem": why}
	var way := reach(s.id)
	if not way.has(hex):
		return {"problem": "Can't get there"}
	return {"problem": "", "pace": way.pace(hex), "path": way.path(hex)}


## What an action does from a hex: {"problem", "chance", "why", "min", "max"}.
func _plan(s: Squad, action: String, target: int, from: int) -> Dictionary:
	var none := {"problem": "", "chance": 0, "why": "", "min": 0, "max": 0}
	none.problem = _why_no_action(s)
	if none.problem == "" and action not in s.type.actions:
		none.problem = "Can't do that"
	if none.problem != "":
		return none
	match action:
		"shoot":
			for other in known(s.side):
				if other.id == target and other.side != s.side:
					return _shot(s, from, other, other.hex, other.is_low())
			none.problem = "No enemy there"
		_:
			none.problem = "Not built yet"
	return none


## A shot of one soldier at another, from where they would stand, whoever's turn it is.
func _shot(shooter: Squad, from: int, target: Squad, at: int, target_is_low: bool) -> Dictionary:
	var shot := {"problem": "", "chance": 0, "why": "", "min": 0, "max": 0}
	var far := level.distance(from, at)
	if far > shooter.type.reach:
		shot.problem = "%d away, range %d" % [far, shooter.type.reach]
	elif not sees(from, at, target_is_low):
		shot.problem = "Not in view"
	else:
		var behind := level.cover(at, from)
		var applies := PackedStringArray()
		if behind.cover != "":
			applies.append(behind.cover)
			shot.why = behind.words
		else:
			shot.why = "from the side" if level.has_cover(at) else "in the open"
		shot.chance = Odds.chance(applies)
		shot.min = mini(shooter.type.damage_min, target.strength)
		shot.max = mini(shooter.type.damage_max, target.strength)
	return shot


## The enemies it knows that can shoot at it on a hex, the best chance first: {"id", "chance", "why", "min", "max"}.
func _threats(s: Squad, hex: int, is_low: bool) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for other in known(s.side):
		if other.side != s.side:
			var shot := _shot(other, other.hex, s, hex, is_low)
			if shot.problem == "":
				shot.erase("problem")
				shot.id = other.id
				list.append(shot)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chance > b.chance or (a.chance == b.chance and a.id < b.id))
	return list


## Always two numbers, so that what comes later doesn't depend on whether this one hit.
func _shoot(s: Squad, target: Squad, plan: Dictionary) -> Array[Dictionary]:
	var hit := _draw(100) < int(plan.chance)
	var damage := s.type.damage_min + _draw(s.type.damage_max - s.type.damage_min + 1)
	damage = mini(damage, target.strength) if hit else 0
	s.attacked = true
	s.facing = level.direction(s.hex, target.hex)
	target.strength -= damage
	var events: Array[Dictionary] = [{"kind": "shot", "id": s.id, "target": target.id, "from": s.hex, "at": target.hex, "facing": s.facing,
			"chance": plan.chance, "why": plan.why, "hit": 1 if hit else 0, "damage": damage, "strength": target.strength}]
	if target.is_out():
		events.append({"kind": "out", "id": target.id, "at": target.hex})
	else:
		events.append_array(_face(target, level.direction(target.hex, s.hex)))
	return events


func _face(s: Squad, facing: int) -> Array[Dictionary]:
	if s.facing == facing:
		return []
	s.facing = facing
	return [{"kind": "turn", "id": s.id, "facing": facing}]


func _draw(below: int) -> int:
	drawn += 1
	return Odds.draw(seed_number, drawn) % below


func _start_side(next_side: int) -> Array[Dictionary]:
	side = next_side
	for s in soldiers:
		if s.side == side:
			s.start_turn()
	return [{"kind": "side", "side": side, "turn": turn}]


## For now it only shoots, when it has a good chance: the best one, then at the weakest.
func _enemy_acts(s: Squad) -> Array[Dictionary]:
	var best: Squad = null
	var most := int(Odds.numbers.enemy_shoots_from)
	for other in known(s.side):
		if other.side == s.side:
			continue
		var chance: int = _plan(s, "shoot", other.id, s.hex).chance
		if chance > most or (chance == most and (best == null or other.strength < best.strength)):
			best = other
			most = chance
	return act(s.id, "shoot", best.id) if best else ([] as Array[Dictionary])
