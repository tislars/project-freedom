class_name Sighting
extends RefCounted
## What one side knows about one enemy unit.

const ENGINE := "Engine noise"  ## The names of contacts of which the type isn't known.
const UNKNOWN := "Unknown unit"

var id: int
var hex: int
var kind: int = -1  ## -1 when only its engine was heard, or prisoners told where it is.
var name: String = ""
var strength: int = Unit.MAX_STRENGTH
var suppression: int = 0
var broken: bool = false
var dug_in: bool = false
var facing: int = 0
var heading: int = -1
var lane := PackedInt32Array()  ## The hexes it was seen firing at as a fire lane.
var cut: int = 0  ## Ends of turns in a row that it was cut off, as far as this side can tell.
var turn: int = 0  ## When this was last true.
var told: bool = false  ## Known from prisoners, and not seen or heard since.
var seen: bool = false  ## In sight right now.


func copy() -> Sighting:
	var s := Sighting.new()
	s.id = id
	s.hex = hex
	s.kind = kind
	s.name = name
	s.strength = strength
	s.suppression = suppression
	s.broken = broken
	s.dug_in = dug_in
	s.facing = facing
	s.heading = heading
	s.lane = lane
	s.cut = cut
	s.turn = turn
	s.told = told
	s.seen = seen
	return s
