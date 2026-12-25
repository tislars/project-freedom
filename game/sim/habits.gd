class_name Habits
extends RefCounted
## What the enemy's troops see of how you fight in one battle: at most one mark per line of his file (HisFile).
## Call see() after every beat. It judges what they see at that moment, and later sightings change nothing.

const EARLY := 2  ## Whoever is close by the end of this turn came early.
const CLOSE := 3
const APART := 3  ## Units further apart than this are in two groups.

var marks: Dictionary = {}  ## Line to mark. A line without a mark: they didn't see it.
var _most: int = 0  ## The most units they saw at once.


func see(b: Battle) -> void:
	var seen: Array[Unit] = []
	for u in b.units:
		var s: Sighting = b.known[1].get(u.id)
		if u.side == 0 and u.alive and not u.broken and u.on < 0 and u.kind != UnitType.SCOUTS and s != null and s.seen:
			seen.append(u)
	if seen.size() > _most:
		_most = seen.size()
		if _most > 1:
			marks.groups = "one" if _together(b, seen) else "two"
	if marks.has("pace"):
		return
	for u in seen:
		if u.moved and b.units.any(func(e: Unit) -> bool: return e.side == 1 and e.alive and b.map.gap(u.hex, e.hex) <= CLOSE):
			marks.pace = "early" if b.turn <= EARLY else "late"
			marks.lead = "infantry" if u.type.foot else "tanks"
			return


func _together(b: Battle, list: Array[Unit]) -> bool:
	var group: Array[Unit] = [list[0]]
	var i := 0
	while i < group.size():
		for u in list:
			if not u in group and b.map.gap(u.hex, group[i].hex) <= APART:
				group.append(u)
		i += 1
	return group.size() == list.size()
