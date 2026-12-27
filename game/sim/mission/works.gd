class_name Works
extends RefCounted
## What an engineer does to the place: charges, and opening what is closed. Plans asks here what it would do, and Deeds has it done.
## A charge is {"hex", "turn", "job"}. With "job" 1 it is the big one that a mission is about, on all hexes of its place, and anyone can set it off.


## The charges a soldier could set off, now or later.
static func charges_of(m: Mission, s: Squad) -> Array[Dictionary]:
	return m.charges.filter(func(c: Dictionary) -> bool: return s.side == Squad.OURS and not c.has("fuse") and (c.job == 1 or s.can("charge")))


static func _charge_at(m: Mission, s: Squad, hex: int) -> Dictionary:
	for c in charges_of(m, s):
		if c.hex == hex:
			return c
	return {}


static func plan_charge(m: Mission, s: Squad, plan: Dictionary, target: int, from: int, what: String = "A charge") -> Dictionary:
	if not m.level.is_next(from, target):
		return Plans._no(plan, 2, "Not near", "%s goes on a hex next to %s, with nothing in between." % [what, s.name])
	if m.known(s.side).any(func(o: Squad) -> bool: return o.hex == target) or (m.charges + m.traps).any(func(c: Dictionary) -> bool: return c.hex == target) or Tank.at(m, target):
		return Plans._no(plan, 2, "No room", "Something is there already.")
	return _sure(plan)


static func plan_open(m: Mission, s: Squad, plan: Dictionary, target: int, from: int) -> Dictionary:
	if not _is_closed(m, from, target) and not is_telephone(m, from, target):
		return Plans._no(plan, 1, "Nothing there", tip_open(s))
	if m.opening.any(func(o: Dictionary) -> bool: return o.hexes == [from, target] or o.hexes == [target, from]):
		return Plans._no(plan, 1, "Nearly done", "It is ready next turn.")
	plan.turns = s.number("open", "turns")
	return _sure(plan)


static func plan_set_off(m: Mission, s: Squad, plan: Dictionary, target: int, from: int) -> Dictionary:
	var it := _charge_at(m, s, target)
	if it.is_empty():
		return Plans._no(plan, 1, "No charge", "There is no charge there.")
	if it.turn >= m.turn:
		return Plans._no(plan, 2, "Next turn", "It can go off from next turn on.")
	for hit in _harmed(m, it, s, from):
		if hit.who.side == s.side or hit.who in m.known(s.side):
			Plans._harm(plan, hit.who, hit.damage, hit.damage, false)
	return _sure(plan)


static func _sure(plan: Dictionary) -> Dictionary:
	plan.chance = 100
	plan.why = "always"
	return plan


## Whether only things he can open are between two neighbours.
static func _is_closed(m: Mission, from: int, to: int) -> bool:
	if not m.level.can_stand(to) or m.level.distance(from, to) != 1:
		return false
	var lines := m.level.between(from, to)
	return not lines.is_empty() and lines.all(func(it: Barrier) -> bool: return it.kind in Level.CAN_OPEN)


static func tip_open(s: Squad) -> String:
	return "%s opens wire, hedges and locked doors, or cuts a telephone, right in front of him." % s.name


## Whether someone on a hex can cut the telephone on the next.
static func is_telephone(m: Mission, from: int, to: int) -> bool:
	return to == m.level.telephone and not m.level.is_cut_off and m.level.can_touch(from, to)


## Whether a grenade or a charge that goes off on a hex breaks the telephone.
static func breaks_telephone(m: Mission, hex: int) -> bool:
	return m.level.telephone >= 0 and not m.level.is_cut_off and m.level.distance(hex, m.level.telephone) <= 1 and m.level.clear(hex, m.level.telephone)


## The same for a charge that lies there already: the big one goes off on all its hexes.
static func set_off_breaks(m: Mission, s: Squad, target: int) -> bool:
	return Array(hexes_of(m, _charge_at(m, s, target))).any(func(hex: int) -> bool: return breaks_telephone(m, hex))


## From now on nobody can call the reinforcements (Alarm).
static func break_telephone(m: Mission) -> void:
	var at := m.level.centre(m.level.telephone)
	m.change({"kind": "telephone", "x": at.x, "y": at.y})


static func is_door(m: Mission, from: int, to: int) -> bool:
	return _is_closed(m, from, to) and m.level.between(from, to).any(func(it: Barrier) -> bool: return it.kind == "locked_door")


