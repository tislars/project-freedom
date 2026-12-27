class_name Coat
extends RefCounted
## The borrowed coat, ADR-101: one of yours puts on the coat of a fallen enemy, and from afar he is one of them. It only buys distance.
## A mission has one when its data says who can wear it. He is still yours, and blue: the enemy is mistaken, not you.


## Who knows his men by face: an old hand, and an officer. You can tell both by their looks.
static func knows_faces(watcher: Squad) -> bool:
	return watcher.stays or watcher.type.is_officer


## Whether an enemy takes him for a friend at first sight. Never who knows his men, nor who knows that you are there. A dog isn't asked: it smells him in any coat, see Nose.
static func fools(watcher: Squad) -> bool:
	return not knows_faces(watcher) and not watcher.is_cold() and watcher.group.mark != "!"


## What an enemy makes of him so many hexes away, instead of `what` he would make of him without it: nothing from afar, and near by something isn't right.
static func seems(watcher: Squad, far: int, what: int) -> int:
	if not fools(watcher):
		return what
	return Senses.NOTHING if far > near() else mini(what, Senses.NOTICED)


## Up to this many hexes away they look twice.
static func near() -> int:
	return int(Senses.numbers.coat)


## Whether there is still a coat in this mission for him to wear.
static func is_for(m: Mission, s: Squad) -> bool:
	return m.coat != "" and s.side == Squad.OURS and s.type.id == m.coat and not m.is_open


## The hexes with a fallen enemy whose coat he can take from there. Only men you had in view when they fell, so a hex never gives one away.
static func places(m: Mission, s: Squad, from: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	if is_for(m, s) and Plans.why_no_action(m, s) == "":
		for other in m.soldiers:
			if other.side == Squad.THEIRS and other.is_out() and other.spotted and not other.type.is_tank and other.hex not in list and (other.hex == from or m.level.is_next(from, other.hex)):
				list.append(other.hex)
	return list


static func plan(m: Mission, s: Squad, action: String, it: Dictionary, target: int, from: int) -> Dictionary:
	if action == "coat_off":
		return Works._sure(it) if s.coat else Plans._no(it, 0, "No coat", "%s wears his own." % s.name)
	if not is_for(m, s):
		return Plans._no(it, 0, "Can't do", "There is no coat here that %s can wear." % s.name)
	if m.alarm and m.alarm.is_on():
		return Plans._no(it, 1, "Too late", "In the alarm they look everyone in the face.")
	if target not in places(m, s, from):
		return Plans._no(it, 1, "Not here", "%s must stand next to a fallen enemy." % s.name)
	return Works._sure(it)


## Whether an action gives him away for what he is, so the coat is gone.
static func ends(action: String) -> bool:
	return action in Plans.ATTACKS or action in Plans.FELLS or action == "coat_off"


static func put_on(m: Mission, s: Squad, target: int) -> void:
	m.coat = ""
	s.coat = true
	m._aim(s, target)
	m._say({"kind": "coat", "id": s.id, "at": target, "on": 1})


## For good: nobody is fooled by it twice.
static func drop(m: Mission, s: Squad) -> void:
	if s.coat:
		s.coat = false
		m._say({"kind": "coat", "id": s.id, "at": s.hex, "on": 0})


static func drop_all(m: Mission) -> void:
	for s in m.soldiers:
		drop(m, s)
