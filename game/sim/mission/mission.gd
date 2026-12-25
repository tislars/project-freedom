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
var groups: Dictionary = {}  ## Of the enemy: name -> Group
var win: Dictionary = {}  ## What wins it, from its data, such as {"kind": "all_out"}. Empty: nothing does.
var is_open: bool = false  ## Everyone knows everyone from the start: "open" in its data. Nobody can hide.
var over: String = ""  ## "won" or "lost" once it has ended.
var turn: int = 1
var side: int = Squad.OURS  ## Whose turn it is.
var seed_number: int
var drawn: int = 0  ## How many numbers of the seed are used.

var _noticed: Dictionary = {}  ## Groups that noticed something in this action, and where. They react when it is over.
var _turning: Dictionary = {}  ## Groups that turn to something when the action is over.
var _in_red: Dictionary = {}  ## Who of yours was in someone's red during this turn of the enemy.
var _stops: bool = false  ## Whether the last step brought an enemy into view that you never saw before.
var _events: Array[Dictionary] = []  ## What has happened in the action that is going on.


## Starts a mission from data/missions/.
static func start(mission_id: String, with_seed: int) -> Mission:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/%s.json" % mission_id))
	var m := on(Level.named(data.level), with_seed)
	m.id = mission_id
	m.name = data.name
	m.level_id = data.level
	m.win = data.get("win", {})
	m.is_open = data.get("open", false)
	for d: Dictionary in data.soldiers:
		m.add(Squad.OURS, d.type, m.level.at(int(d.hex[0]), int(d.hex[1])), int(d.facing), d.name)
	for d: Dictionary in data.enemies:
		var s := m.add(Squad.THEIRS, d.type, m.level.at(int(d.hex[0]), int(d.hex[1])), int(d.facing), d.get("name", ""), d.get("group", ""))
		for stop: Array in d.get("route", []):
			s.route.append(Vector2i(m.level.at(int(stop[0]), int(stop[1])), int(stop[2]) if stop.size() > 2 else -1))
		s.looks = PackedInt32Array(d.get("looks", []))
	m.look_round()
	return m


## An empty mission on a level.
static func on(on_level: Level, with_seed: int) -> Mission:
	var m := Mission.new()
	m.level = on_level
	m.seed_number = with_seed
	return m


func add(of_side: int, type: String, hex: int, facing: int = 0, called: String = "", in_group: String = "") -> Squad:
	var s := Squad.new()
	s.id = soldiers.size()
	s.side = of_side
	s.type = SquadType.all[type]
	s.name = called if called != "" else s.type.name
	s.hex = hex
	s.post = hex
	s.post_facing = facing
	s.facing = facing
	s.strength = s.type.strength
	if of_side == Squad.THEIRS:
		var key := in_group if in_group != "" else "#%d" % s.id
		if not groups.has(key):
			groups[key] = Group.new()
			groups[key].name = key
		s.group = groups[key]
	for action in s.type.actions:
		if SquadType.data.actions[action].has("uses"):
			s.uses[action] = SquadType.number(action, "uses")
	soldiers.append(s)
	return s


## Your side takes in who is in view. For the start of a mission.
func look_round() -> void:
	for s in soldiers:
		if s.side == Squad.THEIRS:
			_look_at(s)


# What you can ask. Nothing here changes the state or draws a number.


## Everyone still in the fight that a side knows of. Reach, previews, targets and the enemy see nobody else, so what a side may know is decided here and nowhere else.
## You know who is in view, and during your turn also who was. The enemy knows who of yours is exposed.
func known(to_side: int) -> Array[Squad]:
	return soldiers.filter(func(s: Squad) -> bool:
		return not s.is_out() and (s.side == to_side or is_open or (s.exposed if s.side == Squad.OURS else s.spotted)))


## The enemies you saw before and don't see now, where you saw them last: {"id", "hex", "facing", "turn"}.
func remembered() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in soldiers:
		if s.side == Squad.THEIRS and not s.is_out() and not s.spotted and s.last_hex >= 0:
			list.append({"id": s.id, "hex": s.last_hex, "facing": s.last_facing, "turn": s.last_turn})
	return list


## Whether one of yours is hidden, as far as you can know.
func is_hidden(soldier: int) -> bool:
	var s := soldiers[soldier]
	return Senses.is_hidden(self, s, s.hex, s.is_still(), s.is_low(), true)


