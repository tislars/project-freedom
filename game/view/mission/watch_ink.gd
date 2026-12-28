class_name WatchInk
extends Control
## The place that a finger was held on, and who watches it: a line to each enemy that sees, hears or smells someone there, or can shoot at him. Drawn over the level, on top of Signs, which it asks for room.
## It is told what Mission.danger() says and knows no rules.

const ROUND := 92.0  ## From the middle of a hex to its corners, in centimetres.
const LETTERS := 32

var signs: Signs
var hex: int = -1  ## -1 while nothing is asked.
var marks: Array[Dictionary] = []  ## For each enemy: {"view", "text": what he does, with symbols, "sees": 1 sees, 0 notices, -1 neither}

var _at: Vector2  ## The middle of the hex, in centimetres.
var pen: Ink  ## Only while drawing.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## `views` are the soldiers on the map, by id.
func open(it: Dictionary, at: Vector2, views: Dictionary) -> void:
	_at = at
	marks = []
	var list := words(it)
	for id: int in list:
		marks.append({"view": views[id], "text": list[id], "sees": sees(it, id)})
	queue_redraw()


func close() -> void:
	hex = -1
	marks = []
	queue_redraw()


static func sees(it: Dictionary, id: int) -> int:
	for eye: Dictionary in it.eyes:
		if eye.id == id:
			return eye.sees
	return -1


## What each enemy in the answer does, with symbols: id -> text.
static func words(it: Dictionary) -> Dictionary:
	var list := {}
	for eye: Dictionary in it.eyes:
		list[eye.id] = ["{seen}" if eye.sees == 1 else "{noticed}"]
	for id: int in it.hears:
		list.get_or_add(id, []).append("{ear}")
	for id: int in it.smelled_by:
		list.get_or_add(id, []).append("{paw}")
	for one: Dictionary in it.threats:
		list.get_or_add(one.id, []).append("{shoot} %d%%" % one.chance)
	for id: int in list:
		list[id] = " ".join(PackedStringArray(list[id]))
	return list


func _draw() -> void:
	if hex < 0 or signs == null:
		return
	pen = Ink.on(self)
	var s := signs.scale_now()
	var view := signs.view
	var from := view.to_screen(LevelProjection.to_picture(_at))
	for mark in marks:
		_line(from, signs.body(mark.view), mark.sees, s)
	var edge := PackedVector2Array()
	for i in 7:
		edge.append(view.to_screen(LevelProjection.to_picture(_at + Vector2.from_angle(PI / 6 + i * PI / 3) * ROUND)))
	pen.draw_polyline(edge, Paper.of("sheet"), 9.0 * s)
	pen.draw_polyline(edge, Paper.of("ink"), 4.0 * s)
	var taken := signs.obstacles()
	taken.append([Rect2(from, Vector2.ZERO).grow(50 * view.zoom()), 6.0])
	var lowest_first := marks.duplicate()
	lowest_first.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return signs.body(a.view).position.y > signs.body(b.view).position.y)
	for mark in lowest_first:
		var size_ := Vector2(Symbols.wide(mark.text, int(LETTERS * s)) + 20 * s, 42 * s)
		var rect: Rect2 = signs.find_place(_near(from, signs.body(mark.view).grow_side(SIDE_TOP, 20 * s)), size_, taken)[0]
		taken.append([rect, 6.0])
		mark.rect = rect
		Paper.sheet(pen, rect, Paper.of("sheet"), Paper.of("theirs"), 2.5)
		Symbols.write(pen, rect.position + Vector2(10, 32) * s, mark.text, int(LETTERS * s), Paper.of("theirs"))
	pen.done()


## Him, or when he is out of view the last place in it on the way to him.
func _near(from: Vector2, him: Rect2) -> Rect2:
	var room := signs.free.grow(-40)
	var to := him.get_center()
	if room.has_point(to):
		return him
	for i in range(49, 0, -1):
		var at := from.lerp(to, i / 50.0)
		if room.has_point(at):
			return Rect2(at, Vector2.ZERO).grow(10)
	return Rect2(to.clamp(room.position, room.end), Vector2.ZERO)


## As the red is: a full line for who sees him, dots for who notices something. In pencil for who only hears him or can only shoot.
func _line(from: Vector2, him: Rect2, how: int, s: float) -> void:
	var to := him.get_center()
	var far := from.distance_to(to)
	var edge := 60.0 * signs.view.zoom()
	if far < edge + him.size.x * 0.6 + 70.0 * s:
		return  # He is right beside it, and his note says enough.
	from = from.move_toward(to, edge)
	to = to.move_toward(from, him.size.x * 0.6)
	if how == 1:
		pen.draw_line(from, to, Paper.of("sheet", 0.9), 10.0 * s)
		pen.draw_line(from, to, Paper.of("theirs"), 5.0 * s)
		return
	var step := (22.0 if how == 0 else 26.0) * s
	var many := mini(int(from.distance_to(to) / step), 200)  # He may be far out of view.
	var strokes := PackedVector2Array()
	for i in many:
		var at := from.move_toward(to, (i + 0.5) * step)
		if not signs.free.grow(60).has_point(at):
			continue
		if how == 0:
			pen.draw_circle(at, 7.0 * s, Paper.of("sheet", 0.9))
			pen.draw_circle(at, 4.5 * s, Paper.of("theirs"))
		else:
			strokes.append_array([at, at.move_toward(to, step * 0.55)])
	if not strokes.is_empty():
		pen.draw_multiline(strokes, Paper.of("sheet", 0.9), 7.0 * s)
		pen.draw_multiline(strokes, Paper.of("ink"), 3.0 * s)
