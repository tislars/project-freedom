class_name Together
extends RefCounted
## Two of yours strike in the same moment, each another enemy, so neither of those sees the other fall. Each does what he could do alone, from where he stands.
## `with` is who strikes along: {"id", "action", "target"}. The screen asks for all of it through Mission.

const SILENT: Array[String] = ["takedown", "knock_out", "pull", "knife"]  ## What can be done together. The first that someone can do is offered first: a knife is used up.


## Who could strike at the same time as he does this, how and whom.
static func find(m: Mission, s: Squad, action: String, target: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if not _can(m, s, action, target):
		return list
	for other in m.soldiers:
		if other.side != Squad.OURS or other == s:
			continue
		for how in SILENT:
			if other.can(how):
				for foe in m.foes(other):
					if foe.id != target and _can(m, other, how, foe.id):
						list.append({"id": other.id, "action": how, "target": foe.id})
	return list


## Both previews, and who sees either of them fall: {"problem", "tip", "first", "second", "seen_by"}.
static func preview(m: Mission, s: Squad, action: String, target: int, with: Dictionary) -> Dictionary:
	if with not in find(m, s, action, target):
		return {"problem": "Not together", "tip": "Both must be hidden and in place, with an action left, and each at another enemy.", "first": {}, "second": {}, "seen_by": []}
	var first := Plans.preview(m, s, action, target, -1)
	var second := Plans.preview(m, m.soldiers[with.id], with.action, with.target, -1)
	return {"problem": "", "tip": "", "first": first, "second": second, "seen_by": witnesses(first, second, [target, with.target])}


## Who sees either of them fall, without the two who do.
static func witnesses(first: Dictionary, second: Dictionary, fall: Array) -> Array:
	var seen_by: Array = []
	for id: int in first.seen_by + second.seen_by:
		if id not in fall and id not in seen_by:
			seen_by.append(id)
	return seen_by


## Who sees one of them fall only gets to know it once both have, and by then those two can't.
static func do(m: Mission, s: Squad, action: String, target: int, with: Dictionary) -> void:
	var other := m.soldiers[with.id]
	var first := Plans.of(m, s, action, target, s.hex, false)
	var second := Plans.of(m, other, with.action, with.target, other.hex, false)
	for who: Squad in [s, other]:
		Coat.drop(m, who)  # Before the blows, so that these stay side by side.
	m._say({"kind": "together", "ids": [s.id, other.id], "targets": [target, with.target]})
	m._waits = true
	Deeds.do(m, s, action, target, first)
	Deeds.do(m, other, with.action, with.target, second)
	m._waits = false
	Notice.tell_witnesses(m)
	Notice.settle(m)


## Whether he can do this now, in silence and unseen.
static func _can(m: Mission, s: Squad, action: String, target: int) -> bool:
	return action in SILENT and s.side == Squad.OURS and Plans.of(m, s, action, target, s.hex).problem == "" and m.is_hidden(s.id)