## The red of an enemy you know: {"dark", "light"}, lists of hexes. Empty for one you don't know.
func red(soldier: int) -> Dictionary:
	var s := soldiers[soldier]
	if s.side != Squad.THEIRS or s not in known(Squad.OURS):
		return {"dark": PackedInt32Array(), "light": PackedInt32Array()}
	return Senses.red(self, s)


## The enemies of a soldier that he can do something with. For yours who you know, for theirs who its own group knows and has in view.
func foes(of: Squad) -> Array[Squad]:
	return known(of.side).filter(func(s: Squad) -> bool:
		return s.side != of.side and (of.side == Squad.OURS or is_open or (knows(of, s) and _group_sees(of.group, s))))


## Whether the group of an enemy knows of one of yours.
func knows(enemy: Squad, s: Squad) -> bool:
	return is_open or enemy.group.knows.has(s.id)


func _group_sees(g: Group, s: Squad) -> bool:
	return soldiers.any(func(o: Squad) -> bool: return o.group == g and not o.is_out() and sees(o.hex, s.hex, s.is_low()))


## Where each enemy you know will be after its next turn, if nothing disturbs it: {"id", "path", "hex", "facing"}.
func ghosts() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in known(Squad.OURS):
		if s.side == Squad.THEIRS:
			var plan := Guards.next_step(self, s, true)
			list.append({"id": s.id, "path": plan.path, "hex": plan.path[-1], "facing": plan.facing})
	return list


## Whether one soldier has another in view, from where they would stand.
func sees(a: int, b: int, b_is_low: bool) -> bool:
	return level.clear(a, b) and not (b_is_low and level.hides(b) and level.distance(a, b) > 1)


## Where a soldier can move to. Nobody can pass a hex where someone stands.
func reach(soldier: int) -> Reach:
	var s := soldiers[soldier]
	var taken := PackedByteArray()
	taken.resize(level.count)
	for other in known(s.side):
		if other.side == s.side or s.side == Squad.OURS:
			taken[other.hex] = 1
	for other in foes(s):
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
	_in_red = {}
	for s in _enemies():
		_follow(s)
		_sense(s)
	for s in _enemies():
		if over == "" and not s.is_out():
			Guards.act(self, s)
			_check_end()
	if over == "":
		for s in _enemies():
			_follow(s)
			_sense(s)
		for s in soldiers:
			if s.exposed and not s.is_out() and not _in_red.has(s.id) and not is_open:
				s.exposed = false
				for g: Group in groups.values():
					g.knows.erase(s.id)
				_say({"kind": "hidden", "id": s.id})
		_end_side()
		turn += 1
		_start_side(Squad.OURS)
	return _events


# Saving.


## The whole state, fit for JSON. JSON has no large whole numbers, so the seed is text.
func to_dict() -> Dictionary:
	return {"version": 1, "id": id, "name": name, "level": level_id, "win": win, "open": is_open, "over": over, "turn": turn, "side": side, "seed": str(seed_number), "drawn": drawn,
			"groups": groups.values().map(func(g: Group) -> Dictionary: return g.to_dict()),
			"soldiers": soldiers.map(func(s: Squad) -> Dictionary: return s.to_dict())}


## `on_level` is only for a level that has no file.
static func from_dict(d: Dictionary, on_level: Level = null) -> Mission:
	var m := on(on_level if on_level else Level.named(d.level), (d.seed as String).to_int())
	m.id = d.id
	m.name = d.name
	m.level_id = d.level
	m.win = d.win
	m.is_open = d.open
	m.over = d.over
	m.turn = int(d.turn)
	m.side = int(d.side)
	m.drawn = int(d.drawn)
	for one: Dictionary in d.groups:
		m.groups[one.name] = Group.from_dict(one)
	for one: Dictionary in d.soldiers:
		var s := Squad.from_dict(one)
		s.group = m.groups.get(one.group)
		s.id = m.soldiers.size()
		m.soldiers.append(s)
	return m


# What changes the state. Only for this class and Guards.


func move_now(s: Squad, hex: int) -> void:
	var plan := Plans.move(self, s, hex)
	_walk(s, plan.path, plan.pace)
	_settle()
	if s.side == Squad.OURS and not s.is_out():
		_noise(int(SquadType.data.moving[s.pace].noise), s.hex, s)
	_settle()


## An enemy goes along a path that it worked out itself.
func walk_now(s: Squad, path: PackedInt32Array) -> void:
	_walk(s, path, "walk")
	_settle()


