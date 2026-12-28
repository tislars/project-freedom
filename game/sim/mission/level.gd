class_name Level
extends RefCounted
## The place where a mission is played, read from data/levels/ as docs/LEVELS.md describes. It never changes, so missions share it. What someone opens or breaks gives another level, see changed().
## A hex is a number: row * cols + column. Everything here is worked out once, in whole centimetres.

const WIDE := 160  ## From hex to hex in a row.
const DOWN := 139  ## From row to row.
const EDGE := 80  ## From the edge of the level to the first centre.
const BLOCKS := 60  ## A thing takes the hexes whose centre is this near, and covers against lines that pass this near.
const LINE_COVER := 160  ## How near to the target a shot must cross a line for cover.
const THING_COVER := 170  ## How near to the target a thing must be for cover.
const CLEAR := 25  ## No line may be this near to a centre.
const DIRECTIONS: Array[Vector2i] = [Vector2i(160, 0), Vector2i(80, 139), Vector2i(-80, 139), Vector2i(-160, 0), Vector2i(-80, -139), Vector2i(80, -139)]
const EVEN: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1)]
const ODD: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]

const CUT := 70  ## How far from its middle a hole in wire or a hedge goes.
const BLOWN := 160  ## How far from its middle a charge breaks walls.
const LAMP := 520  ## How far a lamp shines, as in tools/draw/ink.py.
const WINDOW := 290  ## How far the light of a window falls outside.
const OPENS_NOTHING: Array[String] = ["telephone", "bell", "lamp_out", "lamp_lit", "flock", "load"]  ## Changes that touch no wall and no line.
const CAN_OPEN: Array[String] = ["wire", "hedge", "locked_door"]

static var kinds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/things.json"))
static var _loaded: Dictionary = {}

var name: String
var cols: int
var rows: int
var count: int
var barriers: Array[Barrier] = []
var centres: Array[Vector2i] = []
var ground: PackedStringArray = []  ## The kind of ground of each hex, "floor" in a house.
var house: PackedInt32Array = []  ## The house each hex is in, or -1.
var houses: PackedStringArray = []  ## Their ids.
var places: Dictionary = {}  ## id -> PackedInt32Array of hexes
var edges: Dictionary = {}  ## id -> PackedInt32Array of hexes
var telephone: int = -1  ## The hex where the telephone stands that calls the reinforcements, or -1.
var is_cut_off: bool = false  ## It is broken.
var bell: int = -1  ## The hex where the rope of the church bell hangs, or -1.
var is_rung: bool = false  ## Someone rang it. Once is enough.
var lamps: Dictionary = {}  ## The lamps that burn on a night: hex -> where it stands, in cm.
var dark_lamps: Dictionary = {}  ## The same of those that were put out.
var loads: Dictionary = {}  ## What can still fall: the hex where someone lets it go -> {"kind", "hits": the hexes it comes down on, "stands": in cm}, see Loads.
var next: PackedInt32Array = []  ## Six for each hex: where a step in that direction ends, or -1.

var _from: Level = null  ## The level this one was changed from.
var is_night: bool = false
var lit: PackedInt32Array = []  ## The hexes in the light of a lamp or a window at night. Empty by day.

var _lights: Array[Vector3i] = []  ## Lamps and lit windows: x, y, and how far.
var _warm: PackedInt32Array = []  ## Houses with a light on.
var _dark: PackedByteArray = []  ## For each hex: 1 at night, out of the light.
var _stand: PackedByteArray = []
var _near: Array[PackedInt32Array] = []  ## For each hex the barriers around it.
var _solid: Array[Barrier] = []  ## The lines that stop sight.
var _boxes: PackedInt32Array = []  ## Round each of those the least and most x, and the least and most y. To pass over most of them quickly.
var _broken: Array[Barrier] = []  ## Those of the level it was changed from that aren't here any more, or not whole.
var _seen: PackedByteArray = []  ## For each pair of hexes: 0 not worked out yet, 1 clear, 2 blocked.
var _openings: Array[Barrier] = []  ## Doors and gaps, for problems().
var _has_door: PackedByteArray = []  ## For each house.
var _polygons: Array = []  ## Of the ground: [kind, Array[Vector2i]], later ones on top.
var _wrong: PackedStringArray = []  ## What couldn't be read, for problems().


