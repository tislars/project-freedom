class_name Order
extends RefCounted
## What a unit is told to do. Never changed after it is given: a new wish is a new order.

enum { HOLD, MOVE, RUSH, AMBUSH, ASSAULT, BARRAGE, SMOKE, FALL_BACK, BRIDGE, BUY, LANE = 10, MAN = 11, RIDE = 12, FUSE = 13, BREAK_OFF = 14, FLIGHT = 15, SATCHEL = 16, SPECIALIST = 17, SWING = 18, RELIEVE = 19, NOISE = 20, POTS = 21 }
const STEEL := 22  ## No order of its own, but the button for an ambush with steel.

const NAMES: Array[String] = ["Hold", "Move", "Rush", "Ambush", "Assault", "Barrage", "Smoke", "Fall back", "Bridge", "Call in", "Fire lane", "Man the gun", "Ride", "", "", "", "", "", "Swing round", "Relieve", "Noise", "Smoke pots", "Wait for steel"]

enum { ARRIVED, PINNED, ENTERED }  ## What a signal is given for.

var type: int = HOLD
var path := PackedInt32Array()  ## The hexes to enter, without the one the unit is on. For BUY, the kinds of units. For LANE, the hexes to fire at.
var start: int = 1  ## The beat it starts on. For shells, the beat they land.
var facing: int = -1  ## For hold and ambush. -1 keeps the current one. For a gun that swings round, its new one. For a plane, where it flies to.
var target: int = -1  ## The hex shells land on, where the bridge comes, or the first one that a plane strikes.
var reach: int = 0  ## The distance at which an ambush opens fire.
var steel: bool = false  ## An ambush that lets everyone pass until a vehicle comes.
var who: int = -1  ## The tank to ride on, or the enemy that a barrage follows if scouts guide it, by unit id.
var mans: bool = false  ## After a storm: man the gun that its crew left there this turn.
var aim: int = -1  ## The enemy to fire at first whenever it can, by unit id. -1 leaves it to the unit.
var signaller: int = -1  ## The friend whose signal it waits for, by unit id. It then starts on the beat after that.
var signal_for: int = ARRIVED  ## At the end of its path, or when it sees this enemy pinned or broken, or one that enters an area.
var signal_at: int = -1  ## That enemy by unit id, or the middle of that area.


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


## Climbs on this tank and gets off on this beat, as close to that hex as it can. -1: behind the tank.
static func ride(tank: int, beat: int = Battle.BEATS, near: int = -1) -> Order:
	var o := Order.new()
	o.type = RIDE
	o.who = tank
	o.start = beat
	o.target = near
	return o


## Shells that scouts guide onto this enemy, which is on this hex now.
static func guided(enemy: int, hex: int, beat: int) -> Order:
	var o := shell(hex, beat)
	o.who = enemy
	return o


## Fires at these hexes instead of at enemies, until another order.
static func lane(hexes: PackedInt32Array, face: int) -> Order:
	var o := hold(face)
	o.type = LANE
	o.path = hexes
	return o


## Holds, and turns to this side at the start of this beat.
static func swing(face: int, beat: int) -> Order:
	var o := hold(face)
	o.type = SWING
	o.start = beat
	return o


## An ambush for vehicles only.
static func wait_for_steel(distance: int, face: int = -1) -> Order:
	var o := ambush(distance, face)
	o.steel = true
	return o


## Holds, and lets the engine roar on this beat.
static func noise(beat: int, face: int = -1) -> Order:
	var o := hold(face)
	o.type = NOISE
	o.start = beat
	return o


## Holds, and hides in smoke from the start of this beat.
static func pots(beat: int = 1, face: int = -1) -> Order:
	var o := hold(face)
	o.type = POTS
	o.start = beat
	return o


## Swaps places with the friend on this hex next to it.
static func relieve(hex: int, beat: int = 1) -> Order:
	return along(PackedInt32Array([hex]), RELIEVE, beat)


