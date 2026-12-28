class_name GroundInk
extends Node2D
## Pen lines on the ground, under everything that stands on it: rings round your soldiers, the path in the preview, and rings of noise. Child of LevelView.on_ground.

const FLAT := 0.766  ## How much a circle on the ground is squeezed: sin(LevelProjection.TILT).

var rings: Array[Dictionary] = []  ## {"view": SoldierView, "look": "ours", "chosen", "theirs" or "gone"}
var path: PackedVector2Array = []  ## In centimetres.
var sneaks: bool = true
var path_too: PackedVector2Array = []  ## Of the friend who goes along, see Bond.
var sneaks_too: bool = true
var noises: Array[Dictionary] = []  ## Of the preview: {"at": centimetres, "far": centimetres}
var spreading: Array[Dictionary] = []  ## Rings that run now: {"at", "far", "age", "life"}
var places: Array[Vector2] = []  ## What the mission is about, in centimetres.
var exits: Array[Dictionary] = []  ## Where yours can leave: {"at", "way"}, the way is off the map.
var clear: PackedVector2Array = []  ## Round the hexes too near an enemy to slip away from, two points for each side, in centimetres.
var things: Array[Dictionary] = []  ## What lies there: {"kind": "charge", "big", "trap", "crater", "gone", or a find: "chest" or "grenades", "at"}
var routes: Array[PackedVector2Array] = []  ## Where enemies walk next, in centimetres.

var flocks: Array[PackedVector2Array] = []  ## How near you can come to geese, as `clear`.
var noses: Array[Dictionary] = []  ## How far a dog smells: {"line", as `clear`, "later": it does on its way in the enemy's next turn}
var sniffs: Array[Dictionary] = []  ## The same while its handler walks: {"view": SoldierView, "far": centimetres}
var prints: Array[PackedVector2Array] = []  ## Where yours walked and a dog can follow, in centimetres.


var pen: Ink  ## Only while drawing.


func _init() -> void:
	use_parent_material = true


func spread(at: Vector2, far: float, life: float) -> void:
	spreading.append({"at": at, "far": far, "age": 0.0, "life": life})


func _process(delta: float) -> void:
	for one in spreading:
		one.age += delta
	if not spreading.is_empty():
		spreading = spreading.filter(func(one: Dictionary) -> bool: return one.age < one.life)
		queue_redraw()
	elif rings.any(func(one: Dictionary) -> bool: return is_instance_valid(one.view) and (one.view as SoldierView).walking()) or not sniffs.is_empty():
		queue_redraw()


func _draw() -> void:
	pen = Ink.on(self)
	for way in routes:
		_dots(way, Paper.of("theirs", 0.8), 34.0, 4.0)
	for one in noses:
		_nose(one.line, one.later)
	for one in sniffs:
		if is_instance_valid(one.view) and (one.view as SoldierView).visible:
			_ring((one.view as SoldierView).ground, one.far, Paper.of("sheet", 0.7), 9.0, true)
			_ring((one.view as SoldierView).ground, one.far, Paper.of("theirs", 0.9), 5.0, true)
	for line in flocks:
		_flock(line)
	for way in prints:
		_prints(way)
	for one in things:
		_thing(one)
	if not clear.is_empty():
		var points := PackedVector2Array()
		for at in clear:
			points.append(LevelProjection.to_picture(at))
		pen.draw_multiline(points, Paper.of("sheet", 0.85), 11.0)
		pen.draw_multiline(points, Paper.of("theirs", 0.9), 5.0)
	for exit in exits:
		for step: float in [-30.0, 14.0]:
			var tip := LevelProjection.to_picture(exit.at + exit.way * (step + 34.0))
			var side: Vector2 = (exit.way as Vector2).orthogonal() * 44.0
			pen.draw_multiline(PackedVector2Array([LevelProjection.to_picture(exit.at + exit.way * step + side), tip, tip, LevelProjection.to_picture(exit.at + exit.way * step - side)]), Paper.of("ours", 0.9), 6.0)
	for at in places:
		_ring(at, 70.0, Paper.of("ink", 0.8), 3.0, true)
		_ring(at, 56.0, Paper.of("sheet", 0.8), 3.0, true)
	for one in noises:
		_ring(one.at, one.far, Paper.of("ink", 0.75), 3.0, true)
		_ring(one.at, one.far * 0.94, Paper.of("ink", 0.35), 2.0, true)
	for one in spreading:
		var t: float = one.age / one.life
		for i in 3:
			var part := t - i * 0.09
			if part > 0.0:
				_ring(one.at, one.far * (1.0 - pow(1.0 - part, 2.0)), Paper.of("ink", (1.0 - t) * (0.9 - 0.25 * i)), 6.0 - i, false)
	for one in rings:
		if not is_instance_valid(one.view):
			continue
		var at := (one.view as SoldierView).ground
		match one.look:
			"ours":
				_ring(at, 62.0, Paper.of("ours", 0.9), 3.5, false)
			"chosen":
				_ring(at, 62.0, Paper.of("ours"), 6.5, false)
				_ring(at, 78.0, Paper.of("ours"), 3.0, false)
			"theirs":
				_ring(at, 230.0 if (one.view as SoldierView).is_tank() else 66.0, Paper.of("theirs"), 5.0, true)
			"gone":
				_ring(at, 230.0 if (one.view as SoldierView).is_tank() else 60.0, Paper.of("theirs", 0.7), 3.0, true)
	for one: Array in [[path, sneaks], [path_too, sneaks_too]]:
		if one[0].size() > 1:
			_dots(one[0], Paper.of("ours"), 30.0 if one[1] else 52.0, 5.0 if one[1] else 7.0)
	pen.done()


