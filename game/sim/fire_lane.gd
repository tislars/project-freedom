class_name FireLane
extends RefCounted
## Three connected hexes that a machine gun fires at, whoever is there.

const LENGTH := 3  ## In hexes. One more for a gun that learned to.
const FRESH := 1  ## Extra suppression on the beat a unit walks in, or on to the next hex of the lane.


## Can this unit fire at this hex as part of a lane? Smoke and darkness don't matter.
static func covers(map: BattleMap, u: Unit, h: int) -> bool:
	return h >= 0 and h < map.count and h != u.hex and map.gap(u.hex, h) <= u.type.range_max and map.clear(u.hex, h)


static func most(u: Unit) -> int:
	return LENGTH + int(u.can(Skill.LONG_LANE))


static func problem(map: BattleMap, u: Unit, o: Order) -> String:
	if u.type.lane == 0:
		return "Only machine guns can do that"
	if o.path.size() < LENGTH or o.path.size() > most(u):
		return "A fire lane is three hexes next to each other"
	for i in o.path.size():
		if not covers(map, u, o.path[i]):
			return "The gun can't fire there"
		if o.path.find(o.path[i]) != i or (i > 0 and map.gap(o.path[i - 1], o.path[i]) != 1):
			return "A fire lane is three hexes next to each other"
	if o.facing < 0 or not _faces(map, u.hex, o.facing, o.path):
		return "The whole lane must be in front of the gun"
	return ""


static func _faces(map: BattleMap, from: int, facing: int, hexes: PackedInt32Array) -> bool:
	for h in hexes:
		if not map.in_front(from, facing, h):
			return false
	return true


## The way to face to have all these hexes in front: as now if that works. -1 when it can't be done.
static func facing_for(map: BattleMap, from: int, now: int, hexes: PackedInt32Array) -> int:
	for d: int in [now, map.toward(from, hexes[hexes.size() / 2]), 0, 1, 2, 3, 4, 5]:
		if _faces(map, from, d, hexes):
			return d
	return -1


## The lane over the busiest hexes, or null when there is hardly any traffic within reach.
## traffic: how many routes pass each hex. shut: hexes to stay off, because friends are there.
static func best(b: Battle, u: Unit, traffic: PackedInt32Array, shut: Dictionary) -> Order:
	var most := LENGTH - 1
	var lane: Order = null
	var open := {}
	for h in b.map.count:
		if b.map.gap(u.hex, h) <= u.type.range_max and not shut.has(h) and covers(b.map, u, h):
			open[h] = true
	for first: int in open:
		for d in 6:
			var second := b.map.near[first * 6 + d]
			if not open.has(second):
				continue
			for e in 6:
				var third := b.map.near[second * 6 + e]
				if third == first or not open.has(third) or traffic[first] + traffic[second] + traffic[third] <= most:
					continue
				var hexes := PackedInt32Array([first, second, third])
				var face := facing_for(b.map, u.hex, u.facing, hexes)
				if face >= 0:
					most = traffic[first] + traffic[second] + traffic[third]
					lane = Order.lane(hexes, face)
	return _longer(b, u, traffic, open, lane) if lane != null and most(u) > LENGTH else lane


## The same lane with the busiest hex at one of its ends, if the gun can cover that too.
static func _longer(b: Battle, u: Unit, traffic: PackedInt32Array, open: Dictionary, lane: Order) -> Order:
	var longest := lane
	var gain := 0
	for end: int in [0, LENGTH - 1]:
		for d in 6:
			var h := b.map.near[lane.path[end] * 6 + d]
			if not open.has(h) or h in lane.path or traffic[h] <= gain:
				continue
			var hexes := PackedInt32Array([h]) + lane.path if end == 0 else lane.path + PackedInt32Array([h])
			var face := facing_for(b.map, u.hex, u.facing, hexes)
			if face >= 0:
				gain = traffic[h]
				longest = Order.lane(hexes, face)
	return longest
