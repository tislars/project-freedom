class_name Loads
extends RefCounted
## A load that someone lets fall (design, section 6): logs that roll away over a few hexes, or bricks that drop from a hoist on one. Which hexes is data, the rest is one rule. Use asks here for what it is.
## It looks like an accident. So it gives nobody away, and nobody knows from it that you are there.


## Where they hear it and come to look: the last hex it hits.
static func place(m: Mission, hex: int) -> int:
	return m.level.loads[hex].hits[-1]


## Who is on its hexes, yours too, with `s` on `from`. Not in a tank: that doesn't feel it.
static func _under(m: Mission, s: Squad, hex: int, from: int) -> Array[Squad]:
	return m.soldiers.filter(func(who: Squad) -> bool: return not who.is_out() and not who.type.is_tank and (from if who == s else who.hex) in m.level.loads[hex].hits)


## What it would do. An enemy he doesn't know of isn't told.
static func plan(m: Mission, s: Squad, it: Dictionary, target: int, from: int) -> Dictionary:
	it.hexes = m.level.loads[target].hits
	for who in _under(m, s, target, from):
		if who.side == s.side or who in m.known(s.side):
			Plans._harm(it, who, SquadType.number("use", "damage_load"), SquadType.number("use", "damage_load"), false)
	return Works._sure(it)


## The enemies his side knows of that would see it come down, and go to look. Not who is under it.
static func notices(m: Mission, s: Squad, target: int) -> Array:
	return m.foes(s).filter(func(other: Squad) -> bool: return other.hex not in m.level.loads[target].hits and _sees(m, other, m.level.loads[target].hits)).map(func(other: Squad) -> int: return other.id)


static func _sees(m: Mission, other: Squad, hits: PackedInt32Array) -> bool:
	return not other.is_cold() and other.group.mark != "!" and Array(hits).any(func(hex: int) -> bool:
		return m.level.distance(other.hex, hex) <= Senses.sight(m, hex) and m.level.in_front(other.hex, other.facing, hex) and m.sees(other.hex, hex, false))


## It comes down. They come to look, so who let it go may still go, as at the bell (Squad.rang). Whoever sees it wonders, also who sees a friend under it: see Notice.miss().
static func fall(m: Mission, s: Squad, target: int) -> void:
	var what: Dictionary = m.level.loads[target]
	var at := place(m, target)
	m._say({"kind": "load", "id": s.id, "from": s.hex, "at": target, "facing": s.facing, "what": what.kind, "hexes": Array(what.hits)})
	var under := _under(m, s, target, s.hex)
	s.rang = true
	m.change({"kind": "load", "x": what.stands.x, "y": what.stands.y, "what": what.kind, "hexes": Array(what.hits)})
	var damage := SquadType.number("use", "damage_load")
	m._accident = true
	for who in under:
		who.crushed = who.strength <= damage
		m._hurt(who, damage)
	m._accident = false
	for other in m._enemies():
		if not m.is_open and _sees(m, other, what.hits):
			m.hearsay.because(m, other.group, "accident", at)
			m._noticed[other.group] = at
			m._saw.erase(other.group)
