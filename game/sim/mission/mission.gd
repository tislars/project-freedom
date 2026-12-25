class_name Mission
extends RefCounted
## A mission being played: the whole state, and the only functions that change it.
## Each action returns what happened, as events that a screen plays one after another (docs/MISSION-API.md). An action that isn't allowed returns none and changes nothing.
## What an action would do is worked out in Plans, and what the enemy does in Guards.

var id: String  ## Its file in data/missions/.
var name: String
var level_id: String
var level: Level
var soldiers: Array[Squad] = []
var win: Dictionary = {}  ## What wins it, from its data, such as {"kind": "all_out"}. Empty: nothing does.
var over: String = ""  ## "won" or "lost" once it has ended.
var turn: int = 1
var side: int = Squad.OURS  ## Whose turn it is.
var seed_number: int
var drawn: int = 0  ## How many numbers of the seed are used.

var _events: Array[Dictionary] = []  ## What has happened in the action that is going on.


## Starts a mission from data/missions/.
static func start(mission_id: String, with_seed: int) -> Mission:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s.json" % mission_id))
	var m := on(Level.named(data.level), with_seed)
	m.id = mission_id
	m.name = data.name
	m.level_id = data.level
	m.win = data.get("win", {})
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
	for action in s.type.actions:
		if SquadType.data.actions[action].has("uses"):
			s.uses[action] = SquadType.number(action, "uses")
	soldiers.append(s)
	return s


# What you can ask. Nothing here changes the state or draws a number.


## Everyone still in the fight that a side knows of. Reach, previews, targets and the enemy see nobody else, so what a side may know is decided here and nowhere else.
## For now that is everyone. Hiding and seeing come here (#148).
func known(_to_side: int) -> Array[Squad]:
	return soldiers.filter(func(s: Squad) -> bool: return not s.is_out())


func foes(of: Squad) -> Array[Squad]:
	return known(of.side).filter(func(s: Squad) -> bool: return s.side != of.side)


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
	var far := 0
	var quiet := s.type.sneak() - s.steps
	if Plans.why_no_move(self, s) == "":
		far = (SquadType.crawl() if s.pinned else s.type.speed) - s.steps
	return Reach.find(level, s.hex, far, 0 if s.pace == "walk" else quiet, taken)


## What an action would do, worked out by the same functions as the action itself. `action` is "move", with a hex as target, or one from the soldier's type.
## With `from` it first moves there. See docs/MISSION-API.md for what comes back.
func preview(soldier: int, action: String, target: int, from: int = -1) -> Dictionary:
	return Plans.preview(self, soldiers[soldier], action, target, from)


## Every enemy its side knows, with what the action would do from a hex. For the tags on the enemies.
func targets(soldier: int, from: int = -1, action: String = "shoot") -> Array[Dictionary]:
	var s := soldiers[soldier]
	var list: Array[Dictionary] = []
	for other in foes(s):
		var plan := Plans.of(self, s, action, other.id, from if from >= 0 else s.hex)
		plan.id = other.id
		plan.erase("stage")
		list.append(plan)
	return list


## The targets that make sense for an action aimed at the ground: hexes, or for a fire lane its line (see lane_target).
func places(soldier: int, action: String, from: int = -1) -> PackedInt32Array:
	var s := soldiers[soldier]
	return Plans.places(self, s, action, from if from >= 0 else s.hex)


## The number that stands for a fire lane from a hex in a direction, as target of "lane".
func lane_target(hex: int, d: int) -> int:
	return hex * 6 + d


## The bar: each action of the soldier, with why it can't be used now and what would help: {"action", "problem", "tip", "left"}.
func actions(soldier: int, from: int = -1) -> Array[Dictionary]:
	var s := soldiers[soldier]
	return Plans.bar(self, s, from if from >= 0 else s.hex)


# What you can do.


