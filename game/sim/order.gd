class_name Order
extends RefCounted
## What a unit is told to do. Never changed after it is given: a new wish is a new order.

enum { HOLD, MOVE, RUSH, AMBUSH, ASSAULT, BARRAGE }

const NAMES: Array[String] = ["Hold", "Move", "Rush", "Ambush", "Assault", "Barrage"]

var type: int = HOLD
var path := PackedInt32Array()  ## The hexes to enter, without the one the unit is on.
var start: int = 1  ## The beat it starts on. For a barrage, the beat it lands.
var facing: int = -1  ## For hold and ambush. -1 keeps the current one.
var target: int = -1  ## The hex a barrage lands on.
var reach: int = 0  ## The distance at which an ambush opens fire.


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


static func shell(hex: int, beat: int) -> Order:
	var o := Order.new()
	o.type = BARRAGE
	o.target = hex
	o.start = beat
	return o


func moves() -> bool:
	return type == MOVE or type == RUSH or type == ASSAULT


func to_dict() -> Dictionary:
	return {"type": type, "path": Array(path), "start": start, "facing": facing, "target": target, "reach": reach}


static func from_dict(d: Dictionary) -> Order:
	var o := Order.new()
	o.type = int(d.type)
	for h: float in d.path:
		o.path.append(int(h))
	o.start = int(d.start)
	o.facing = int(d.facing)
	o.target = int(d.target)
	o.reach = int(d.reach)
	return o
