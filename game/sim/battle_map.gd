class_name BattleMap
extends RefCounted
## The ground: hexes, terrain, distances, lines of sight and routes. Shared by all copies of a battle.
##
## A hex is a number: row * width + column. Odd rows are shifted half a hex to the right.
## Directions count anticlockwise: 0 east, 1 north-east, 2 north-west, 3 west, 4 south-west, 5 south-east.

const DIRS: Array[Vector3i] = [
	Vector3i(1, -1, 0), Vector3i(1, 0, -1), Vector3i(0, 1, -1), Vector3i(-1, 1, 0), Vector3i(-1, 0, 1), Vector3i(0, -1, 1)
]
const FAR := 1 << 20
const ICE_COST := 12
const MUD_COST := 8
const WRECK_COST := 12

var width: int
var height: int
var count: int
var kinds := PackedStringArray()
var cover := PackedInt32Array()
var foot_cost := PackedInt32Array()
var wheel_cost := PackedInt32Array()
var blocks := PackedByteArray()
var hill := PackedByteArray()
var road := PackedByteArray()
var near := PackedInt32Array()  ## Six neighbours per hex, -1 where the map ends.
var cubes: Array[Vector3i] = []
var home: Array[PackedInt32Array] = []  ## Per side and foot/wheels: the cost of the way back to its own edge.
var next_home: Array[PackedInt32Array] = []  ## In the same order: the next hex on that way, -1 at the edge.
var _ahead: Dictionary = {}  ## See ahead().
var _sight := PackedByteArray()  ## 0 not worked out yet, 1 blocked, 2 clear.
var _bearing := PackedByteArray()
var _gap := PackedByteArray()
var _wrecked: BattleMap  ## This map after its charge has gone off, to work that out only once.


func _init(rows: Array = [], weather: Conditions = Conditions.all[0]) -> void:
	if rows.is_empty():
		return
	var terrain: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/terrain.json"))
	height = rows.size()
	width = (rows[0] as String).length()
	count = width * height
	near.resize(count * 6)
	for h in count:
		var letter: String = (rows[h / width] as String)[h % width]
		var t: Dictionary = terrain[letter]
		kinds.append(letter)
		cover.append(int(t.cover))
		foot_cost.append(ICE_COST if weather.ice and letter == "~" else int(t.foot))
		wheel_cost.append(MUD_COST if weather.mud and letter == "." else int(t.wheels))
		blocks.append(1 if t.blocks else 0)
		hill.append(1 if t.hill else 0)
		road.append(1 if t.road else 0)
		var r := h / width
		var x := h % width - (r - (r & 1)) / 2
		cubes.append(Vector3i(x, -x - r, r))
	for h in count:
		for d in 6:
			near[h * 6 + d] = at_cube(cubes[h] + DIRS[d])
	_sight.resize(count * count)
	_bearing.resize(count * count)
	_gap.resize(count * count)
	for a in count:
		for b in count:
			var v := cubes[a] - cubes[b]
			_gap[a * count + b] = maxi(absi(v.x), maxi(absi(v.y), absi(v.z)))
	_find_ways_home()


func _find_ways_home() -> void:
	home.clear()
	next_home.clear()
	for side in 2:
		for foot in 2:
			home.append(_way_home(side, foot == 1))


## Another map with the same ground, so two threads can each look up lines of sight.
func copy() -> BattleMap:
	var m := BattleMap.new()
	m.width = width
	m.height = height
	m.count = count
	m.kinds = kinds.duplicate()
	m.cover = cover
	m.foot_cost = foot_cost.duplicate()
	m.wheel_cost = wheel_cost.duplicate()
	m.blocks = blocks
	m.hill = hill
	m.road = road.duplicate()
	m.near = near
	m.cubes = cubes
	m.home = home.duplicate()
	m.next_home = next_home.duplicate()
	m._sight = _sight.duplicate()
	m._bearing = _bearing.duplicate()
	m._gap = _gap
	return m


## A map with a bridge on this hex. Other copies of the battle keep the old one.
func with_bridge(h: int) -> BattleMap:
	var m := copy()
	m.kinds[h] = "b"
	m.foot_cost[h] = 6
	m.wheel_cost[h] = 6
	m.road[h] = 1
	m._find_ways_home()
	return m


## A map on which this bridge is blown up: slow for soldiers, and no way through for the rest.
func with_wreck(h: int) -> BattleMap:
	if _wrecked == null or _wrecked.kinds[h] != "w":
		_wrecked = copy()
		_wrecked.kinds[h] = "w"
		_wrecked.foot_cost[h] = WRECK_COST
		_wrecked.wheel_cost[h] = 0
		_wrecked.road[h] = 0
		_wrecked._find_ways_home()
	return _wrecked


## A map to find routes on for foot units that can use this ford.
func with_ford(h: int) -> BattleMap:
	var m := copy()
	m.foot_cost[h] = Specialist.FORD_COST
	return m


func at(column: int, row: int) -> int:
	return row * width + column


func at_cube(c: Vector3i) -> int:
	var col := c.x + (c.z - (c.z & 1)) / 2
	if c.z < 0 or c.z >= height or col < 0 or col >= width:
		return -1
	return c.z * width + col


func gap(a: int, b: int) -> int:
	return _gap[a * count + b]


## The directions from a that point best at b, as bits. Two bits when b lies exactly in between.
func bearing(a: int, b: int) -> int:
	var key := a * count + b
	if _bearing[key] == 0 and a != b:
		var v := cubes[b] - cubes[a]
		var best := -FAR
		var bits := 0
		for d in 6:
			var dot := DIRS[d].x * v.x + DIRS[d].y * v.y + DIRS[d].z * v.z
			if dot > best:
				best = dot
				bits = 0
			if dot == best:
				bits |= 1 << d
		_bearing[key] = bits
	return _bearing[key]