func act_now(s: Squad, action: String, target: int) -> void:
	# Whether it may is decided by what its side knows, what it does by what is true.
	_do(s, action, target, Plans.of(self, s, action, target, s.hex, false))
	var noise := SquadType.number(action, "noise")
	if s.side == Squad.OURS and noise > 0:
		_noise(noise, target if action == "distract" else s.hex, s)
	_settle()


func face_now(s: Squad, facing: int) -> void:
	_face(s, facing)
	_sense(s)


## It looks in all directions, and then where it looked before.
func look_about(s: Squad) -> void:
	var facing := s.facing
	for d in 6:
		s.facing = d
		_sense(s, false)
	s.facing = facing
	_settle()


## It has seen nothing, and forgets about it. But the next time counts as the second.
func calm(g: Group) -> void:
	if g.mark == "?":
		g.mark = ""
		_say_mark(g)


func look_at(s: Squad, hex: int) -> void:
	_aim(s, hex, true)


func watch(s: Squad) -> void:
	s.watching = true
	_say({"kind": "watch", "id": s.id, "facing": s.facing})


## Every event goes through here, so nothing is told about an enemy you don't know.
func _say(event: Dictionary) -> void:
	for key: String in ["id", "target"]:
		if event.has(key) and soldiers[event[key]].side == Squad.THEIRS and not is_open and not soldiers[event[key]].spotted:
			if key == "target" or event.kind != "shot":
				return
			event.merge({"id": -1, "from": -1}, true)  # A bullet from nowhere.
			break
	_events.append(event)


## Whether an enemy is in view of any of yours.
func _is_in_view(s: Squad) -> bool:
	return is_open or soldiers.any(func(o: Squad) -> bool: return o.side == Squad.OURS and not o.is_out() and sees(o.hex, s.hex, s.is_low()))


## Takes in an enemy that is in view. True when you never saw it before.
func _look_at(s: Squad) -> bool:
	if s.is_out() or not _is_in_view(s):
		return false
	var is_new := s.last_hex < 0
	var was := s.spotted
	s.spotted = true
	s.last_hex = s.hex
	s.last_facing = s.facing
	s.last_turn = turn
	if not was and not is_open:
		_say({"kind": "spotted", "id": s.id, "at": s.hex, "facing": s.facing, "new": 1 if is_new else 0})
	return is_new


## In the enemy's turn you also lose who goes out of view.
func _follow(s: Squad) -> void:
	if _is_in_view(s):
		_look_at(s)
	elif s.spotted:
		_say({"kind": "lost", "id": s.id, "at": s.last_hex})
		s.spotted = false


## An enemy looks where it faces now.
func _sense(watcher: Squad, react: bool = true) -> void:
	if watcher.is_out() or is_open:
		return
	for s in soldiers:
		if s.side == Squad.OURS and not s.is_out():
			_perceive(watcher, s)
	if react:
		_settle()


func _perceive(watcher: Squad, s: Squad) -> void:
	if is_open:
		return
	var what := Senses.perceives_now(self, watcher, s)
	if watcher.group.knows.has(s.id) and sees(watcher.hex, s.hex, s.is_low()):
		watcher.group.knows[s.id] = s.hex
	if what != Senses.NOTHING:
		_in_red[s.id] = true
	if what == Senses.SEEN:
		_expose(s)
		_know(watcher.group, s.hex, s)
	elif what == Senses.NOTICED:
		_noticed[watcher.group] = s.hex


## A group knows that you are there, and with `s` also who and where.
func _know(g: Group, place: int, s: Squad = null) -> void:
	if is_open or not _is_alive(g):
		return
	if s and s.exposed and not g.knows.has(s.id):
		g.knows[s.id] = s.hex
	g.place = place
	if g.mark != "!":
		g.mark = "!"
		_turning[g] = true
		if side == Squad.THEIRS:
			g.found = turn
		_say_mark(g)


## Something is there. The second time, in a later round, it knows.
func _suspect(g: Group, place: int) -> void:
	if is_open or not _is_alive(g):
		return
	if g.mark != "!" and g.noticed > 0 and g.noticed < turn:
		_know(g, place)
		return
	g.place = place
	if g.mark == "!":
		return
	g.noticed = turn
	for s in soldiers:
		if s.group == g:
			s.errand = "go"
	_turning[g] = true
	if g.mark != "?":
		g.mark = "?"
		_say_mark(g)