## A pencil line: short strokes along the way, longer when he walks.
func _dots(way: PackedVector2Array, colour: Color, long: float, width: float) -> void:
	var points := PackedVector2Array()
	var smooth := PackedVector2Array()
	for i in way.size() - 1:
		for s in 4:
			smooth.append(way[i].cubic_interpolate(way[i + 1], way[maxi(0, i - 1)], way[mini(way.size() - 1, i + 2)], s / 4.0))
	smooth.append(way[-1])
	var walked := 0.0
	for i in smooth.size() - 1:
		var a := smooth[i]
		var b := smooth[i + 1]
		var far := a.distance_to(b)
		var at := 0.0
		while at < far:
			var phase := fmod(walked + at, long * 1.7)
			var step := minf(far - at, (long if phase < long else long * 1.7) - phase + 0.01)
			if phase < long:
				points.append(LevelProjection.to_picture(a.lerp(b, at / far)))
				points.append(LevelProjection.to_picture(a.lerp(b, (at + step) / far)))
			at += step
		walked += far
	if points.size() > 1:
		pen.draw_multiline(points, colour, width)


## Where a dog smells you: strokes with a gap at each corner, and its paw at the bottom. Thin dots for where it will on its way.
func _nose(line: PackedVector2Array, later: bool) -> void:
	var points := PackedVector2Array()
	var low := Vector2(0, -INF)
	for i in range(0, line.size() - 1, 2):
		var a := LevelProjection.to_picture(line[i])
		var b := LevelProjection.to_picture(line[i + 1])
		if later:
			points.append_array([a.lerp(b, 0.36), a.lerp(b, 0.64)])
		else:
			points.append_array([a.lerp(b, 0.14), a.lerp(b, 0.86)])
		if a.lerp(b, 0.5).y > low.y:
			low = a.lerp(b, 0.5)
	if points.is_empty():
		return
	pen.draw_multiline(points, Paper.of("sheet", 0.8), 9.0 if later else 12.0)
	pen.draw_multiline(points, Paper.of("theirs", 0.8 if later else 1.0), 4.0 if later else 6.0)
	if not later:
		pen.draw_circle(low, 27.0, Paper.of("sheet"))
		pen.draw_circle(low, 27.0, Paper.of("theirs"), false, 3.0)
		Symbols.draw(pen, "paw", low, 36.0, Paper.of("theirs"))


## How near you can come to geese: a row of short strokes.
func _flock(line: PackedVector2Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, line.size() - 1, 2):
		var a := LevelProjection.to_picture(line[i])
		var b := LevelProjection.to_picture(line[i + 1])
		points.append_array([a.lerp(b, 0.05), a.lerp(b, 0.35), a.lerp(b, 0.65), a.lerp(b, 0.95)])
	if not points.is_empty():
		pen.draw_multiline(points, Paper.of("sheet", 0.85), 11.0)
		pen.draw_multiline(points, Paper.of("ink", 0.9), 5.0)


## Footprints, left and right in turn.
func _prints(way: PackedVector2Array) -> void:
	var points := PackedVector2Array()
	var left := 1.0
	for i in way.size() - 1:
		var on := (way[i + 1] - way[i]).normalized()
		for t: float in [0.2, 0.53, 0.86]:
			var at := way[i].lerp(way[i + 1], t) + on.orthogonal() * 13.0 * left
			points.append_array([LevelProjection.to_picture(at - on * 13.0), LevelProjection.to_picture(at + on * 13.0)])
			left = -left
	if points.size() > 1:
		pen.draw_multiline(points, Paper.of("sheet", 0.75), 12.0)
		pen.draw_multiline(points, Paper.of("ours", 0.95), 7.0)