## Takes over the empty gun on its hex.
static func man(face: int = -1) -> Order:
	var o := hold(face)
	o.type = MAN
	return o


## Calls in new units. A turn's orders have it under Battle.buyer(side) instead of a unit.
static func buy(kinds: PackedInt32Array) -> Order:
	var o := Order.new()
	o.type = BUY
	o.path = kinds
	return o


## A plane for the next turn. A turn's orders have it under Battle.flyer(side) instead of a unit.
static func flight(mark: int, dir: int) -> Order:
	var o := Order.new()
	o.type = FLIGHT
	o.target = mark
	o.facing = dir
	return o


## Calls off the battle. A turn's orders have it under Battle.quitter(side) instead of a unit.
static func break_off() -> Order:
	var o := Order.new()
	o.type = BREAK_OFF
	return o


## Puts the charge under this bridge, to go off on this beat of this turn or the next (7 to 12). 0: not yet. A turn's
## orders have it under Battle.fuser(side) instead of a unit.
static func fuse(bridge_hex: int, beat: int) -> Order:
	var o := Order.new()
	o.type = FUSE
	o.target = bridge_hex
	o.start = beat
	return o


## Who comes along with which unit, which counts on turn 1 only, and the hex for the act or -1. A turn's orders have it
## under Battle.helper(side) instead of a unit.
static func specialist(who: int, unit_id: int, hex: int = -1) -> Order:
	var o := Order.new()
	o.type = SPECIALIST
	o.path = PackedInt32Array([who, unit_id])
	o.target = hex
	return o


## Papers about this place, for this unit to carry. A turn's orders have it under Battle.satcheler(side) instead of a unit.
static func satchel(carrier: int, place: int) -> Order:
	var o := Order.new()
	o.type = SATCHEL
	o.target = place
	o.aim = carrier
	return o


func moves() -> bool:
	return type == MOVE or type == RUSH or type == ASSAULT or type == FALL_BACK or type == RELIEVE


func shells() -> bool:
	return type == BARRAGE or type == SMOKE


func waits() -> bool:
	return signaller >= 0


## The same order, to start on a signal instead of a beat.
func on_signal(who: int, what: int, where: int = -1) -> Order:
	var o := from_dict(to_dict())
	o.start = Battle.BEATS + 1
	o.signaller = who
	o.signal_for = what
	o.signal_at = where
	return o


## The same order, to start on this beat.
func on_beat(beat: int) -> Order:
	var o := from_dict(to_dict())
	o.start = beat
	o.signaller = -1
	return o


## Do both orders wait for the same signal?
func waits_like(o: Order) -> bool:
	return signaller == o.signaller and signal_for == o.signal_for and signal_at == o.signal_at


## The same order, with or without manning the gun after a storm.
func manning(on: bool) -> Order:
	var o := from_dict(to_dict())
	o.mans = on
	return o


## The same order, with its front to this side.
func turned(face: int) -> Order:
	var o := from_dict(to_dict())
	o.facing = face
	return o


func aimed_at(enemy: int) -> Order:
	var o := from_dict(to_dict())
	o.aim = enemy
	return o


func to_dict() -> Dictionary:
	return {"type": type, "path": Array(path), "start": start, "facing": facing, "target": target, "reach": reach, "steel": steel, "mans": mans, "who": who, "aim": aim, "signaller": signaller, "signal_for": signal_for, "signal_at": signal_at}


static func from_dict(d: Dictionary) -> Order:
	var o := Order.new()
	o.type = int(d.type)
	for h: float in d.path:
		o.path.append(int(h))
	o.start = int(d.start)
	o.facing = int(d.facing)
	o.target = int(d.target)
	o.reach = int(d.reach)
	o.steel = d.get("steel", false)
	o.who = int(d.get("who", -1))
	o.mans = d.get("mans", false)
	o.aim = int(d.aim)
	o.signaller = int(d.get("signaller", -1))
	o.signal_for = int(d.get("signal_for", ARRIVED))
	o.signal_at = int(d.get("signal_at", -1))
	return o
