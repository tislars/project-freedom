class_name Conditions
extends RefCounted
## The weather, season and time of day of a battle, read from data/conditions.json. Both sides know them.

const HEARING := 8

static var all: Array[Conditions] = _load()

var id: String
var name: String
var note: String  ## The rule in one line.
var less: int  ## Hexes taken off everyone's sight in the open.
var limit: int  ## The furthest anyone but scouts can see.
var limit_scouts: int
var until: int  ## The last turn of that limit, 0 when it stays.
var flash: bool  ## Whoever fires is seen from the normal distance.
var hearing: int
var mud: bool  ## Vehicles are slow on open ground.
var ice: bool  ## Soldiers can cross the river.
var no_digging: bool
var look: Dictionary  ## For the view only.


static func _load() -> Array[Conditions]:
	var list: Array[Conditions] = []
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/conditions.json")):
		var c := Conditions.new()
		c.id = d.id
		c.name = d.name
		c.note = d.note
		c.less = int(d.get("less", 0))
		c.limit = int(d.get("limit", 99))
		c.limit_scouts = int(d.get("limit_scouts", 99))
		c.until = int(d.get("until", 0))
		c.flash = d.get("flash", false)
		c.hearing = int(d.get("hearing", HEARING))
		c.mud = d.get("mud", false)
		c.ice = d.get("ice", false)
		c.no_digging = d.get("no_digging", false)
		c.look = d.look
		list.append(c)
	return list


static func named(wanted: String) -> Conditions:
	for c in all:
		if c.id == wanted:
			return c
	push_error("Unknown conditions " + wanted)
	return all[0]


## Can planes fly on this turn? Not in rain, in fog or at night.
func flies(turn: int) -> bool:
	return less == 0 and not limits(turn)


func limits(turn: int) -> bool:
	return limit < 99 and (until == 0 or turn <= until)
