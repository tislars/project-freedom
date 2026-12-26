class_name GroundInk
extends Node2D
## Pen lines on the ground, under everything that stands on it: rings round your soldiers, the path in the preview, and rings of noise. Child of LevelView.on_ground.

const FLAT := 0.766  ## How much a circle on the ground is squeezed: sin(LevelProjection.TILT).

var rings: Array[Dictionary] = []  ## {"view": SoldierView, "look": "ours", "chosen", "theirs" or "gone"}
var path: PackedVector2Array = []  ## In centimetres.
var sneaks: bool = true
var noises: Array[Dictionary] = []  ## Of the preview: {"at": centimetres, "far": centimetres}
var spreading: Array[Dictionary] = []  ## Rings that run now: {"at", "far", "age", "life"}
var routes: Array[PackedVector2Array] = []  ## Where enemies walk next, in centimetres.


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
	elif rings.any(func(one: Dictionary) -> bool: return is_instance_valid(one.view) and (one.view as SoldierView).walking()):
		queue_redraw()


func _draw() -> void:
	pen = Ink.on(self)
	for way in routes:
		_dots(way, Paper.of("theirs", 0.8), 34.0, 4.0)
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
				_ring(at, 66.0, Paper.of("theirs"), 5.0, true)
			"gone":
				_ring(at, 60.0, Paper.of("theirs", 0.7), 3.0, true)
	if path.size() > 1:
		_dots(path, Paper.of("ours"), 30.0 if sneaks else 52.0, 5.0 if sneaks else 7.0)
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
