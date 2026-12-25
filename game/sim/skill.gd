class_name Skill
extends RefCounted
## What units learn in the campaign, read from data/skills.json. A path has two skills, and belongs to one type of unit.

const FOLLOW := "follow"
const PRISONERS := "prisoners"
const TRENCH := "trench"
const LAST_OUT := "last_out"
const SWING := "swing"
const LONG_LANE := "long_lane"
const RELIEVE := "relieve"
const RIDE_ALONG := "ride_along"
const LIE_LOW := "lie_low"
const READ_ON := "read_on"
const NOISE := "noise"
const SLIP_AWAY := "slip_away"
const ROLL_ON := "roll_on"
const SMOKE_POTS := "smoke_pots"
const ON_THE_MOVE := "on_the_move"
const WAIT_FOR_STEEL := "wait_for_steel"

static var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json"))
static var _all: Dictionary = _index()  ## Skill id to {name, text, kind, path}.


static func _index() -> Dictionary:
	var all := {}
	for p: Dictionary in rules.paths:
		for s: Dictionary in p.skills:
			all[s.id] = s.merged({"kind": UnitType.index(p.type), "path": p.name})
	return all


static func about(id: String) -> Dictionary:
	return _all[id]


## The type of unit that can use this skill. A crew without its gun can't.
static func kind_of(id: String) -> int:
	return _all[id].kind


## The paths for this type of unit, by its id.
static func paths(type: String) -> Array:
	return rules.paths.filter(func(p: Dictionary) -> bool: return p.type == type)


## The skills of a unit with so many battles behind it on this path. Path "": none yet.
static func learned(battles: int, path: String) -> PackedStringArray:
	var got := PackedStringArray()
	for p: Dictionary in rules.paths:
		if p.id == path:
			for i in 2:
				if battles >= int(rules[["first", "second"][i]]):
					got.append(p.skills[i].id)
	return got


## What this unit can do that others can't, in one sentence per skill. "" for a unit without skills.
static func tell(skills: PackedStringArray) -> String:
	if skills.is_empty():
		return ""
	return "%s: %s" % [about(skills[0]).path, ", and ".join(Array(skills).map(func(id: String) -> String: return about(id).text))]
