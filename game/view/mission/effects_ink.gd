class_name EffectsInk
extends Control
## What flies and flashes, drawn over the level with the same pen: bullets, sparks, stones, smoke and words such as "Missed". Everything here is over in a second or two.
## Places are in pixels of the level's picture.

const LIFE := {"flash": 0.13, "tracer": 0.16, "splinter": 0.45, "blast": 0.6, "puff": 0.5, "word": 1.25, "blow": 0.25}

var view: LevelView
var rate: float = 1.0
var lines: Array[Dictionary] = []  ## The shots at you in the last turn: {"from", "to", "hit"}. They stay until they are taken away.
var aim: PackedVector2Array = []  ## From the shooter to his target in the preview.
var aim_too: PackedVector2Array = []  ## The same of who strikes along.

var _going: Array[Dictionary] = []


var pen: Ink  ## Only while drawing.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func add(kind: String, at: Vector2, more: Dictionary = {}) -> void:
	if kind == "flash" and Comfort.is_calm():
		return
	var one := {"kind": kind, "at": at, "age": 0.0, "life": LIFE.get(kind, 0.5), "seed": _going.size() * 7 + int(at.x)}
	one.merge(more, true)
	_going.append(one)
	queue_redraw()


func busy() -> bool:
	return not _going.is_empty()


func clear() -> void:
	_going.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _going.is_empty():
		return
	for one in _going:
		one.age += delta * rate
	_going = _going.filter(func(one: Dictionary) -> bool: return one.age < one.life)
	queue_redraw()


func _draw() -> void:
	pen = Ink.on(self)
	var s := view.zoom() / 0.62
	for line in lines:
		_dashes(view.to_screen(line.from), view.to_screen(line.to), Paper.of("theirs", 0.7), 3.0, 14.0)
		var end := view.to_screen(line.to)
		if line.hit:
			pen.draw_circle(end, 7, Paper.of("theirs", 0.9))
		else:
			for d: Vector2 in [Vector2(7, 7), Vector2(7, -7)]:
				pen.draw_line(end - d, end + d, Paper.of("theirs", 0.9), 3.0)
	for one: PackedVector2Array in [aim, aim_too]:
		if one.size() == 2:
			_dashes(view.to_screen(one[0]), view.to_screen(one[1]), Paper.of("ours"), 4.0, 20.0)
	for one in _going:
		var t: float = one.age / one.life
		var at := view.to_screen(one.at)
		if one.age < 0.0:
			continue
		match one.kind:
			"flash":
				var way: Vector2 = one.way
				_star(at + way * 16 * s, 26 * s * (1.0 - t * 0.5), 7, one.seed, Color("ffd23e"))
				_star(at + way * 14 * s, 13 * s, 6, one.seed + 3, Color("fff8df"))
			"tracer":
				var to := view.to_screen(one.to)
				var head := at.lerp(to, clampf(t * 1.6, 0.0, 1.0))
				var tail := at.lerp(to, clampf(t * 1.6 - 0.55, 0.0, 1.0))
				pen.draw_line(tail, head, Paper.of("ink"), 7.0)
				pen.draw_line(tail, head, Color("ffe27a"), 3.5)
			"splinter":
				for i in 8:
					var way := Vector2.from_angle(one.seed + i * 0.83) * Vector2(1, 0.7)
					var from := at + way * (8 + 46 * t) * s + Vector2(0, 40 * t * t) * s
					pen.draw_line(from, from + way * 12 * s * (1.0 - t), Paper.of("ink", 1.0 - t), 3.5)
				pen.draw_arc(at, (10 + 24 * t) * s, 0, TAU, 14, Paper.of("faint", 0.8 * (1.0 - t)), 5.0 * (1.0 - t) + 1.0)
			"blow":
				_star(at, 34 * s * (0.6 + 0.4 * t), 8, one.seed, Paper.of("sheet"))
			"blast":
				if t < 0.35 and not Comfort.is_calm():
					_star(at, 130 * s * (0.4 + t * 1.8), 11, one.seed, Color("ffd23e"))
					_star(at, 74 * s * (0.4 + t * 1.8), 9, one.seed + 5, Color("fff8df"))
				for i in 9:
					var way := Vector2.from_angle(i * TAU / 9 + one.seed) * Vector2(1, 0.7)
					pen.draw_circle(at + way * 120 * s * sqrt(t), 30 * s * (1.0 - t * 0.5), Paper.of("faint", 0.55 * (1.0 - t)))
					pen.draw_arc(at + way * 120 * s * sqrt(t), 30 * s * (1.0 - t * 0.5), 0, TAU, 12, Paper.of("ink", 0.8 * (1.0 - t)), 2.5)
			"puff":
				for i in 5:
					var way := Vector2.from_angle(i * TAU / 5 + one.seed) * Vector2(1, 0.6)
					pen.draw_arc(at + way * 26 * s * t, 11 * s, 0, TAU, 10, Paper.of("ink", 0.7 * (1.0 - t)), 2.5)
			"throw":
				var to := view.to_screen(one.to)
				var now := at.lerp(to, t) - Vector2(0, sin(t * PI) * 130 * s)
				pen.draw_circle(now, 8 * s, Paper.of("ink"))
				pen.draw_circle(now, 5 * s, Paper.of("sheet"))
			"word":
				var rise := 1.0 - pow(1.0 - minf(1.0, t * 2.5), 3.0)
				var size_ := int(Comfort.letters(one.get("size", 34)) * (1.0 + (0.0 if Comfort.is_calm() else 0.5) * maxf(0.0, 1.0 - t * 7.0)))
				var ink := Paper.of(one.get("colour", "ink"), minf(1.0, (1.0 - t) * 4.0))
				var where := at - Vector2(0, (20 + 34 * rise))
				pen.draw_text(Paper.bold, where - Vector2(Paper.wide(one.text, size_) / 2, 0), one.text, size_, ink, 12, Paper.of("sheet", ink.a))
	pen.done()


func _star(at: Vector2, r: float, points: int, seed_: int, fill: Color) -> void:
	var star := PackedVector2Array()
	for i in points * 2:
		star.append(at + Vector2.from_angle(i * PI / points + seed_) * r * (1.0 - 0.25 * absf(sin(seed_ + i * 2.1)) if i % 2 == 0 else 0.45))
	pen.draw_colored_polygon(star, fill)
	star.append(star[0])
	pen.draw_polyline(star, Paper.of("ink"), 2.5)


func _dashes(from: Vector2, to: Vector2, colour: Color, width: float, long: float) -> void:
	var points := PackedVector2Array()
	var far := from.distance_to(to)
	var at := 0.0
	while at < far:
		points.append(from.lerp(to, at / far))
		points.append(from.lerp(to, minf(1.0, (at + long) / far)))
		at += long * 1.7
	if points.size() > 1:
		pen.draw_multiline(points, colour, width)
