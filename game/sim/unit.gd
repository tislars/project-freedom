class_name Unit
extends RefCounted
## One unit in a battle.

const MAX_STRENGTH := 10
const PINNED := 6
const BROKEN := 12
const MOST_SUPPRESSION := 16  ## So a broken unit recovers in three quiet turns.

var id: int
var side: int
var kind: int
var type: UnitType
var name: String
var hex: int
var facing: int
var strength: int = MAX_STRENGTH
var suppression: int = 0
var broken: bool = false
var dug_in: bool = false
var alive: bool = true  ## False when destroyed or gone from the map.
var out: bool = false  ## Left over an exit, so not lost.
var saved: bool = false  ## Lost, but its side picked up the survivors.
var cut: int = 0  ## Ends of turns in a row without an open way home. More than 0 is cut off.
var shut: int = -1  ## About where that way is closed, a hex. Only its own side knows.
var order: Order = Order.new()
var aim: int = -1  ## The enemy it fires at first, until it gets another order.
var step: int = 0  ## How far along the order's path.
var points: int = 0  ## Movement points saved for the next hex.
var sprung: bool = false  ## The ambush has been triggered.
var fired: bool = false  ## Fired this turn, so it can be seen in cover.
var moved: bool = false  ## Entered a hex on this beat.
var arrived: bool = false  ## Reached the end of its path this turn.
var stopped: bool = false  ## An enemy ended its move this turn, before the end of its path.
var heading: int = -1  ## The way it last moved this turn, -1 if it stood still.

var on: int = -1  ## The tank it rides on, by unit id. It is then on the hex of that tank.
var rode: int = -1  ## The tank it was on this turn. It does nothing else in that turn.
var skills := PackedStringArray()  ## Learned in the campaign, as ids of Skill. In a view of an enemy, those that were seen.
var smoked: bool = false  ## Has used its smoke pots. Only its own side knows.


func pinned() -> bool:
	return suppression >= PINNED


func walking() -> bool:
	return order.moves() and step < order.path.size()


func rest_of_path() -> PackedInt32Array:
	return order.path.slice(step) if order.moves() else PackedInt32Array()


## Does it have this skill, and is it still the type of unit that can use it?
func can(skill: String) -> bool:
	return skill in skills and Skill.kind_of(skill) == kind


func able() -> PackedStringArray:
	return PackedStringArray(Array(skills).filter(can))


func rides() -> bool:
	return type.rides or can(Skill.RIDE_ALONG)


func state_name() -> String:
	return "Broken" if broken else ("Pinned" if pinned() else "Steady")


func copy() -> Unit:
	var u := Unit.new()
	u.id = id
	u.side = side
	u.kind = kind
	u.type = type
	u.name = name
	u.hex = hex
	u.facing = facing
	u.strength = strength
	u.suppression = suppression
	u.broken = broken
	u.dug_in = dug_in
	u.alive = alive
	u.out = out
	u.saved = saved
	u.cut = cut
	u.shut = shut
	u.order = order
	u.aim = aim
	u.step = step
	u.points = points
	u.sprung = sprung
	u.fired = fired
	u.moved = moved
	u.arrived = arrived
	u.stopped = stopped
	u.heading = heading
	u.on = on
	u.rode = rode
	u.skills = skills
	u.smoked = smoked
	return u