func move(soldier: int, hex: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	var plan := Plans.move(self, s, hex)
	if plan.problem != "":
		return []
	_events = []
	move_now(s, hex)
	_check_end()
	return _events


## Turning is free, before the action.
func turn_to(soldier: int, facing: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	_events = []
	if Plans.why_no_action(self, s) == "" and facing >= 0 and facing <= 5:
		_face(s, facing)
	return _events


## Does an action of the soldier's type. The target is a soldier or a hex, depending on the action.
func act(soldier: int, action: String, target: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	if Plans.of(self, s, action, target, s.hex).problem != "":
		return []
	_events = []
	act_now(s, action, target)
	_check_end()
	return _events


## Ends your turn and plays the whole turn of the enemy.
func end_turn() -> Array[Dictionary]:
	if side != Squad.OURS or over != "":
		return []
	_events = []
	_end_side()
	_start_side(Squad.THEIRS)
	for s in soldiers:
		if s.side == Squad.THEIRS and not s.is_out() and over == "":
			Guards.act(self, s)
			_check_end()
	if over == "":
		_end_side()
		turn += 1
		_start_side(Squad.OURS)
	return _events


# Saving.


## The whole state, fit for JSON. JSON has no large whole numbers, so the seed is text.
func to_dict() -> Dictionary:
	return {"version": 1, "id": id, "name": name, "level": level_id, "win": win, "over": over, "turn": turn, "side": side, "seed": str(seed_number), "drawn": drawn,
			"soldiers": soldiers.map(func(s: Squad) -> Dictionary: return s.to_dict())}


## `on_level` is only for a level that has no file.
static func from_dict(d: Dictionary, on_level: Level = null) -> Mission:
	var m := on(on_level if on_level else Level.named(d.level), (d.seed as String).to_int())
	m.id = d.id
	m.name = d.name
	m.level_id = d.level
	m.win = d.win
	m.over = d.over
	m.turn = int(d.turn)
	m.side = int(d.side)
	m.drawn = int(d.drawn)
	for one: Dictionary in d.soldiers:
		var s := Squad.from_dict(one)
		s.id = m.soldiers.size()
		m.soldiers.append(s)
	return m


# What changes the state. Only for this class and Guards.


func move_now(s: Squad, hex: int) -> void:
	var plan := Plans.move(self, s, hex)
	_walk(s, plan.path, plan.pace)


func act_now(s: Squad, action: String, target: int) -> void:
	_do(s, action, target, Plans.of(self, s, action, target, s.hex))


func look_at(s: Squad, hex: int) -> void:
	_aim(s, hex, true)


func watch(s: Squad) -> void:
	s.watching = true
	_say({"kind": "watch", "id": s.id, "facing": s.facing})


func _say(event: Dictionary) -> void:
	_events.append(event)


## Goes along a path step by step. A fire lane or a bullet can end it before the end.
func _walk(s: Squad, path: PackedInt32Array, pace: String) -> void:
	s.pace = pace
	s.moved = true
	var told := 0
	for i in range(1, path.size()):
		s.hex = path[i]
		s.steps += 1
		if not s.pinned:
			s.facing = level.direction(path[i - 1], path[i])
		var lanes := _lanes_at(s)
		var watchers := Plans.watchers_at(self, s, s.hex, s.is_low())
		if lanes.is_empty() and watchers.is_empty():
			continue
		_say_move(s, path.slice(told, i + 1))
		told = i
		for gunner in lanes:
			_fire_lane(gunner, s)
		for w: Dictionary in watchers:
			if not s.is_out():
				_shoot(soldiers[w.id], s, w)
		if s.is_out() or not lanes.is_empty():
			return
	if told < path.size() - 1:
		_say_move(s, path.slice(told))


func _say_move(s: Squad, path: PackedInt32Array) -> void:
	_say({"kind": "move", "id": s.id, "path": path, "pace": s.pace if s.pace != "" else "walk", "facing": s.facing})


## The gunners whose fire lane someone is in.
func _lanes_at(s: Squad) -> Array[Squad]:
	return soldiers.filter(func(gunner: Squad) -> bool: return gunner.side != s.side and s.hex in gunner.lane)


func _fire_lane(gunner: Squad, s: Squad) -> void:
	gunner.attacked = true
	_say({"kind": "lane_fires", "id": gunner.id, "target": s.id, "from": gunner.hex, "at": s.hex})
	_attacked(s, gunner)
	_pin(s)


func _do(s: Squad, action: String, target: int, plan: Dictionary) -> void:
	s.acted = true
	match action:
		"shoot":
			_shoot(s, soldiers[target], plan)
		"suppress":
			s.attacked = true
			_aim(s, soldiers[target].hex)
			_say({"kind": "suppress", "id": s.id, "target": target, "from": s.hex, "at": soldiers[target].hex, "facing": s.facing})
			for other in Plans.burst(self, s, soldiers[target].hex):
				_attacked(other, s)
				_pin(other)
		"storm":
			var other := soldiers[target]
			var way := PackedInt32Array([s.hex, other.hex])
			s.attacked = true
			_aim(s, other.hex)
			_say({"kind": "storm", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing})
			_attacked(other, s)
			_hurt(other, SquadType.number("storm", "damage"))
			if other.is_out():
				s.hex = other.hex
				_say_move(s, way)
		"grenades":
			s.attacked = true
			s.uses.grenades -= 1
			_aim(s, target)
			_say({"kind": "grenade", "id": s.id, "from": s.hex, "at": target, "facing": s.facing, "left": s.uses.grenades})
			for other in Plans.blast(self, target, SquadType.number("grenades", "blast")):
				if other.side != s.side:
					_attacked(other, s)
				_hurt(other, SquadType.number("grenades", "damage"))
		"lane":
			s.lane = Plans.lane_hexes(self, target)
			_aim(s, s.lane[0])
			_say({"kind": "lane", "id": s.id, "hexes": s.lane, "facing": s.facing})


## Always two numbers, so that what comes later doesn't depend on whether this one hit.
func _shoot(s: Squad, target: Squad, plan: Dictionary) -> void:
	var hit := _draw(100) < int(plan.chance)
	var damage := s.type.damage_min + _draw(s.type.damage_max - s.type.damage_min + 1)
	damage = mini(damage, target.strength) if hit else 0
	s.attacked = true
	var watched := 1 if s.watching else 0
	s.watching = false
	_aim(s, target.hex)
	_say({"kind": "shot", "id": s.id, "target": target.id, "from": s.hex, "at": target.hex, "facing": s.facing, "watch": watched,
			"chance": plan.chance, "why": plan.why, "hit": 1 if hit else 0, "damage": damage, "strength": target.strength - damage})
	target.strength -= damage
	if target.is_out():
		_fall(target)
		return
	_attacked(target, s)
	_aim(target, s.hex, true)


## Looks at a hex, unless it is pinned.
func _aim(s: Squad, hex: int, tell: bool = false) -> void:
	if s.pinned or hex == s.hex:
		return
	if tell:
		_face(s, level.direction(s.hex, hex))
	else:
		s.facing = level.direction(s.hex, hex)


func _face(s: Squad, facing: int) -> void:
	if s.facing != facing and not s.pinned:
		s.facing = facing
		_say({"kind": "turn", "id": s.id, "facing": facing})


func _attacked(target: Squad, by: Squad) -> void:
	if by.id not in target.attacked_by:
		target.attacked_by.append(by.id)


func _pin(s: Squad) -> void:
	if s.pinned or s.is_out():
		return
	s.pinned = Squad.PINNED
	s.watching = false
	s.lane = PackedInt32Array()
	_say({"kind": "pinned", "id": s.id, "at": s.hex})


func _hurt(s: Squad, damage: int) -> void:
	damage = mini(damage, s.strength)
	s.strength -= damage
	_say({"kind": "hurt", "id": s.id, "at": s.hex, "damage": damage, "strength": s.strength})
	if s.is_out():
		_fall(s)


func _fall(s: Squad) -> void:
	s.pinned = Squad.FREE
	s.watching = false
	s.lane = PackedInt32Array()
	_say({"kind": "out", "id": s.id, "at": s.hex})


func _draw(below: int) -> int:
	drawn += 1
	return Odds.draw(seed_number, drawn) % below


func _start_side(next_side: int) -> void:
	side = next_side
	for s in soldiers:
		if s.side == side:
			s.start_turn()
	_say({"kind": "side", "side": side, "turn": turn})


## Whoever began the turn pinned gets up at its end.
func _end_side() -> void:
	for s in soldiers:
		if s.side == side and s.pinned == Squad.LAST_TURN:
			s.pinned = Squad.FREE
			_say({"kind": "free", "id": s.id})


func _check_end() -> void:
	if over != "":
		return
	var standing := func(of_side: int) -> bool: return soldiers.any(func(s: Squad) -> bool: return s.side == of_side and not s.is_out())
	match win.get("kind", ""):
		"all_out":
			if not standing.call(Squad.THEIRS):
				over = "won"
	if not win.is_empty() and over == "" and not standing.call(Squad.OURS):
		over = "lost"
	if over != "":
		_say({"kind": "end", "won": 1 if over == "won" else 0})