## A level from data/levels/, read once.
static func named(id: String) -> Level:
	if not _loaded.has(id):
		_loaded[id] = from_data(JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/%s.json" % id)))
	return _loaded[id]


## Columns and rows of a level, without working out the rest of it.
static func size_of(id: String) -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/%s.json" % id))
	return [int(data.cols), int(data.rows)]


## The middle of a hex on any level, in centimetres.
static func centre_of(column_: int, row_: int) -> Vector2i:
	return Vector2i(EDGE + WIDE * column_ + (EDGE if row_ & 1 else 0), EDGE + DOWN * row_)


static func from_data(data: Dictionary) -> Level:
	var level := Level.new()
	level.name = data.get("name", "")
	level.cols = int(data.cols)
	level.rows = int(data.rows)
	level.count = level.cols * level.rows
	level._read_barriers(data)
	level._read_hexes(data)
	level._find_steps()
	level.is_night = data.get("time", "day") == "night"
	level._read_lights(data)
	level._find_light()
	for part: Array in [[data.get("places", []), level.places], [data.get("edges", []), level.edges]]:
		for d: Dictionary in part[0]:
			var hexes := PackedInt32Array()
			for v: Array in d.hexes:
				hexes.append(level.at(int(v[0]), int(v[1])))
			part[1][d.id] = hexes
	return level


## This level after something in it was opened or broken. A change is {"kind", "x", "y"}: "cut" makes a hole in wire and hedges, "unlock" opens a locked door there, "blast" breaks every wall and line around it.
## {"kind": "gone", "hexes"} takes away a bridge, "telephone" is the end of that, "bell" has rung, "lamp_out" and "lamp_lit" are of the lamp there, and "load" has fallen. {"kind": "flock", "hexes"} takes those hexes from everyone, see Geese. It uses again what was worked out before, so this is fast.
func changed(change: Dictionary) -> Level:
	var it := Level.new()
	for field: String in ["name", "cols", "rows", "count", "centres", "house", "houses", "places", "edges", "_openings", "_has_door", "_polygons", "is_night", "_lights", "_warm", "telephone", "is_cut_off", "bell", "is_rung"]:
		it.set(field, get(field))
	it.lamps = lamps.duplicate()
	it.dark_lamps = dark_lamps.duplicate()
	it.loads = loads.duplicate()
	it._from = self
	it.barriers = barriers.duplicate()
	it._near = _near.duplicate()
	it.ground = ground.duplicate()
	it.next = next.duplicate()
	it._stand = _stand.duplicate()
	if change.kind in OPENS_NOTHING:  # What is seen from where stays the same.
		it._seen = _seen
		it._from = _from
	else:
		it._seen.resize(count * count)
	var hexes := {}  # Where the steps may be different.
	if change.kind == "telephone":
		it.is_cut_off = true
	elif change.kind == "bell":
		it.is_rung = true
	elif change.kind == "load":
		it.loads.erase(hex_at(Vector2i(int(change.x), int(change.y))))
	elif change.kind in ["lamp_out", "lamp_lit"]:
		var at := Vector2i(int(change.x), int(change.y))
		var from := it.lamps if change.kind == "lamp_out" else it.dark_lamps
		var to := it.dark_lamps if change.kind == "lamp_out" else it.lamps
		for hex: int in from.keys():
			if from[hex] == at:
				to[hex] = at
				from.erase(hex)
		it._lights = _lights.filter(func(light: Vector3i) -> bool: return light != Vector3i(at.x, at.y, LAMP))
		if change.kind == "lamp_lit":
			it._lights.append(Vector3i(at.x, at.y, LAMP))
	elif change.kind == "flock":
		for hex: int in change.hexes:
			it._stand[hex] = 0
			hexes[hex] = true
	elif change.kind == "gone":
		for hex: int in change.hexes:
			if ground[hex] == "bridge":
				it.ground[hex] = "water"
				it._stand[hex] = 0
				hexes[hex] = true
	else:
		var middle := Vector2i(int(change.x), int(change.y))
		for i in barriers.size():
			var parts := _what_is_left(barriers[i], change.kind, middle)
			if parts == [barriers[i]]:
				continue
			var more := PackedInt32Array()
			for part: Barrier in parts.slice(1):
				more.append(it.barriers.size())
				it.barriers.append(part)
			it.barriers[i] = parts[0]
			for hex in count:
				if i in _near[hex]:
					it._near[hex] = it._near[hex] + more
					hexes[hex] = true
	it._solid = it.barriers.filter(func(b: Barrier) -> bool: return not b.sight)
	it._broken = _broken if it._from == _from else _solid.filter(func(b: Barrier) -> bool: return b not in it._solid)
	for hex: int in hexes:
		for d in 6:
			var to := _neighbour(hex, d)
			if to >= 0:
				var can := it._can_step(hex, to)
				it.next[hex * 6 + d] = to if can else -1
				it.next[to * 6 + (d + 3) % 6] = hex if can else -1
	it._find_light()
	return it


static func _what_is_left(it: Barrier, change: String, middle: Vector2i) -> Array:
	if it.post or it.kind == "gap":
		return [it]
	if change == "unlock":
		return [Barrier.make("door", kinds.lines.door, it.a, it.b)] if it.kind == "locked_door" and Geometry.near(middle, it.a, it.b, CLEAR) else [it]
	if change == "cut" and it.kind not in CAN_OPEN.slice(0, 2):
		return [it]
	var parts := Geometry.outside(it.a, it.b, middle, CUT if change == "cut" else BLOWN)
	if parts == [[it.a, it.b]]:
		return [it]
	if parts.is_empty():
		return [Barrier.make("gap", {}, it.a, it.b)]
	return parts.map(func(part: Array) -> Barrier: return Barrier.make(it.kind, kinds.lines[it.kind], part[0], part[1]))


## The hex at a column and row, or -1 outside the level.
func at(column: int, row: int) -> int:
	return row * cols + column if column >= 0 and column < cols and row >= 0 and row < rows else -1


func column(hex: int) -> int:
	return hex % cols


func row(hex: int) -> int:
	@warning_ignore("integer_division")
	return hex / cols


func centre(hex: int) -> Vector2i:
	return centres[hex]


## The hex whose centre is nearest to a point, or -1 when that is more than a hex away.
func hex_at(point: Vector2i) -> int:
	var best := -1
	var least := WIDE * WIDE
	var middle := roundi(float(point.y - EDGE) / DOWN)
	for r in range(middle - 1, middle + 2):
		var c := roundi(float(point.x - EDGE - (EDGE if r & 1 else 0)) / WIDE)
		var hex := at(c, r)
		if hex >= 0:
			var off := point - centres[hex]
			if Geometry.dot(off, off) < least:
				least = Geometry.dot(off, off)
				best = hex
	return best


## In hexes, straight through everything.
func distance(a: int, b: int) -> int:
	var down := absi(row(a) - row(b))
	@warning_ignore("integer_division")
	var across := absi(centres[a].x - centres[b].x) / EDGE  # In half hexes.
	@warning_ignore("integer_division")
	return down + maxi(0, (across - down) / 2)


## The direction, 0 to 5, that points most nearly from one hex to another.
func direction(from: int, to: int) -> int:
	var best := 0
	var most := -0x7fffffff
	for d in 6:
		var along := Geometry.dot(DIRECTIONS[d], centres[to] - centres[from])
		if along > most:
			most = along
			best = d
	return best


## Whether a hex lies in front of someone who looks in a direction: within 60 degrees to either side.
func in_front(hex: int, facing: int, other: int) -> bool:
	var to := centres[other] - centres[hex]
	return Geometry.dot(DIRECTIONS[facing], to) * 2 >= WIDE * Geometry.length(to)


## A row of hexes in one direction. Empty when it leaves the level.
func line(start: int, d: int, long: int) -> PackedInt32Array:
	var hexes := PackedInt32Array()
	var hex := start
	for i in long:
		if hex < 0:
			return PackedInt32Array()
		hexes.append(hex)
		hex = _neighbour(hex, d)
	return hexes


## Whether one step goes from a hex to another. This is what "next to you" means: not across a wall.
func is_next(a: int, b: int) -> bool:
	return b >= 0 and b in next.slice(a * 6, a * 6 + 6)


## The lines that stop a step between two neighbours.
func between(a: int, b: int) -> Array[Barrier]:
	var list: Array[Barrier] = []
	for i in _near[a]:
		var it := barriers[i]
		if not it.post and not it.walk and Geometry.crosses(centres[a], centres[b], it.a, it.b):
			list.append(it)
	return list


## Whether someone on a hex can reach another next to it, also when nobody can stand there.
func can_touch(a: int, b: int) -> bool:
	return b >= 0 and b < count and distance(a, b) == 1 and between(a, b).is_empty()


func can_stand(hex: int) -> bool:
	return hex >= 0 and hex < count and _stand[hex] == 1


## Whether crops or bushes hide who is still or sneaks here.
func hides(hex: int) -> bool:
	return kinds.ground[ground[hex]].get("hides", false)


## Whether it is night there, and no light falls on it.
func is_dark(hex: int) -> bool:
	return _dark[hex] == 1


## Whether the line between two hexes is clear of walls. The same both ways.
func clear(a: int, b: int) -> bool:
	var pair := mini(a, b) * count + maxi(a, b)
	if _seen[pair] == 0:
		_seen[pair] = 1
		if _from and _from.clear(a, b):
			return true  # Nothing is ever built.
		if _from and not _broken.any(func(wall: Barrier) -> bool: return Geometry.crosses(centres[a], centres[b], wall.a, wall.b)):
			_seen[pair] = 2  # What stopped it is still whole.
		elif _is_stopped(centres[a], centres[b]):
			_seen[pair] = 2
	return _seen[pair] == 1


func _is_stopped(from: Vector2i, to: Vector2i) -> bool:
	if _boxes.is_empty():
		for wall in _solid:
			_boxes.append_array([mini(wall.a.x, wall.b.x), maxi(wall.a.x, wall.b.x), mini(wall.a.y, wall.b.y), maxi(wall.a.y, wall.b.y)])
	var left := mini(from.x, to.x)
	var right := maxi(from.x, to.x)
	var top := mini(from.y, to.y)
	var bottom := maxi(from.y, to.y)
	for i in _solid.size():
		if _boxes[i * 4] <= right and _boxes[i * 4 + 1] >= left and _boxes[i * 4 + 2] <= bottom and _boxes[i * 4 + 3] >= top and Geometry.crosses(from, to, _solid[i].a, _solid[i].b):
			return true
	return false


## Whether a blast on one hex reaches another: walls next to it break, others stop it.
func blast_reaches(a: int, b: int) -> bool:
	return clear(a, b) or _solid.all(func(wall: Barrier) -> bool:
		return not Geometry.crosses(centres[a], centres[b], wall.a, wall.b) or Geometry.crosses_near(centres[a], centres[b], wall.a, wall.b, BLOWN))


## What protects someone on `target` against a shot from another hex: {"cover": "light", "heavy" or "", "words"}. The best one counts, not the sum.
func cover(target: int, from: int) -> Dictionary:
	var ground_kind: Dictionary = kinds.ground[ground[target]]
	var best := {"cover": ground_kind.get("cover", ""), "words": ground_kind.get("words", "")}
	for i in _near[target]:
		var it := barriers[i]
		if it.cover == "" or best.cover == "heavy" or best.cover == it.cover:
			continue
		if _covers(it, centres[target], centres[from]):
			best = {"cover": it.cover, "words": it.words}
	return best


## Whether there is anything next to this hex that covers from some side.
func has_cover(hex: int) -> bool:
	if kinds.ground[ground[hex]].has("cover"):
		return true
	for i in _near[hex]:
		var it := barriers[i]
		if it.cover != "" and Geometry.near(centres[hex], it.a, it.b, THING_COVER if it.post else LINE_COVER):
			return true
	return false


func _covers(it: Barrier, target: Vector2i, from: Vector2i) -> bool:
	if it.post:
		return Geometry.near(target, it.a, it.a, THING_COVER) and Geometry.passes(target, from, it.a, BLOCKS)
	return Geometry.crosses_near(target, from, it.a, it.b, LINE_COVER)


## What is wrong with the data, for the test on the levels.
func problems() -> PackedStringArray:
	var list := _wrong.duplicate()
	for hex in count:
		if not can_stand(hex):
			continue
		for i in _near[hex]:
			var it := barriers[i]
			if not it.post and Geometry.near(centres[hex], it.a, it.b, CLEAR):
				list.append("%s within %d of the centre of %s" % [it.kind, CLEAR, _spot(hex)])
		for d in 3:
			var to := next[hex * 6 + d]
			if to >= 0 and _ground_at((centres[hex] + centres[to]) / 2) == "water":
				list.append("a step over water at %s" % _spot(hex))
	for it in barriers:
		if it.post and not centres.any(func(p: Vector2i) -> bool: return Geometry.near(p, it.a, it.a, BLOCKS)):
			list.append("%s at %s stands on no hex" % [it.kind, it.a])
	for it in _openings:
		if not _is_used(it):
			list.append("nobody fits through the %s at %s" % [it.kind, (it.a + it.b) / 2])
	var main := _largest_part()
	for part: Dictionary in [places, edges]:
		for id: String in part:
			for hex: int in part[id]:
				if hex < 0 or main[hex] == 0 and not (part == places and _is_beside(hex, main)):
					list.append("%s can't be reached at %s" % [id, _spot(hex)])
	for hex: int in loads:
		var hits: PackedInt32Array = loads[hex].hits
		if not _is_beside(hex, main):
			list.append("nobody can get at the %s at %s" % [loads[hex].kind, _spot(hex)])
		if hits.is_empty() or Array(hits).any(func(hit: int) -> bool: return hit < 0 or main[hit] == 0):
			list.append("the %s at %s come down where nobody can stand" % [loads[hex].kind, _spot(hex)])
		elif loads[hex].kind == "logs" and (not can_touch(hex, hits[0]) or range(1, hits.size()).any(func(i: int) -> bool: return not is_next(hits[i - 1], hits[i]))):
			list.append("the logs at %s don't roll from hex to hex" % _spot(hex))
	for h in houses.size():
		if not _has_door[h]:
			list.append("house %s has no door" % houses[h])
	for hex in count:
		if house[hex] >= 0 and can_stand(hex) and main[hex] == 0:
			list.append("house %s can't be reached at %s" % [houses[house[hex]], _spot(hex)])
	return list


## Whether something stands here, a gun for instance, that you can touch from a hex that can be reached.
func _is_beside(hex: int, main: PackedByteArray) -> bool:
	return hex >= 0 and not can_stand(hex) and ground[hex] != "water" and range(6).any(func(d: int) -> bool:
		var from := _neighbour(hex, d)
		return from >= 0 and main[from] == 1 and can_touch(from, hex))


func _spot(hex: int) -> String:
	return "(%d,%d)" % [column(hex), row(hex)] if hex >= 0 else "a hex outside the level"


func _is_used(opening: Barrier) -> bool:
	for hex in count:
		for d in 3:
			var to := _neighbour(hex, d)
			if to >= 0 and _can_step(hex, to, true) and Geometry.crosses(centres[hex], centres[to], opening.a, opening.b):
				return true
	return false


## 1 for each hex in the largest part of the level that hangs together, with locked doors open.
func _largest_part() -> PackedByteArray:
	var part := PackedInt32Array()
	part.resize(count)
	var most := 0
	var largest := 0
	var parts := 0
	for start in count:
		if not can_stand(start) or part[start] > 0:
			continue
		parts += 1
		part[start] = parts
		var queue := PackedInt32Array([start])
		var i := 0
		while i < queue.size():
			for d in 6:
				var to := _neighbour(queue[i], d)
				if to >= 0 and part[to] == 0 and _can_step(queue[i], to, true):
					part[to] = parts
					queue.append(to)
			i += 1
		if queue.size() > most:
			most = queue.size()
			largest = parts
	var result := PackedByteArray()
	for hex in count:
		result.append(1 if largest > 0 and part[hex] == largest else 0)
	return result


func _neighbour(hex: int, d: int) -> int:
	var r := row(hex)
	var step := ODD[d] if r & 1 else EVEN[d]
	return at(column(hex) + step.x, r + step.y)


func _can_step(from: int, to: int, unlocked: bool = false) -> bool:
	if not can_stand(from) or not can_stand(to):
		return false
	for i in _near[from]:
		var it := barriers[i]
		if not it.post and not it.walk and not (unlocked and it.kind == "locked_door") and Geometry.crosses(centres[from], centres[to], it.a, it.b):
			return false
	return true


func _find_steps() -> void:
	next.resize(count * 6)
	next.fill(-1)
	for hex in count:
		for d in 3:
			var to := _neighbour(hex, d)
			if to >= 0 and _can_step(hex, to):
				next[hex * 6 + d] = to
				next[to * 6 + d + 3] = hex


func _read_lights(data: Dictionary) -> void:
	for d: Dictionary in data.get("things", []):
		if d.kind == "lamp":
			_lights.append(Vector3i(int(d.x), int(d.y), LAMP))
			if is_night:
				lamps[hex_at(Vector2i(int(d.x), int(d.y)))] = Vector2i(int(d.x), int(d.y))
	var h := 0
	for d: Dictionary in data.get("houses", []):
		for window: Dictionary in d.get("windows", []):
			if window.get("lit", false):
				var along := int(window.at)
				_lights.append(Vector3i(int(d.x) + (along if window.side in ["n", "s"] else (int(d.w) if window.side == "e" else 0)),
						int(d.y) + (along if window.side in ["e", "w"] else (int(d.d) if window.side == "s" else 0)), WINDOW))
				if h not in _warm:
					_warm.append(h)
		h += 1


## Light falls in a circle, and stops at walls. A house with a lit window is light inside.
func _find_light() -> void:
	_dark.resize(count)
	if not is_night:
		return
	for hex in count:
		var is_lit := house[hex] in _warm or _lights.any(func(light: Vector3i) -> bool:
			var from := Vector2i(light.x, light.y)
			return Geometry.near(centres[hex], from, from, light.z) and not _solid.any(func(wall: Barrier) -> bool: return Geometry.crosses(from, centres[hex], wall.a, wall.b)))
		_dark[hex] = 0 if is_lit else 1
		if is_lit:
			lit.append(hex)


func _read_hexes(data: Dictionary) -> void:
	for d: Dictionary in data.get("ground", []):
		if kinds.ground.has(d.kind):
			_polygons.append([d.kind, _points(d.points)])
		else:
			_wrong.append("unknown ground " + d.kind)
	for r in rows:
		for c in cols:
			centres.append(centre_of(c, r))
	_near.resize(count)
	for i in barriers.size():
		var it := barriers[i]
		var low := Vector2i(mini(it.a.x, it.b.x), mini(it.a.y, it.b.y)) - Vector2i(THING_COVER, THING_COVER)
		var high := Vector2i(maxi(it.a.x, it.b.x), maxi(it.a.y, it.b.y)) + Vector2i(THING_COVER, THING_COVER)
		for hex in count:
			var p := centres[hex]
			if p.x >= low.x and p.x <= high.x and p.y >= low.y and p.y <= high.y:
				_near[hex].append(i)
	for d: Dictionary in _all_things(data):
		var hex := hex_at(Vector2i(int(d.x), int(d.y)))
		match d.kind:
			"telephone":
				telephone = hex
			"bell":
				bell = hex
			"logs", "hoist":
				loads[hex] = {"kind": d.kind, "hits": PackedInt32Array(d.get("hits", []).map(func(v: Array) -> int: return at(int(v[0]), int(v[1])))), "stands": Vector2i(int(d.x), int(d.y))}
	house.resize(count)
	house.fill(-1)
	_stand.resize(count)
	_seen.resize(count * count)
	var h := 0
	for d: Dictionary in data.get("houses", []):
		for hex in count:
			var p := centres[hex]
			if p.x > int(d.x) and p.x < int(d.x) + int(d.w) and p.y > int(d.y) and p.y < int(d.y) + int(d.d):
				house[hex] = h
		h += 1
	for hex in count:
		ground.append("floor" if house[hex] >= 0 else _ground_at(centres[hex]))
		var free: bool = kinds.ground[ground[hex]].get("stand", true)
		for i in _near[hex]:
			if barriers[i].post and Geometry.near(centres[hex], barriers[i].a, barriers[i].a, BLOCKS):
				free = false
		_stand[hex] = 1 if free else 0


## Outside and in the houses.
static func _all_things(data: Dictionary) -> Array:
	return data.get("houses", []).reduce(func(all: Array, h: Dictionary) -> Array: return all + h.get("things", []), data.get("things", []))


func _ground_at(point: Vector2i) -> String:
	for i in range(_polygons.size() - 1, -1, -1):
		if Geometry.inside(point, _polygons[i][1]):
			return _polygons[i][0]
	return "grass"


func _read_barriers(data: Dictionary) -> void:
	for d: Dictionary in data.get("houses", []):
		_read_house(d)
	for d: Dictionary in data.get("lines", []):
		var gaps: Array = []
		for gap: Dictionary in d.get("gaps", []):
			gaps.append({"kind": "gap", "at": int(gap.at), "width": int(gap.width)})
		_add_line(d.kind, _points(d.points), gaps)
	_add_things(data.get("things", []))


func _read_house(d: Dictionary) -> void:
	var north_west := Vector2i(int(d.x), int(d.y))
	var south_east := north_west + Vector2i(int(d.w), int(d.d))
	var north_east := Vector2i(south_east.x, north_west.y)
	var south_west := Vector2i(north_west.x, south_east.y)
	var sides := {"n": [north_west, north_east], "e": [north_east, south_east], "s": [south_west, south_east], "w": [north_west, south_west]}
	var holes := {"n": [], "e": [], "s": [], "w": []}
	for door: Dictionary in d.get("doors", []):
		holes[door.side].append(_hole("locked_door" if door.get("locked", false) else "door", int(door.at)))
	for window: Dictionary in d.get("windows", []):
		holes[window.side].append(_hole("window", int(window.at)))
	for side: String in sides:
		var points: Array[Vector2i] = [sides[side][0], sides[side][1]]
		_add_line("house_wall", points, holes[side])
	for wall: Dictionary in d.get("inner", []):
		var points := _points([wall.from, wall.to])
		if points[0].x > points[1].x or (points[0].x == points[1].x and points[0].y > points[1].y):
			points.reverse()  # A door counts from the west or north end.
		_add_line("house_wall", points, wall.get("doors", []).map(func(along: float) -> Dictionary: return _hole("door", int(along))))
	_add_things(d.get("things", []))
	houses.append(d.id)
	_has_door.append(0 if d.get("doors", []).is_empty() else 1)


static func _hole(kind: String, along: int) -> Dictionary:
	return {"kind": kind, "at": along, "width": int(kinds.lines[kind].width)}


func _add_things(list: Array) -> void:
	for d: Dictionary in list:
		if not kinds.things.has(d.kind):
			_wrong.append("unknown thing " + d.kind)
		elif not kinds.things[d.kind].get("stand", true):
			var it := Barrier.make(d.kind, kinds.things[d.kind], Vector2i(int(d.x), int(d.y)), Vector2i(int(d.x), int(d.y)))
			it.post = true
			barriers.append(it)


## Adds a line through these points, with holes in it: {"kind", "at", "width"}, counted along the whole line to the middle of the hole.
func _add_line(kind: String, points: Array[Vector2i], holes: Array) -> void:
	if not kinds.lines.has(kind):
		_wrong.append("unknown line " + kind)
		return
	var start := 0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var long := Geometry.length(b - a)
		var cuts := PackedInt32Array([0, long])
		for hole: Dictionary in holes:
			@warning_ignore("integer_division")
			for cut: int in [hole.at - hole.width / 2 - start, hole.at + hole.width / 2 - start]:
				if cut > 0 and cut < long and cut not in cuts:
					cuts.append(cut)
		cuts.sort()
		for j in cuts.size() - 1:
			@warning_ignore("integer_division")
			var middle := (cuts[j] + cuts[j + 1]) / 2 + start
			var part := kind
			for hole: Dictionary in holes:
				if absi(middle - int(hole.at)) * 2 < int(hole.width):
					part = hole.kind
			_add_part(part, a + (b - a) * cuts[j] / maxi(long, 1), a + (b - a) * cuts[j + 1] / maxi(long, 1) if cuts[j + 1] < long else b)
		start += long
	for hole: Dictionary in holes:
		if int(hole.at) * 2 < int(hole.width) or int(hole.at) * 2 + int(hole.width) > start * 2:
			_wrong.append("a %s at %d doesn't fit in its %s" % [hole.kind, hole.at, kind])


func _add_part(kind: String, a: Vector2i, b: Vector2i) -> void:
	if a == b:
		return
	var it := Barrier.make(kind, kinds.lines.get(kind, {}), a, b)
	if kind in ["gap", "door", "locked_door"]:
		_openings.append(it)
	if kind == "gap":
		return
	barriers.append(it)
	if not it.sight:
		_solid.append(it)


static func _points(list: Array) -> Array[Vector2i]:
	var points: Array[Vector2i] = []
	for v: Array in list:
		points.append(Vector2i(int(v[0]), int(v[1])))
	return points