func _ring(at: Vector2, radius: float, colour: Color, width: float, broken: bool) -> void:
	var middle := LevelProjection.to_picture(at)
	var r := radius * LevelProjection.METRE / 100.0
	var n := clampi(int(r / 4.0), 28, 160)
	if broken:
		n = clampi(n / 2 * 2, 28, 120)
		var points := PackedVector2Array()
		for i in n:
			points.append(middle + Vector2.from_angle(i * TAU / n) * Vector2(r, r * FLAT))
		pen.draw_multiline(points, colour, width)
	else:
		var points := PackedVector2Array()
		for i in n + 1:
			var wobble := 1.0 + 0.012 * sin(i * 0.9)
			points.append(middle + Vector2.from_angle(i * TAU / n) * Vector2(r, r * FLAT) * wobble)
		pen.draw_polyline(points, colour, width)


func _thing(one: Dictionary) -> void:
	var at := LevelProjection.to_picture(one.at)
	match one.kind:
		"charge", "big":
			var k := 1.6 if one.kind == "big" else 1.0
			var box := Rect2(at - Vector2(26, 26) * k, Vector2(52, 30) * k)
			pen.draw_rect(box, Color("b98b4e"))
			pen.draw_frame(box, Paper.of("ink"), 3.0)
			for i in 3:  # Three sticks in a band.
				pen.draw_line(box.position + Vector2(0, box.size.y * (i + 0.5) / 3), box.position + Vector2(box.size.x, box.size.y * (i + 0.5) / 3), Paper.of("ink"), 2.0)
			pen.draw_rect(Rect2(box.get_center().x - 6 * k, box.position.y, 12 * k, box.size.y), Paper.of("ours"))
			pen.draw_polyline(PackedVector2Array([Vector2(box.end.x, box.position.y + 8), box.end + Vector2(18, -34) * k, box.end + Vector2(26, -14) * k]), Paper.of("ink"), 3.0)
		"chest", "grenades":  # A box with a lid: a white one with a blue cross, or a crate with three grenades on it.
			var is_chest: bool = one.kind == "chest"
			var box := Rect2(at - Vector2(36, 34), Vector2(72, 46))
			if not is_chest:
				for i in 3:
					var top := Vector2(box.position.x + 17 + 19 * i, box.position.y - 4)
					pen.draw_circle(top, 9, Color("6b7348"))
					pen.draw_circle(top, 9, Paper.of("ink"), false, 2.5)
			pen.draw_rect(box, Color("f3ecdc") if is_chest else Color("8f8a55"))
			pen.draw_frame(box, Paper.of("ink"), 3.5)
			pen.draw_line(box.position + Vector2(0, 12), box.position + Vector2(box.size.x, 12), Paper.of("ink"), 2.5)
			if is_chest:
				var middle := box.get_center() + Vector2(0, 6)
				pen.draw_rect(Rect2(middle - Vector2(4, 12), Vector2(8, 24)), Color("33567d"))
				pen.draw_rect(Rect2(middle - Vector2(12, 4), Vector2(24, 8)), Color("33567d"))
		"trap":
			pen.draw_line(at + Vector2(-46, 10), at + Vector2(46, -10), Paper.of("sheet"), 6.0)
			pen.draw_line(at + Vector2(-46, 10), at + Vector2(46, -10), Paper.of("ink"), 3.0)
			for end: float in [-1.0, 1.0]:
				pen.draw_line(at + Vector2(46, -10) * end, at + Vector2(46, -10) * end - Vector2(0, 20), Paper.of("ink"), 5.0)
			pen.draw_circle(at + Vector2(-34, -2), 13, Paper.of("ours"))
			pen.draw_circle(at + Vector2(-34, -2), 13, Paper.of("ink"), false, 2.5)
		"crater":
			var points := PackedVector2Array()
			for i in 18:
				points.append(at + Vector2.from_angle(i * TAU / 18) * Vector2(96, 96 * FLAT) * (1.0 if i % 2 == 0 else 0.72))
			pen.draw_colored_polygon(points, Color(0.13, 0.11, 0.09, 0.62))
		"gone":
			_ring(one.at, 70.0, Paper.of("theirs", 0.9), 4.0, true)
			pen.draw_line(at + Vector2(-30, -22), at + Vector2(30, 22), Paper.of("theirs"), 6.0)
			pen.draw_line(at + Vector2(30, -22), at + Vector2(-30, 22), Paper.of("theirs"), 6.0)