func _say_mark(g: Group) -> void:
	for s in soldiers:
		if s.group == g and not s.is_out():
			_say({"kind": "mark", "id": s.id, "mark": g.mark, "at": s.hex})


func _is_alive(g: Group) -> bool:
	return soldiers.any(func(s: Squad) -> bool: return s.group == g and not s.is_out())


## After an action: who noticed something reacts, and turns to it.
func _settle() -> void:
	for g: Group in _noticed:
		_suspect(g, _noticed[g])
	_noticed = {}
	for g: Group in _turning:
		for s in soldiers:
			if s.group == g and not s.is_out():
				_aim(s, g.place, true)
	_turning = {}


## The friends of an enemy that falls: its own group, and who sees it.
func _miss(fallen: Squad) -> void:
	for other in _enemies():
		if other.group == fallen.group or (level.distance(other.hex, fallen.hex) <= int(Senses.numbers.light)
				and level.in_front(other.hex, other.facing, fallen.hex) and sees(other.hex, fallen.hex, false)):
			_know(other.group, fallen.hex)


func _expose(s: Squad) -> void:
	if s.side == Squad.OURS and not s.exposed and not s.is_out():
		s.exposed = true
		if not is_open:
			_say({"kind": "exposed", "id": s.id})


func _noise(noise: int, at: int, by: Squad) -> void:
	if noise == 0 or is_open:
		return
	_say({"kind": "noise", "level": noise, "at": at, "reach": Senses.carries(noise)})
	for other in _enemies():
		if not Senses.hears(self, other, noise, at):
			continue
		if by.attacked and at == by.hex and sees(other.hex, by.hex, false):
			_know(other.group, at, by)  # It looks up, and sees who does it.
		elif noise >= 3:
			_know(other.group, at)
		else:
			_suspect(other.group, at)


## Whoever attacks gives itself away.
func _attack(s: Squad) -> void:
	s.attacked = true
	if s.side == Squad.THEIRS:
		_look_at(s)
		for g: Group in groups.values():
			if g != s.group:
				_know(g, s.hex)
	_expose(s)


## Goes along a path step by step. A fire lane, a bullet or an enemy you didn't know can end it before the end.
func _walk(s: Squad, path: PackedInt32Array, pace: String) -> void:
	s.pace = pace
	s.moved = true
	var told := 0
	for i in range(1, path.size()):
		if soldiers.any(func(other: Squad) -> bool: return other.hex == path[i] and not other.is_out()):
			_say_move(s, path.slice(told, i))  # Someone it didn't know of stands there.
			return
		var was_seen := s.spotted
		s.hex = path[i]
		s.steps += 1
		if not s.pinned:
			s.facing = level.direction(path[i - 1], path[i])
		if s.side == Squad.THEIRS and not is_open:
			if not _is_in_view(s):
				if was_seen:
					_say_move(s, path.slice(told, i))
				told = i
			elif not was_seen:
				told = i
			_follow(s)
			var knew := [s.group.mark, s.group.knows.size()]
			_sense(s, false)
			if knew != [s.group.mark, s.group.knows.size()] or (s.group.mark != "?" and _noticed.has(s.group)):
				_say_move(s, path.slice(told, i + 1))  # It stops at what it finds.
				return
		var news := s.side == Squad.OURS and not is_open and _come_upon(s, path.slice(told, i + 1))
		if news:
			told = i
		var lanes := _lanes_at(s)
		var watchers := Plans.watchers_at(self, s, s.hex, s.is_low(), _watchers_of(s))
		if not lanes.is_empty() or not watchers.is_empty():
			_say_move(s, path.slice(told, i + 1))
			told = i
		for gunner in lanes:
			_fire_lane(gunner, s)
		for w: Dictionary in watchers:
			if not s.is_out():
				_shoot(soldiers[w.id], s, w)
		if s.is_out() or not lanes.is_empty():
			return
		if news and _stops:
			s.moved = i == path.size() - 1
			return
	_say_move(s, path.slice(told))


## One of yours takes a step: who comes into view, and who sees him. True when something of it was told, after the path so far.
func _come_upon(s: Squad, path: PackedInt32Array) -> bool:
	_stops = false
	var before := _events
	_events = []
	for other in soldiers:
		if other.side == Squad.THEIRS and not other.is_out():
			if _look_at(other):
				_stops = true
	for other in soldiers:
		if other.side == Squad.THEIRS and not other.is_out():
			_perceive(other, s)
	var news := _events
	_events = before
	if news.is_empty():
		return false
	_say_move(s, path)
	_events.append_array(news)
	return true


