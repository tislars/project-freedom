class_name Use
extends RefCounted
## What stands in a village and works for whoever is next to it (design, section 6): the rope of the church bell, at night the lamps, and a load that can fall, see Loads. Plans asks here what it would do, and Deeds has it done.


## The hexes of everything that can still be used.
static func things(m: Mission) -> PackedInt32Array:
	var list := PackedInt32Array(m.level.loads.keys())
	if m.is_open:  # They know everything already, but a load still hurts.
		return list
	if m.level.bell >= 0 and not m.level.is_rung:
		list.append(m.level.bell)
	list.append_array(PackedInt32Array(m.level.lamps.keys()))
	return list


## What stands on a hex: "bell", "lamp", "logs", "hoist", or "".
static func what(m: Mission, hex: int) -> String:
	return m.level.loads[hex].kind if m.level.loads.has(hex) else "bell" if is_bell(m, hex) else "lamp" if m.level.lamps.has(hex) else ""


## What someone on a hex can use: the hexes of those things, on his own or on the next.
static func near(m: Mission, from: int) -> PackedInt32Array:
	return PackedInt32Array(Array(things(m)).filter(func(hex: int) -> bool: return hex == from or m.level.can_touch(from, hex)))


static func is_bell(m: Mission, hex: int) -> bool:
	return hex >= 0 and hex == m.level.bell


static func plan(m: Mission, s: Squad, it: Dictionary, target: int, from: int) -> Dictionary:
	if target not in near(m, from):
		return Plans._no(it, 1, "Nothing there", "%s must stand next to something that works." % s.name)
	if m.level.loads.has(target):
		return Loads.plan(m, s, it, target, from)
	return Works._sure(it)


## The enemies his side knows of that would see this lamp go out, and go to light it again. Or this load come down.
static func notices(m: Mission, s: Squad, target: int) -> Array:
	if m.level.loads.has(target):
		return Loads.notices(m, s, target)
	if what(m, target) != "lamp":
		return []
	return m.foes(s).filter(func(other: Squad) -> bool: return looks_at(m, other, target)).map(func(other: Squad) -> int: return other.id)


## Whether someone would miss the light of a lamp now. It can be seen from as far as anything by day, or as far as the fog allows.
static func looks_at(m: Mission, s: Squad, lamp: int) -> bool:
	return not s.is_cold() and not s.type.is_tank and s.group.mark != "!" and m.level.distance(s.hex, lamp) <= mini(int(Senses.numbers.light), m.day.sight) \
			and (s.hex == lamp or m.level.in_front(s.hex, s.facing, lamp)) and m.level.clear(s.hex, lamp)


## A lamp that doesn't burn is something to go and look at, once for each time that it goes out.
static func miss(m: Mission, s: Squad) -> void:
	for lamp: int in m.level.dark_lamps:
		if lamp not in s.group.dark and looks_at(m, s, lamp):
			s.group.dark.append(lamp)
			m._noticed[s.group] = lamp
			m._saw.erase(s.group)
			m.hearsay.because(m, s.group, "lamp")


## The dark lamp next to him that he came for, or -1. Not once he knows that you are there.
static func to_light(m: Mission, s: Squad) -> int:
	if s.pinned or m.is_open or s.type.is_tank or s.group.mark == "!":
		return -1
	for lamp in s.group.dark:
		if s.hex == lamp or m.level.can_touch(s.hex, lamp):
			return lamp
	return -1


## He lights it again. That takes his turn.
static func light(m: Mission, s: Squad, lamp: int) -> void:
	var at: Vector2i = m.level.dark_lamps[lamp]
	m._say({"kind": "lit", "id": s.id, "from": s.hex, "at": lamp, "facing": s.facing})
	for g: Group in m.groups.values():
		g.dark = PackedInt32Array(Array(g.dark).filter(func(hex: int) -> bool: return hex != lamp))
	m.change({"kind": "lamp_lit", "x": at.x, "y": at.y})


## They come to look where it rang. So who rang may still go, if he hasn't moved this turn: Squad.rang.
static func do(m: Mission, s: Squad, target: int) -> void:
	m._aim(s, target)
	if m.level.loads.has(target):
		Loads.fall(m, s, target)
		return
	if what(m, target) == "lamp":
		var stands: Vector2i = m.level.lamps[target]
		m._say({"kind": "lamp", "id": s.id, "from": s.hex, "at": target, "facing": s.facing})
		m.change({"kind": "lamp_out", "x": stands.x, "y": stands.y})
		return
	var at := m.level.centre(target)
	s.rang = true
	m._say({"kind": "bell", "id": s.id, "from": s.hex, "at": target, "facing": s.facing})
	m.change({"kind": "bell", "x": at.x, "y": at.y})
