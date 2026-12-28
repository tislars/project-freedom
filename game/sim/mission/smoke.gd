class_name Smoke
extends RefCounted
## A cloud of smoke: a wall for sight on a hex and those round it (design, section 9). Nobody sees or shoots into it, out of it or through it, on either side, except at who is right next to him.
## Everything that looks asks Mission.sees(), and that asks here. Noise, stones, grenades and blasts go through it.

const NEAR := 80  ## How near to the middle of a hex in smoke a line must pass to be stopped, in centimetres: half a hex.


static func plan(m: Mission, s: Squad, it: Dictionary, target: int, from: int) -> Dictionary:
	var far := s.number("smoke", "range")
	if target < 0 or target >= m.level.count or m.level.distance(from, target) > far:
		return Plans._no(it, 2, "Too far", "%s throws up to %d hexes." % [s.name, far])
	if not m.level.clear(from, target):
		return Plans._no(it, 3, "No view", "A wall is in between. Throw through a window or a door.")
	if m.smokes.any(func(one: Dictionary) -> bool: return one.hex == target and one.till > m.turn):
		return Plans._no(it, 2, "No need", "Fresh smoke hangs there already.")
	return Works._sure(it)


## The hexes a cloud covers. It doesn't go through the wall of a house.
static func hexes(level: Level, hex: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	for other in level.count:
		if level.distance(hex, other) <= SquadType.number("smoke", "blast") and level.clear(hex, other):
			list.append(other)
	return list


static func _cloud(m: Mission, hex: int) -> Dictionary:
	return {"hex": hex, "hexes": Array(hexes(m.level, hex)), "till": m.turn + SquadType.number("smoke", "turns") - 1}


static func put(m: Mission, hex: int) -> void:
	m.smokes.append(_cloud(m, hex))


## Whether smoke is in the way between two hexes.
static func blocks(m: Mission, a: int, b: int) -> bool:
	if m.smokes.is_empty():
		return false
	var far := m.level.distance(a, b)
	if far <= 1 or (far == 2 and m.tanks.any(func(t: Squad) -> bool: return t.hex in [a, b])):  # A tank is a hex wider.
		return false
	var from := m.level.centres[a]
	var to := m.level.centres[b]
	for one in m.smokes:
		if Geometry.near(m.level.centres[one.hex], from, to, NEAR + Level.WIDE):
			for hex: int in one.hexes:
				if Geometry.near(m.level.centres[hex], from, to, NEAR):
					return true
	return false


## At the end of the enemy's turn: what has hung there long enough is gone.
static func lift(m: Mission) -> void:
	for one in m.smokes.filter(func(it: Dictionary) -> bool: return it.till <= m.turn):
		m.smokes.erase(one)
		m._say({"kind": "smoke_lifts", "at": one.hex})


## An answer as it would be with this smoke. Everything is as it was afterwards.
static func _as_if(m: Mission, smokes: Array[Dictionary], ask: Callable) -> Variant:
	var before := m.smokes
	m.smokes = smokes
	var answer: Variant = m.afresh(ask)
	m.smokes = before
	return answer


## The same with one cloud more.
static func with_one(m: Mission, hex: int, ask: Callable) -> Variant:
	var more := m.smokes.duplicate()
	more.append(_cloud(m, hex))
	return _as_if(m, more, ask)


## Whether something is so when the smoke has gone that lifts at the end of the enemy's next turn. False when none does.
static func once_lifted(m: Mission, ask: Callable) -> bool:
	var rest := m.smokes.filter(func(one: Dictionary) -> bool: return one.till > m.turn)
	return rest.size() < m.smokes.size() and _as_if(m, rest, ask)


## What a preview says of throwing it: whether he is hidden then, who could still shoot at him, and `saves`, who of yours nobody can shoot at any more. As far as his side can know.
static func foretell(m: Mission, s: Squad, target: int, from: int, result: Dictionary) -> void:
	var low: bool = result.pace != "walk" and not s.attacked
	var heard := Plans.noise_of(m, "smoke", target, from).y
	var turned := {}  # Who hears it looks there.
	for id: int in result.hears:
		var other := m.soldiers[id]
		if other.group.mark != "!" and not other.pinned and other.hex != heard and not other.type.is_tank:
			turned[id] = m.level.direction(other.hex, heard)
	var at_risk := func() -> Array:
		return m.soldiers.filter(func(o: Squad) -> bool: return o.side == s.side and not o.is_out() and not Plans.threats(m, o, from if o == s else o.hex, low if o == s else o.is_low()).is_empty()).map(func(o: Squad) -> int: return o.id)
	var after: Array = with_one(m, target, at_risk)
	result.saves = (at_risk.call() as Array).filter(func(id: int) -> bool: return id not in after)
	var left: Array = with_one(m, target, func() -> Array: return Plans.threats(m, s, from, low)).map(func(one: Dictionary) -> int: return one.id)
	result.threats = result.threats.filter(func(one: Dictionary) -> bool: return one.id in left)
	var is_seen: bool = result.eyes.any(func(eye: Dictionary) -> bool: return eye.sees == 1)
	result.hidden = 1 if not is_seen and with_one(m, target, func() -> bool: return Senses.is_hidden(m, s, from, s.is_still() and from == s.hex, low, true, turned)) else 0