func _say_move(s: Squad, path: PackedInt32Array) -> void:
	if path.size() < 2:
		return
	_say({"kind": "move", "id": s.id, "path": path, "pace": s.pace if s.pace != "" else "walk", "facing": s.facing})


## The gunners whose fire lane someone is in.
func _lanes_at(s: Squad) -> Array[Squad]:
	return soldiers.filter(func(gunner: Squad) -> bool: return gunner.side != s.side and s.hex in gunner.lane)


## Who waits for someone like this, and knows him.
func _watchers_of(s: Squad) -> Array[Squad]:
	return soldiers.filter(func(other: Squad) -> bool: return other.watching and other.side != s.side and knows(other, s))


func _fire_lane(gunner: Squad, s: Squad) -> void:
	_attack(gunner)
	_say({"kind": "lane_fires", "id": gunner.id, "target": s.id, "from": gunner.hex, "at": s.hex})
	_attacked(s, gunner)
	_pin(s)
	_noise(SquadType.number("lane", "noise_fired"), gunner.hex, gunner)


func _do(s: Squad, action: String, target: int, plan: Dictionary) -> void:
	s.acted = true
	match action:
		"shoot":
			_shoot(s, soldiers[target], plan)
		"suppress":
			_attack(s)
			_aim(s, soldiers[target].hex)
			_say({"kind": "suppress", "id": s.id, "target": target, "from": s.hex, "at": soldiers[target].hex, "facing": s.facing})
			for other in Plans.burst(self, s, soldiers[target].hex):
				_pin(other)
				_attacked(other, s)
		"storm":
			var other := soldiers[target]
			var way := PackedInt32Array([s.hex, other.hex])
			_attack(s)
			_aim(s, other.hex)
			_say({"kind": "storm", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing})
			_hurt(other, SquadType.number("storm", "damage"))
			_attacked(other, s)
			if other.is_out():
				s.hex = other.hex
				_say_move(s, way)
		"grenades":
			_attack(s)
			s.uses.grenades -= 1
			_aim(s, target)
			_say({"kind": "grenade", "id": s.id, "from": s.hex, "at": target, "facing": s.facing, "left": s.uses.grenades})
			for other in Plans.blast(self, target, SquadType.number("grenades", "blast")):
				_hurt(other, SquadType.number("grenades", "damage"))
				if other.side != s.side:
					_attacked(other, s)
		"takedown":
			var other := soldiers[target]
			_aim(s, other.hex)
			_say({"kind": "takedown", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing})
			_hurt(other, SquadType.number("takedown", "damage"))
			_attacked(other, s)
		"distract":
			_aim(s, target)
			_say({"kind": "stone", "id": s.id, "from": s.hex, "at": target, "facing": s.facing})
		"lane":
			s.lane = Plans.lane_hexes(self, target)
			_aim(s, s.lane[0])
			_say({"kind": "lane", "id": s.id, "hexes": s.lane, "facing": s.facing})


## Always two numbers, so that what comes later doesn't depend on whether this one hit.
func _shoot(s: Squad, target: Squad, plan: Dictionary) -> void:
	var hit := _draw(100) < int(plan.chance)
	var damage := s.type.damage_min + _draw(s.type.damage_max - s.type.damage_min + 1)
	damage = mini(damage, target.strength) if hit else 0
	_attack(s)
	var watched := 1 if s.watching else 0
	s.watching = false
	_aim(s, target.hex)
	_say({"kind": "shot", "id": s.id, "target": target.id, "from": s.hex, "at": target.hex, "facing": s.facing, "watch": watched,
			"chance": plan.chance, "why": plan.why, "hit": 1 if hit else 0, "damage": damage, "strength": target.strength - damage})
	target.strength -= damage
	if target.is_out():
		_fall(target)
		return
	if plan.get("pins", false):
		_pin(target)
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
	if s.spotted:
		s.last_facing = s.facing


func _attacked(target: Squad, by: Squad) -> void:
	if target.is_out():
		return
	if target.side == Squad.THEIRS:
		_know(target.group, by.hex, by)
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
	if s.side == Squad.THEIRS:
		_miss(s)


func _enemies() -> Array[Squad]:
	return soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS and not s.is_out())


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
