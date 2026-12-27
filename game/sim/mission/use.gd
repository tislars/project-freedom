class_name Use
extends RefCounted
## What stands in a village and works for whoever is next to it (design, section 6): the rope of the church bell. Plans asks here what it would do, and Deeds has it done.


## The hexes of everything that can still be used.
static func things(m: Mission) -> PackedInt32Array:
	var list := PackedInt32Array()
	if m.is_open:  # They know everything already.
		return list
	if m.level.bell >= 0 and not m.level.is_rung:
		list.append(m.level.bell)
	return list


## What stands on a hex: "bell", or "".
static func what(m: Mission, hex: int) -> String:
	return "bell" if is_bell(m, hex) else ""


## What someone on a hex can use: the hexes of those things, on his own or on the next.
static func near(m: Mission, from: int) -> PackedInt32Array:
	return PackedInt32Array(Array(things(m)).filter(func(hex: int) -> bool: return hex == from or m.level.can_touch(from, hex)))


static func is_bell(m: Mission, hex: int) -> bool:
	return hex >= 0 and hex == m.level.bell


static func plan(m: Mission, s: Squad, it: Dictionary, target: int, from: int) -> Dictionary:
	if target not in near(m, from):
		return Plans._no(it, 1, "Nothing there", "%s must stand next to a bell rope." % s.name)
	return Works._sure(it)


## They come to look where it rang. So who rang may still go, if he hasn't moved this turn: Squad.rang.
static func do(m: Mission, s: Squad, target: int) -> void:
	var at := m.level.centre(target)
	m._aim(s, target)
	s.rang = true
	m._say({"kind": "bell", "id": s.id, "from": s.hex, "at": target, "facing": s.facing})
	m.change({"kind": "bell", "x": at.x, "y": at.y})
