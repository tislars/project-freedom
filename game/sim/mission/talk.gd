class_name Talk
extends RefCounted
## What an enemy lets slip to who watches him from near by (design, section 7): where other men are and what they do. Who knows about whom is in the mission's data, "slips".
## You see that he knows something, and never about whom before you hear it.


## Whether you see that an enemy knows something that you haven't heard yet.
static func knows_something(m: Mission, s: Squad) -> bool:
	return s.side == Squad.THEIRS and s.group.slips != "" and s in m.known(Squad.OURS)


## Whether someone who observes him from a hex hears it too.
static func is_heard(m: Mission, s: Squad, from: int) -> bool:
	return knows_something(m, s) and is_near(m, s, from)


static func is_near(m: Mission, s: Squad, from: int) -> bool:
	return m.level.distance(from, s.hex) <= SquadType.number("observe", "near")


## He tells of everyone with that name who still stands and whom you didn't know all about. You learn their orders, and where they are now.
static func hear(m: Mission, s: Squad) -> void:
	var about := m._enemies().filter(func(other: Squad) -> bool: return other.name == s.group.slips and other.group != s.group and not (other.spotted and other.group.observed))
	s.group.slips = ""
	_learn(m, about)
	m._say({"kind": "slipped", "id": s.id, "about": about.map(func(other: Squad) -> int: return other.id), "hexes": PackedInt32Array(about.map(func(other: Squad) -> int: return other.hex))})


## Your side knows of everyone with a role before it begins, as if you had just heard it: "told" in the data of a mission. Who could only have told of them has nothing left to say.
static func know(m: Mission, role: String) -> void:
	_learn(m, m._enemies().filter(func(s: Squad) -> bool: return s.group.role == role))
	for g: Group in m.groups.values():
		if g.slips != "" and m._enemies().all(func(s: Squad) -> bool: return s.name != g.slips or s.group == g or s.group.role == role):
			g.slips = ""


static func _learn(m: Mission, about: Array[Squad]) -> void:
	for other in about:
		other.group.observed = true
		if not other.spotted:
			other.told = true
			other.last_hex = other.hex
			other.last_facing = other.facing
			other.last_turn = m.turn


## Whom you only know of because you heard it: {"id", "hex", "inside"}, the house he is in or -1. Not any more once you see him, nor of the reserve once it goes looking. In a mission that starts suspicious it still waits.
static func told(m: Mission) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in m.soldiers:
		if s.told and not s.is_out() and (s.group.role != "reserve" or m.alarm == null or m.alarm.state == Alarm.QUIET or m.alarm.waits):
			list.append({"id": s.id, "hex": s.last_hex, "inside": m.level.house[s.last_hex]})
	return list
