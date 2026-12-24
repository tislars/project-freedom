class_name Village
extends RefCounted
## Lays out the villages of a map, and draws their buildings. The streets connect the roads to a square,
## houses line the streets, and each village has the landmark of the nearest place in the map data.

const STREET := 6.5  ## Half the width of a street.
const LANDMARKS := {"church": Vector2(50, 32), "mill": Vector2(34, 34), "tower": Vector2(36, 36), "manor": Vector2(48, 38)}
const GRAND := 1.3  ## Landmarks are drawn this much larger than their numbers.
const ROOFS: Array[Color] = [Color("8a5946"), Color("7a6656"), Color("94664e"), Color("5e6265")]

var streets: Dictionary = {}  ## Pairs of village hexes with a street between them, lowest first.
var squares := PackedInt32Array()  ## The hex in the middle of each village.
var houses: Array[Dictionary] = []  ## {at, angle, size, hex, roof, shape}
var gardens: Array[Dictionary] = []  ## {at, angle, size, tone}
var _map: BattleMap
var _doors: Dictionary = {}  ## Road hex to the only village hex it leads into.
var _road := PackedVector2Array()  ## Points on the roads in and around the villages.


func _init(map: BattleMap) -> void:
	_map = map
	var done := {}
	for h in map.count:
		if map.kinds[h] != "v" or done.has(h):
			continue
		var all := _reach(h)
		var middle := h
		for a: int in all:
			done[a] = true
			if _spread(a, all) < _spread(middle, all):
				middle = a
		squares.append(middle)
		var toward := _reach(middle)
		for a: int in all:
			for r in map.near.slice(a * 6, a * 6 + 6):
				if r >= 0 and map.kinds[r] in ["=", "b"] and (not _doors.has(r) or toward[a].x < toward[_doors[r]].x):
					_doors[r] = a
		for r: int in _doors:
			var a: int = _doors[r]
			while toward.has(a) and a != middle:
				var next: int = toward[a].y
				streets[Vector2i(mini(a, next), maxi(a, next))] = true
				a = next


## Is there a road between these two neighbours, as far as the village is concerned?
func joins(a: int, b: int) -> bool:
	if _map.kinds[a] == "v" and _map.kinds[b] == "v":
		return streets.has(Vector2i(mini(a, b), maxi(a, b)))
	if _map.kinds[a] == "v" or _map.kinds[b] == "v":
		return _doors.get(b if _map.kinds[a] == "v" else a) == (a if _map.kinds[a] == "v" else b)
	return true


## All hexes of the village around this one: how many steps away, and the next hex on the way back.
func _reach(from: int) -> Dictionary:
	var all := {from: Vector2i(0, from)}
	var queue := PackedInt32Array([from])
	var i := 0
	while i < queue.size():
		for to in _map.near.slice(queue[i] * 6, queue[i] * 6 + 6):
			if to >= 0 and _map.kinds[to] == "v" and not all.has(to):
				all[to] = Vector2i(all[queue[i]].x + 1, queue[i])
				queue.append(to)
		i += 1
	return all


func _spread(a: int, all: Dictionary) -> int:
	return all.keys().reduce(func(sum: int, b: int) -> int: return sum + _map.gap(a, b), 0)


