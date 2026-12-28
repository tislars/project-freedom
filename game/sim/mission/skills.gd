class_name Skills
extends RefCounted
## What a veteran learnt: one more action, two or three to choose from for each type (design, section 9). Which and how much is in data/units.json. Works like Plans and Deeds: plan() changes nothing, do() does it.

const ALL: Array[String] = ["knife", "pull", "climb", "trap", "smoke", "cut_down", "go", "fuse", "patch"]
const LOW: Array[String] = ["low_wall", "sandbags", "hedge", "fence", "window"]  ## What someone can climb over.
const WAS := {"stow": "pull"}  ## Skills that gave way to another: who learnt it before has the new one.
const FRIENDS: Array[String] = ["go", "patch"]  ## Those that are for a friend.


## Those a type can choose from: {"id", "name", "text"}.
static func of_type(type: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for d: Dictionary in SquadType.data.skills:
		if d.type == type:
			list.append({"id": d.id, "name": d.name, "text": d.text})
	return list


static func plan(m: Mission, s: Squad, action: String, it: Dictionary, target: int, from: int) -> Dictionary:
	match action:
		"trap", "fuse":
			return Works.plan_charge(m, s, it, target, from, "A tripwire" if action == "trap" else "A charge")
		"climb":
			return _climb(m, s, it, target, from)
		"smoke":
			return Smoke.plan(m, s, it, target, from)
		"cut_down":
			return _cut_down(m, s, it, target, from)
	for other in Plans.whom(m, s, action):
		if other.id == target:
			match action:
				"knife":
					return _knife(m, s, it, other, from)
				"pull":
					return _pull(m, s, it, other, from)
				"go":
					return _go(m, s, it, other, from)
				"patch":
					return _patch(m, s, it, other, from)
	return Plans._no(it, 1, "No target", tip(s, action))


static func _knife(m: Mission, s: Squad, it: Dictionary, other: Squad, from: int) -> Dictionary:
	if not Plans._hides(m, s, from, true):
		return Plans._no(it, 2, "Not hidden", "The knife only works unseen. %s must get out of their sight first." % s.name)
	if m.level.distance(from, other.hex) > SquadType.number("knife", "range"):
		return Plans._no(it, 3, "Too far", "%s throws it up to %d hexes." % [s.name, SquadType.number("knife", "range")])
	if not m.sees(from, other.hex, other.is_low()):
		return Plans._no(it, 3, "No view", "%s must see him." % s.name)
	Works._sure(it)
	it.why = "hidden"
	it.if_unseen = 1
	Plans._harm(it, other, SquadType.number("knife", "damage"), SquadType.number("knife", "damage"), false)
	return it


## A takedown that also works through a window, and brings the body along.
static func _pull(m: Mission, s: Squad, it: Dictionary, other: Squad, from: int) -> Dictionary:
	it = Plans._takedown(m, s, it, other, from, true)
	if it.problem == "":
		it.lies = from
	return it


## Whether he can pull someone from there: next to him, with nothing in between but a window.
static func can_pull(m: Mission, from: int, at: int) -> bool:
	return m.level.can_stand(from) and m.level.distance(from, at) == 1 and m.level.between(from, at).all(func(line: Barrier) -> bool: return line.kind == "window")


static func _go(m: Mission, s: Squad, it: Dictionary, other: Squad, from: int) -> Dictionary:
	if other.acted:
		return Plans._no(it, 2, "Has acted", "%s has done his action already." % other.name)
	if other.pace == "" or other.again > 0:
		return Plans._no(it, 2, "No need" if other.pace == "" else "Has gone twice", "It is for a friend who has moved once, and hasn't acted.")
	if other.pinned:
		return Plans._no(it, 2, "Is pinned", "%s can't get up now." % other.name)
	if m.level.distance(from, other.hex) > SquadType.number("go", "range"):
		return Plans._no(it, 3, "Too far", "Up to %d hexes away." % SquadType.number("go", "range"))
	if not m.sees(from, other.hex, false):
		return Plans._no(it, 3, "No view", "%s must see him." % s.name)
	return Works._sure(it)


static func _patch(m: Mission, s: Squad, it: Dictionary, other: Squad, from: int) -> Dictionary:
	if other.strength >= other.type.strength:
		return Plans._no(it, 2, "Not hurt", "%s has all his strength." % other.name)
	if not m.level.is_next(from, other.hex):
		return Plans._no(it, 3, "Not near", "%s must stand next to him, with nothing in between." % s.name)
	return Works._sure(it)


static func _climb(m: Mission, s: Squad, it: Dictionary, target: int, from: int) -> Dictionary:
	if s.pinned:
		return Plans._no(it, 0, "Is pinned", "%s must keep his head down now." % s.name)
	var lines: Array[Barrier] = []
	if m.level.can_stand(target) and m.level.distance(from, target) == 1:
		lines = m.level.between(from, target)
	if lines.is_empty() or not lines.all(func(line: Barrier) -> bool: return line.kind in LOW):
		return Plans._no(it, 1, "Nothing there", tip(s, "climb"))
	if m.known(s.side).any(func(o: Squad) -> bool: return o != s and o.hex == target) or m.soldiers.any(func(o: Squad) -> bool: return o.is_down() and o.hex == target) or Tank.at(m, target):
		return Plans._no(it, 2, "No room", "Someone is there already.")
	return Works._sure(it)


static func _cut_down(m: Mission, s: Squad, it: Dictionary, target: int, from: int) -> Dictionary:
	if target < 0 or target >= m.level.count or m.level.distance(from, target) > s.type.reach:
		return Plans._no(it, 2, "Too far", "Range %d." % s.type.reach)
	if m.level.distance(from, target) > m.day.sight:
		return Plans._no(it, 2, "Too far", Plans.too_foggy(m))
	if line_before(m, target, from) == null:
		return Plans._no(it, 1, "Nothing there", tip(s, "cut_down"))
	return Works._sure(it) if m.sees(from, target, false) else Plans._no(it, 3, "No view", "%s must see it." % s.name)


## The hedge or wire right before a hex, for who shoots at it.
static func line_before(m: Mission, target: int, from: int) -> Barrier:
	if target == from or not m.level.can_stand(target):
		return null
	for i in m.level._near[target]:
		var it := m.level.barriers[i]
		if it.kind in ["hedge", "wire"] and Geometry.crosses_near(m.level.centre(target), m.level.centre(from), it.a, it.b, Level.LINE_COVER):
			return it
	return null


static func places(m: Mission, s: Squad, action: String, from: int, one: bool = false) -> PackedInt32Array:
	var list := PackedInt32Array()
	var hexes: Array = range(m.level.count) if action in ["cut_down", "smoke"] else [from] + range(6).map(func(d: int) -> int: return m.level._neighbour(from, d))
	for hex: int in hexes:
		if hex >= 0 and Plans.of(m, s, action, hex, from).problem == "":
			list.append(hex)
			if one:
				break
	return list


## Why there is nothing it could be for.
static func tip(s: Squad, action: String) -> String:
	match action:
		"knife", "pull":
			return "%s knows of no enemy." % s.name
		"climb":
			return "%s climbs over a low wall, a hedge or a fence, or through a window, right in front of him." % s.name
		"trap":
			return "There is no room for a tripwire next to %s." % s.name
		"smoke":
			return "%s can't throw smoke anywhere from here." % s.name
		"cut_down":
			return "%s sees no hedge or wire he can cut down from here." % s.name
		"fuse":
			return "There is no room for a charge next to %s." % s.name
	return "Nobody is there to help."


static func do(m: Mission, s: Squad, action: String, target: int) -> void:
	var takes: String = SquadType.data.actions[action].get("takes", action)
	if s.uses.has(takes):
		s.uses[takes] -= 1
	var at := target if action in Plans.ON_GROUND else m.soldiers[target].hex
	if action == "cut_down":
		Deeds._attack(m, s)
	m._aim(s, at)
	var event := {"kind": action, "id": s.id, "from": s.hex, "at": at, "facing": s.facing, "left": s.left(action)}
	if action not in Plans.ON_GROUND:
		event.target = target
	match action:
		"knife":
			m._say(event)
			m._hurt(m.soldiers[target], SquadType.number("knife", "damage"))
			m._attacked(m.soldiers[target], s)
		"pull":
			var other := m.soldiers[target]
			m._say(event)
			m._hurt(other, SquadType.number("takedown", "damage"))  # Who looks at him sees him go.
			m._attacked(other, s)
			if other.is_out():
				m._say({"kind": "dragged", "id": other.id, "from": other.hex, "at": s.hex})
				other.hex = s.hex
		"climb":
			m._say(event)
			Deeds.walk(m, s, PackedInt32Array([s.hex, target]), s.pace if s.pace != "" else "sneak")
			Nose.arrive(m, s)
		"trap":
			m.traps.append({"hex": target, "id": s.id})
			m._say(event)
		"smoke":
			Smoke.put(m, target)
			m._say(event)
		"cut_down":
			var line := line_before(m, target, s.hex)
			var point := Geometry.crossing(m.level.centre(target), m.level.centre(s.hex), line.a, line.b)
			m._say(event)
			m.change({"kind": "cut", "x": point.x, "y": point.y})
		"go":
			move_again(m.soldiers[target])
			m._say(event)
		"fuse":
			m.charges.append({"hex": target, "turn": m.turn, "job": 0, "fuse": m.turn + SquadType.number("fuse", "turns"), "id": s.id})
			m._say(event)
		"patch":
			var friend := m.soldiers[target]
			friend.strength = mini(friend.strength + SquadType.number("patch", "strength"), friend.type.strength)
			event.strength = friend.strength
			m._say(event)


## A second move, as far and as quiet as the first.
static func move_again(s: Squad) -> void:
	s.again = maxi(s.steps, 1)
	s.moved = false


## An enemy steps on a tripwire. True when there was one.
static func spring(m: Mission, s: Squad) -> bool:
	for trap in m.traps:
		if s.side == Squad.THEIRS and m.level.distance(trap.hex, s.hex) <= Tank.wide(s):
			m.traps.erase(trap)
			m._did(m.soldiers[trap.id], "trap_fires")
			m._say({"kind": "trap_fires", "at": trap.hex})
			for other in Plans.blast(m, trap.hex, SquadType.number("grenades", "blast")):
				m._hurt(other, SquadType.number("trap", "damage"))
			if Works.breaks_telephone(m, trap.hex):
				Works.break_telephone(m)
			Notice.noise(m, SquadType.number("trap", "noise_fired"), trap.hex, m.soldiers[trap.id])
			return true
	return false
