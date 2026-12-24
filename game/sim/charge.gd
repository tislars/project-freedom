class_name Charge
extends RefCounted
## The one charge of the defender, on maps that have it: under which bridge, when it goes off, and what the attacker knows.

const LOSS := 6  ## The strength it costs whoever is on the bridge.
const SHOCK := 6  ## The suppression on the hexes around it.
const LONGEST := 2 * Battle.BEATS  ## The beats the clock can run: this turn and the next.
const PULL := 2  ## The beats in a row on the bridge that it takes to pull the charge out.

var bridges := PackedInt32Array()  ## Where it can be. Both sides know.
var hex: int = -1  ## Where it is. -1 in the view of an attacker who hasn't found it.
var live: bool = true  ## It is still there. Both sides know.
var clock: int = 0  ## The beat it goes off, counted from the start of this turn. 0 when not set. Never in the attacker's view.
var searched := PackedInt32Array()  ## The bridges the attacker has looked at. Never in the defender's view.
var pulling: int = 0  ## Beats in a row that a soldier has worked on it.
var wreck: int = -1  ## The bridge that it blew up.


func copy() -> Charge:
	var c := Charge.new()
	c.bridges = bridges
	c.hex = hex
	c.live = live
	c.clock = clock
	c.searched = searched.duplicate()
	c.pulling = pulling
	c.wreck = wreck
	return c


## Why the defender can't do this now, or "" when it can. The target is the bridge, the start the beat, 0 for not yet.
func problem(o: Order, turn: int) -> String:
	if not live:
		return "The charge is gone"
	if clock > 0:
		return "The clock is running, and nothing can stop it"
	if o.start < 0 or o.start > LONGEST:
		return "There is no such beat"
	if o.target != hex and (turn > 1 or not o.target in bridges):
		return "The charge stays where it is"
	return ""


## The bridges it can be under, for all the attacker knows.
func suspects() -> PackedInt32Array:
	if hex >= 0:
		return PackedInt32Array([hex])
	return PackedInt32Array(Array(bridges).filter(func(h: int) -> bool: return not h in searched))