## Where these make sense from a hex.
static func places(m: Mission, s: Squad, action: String, from: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	if action == "set_off":
		for c in charges_of(m, s):
			list.append(c.hex)
	else:
		for d in 6:
			list.append(m.level._neighbour(from, d))
	return PackedInt32Array(Array(list).filter(func(hex: int) -> bool: return hex >= 0 and Plans.of(m, s, action, hex, from).problem == ""))


static func hexes_of(m: Mission, charge: Dictionary) -> PackedInt32Array:
	return m.level.places[m.win.place] if charge.job == 1 else PackedInt32Array([charge.hex])


## Who a charge touches when it goes off: {"who", "damage"}. `s` stands on `from`. Who stands on a bridge that goes, goes with it.
static func _harmed(m: Mission, charge: Dictionary, s: Squad, from: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var hexes := hexes_of(m, charge)
	for who in m.soldiers:
		var at := from if who == s else who.hex
		if who.is_down() and charge.job == 1 and at in hexes and m.level.ground[at] == "bridge":
			list.append({"who": who, "damage": 0})
		if who.is_out():
			continue
		var damage := 0
		for hex in hexes:
			var far := m.level.distance(hex, at)
			if far <= SquadType.number("charge", "blast_far") and m.level.blast_reaches(hex, at):
				damage = maxi(damage, SquadType.number("charge", "damage" if far <= SquadType.number("charge", "blast") else "damage_far"))
		if charge.job == 1 and at in hexes and m.level.ground[at] == "bridge":
			damage = who.strength
		if damage > 0:
			list.append({"who": who, "damage": damage})
	return list


static func place_charge(m: Mission, s: Squad, target: int) -> void:
	s.uses.charge -= 1
	m._aim(s, target)
	m.charges.append({"hex": target, "turn": m.turn, "job": 0})
	m._say({"kind": "charge", "id": s.id, "from": s.hex, "at": target, "facing": s.facing, "left": s.uses.charge})


## Opens it for the start of your next turn, or at once for who is quick.
static func start_opening(m: Mission, s: Squad, target: int) -> void:
	m._aim(s, target)
	m.opening.append({"hexes": [s.hex, target], "turn": m.turn + s.number("open", "turns")})
	m._say({"kind": "open", "id": s.id, "from": s.hex, "at": target, "facing": s.facing, "what": "telephone" if target == m.level.telephone else m.level.between(s.hex, target)[0].kind, "now": 1 if s.number("open", "turns") == 0 else 0})
	if s.number("open", "turns") == 0:
		finish_openings(m)


static func finish_openings(m: Mission) -> void:
	var ready := m.opening.filter(func(o: Dictionary) -> bool: return o.turn <= m.turn)
	m.opening = m.opening.filter(func(o: Dictionary) -> bool: return o not in ready)
	for o: Dictionary in ready:
		if is_telephone(m, o.hexes[0], o.hexes[1]):
			break_telephone(m)
		var level := m.level
		for it in level.between(o.hexes[0], o.hexes[1]):
			var point := Geometry.crossing(level.centre(o.hexes[0]), level.centre(o.hexes[1]), it.a, it.b)
			m.change({"kind": "unlock" if it.kind == "locked_door" else "cut", "x": point.x, "y": point.y})


static func set_off(m: Mission, s: Squad, target: int) -> void:
	blow(m, s, _charge_at(m, s, target))


## The charges with a fuse go off by themselves, at the end of the enemy's turn.
static func burn_down(m: Mission) -> void:
	for it: Dictionary in m.charges.filter(func(c: Dictionary) -> bool: return c.has("fuse") and c.fuse <= m.turn):
		blow(m, m.soldiers[it.id], it)
		Notice.noise(m, SquadType.number("set_off", "noise"), it.hex, m.soldiers[it.id])
		Notice.settle(m)


static func blow(m: Mission, s: Squad, it: Dictionary) -> void:
	var target: int = it.hex
	m.charges.erase(it)
	if it.job == 0:
		m._did(s, "blast")
	var hexes := hexes_of(m, it)
	m._say({"kind": "blast", "id": s.id, "at": target, "hexes": hexes, "job": it.job})
	for hit in _harmed(m, it, s, s.hex):
		if hit.who.is_down():
			m._lose(hit.who)
			continue
		if it.job == 1 and hit.who.side == Squad.OURS and hit.who.hex in hexes and m.level.ground[hit.who.hex] == "bridge":
			hit.who.fallen = true  # Nobody gets him out of the river.
		m._hurt(hit.who, hit.damage)
	if Array(hexes).any(func(hex: int) -> bool: return breaks_telephone(m, hex)):
		break_telephone(m)
	for hex in hexes:
		m.change({"kind": "blast", "x": m.level.centre(hex).x, "y": m.level.centre(hex).y})
	if it.job == 1:
		m.change({"kind": "gone", "hexes": Array(hexes)})
		m.job.set_state(m, "done")
