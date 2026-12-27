class_name Finds
extends RefCounted
## Something small that lies off your way (design, section 8): one in a mission at most, and never needed for the job. Whoever of yours stands on it takes it along, and it is only yours when he gets home.
## Where it lies is in the mission's data, "find". What each kind is and does is in data/units.json, "finds".

const THERE := "there"
const CARRIED := "carried"
const HOME := "home"
const LOST := "lost"

static var all: Dictionary = SquadType.data.finds


## After each action: does one of yours stand on it?
static func take(m: Mission) -> void:
	if m.find.is_empty() or m.find.has("by"):
		return
	var at := hex(m)
	for s in m.soldiers:
		if s.side == Squad.OURS and not s.is_out() and s.hex == at:
			m.find.by = s.id
			m._say({"kind": "took", "id": s.id, "at": at, "find": m.find.kind})
			return


static func hex(m: Mission) -> int:
	return m.level.at(int(m.find.hex[0]), int(m.find.hex[1]))


## Whether it still lies there, or what became of who has it. "" when the mission has none.
static func state(m: Mission) -> String:
	if m.find.is_empty():
		return ""
	if not m.find.has("by"):
		return THERE
	var who := m.soldiers[m.find.by]
	if who.fate == "":
		return CARRIED if m.over == "" else HOME  # Where nobody has to leave, all are home at the end.
	return HOME if who.fate == "home" else LOST


## What the briefing says: what lies there, and what it is good for.
static func words(find: Dictionary) -> String:
	return (all[find.kind].there as String).format({"where": find.where})
