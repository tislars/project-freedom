class_name Stopwatch
extends RefCounted
## When a side may stop a turn halfway: only for something that it couldn't have known (ADR-049).

const NEAR := 5  ## How close to its units a new enemy has to be.
const WORSE: Array[String] = ["", "Stopped", "Pinned", "Broken", "Lost"]


## Can this side pay for new orders?
static func ready(b: Battle, side: int) -> bool:
	return b.command[side] >= Command.price("stopwatch")


## What has gone wrong with the units of this side in this turn so far, unit id to a word.
static func trouble(b: Battle, side: int) -> Dictionary:
	var found := {}
	for u in b.units:
		if u.side != side or not b._stood.has(u.id):
			continue
		var what := "Lost" if not u.alive else (u.state_name() if u.broken or u.pinned() else ("Stopped" if u.stopped else ""))
		if what != "":
			found[u.id] = what
	return found


## Keeps the worst of both for each unit, in the first.
static func worst(all: Dictionary, more: Dictionary) -> void:
	for id: int in more:
		if WORSE.find(more[id]) > WORSE.find(all.get(id, "")):
			all[id] = more[id]


## What this side didn't expect: {unit, hex, text}. foreseen: the trouble that its forecast had told of, on any beat.
static func surprises(b: Battle, side: int, foreseen: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for id: int in b.known[side]:
		var s: Sighting = b.known[side][id]
		if s.kind >= 0 and not b._knew[side].has(id) and b.units.any(func(u: Unit) -> bool: return u.side == side and u.alive and b.map.gap(u.hex, s.hex) <= NEAR):
			found.append({"unit": id, "hex": s.hex, "text": "New"})
	var now := trouble(b, side)
	for id: int in now:
		if WORSE.find(now[id]) > WORSE.find(foreseen.get(id, "")):
			found.append({"unit": id, "hex": b.unit(id).hex, "text": now[id]})
	return found


## The new orders that the computer gives for this side in a stopped turn, or none.
static func answer(b: Battle, side: int, foreseen: Dictionary, leader: Dictionary = {}) -> Dictionary:
	var why := surprises(b, side, foreseen) if ready(b, side) else ([] as Array[Dictionary])
	if why.is_empty():
		return {}
	return AI.new().stop(b.view(side), side, PackedInt32Array(why.map(func(s: Dictionary) -> int: return s.hex)), leader)


## The trouble that this side's own forecast tells of, with these orders of its own.
static func foresee(b: Battle, side: int, orders: Dictionary) -> Dictionary:
	return Forecast.make(b, side, orders, {}, {}).trouble if ready(b, side) else {}


## Plays a turn between two computers, who can both stop it.
static func play(b: Battle, orders: Dictionary) -> void:
	var foreseen := range(2).map(func(side: int) -> Dictionary: return foresee(b, side, orders))
	b.begin(orders)
	b.play(Battle.STOP)
	var again := answer(b, 0, foreseen[0])
	again.merge(answer(b, 1, foreseen[1], b.commander))
	b.redirect(again)
	b.play(Battle.BEATS)