## Puts the buildings along these roads.
func settle(roads: Array[PackedVector2Array], places: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var walks: Array[PackedVector2Array] = []
	for line in roads:
		if squares.is_empty() or not _village_near(line[line.size() / 2]):
			continue
		var walk := PackedVector2Array()
		for i in line.size() - 1:
			var steps := maxi(1, int(line[i].distance_to(line[i + 1]) / 5.0))
			for s in steps:
				walk.append(line[i].lerp(line[i + 1], float(s) / steps))
		walk.append(line[-1])
		walks.append(walk)
		_road.append_array(walk)
	for s in squares:
		var shape := ""
		var near := BattleMap.FAR
		for p: Dictionary in places:
			var away := _map.gap(s, _map.at(int(p.hexes[0][0]), int(p.hexes[0][1])))
			if away < near:
				near = away
				shape = p.landmark
		if shape != "":
			_place_landmark(s, shape)
	for walk in walks:
		for side: float in [-1.0, 1.0]:
			for i in range(1, walk.size() - 1):
				var along := (walk[i + 1] - walk[i - 1]).normalized()
				var size := Vector2(rng.randf_range(15, 24), rng.randf_range(10.5, 13.5))
				var at := walk[i] + along.orthogonal() * side * (STREET + 1.5 + size.y / 2 + rng.randf() * 2.5)
				_build(at, along.angle() + rng.randf_range(-0.07, 0.07), size, rng)
	# Farms and sheds behind the streets, then gardens in what is left.
	for h in _map.count:
		if _map.kinds[h] != "v":
			continue
		for i in 30:
			var at := Ground.centre(h, _map.width) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 34
			_build(at, _angle_near(at) + (PI / 2 if rng.randf() < 0.4 else 0.0), Vector2(rng.randf_range(12, 21), rng.randf_range(9, 12)), rng)
		for i in 45:
			var at := Ground.centre(h, _map.width) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 38
			var plot := {"at": at, "angle": _angle_near(at), "size": Vector2(rng.randf_range(13, 24), rng.randf_range(10, 16)), "tone": rng.randi() % 3}
			if _free(plot, 0.5):
				gardens.append(plot)


func _village_near(p: Vector2) -> bool:
	for h in _map.count:
		if _map.kinds[h] == "v" and Ground.centre(h, _map.width).distance_to(p) < Ground.W * 1.1:
			return true
	return false


## On the corner of the square with the most room.
func _place_landmark(square: int, shape: String) -> void:
	var best := 0.0
	var spot := {}
	for k in 6:
		var v := Vector2.from_angle(PI / 3 * k + PI / 6)
		var at: Vector2 = Ground.centre(square, _map.width) + v * (19 + LANDMARKS[shape].y / 2)
		var room := 60.0
		for p in _road:
			room = minf(room, p.distance_to(at))
		if room > best + 0.5:
			best = room
			spot = {"at": at, "angle": wrapf(v.angle() - PI / 2, -PI / 2, PI / 2), "size": LANDMARKS[shape], "hex": square, "roof": 1, "shape": shape}
	houses.append(spot)


func _build(at: Vector2, angle: float, size: Vector2, rng: RandomNumberGenerator) -> void:
	var hex := Ground.hex_at(at, _map)
	if hex < 0 or _map.kinds[hex] != "v":
		return
	var house := {"at": at, "angle": angle, "size": size, "hex": hex, "roof": rng.randi() % ROOFS.size(), "shape": "wing" if size.x > 20 and rng.randf() < 0.45 else "house"}
	if _free(house, 2.0):
		houses.append(house)


func _angle_near(at: Vector2) -> float:
	var near := INF
	var angle := 0.0
	for h in houses:
		if h.at.distance_squared_to(at) < near:
			near = h.at.distance_squared_to(at)
			angle = h.angle
	return angle


func _free(it: Dictionary, room: float) -> bool:
	var frame := Transform2D(it.angle, it.at).affine_inverse()
	var half: Vector2 = it.size / 2 + Vector2.ONE * (STREET + 0.5)
	for p in _road:
		var q: Vector2 = (frame * p).abs()
		if q.x < half.x and q.y < half.y:
			return false
	for s in squares:
		if Ground.centre(s, _map.width).distance_to(it.at) < 17 + it.size.y / 2:
			return false
	var hex := Ground.hex_at(it.at, _map)
	if hex < 0 or _map.kinds[hex] != "v":
		return false
	return not (houses + gardens).any(func(o: Dictionary) -> bool: return _touch(it, o, room) or _touch(o, it, room))


static func _touch(a: Dictionary, b: Dictionary, room: float) -> bool:
	if a.at.distance_to(b.at) > (a.size.length() + b.size.length()) / 2 + room:
		return false
	var to := Transform2D(a.angle, a.at).affine_inverse() * Transform2D(b.angle, b.at)
	for x: float in [-0.5, 0.0, 0.5]:
		for y: float in [-0.5, 0.0, 0.5]:
			var q: Vector2 = (to * (b.size * Vector2(x, y))).abs()
			if q.x < a.size.x / 2 + room and q.y < a.size.y / 2 + room:
				return true
	return false


# --- Drawing ---


## sun: the direction on the map that light comes from.
func draw(on: CanvasItem, sun: Vector2, white: bool) -> void:
	for g in gardens:
		_draw_garden(on, g, white)
	for s in squares:
		var c := Ground.centre(s, _map.width)
		var stone := Color("a5a7a6") if white else Color("a99d7f")
		on.draw_circle(c, 17.5, Color(stone.darkened(0.45), 0.6), true, -1, true)
		on.draw_circle(c, 16, stone, true, -1, true)
		for r: float in [5.5, 9.0, 12.5]:
			on.draw_arc(c, r, 0, TAU, 28, Color(stone.darkened(0.25), 0.55), 1.0, true)
		on.draw_circle(c - sun, 3.4, Color(0, 0, 0, 0.4), true, -1, true)
		on.draw_circle(c, 3.0, Color("6d6a60"), true, -1, true)
		on.draw_circle(c, 1.7, Color("2b3538"), true, -1, true)
	for h in houses:
		_shadow(on, h, -sun)
	for h in houses:
		var roof := ROOFS[h.roof]
		var grand := Vector2.ONE * (GRAND if h.shape in LANDMARKS else 1.0)
		on.draw_set_transform(h.at, h.angle, grand)
		var light := sun.rotated(-h.angle)
		match h.shape:
			"house", "wing":
				_roof(on, Rect2(-h.size / 2, h.size), roof, light, white)
				if h.shape == "wing":
					_roof(on, Rect2(-h.size.x / 2 + 2, -h.size.y / 2 - 3, 8, h.size.y + 4), roof, light, white)
				_chimney(on, Vector2(h.size.x * 0.28, -h.size.y * 0.16), light)
			"church":
				_roof(on, Rect2(-11, -6.5, 29, 13), Color("7d7a72"), light, white)
				_roof(on, Rect2(1, -11, 9, 22), Color("7d7a72"), light, white)
				_spire(on, Vector2(-13, 0), 7.5, 4, Color("5d6f62"), light, white)
			"manor":
				_roof(on, Rect2(-18, -14, 36, 11), ROOFS[0], light, white)
				_roof(on, Rect2(-18, -14, 10, 28), ROOFS[0], light, white)
				_roof(on, Rect2(8, -14, 10, 28), ROOFS[0], light, white)
				on.draw_rect(Rect2(-7, -2, 14, 15), Color("a59a7c") if not white else Color("b5b9ba"))
				on.draw_circle(Vector2(0, 5), 3.5, Color("506a4a") if not white else Color("dfe5e9"), true, -1, true)
				_chimney(on, Vector2(-5, -9), light)
				_chimney(on, Vector2(5, -9), light)
			"tower":
				on.draw_circle(Vector2.ZERO, 14, Color("7d7868"), true, -1, true)
				on.draw_arc(Vector2.ZERO, 12.4, light.angle() + 2.0, light.angle() + 4.3, 20, Color("4f4b41"), 3.0, true)
				on.draw_arc(Vector2.ZERO, 12.4, light.angle() - 1.2, light.angle() + 1.2, 20, Color("b4ad97"), 3.0, true)
				for i in 10:
					on.draw_circle(Vector2.from_angle(i * TAU / 10) * 12.8, 1.7, Color("dde3e7") if white else Color("9c957f"), true, -1, true)
				_spire(on, Vector2.ZERO, 8.5, 8, ROOFS[2], light, white)
			"mill":
				_spire(on, Vector2.ZERO, 11.0, 8, Color("7d5140"), light, white)
				for i in 4:
					var v := Vector2.from_angle(0.5 + i * PI / 2)
					var w := v.orthogonal()
					var sail := PackedVector2Array([v * 5, v * 23, v * 23 + w * 5.5, v * 5 + w * 5.5])
					on.draw_set_transform(h.at - sun * 5, h.angle, grand)
					on.draw_colored_polygon(sail, Color(0, 0, 0, 0.28))
					on.draw_set_transform(h.at, h.angle, grand)
					on.draw_colored_polygon(sail, Color("e4dcc4"))
					on.draw_line(Vector2.ZERO, v * 24, Color("4a3b29"), 1.8, true)
					for k in range(6, 24, 4):
						on.draw_line(v * k, v * k + w * 5.5, Color("4a3b29", 0.6), 0.9, true)
				on.draw_circle(Vector2.ZERO, 2.6, Color("4a3b29"), true, -1, true)
	on.draw_set_transform(Vector2.ZERO)


func _shadow(on: CanvasItem, h: Dictionary, cast: Vector2) -> void:
	var dark := Color(0.05, 0.06, 0.04, 0.42)
	if h.shape in ["mill", "tower"]:
		on.draw_circle(h.at + cast * 8, h.size.x / 2 - 1.0, dark, true, -1, true)
		return
	var boxes := [Rect2(-h.size / 2, h.size)]
	if h.shape == "manor":
		boxes = [Rect2(-18, -14, 36, 28)]
	if h.shape == "church":
		boxes = [Rect2(-11, -6.5, 29, 13), Rect2(1, -11, 9, 22), Rect2(-20, -7, 14, 14)]
	var grand := GRAND if h.shape in LANDMARKS else 1.0
	var flat := PackedVector2Array()
	for box: Rect2 in boxes:
		# The outline of the box and its shifted copy together.
		var points := PackedVector2Array()
		for c: Vector2 in [box.position, box.position + Vector2(box.size.x, 0), box.end, box.position + Vector2(0, box.size.y)]:
			var p: Vector2 = h.at + c.rotated(h.angle) * grand
			points.append_array([p, p + cast * (9.0 if h.shape == "church" else 5.5)])
		var hull := Geometry2D.convex_hull(points)
		flat = hull if flat.is_empty() else Geometry2D.merge_polygons(flat, hull)[0]
	on.draw_set_transform(Vector2.ZERO)
	on.draw_colored_polygon(flat, dark)


## A roof with its ridge along the longest side.
static func _roof(on: CanvasItem, box: Rect2, roof: Color, light: Vector2, white: bool) -> void:
	var c := box.get_center()
	var along := Vector2(box.size.x / 2, 0)
	var out := Vector2(0, box.size.y / 2)
	if box.size.y > box.size.x:
		along = Vector2(0, box.size.y / 2)
		out = Vector2(box.size.x / 2, 0)
	for side: float in [-1.0, 1.0]:
		var bright := light.dot((out * side).normalized())
		var tone := roof
		if white:
			tone = roof.lerp(Color("d6dde3"), 0.86 if bright < 0 else 0.7)
		tone = tone.lightened(0.16 * bright) if bright > 0 else tone.darkened(-0.34 * bright)
		on.draw_colored_polygon([c - along, c + along, c + along + out * side, c - along + out * side], tone)
		for k in range(1, int(along.length() * 2 / 3.0)):
			var p := c - along + along.normalized() * k * 3.0
			on.draw_line(p, p + out * side, Color(tone.darkened(0.3), 0.45), 0.7)
	on.draw_line(c - along, c + along, roof.lightened(0.35) if not white else Color("eef2f5"), 1.1, true)
	on.draw_rect(box, Color(0.1, 0.08, 0.06, 0.5), false, 0.8)


static func _spire(on: CanvasItem, at: Vector2, radius: float, sides: int, tone: Color, light: Vector2, white: bool) -> void:
	for i in sides:
		var a := (i - 0.5) * TAU / sides
		var bright := light.dot(Vector2.from_angle(a + PI / sides))
		var face := tone.lerp(Color("d6dde3"), 0.7) if white else tone
		on.draw_colored_polygon([at, at + Vector2.from_angle(a) * radius * (1.35 if sides == 4 else 1.0), at + Vector2.from_angle(a + TAU / sides) * radius * (1.35 if sides == 4 else 1.0)], face.lightened(0.3 * bright) if bright > 0 else face.darkened(-0.45 * bright))
	on.draw_circle(at, 1.2, Color("d8c88e"), true, -1, true)


static func _chimney(on: CanvasItem, at: Vector2, light: Vector2) -> void:
	on.draw_line(at, at - light * 5, Color(0, 0, 0, 0.35), 2.4)
	on.draw_rect(Rect2(at - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), Color("5c4a40"))
	on.draw_rect(Rect2(at - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color("1d1815"))


func _draw_garden(on: CanvasItem, g: Dictionary, white: bool) -> void:
	on.draw_set_transform(g.at, g.angle)
	var soil: Color = [Color("6e6040"), Color("646a40"), Color("77734a")][g.tone]
	var rows: Color = [Color("5c6a3c"), Color("757d49"), Color("8b8654")][g.tone]
	if white:
		soil = soil.lerp(Color("c3cad0"), 0.8)
		rows = rows.lerp(Color("a8aeb0"), 0.8)
	var box := Rect2(-g.size / 2, g.size)
	on.draw_rect(box, soil)
	for y in range(2, int(g.size.y) - 1, 3):
		on.draw_line(box.position + Vector2(1.5, y), box.position + Vector2(g.size.x - 1.5, y), rows, 1.3)
	# Hedges and low walls.
	on.draw_rect(box, Color("4b5530") if g.tone == 1 and not white else Color("8b8571").darkened(0.15), false, 1.3)
	on.draw_set_transform(Vector2.ZERO)