## One direction from a to b.
func toward(a: int, b: int) -> int:
	var bits := bearing(a, b)
	for d in 6:
		if bits & (1 << d):
			return d
	return 0


## Is b in front of a unit on a that faces this way? The front is three hex sides wide.
func in_front(a: int, facing: int, b: int) -> bool:
	return bearing(a, b) & front_bits(facing) != 0


## The hexes in front within this distance that can be seen from here, without smoke.
func ahead(from: int, facing: int, distance: int) -> PackedInt32Array:
	var key := (from * 6 + facing) * 10 + distance
	if not _ahead.has(key):
		var all := PackedInt32Array()
		for h in count:
			if h != from and gap(from, h) <= distance and in_front(from, facing, h) and clear(from, h):
				all.append(h)
		_ahead[key] = all
	return _ahead[key]


static func front_bits(facing: int) -> int:
	return (1 << facing) | (1 << ((facing + 1) % 6)) | (1 << ((facing + 5) % 6))


## Can you look from a to b? The same both ways. A hill sees, and is seen, over everything.
## smoke has hexes as keys, which block the view like a forest.
func clear(a: int, b: int, smoke: Dictionary = {}) -> bool:
	var key := a * count + b
	if _sight[key] == 0:
		var ok := hill[a] == 1 or hill[b] == 1 or _line(a, b, 1) or _line(a, b, -1)
		_sight[key] = 2 if ok else 1
		_sight[b * count + a] = _sight[key]
	if smoke.is_empty() or _sight[key] == 1 or hill[a] == 1 or hill[b] == 1:
		return _sight[key] == 2
	return _line(a, b, 1, smoke) or _line(a, b, -1, smoke)


func _line(a: int, b: int, nudge: int, smoke: Dictionary = {}) -> bool:
	# Whole numbers only: positions along the line in units of 1/(12 n) hex. The nudge breaks ties to one side.
	if a > b:
		var t := a
		a = b
		b = t
	var n := gap(a, b)
	var m := 12 * n
	for i in range(1, n):
		var p := cubes[a] * (12 * (n - i)) + cubes[b] * (12 * i) + Vector3i(nudge, nudge, -2 * nudge)
		var q := Vector3i(_round(p.x, m), _round(p.y, m), _round(p.z, m))
		var e := Vector3i(absi(q.x * m - p.x), absi(q.y * m - p.y), absi(q.z * m - p.z))
		if e.x > e.y and e.x > e.z:
			q.x = -q.y - q.z
		elif e.y > e.z:
			q.y = -q.x - q.z
		else:
			q.z = -q.x - q.y
		var h := at_cube(q)
		if h >= 0 and (blocks[h] == 1 or smoke.has(h)):
			return false
	return true


static func _round(v: int, m: int) -> int:
	return floori(float(2 * v + m) / float(2 * m))


## The movement points it takes to go from one hex to the next, or 0 when it can't.
func step_cost(from: int, to: int, foot: bool) -> int:
	if foot:
		return foot_cost[to]
	if road[from] == 1 and road[to] == 1:
		return 3
	return wheel_cost[to]


## The cheapest way from one hex to all others: [costs, previous hex]. extra adds a cost per hex.
func flood(from: int, foot: bool, extra := PackedInt32Array()) -> Array[PackedInt32Array]:
	var cost := PackedInt32Array()
	var prev := PackedInt32Array()
	cost.resize(count)
	prev.resize(count)
	cost.fill(FAR)
	prev.fill(-1)
	cost[from] = 0
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(1)
	buckets[0] = PackedInt32Array([from])
	var c := 0
	while c < buckets.size():
		var i := 0
		while i < buckets[c].size():
			var h := buckets[c][i]
			i += 1
			if cost[h] != c:
				continue
			for d in 6:
				var to := near[h * 6 + d]
				if to < 0:
					continue
				var s := step_cost(h, to, foot)
				if s == 0:
					continue
				var total := c + s + (extra[to] if not extra.is_empty() else 0)
				if total < cost[to]:
					cost[to] = total
					prev[to] = h
					while buckets.size() <= total:
						buckets.append(PackedInt32Array())
					buckets[total].append(to)
		c += 1
	return [cost, prev]


static func route(prev: PackedInt32Array, to: int) -> PackedInt32Array:
	var way := PackedInt32Array()
	while prev[to] >= 0:
		way.append(to)
		to = prev[to]
	way.reverse()
	return way


func edge(side: int, h: int) -> bool:
	return h % width == (0 if side == 0 else width - 1)


func _way_home(side: int, foot: bool) -> PackedInt32Array:
	var best := PackedInt32Array()
	best.resize(count)
	best.fill(FAR)
	var next := PackedInt32Array()
	next.resize(count)
	next.fill(-1)
	var queue := PackedInt32Array()
	for h in count:
		if edge(side, h) and foot_cost[h] > 0:
			best[h] = 0
			queue.append(h)
	var i := 0
	while i < queue.size():
		var h := queue[i]
		i += 1
		for d in 6:
			var to := near[h * 6 + d]
			if to < 0 or step_cost(to, h, foot) == 0 or foot_cost[to] == 0:
				continue
			var total := best[h] + step_cost(to, h, foot)
			if total < best[to]:
				best[to] = total
				next[to] = h
				queue.append(to)
	next_home.append(next)
	return best
