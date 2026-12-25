class_name Command
extends RefCounted
## The one budget of a side for everything special in a battle: the points it starts with, and the prices.

static var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/command.json"))


## The points of each side at the start of a battle of this many turns.
static func start(turns: int) -> int:
	return int(rules.points_long if turns >= int(rules.long) else rules.points)


static func price(what: String) -> int:
	return int(rules.prices[what])


## The most points this side's plan can cost, if everything in it happens. armed: its stopwatch is on.
static func cost(b: Battle, side: int, orders: Dictionary, armed: bool = false) -> int:
	var lights: Array[Order] = []
	for u in b.units:
		var o: Order = orders.get(u.id, u.order)
		if u.side == side and u.alive and o.waits() and not lights.any(o.waits_like):
			lights.append(o)
	var sum := lights.size() * price("signal")
	if orders.has(Battle.satcheler(side)):
		sum += price("satchel")
	if orders.has(Battle.flyer(side)) or not b.booked[side].is_empty():
		sum += price("flight")
	if not orders.is_empty() if b.stopped() else armed:
		sum += price("stopwatch")
	return sum
