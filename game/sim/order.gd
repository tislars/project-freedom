class_name Order
extends RefCounted
## What a unit is told to do. Never changed after it is given: a new wish is a new order.

enum { HOLD, MOVE, RUSH, AMBUSH, ASSAULT, BARRAGE, SMOKE, FALL_BACK, BRIDGE, BUY, LANE = 10 }

const NAMES: Array[String] = ["Hold", "Move", "Rush", "Ambush", "Assault", "Barrage", "Smoke", "Fall back", "Bridge", "Call in", "Fire lane"]

var type: int = HOLD
var path := PackedInt32Array()  ## The hexes to enter, without the one the unit is on. For BUY, the kinds of units. For LANE, the hexes to fire at.
var start: int = 1  ## The beat it starts on. For shells, the beat they land.
var facing: int = -1  ## For hold and ambush. -1 keeps the current one.
var target: int = -1  ## The hex shells land on, or where the bridge comes.
var reach: int = 0  ## The distance at which an ambush opens fire.
var aim: int = -1  ## The enemy to fire at first whenever it can, by unit id. -1 leaves it to the unit.


static func hold(face: int = -1) -> Order:
	var o := Order.new()
	o.facing = face
	return o


static func ambush(distance: int, face: int = -1) -> Order:
	var o := hold(face)
	o.type = AMBUSH
	o.reach = distance
	return o


static func along(way: PackedInt32Array, kind: int = MOVE, beat: int = 1) -> Order:
	var o := Order.new()
	o.type = kind
	o.path = way
	o.start = beat
	return o


static func shell(hex: int, beat: int, kind: int = BARRAGE) -> Order:
	var o := Order.new()
	o.type = kind
	o.target = hex
	o.start = beat
	return o


static func bridge(hex: int) -> Order:
	var o := Order.new()
	o.type = BRIDGE
	o.target = hex
	return o


## Fires at these hexes instead of at enemies, until another order.
static func lane(hexes: PackedInt32Array, face: int) -> Order:
	var o := hold(face)
	o.type = LANE
	o.path = hexes
	return o


## Calls in new units. A turn's orders have it under Battle.buyer(side) instead of a unit.
static func buy(kinds: PackedInt32Array) -> Order:
	var o := Order.new()
	o.type = BUY
	o.path = kinds
	return o


func moves() -> bool:
	return type == MOVE or type == RUSH or type == ASSAULT or type == FALL_BACK


func shells() -> bool:
	return type == BARRAGE or type == SMOKE


func aimed_at(enemy: int) -> Order:
	var o := from_dict(to_dict())
	o.aim = enemy
	return o


func to_dict() -> Dictionary:
	return {"type": type, "path": Array(path), "start": start, "facing": facing, "target": target, "reach": reach, "aim": aim}


static func from_dict(d: Dictionary) -> Order:
	var o := Order.new()
	o.type = int(d.type)
	for h: float in d.path:
		o.path.append(int(h))
	o.start = int(d.start)
	o.facing = int(d.facing)
	o.target = int(d.target)
	o.reach = int(d.reach)
	o.aim = int(d.aim)
	return o
