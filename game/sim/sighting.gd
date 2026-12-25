class_name Sighting
extends RefCounted
## What one side knows about one enemy unit.

var id: int
var hex: int
var kind: int = -1  ## -1 when only its engine was heard, or this side was told where it is.
var name: String = ""
var strength: int = Unit.MAX_STRENGTH
var suppression: int = 0
var broken: bool = false
var dug_in: bool = false
var facing: int = 0
var heading: int = -1
var on: int = -1  ## The tank it rode on when it was last seen, by unit id.
var lane := PackedInt32Array()  ## The hexes it was seen firing at as a fire lane.
var cut: int = 0  ## Ends of turns in a row that it was cut off, as far as this side can tell.
var skills := PackedStringArray()  ## What it can do that others can't. Seen together with its type.
var turn: int = 0  ## When this was last true.
var seen: bool = false  ## In sight right now.
var told: bool = false  ## Only known from the radio post or prisoners, so this could be anything.
var prisoners: bool = false  ## It was prisoners who told.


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
	s.on = on
	s.lane = lane
	s.cut = cut
	s.skills = skills
	s.turn = turn
	s.seen = seen
	s.told = told
	s.prisoners = prisoners
	return s
