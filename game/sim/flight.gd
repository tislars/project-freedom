class_name Flight
extends RefCounted
## A plane that crosses the map in a straight line along one of the six directions, a turn after it was asked for.
## The hex it strikes and its direction say everything else: the line, the edge it comes from and the beat.

const MOST := 2  ## Per side in a battle.
const SPEED := 4  ## Hexes per beat.
const SPEED_LARGE := 6  ## The same on a large map.
const WIDE := 24  ## A map with more columns than this is large.
const LENGTH := 3  ## Hexes that it strikes, from the marked one on.
const SOFT := 3  ## Attack on soldiers.
const HARD := 4  ## Attack on vehicles.
const PRESS := 4  ## Suppression of a strike.


static func speed(map: BattleMap) -> int:
	return SPEED_LARGE if map.width > WIDE else SPEED


## All hexes it flies over, from edge to edge.
static func way(map: BattleMap, mark: int, dir: int) -> PackedInt32Array:
	var from := mark
	while map.near[from * 6 + (dir + 3) % 6] >= 0:
		from = map.near[from * 6 + (dir + 3) % 6]
	var line := PackedInt32Array()
	while from >= 0:
		line.append(from)
		from = map.near[from * 6 + dir]
	return line


## The beat on which it strikes.
static func beat(map: BattleMap, mark: int, dir: int) -> int:
	return way(map, mark, dir).find(mark) / speed(map) + 1


## The hexes it strikes. Fewer when the map ends.
static func struck(map: BattleMap, mark: int, dir: int) -> PackedInt32Array:
	var hexes := PackedInt32Array()
	while mark >= 0 and hexes.size() < LENGTH:
		hexes.append(mark)
		mark = map.near[mark * 6 + dir]
	return hexes


## Where both sides hear it come from.
static func edge(map: BattleMap, mark: int, dir: int) -> String:
	var from := way(map, mark, dir)[0]
	if from % map.width == 0 and dir in [0, 1, 5]:
		return "west"
	if from % map.width == map.width - 1 and dir in [2, 3, 4]:
		return "east"
	return "north" if from < map.width else "south"


## The flights that would do this side most harm, at most one per direction: {mark, dir}, the worst first.
## moments: how the turn in which it flies could begin. from: the only edge it can come from, "" for any.
static func worst(moments: Array[Battle], side: int, from: String = "") -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if moments.is_empty():
		return list
	var map := moments[0].map
	var beats := _beats(map)
	var passed := Battle.STOP if moments[0].stopped() else 0
	var harm := {}  # mark * 6 + dir to what it does, all moments together.
	for b in moments:
		for u in b.units:
			if not u.alive:
				continue
			var value := PRESS + 2 * maxi(0, (HARD if u.type.vehicle else SOFT) - b._shelter(u))
			if u.side != side:
				value *= -2
			var there := places(map, u, passed)
			for n in there.size():
				if n > 0 and there[n] == there[n - 1]:
					continue
				var until := n
				while until + 1 < there.size() and there[until + 1] == there[n]:
					until += 1
				for dir in 6:
					var mark := there[n]
					for i in LENGTH:
						if mark < 0:
							break
						var key := mark * 6 + dir
						if beats[key] > maxi(n, passed) and beats[key] <= until + 1:
							harm[key] = harm.get(key, 0) + value
						mark = map.near[mark * 6 + (dir + 3) % 6]
	var best := {}
	var keys := harm.keys()
	keys.sort()
	for key: int in keys:
		var dir := key % 6
		if harm[key] > harm.get(best.get(dir, -1), 0) and (from == "" or edge(map, key / 6, dir) == from):
			best[dir] = key
	var order: Array = best.values()
	order.sort_custom(func(a: int, b: int) -> bool: return harm[a] > harm[b] if harm[a] != harm[b] else a < b)
	for key: int in order:
		list.append({"mark": key / 6, "dir": key % 6})
	return list


## The beat of every flight at once, by mark * 6 + dir.
static func _beats(map: BattleMap) -> PackedByteArray:
	var all := PackedByteArray()
	all.resize(map.count * 6)
	var pace := speed(map)
	for h in map.count:
		for dir in 6:
			if map.near[h * 6 + (dir + 3) % 6] >= 0:
				continue
			var at := h
			var i := 0
			while at >= 0:
				all[at * 6 + dir] = i / pace + 1
				at = map.near[at * 6 + dir]
				i += 1
	return all


## Where this unit is on each beat if nothing stops it. passed: the beats of this turn that are over.
static func places(map: BattleMap, u: Unit, passed: int) -> PackedInt32Array:
	var all := PackedInt32Array()
	var at := u.hex
	var step := u.step
	var points := u.points
	var goes := u.walking() and not u.pinned() and not u.broken
	for b in range(1, Battle.BEATS + 1):
		if goes and b > passed and b >= u.order.start:
			points += u.type.speed
			while step < u.order.path.size():
				var cost := map.step_cost(at, u.order.path[step], u.type.foot)
				if cost == 0 or points < cost:
					break
				points -= cost
				at = u.order.path[step]
				step += 1
		all.append(at)
	return all
