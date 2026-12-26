class_name Ink
extends RefCounted
## A pen that gathers what it draws. Godot gives every line and polygon its own draw call, which adds up on a tablet. This makes one list of triangles of them, and writes the text on top.
## Order stays right: a shape that would come over text that waits, first puts that text down. Call `done()` at the end of _draw.

const EDGE := 1.0  ## The soft edge of a line, in pixels.

var origin: Vector2  ## Added to every place.

var _to: RID
var _points := PackedVector2Array()
var _colours := PackedColorArray()
var _index := PackedInt32Array()
var _texts: Array[Array] = []  ## [what makes it the same draw call, how to write it]
var _written: Array[Rect2] = []


static func on(item: CanvasItem) -> Ink:
	return Ink.to(item.get_canvas_item())


static func to(item: RID) -> Ink:
	var it := Ink.new()
	it._to = item
	return it


func done() -> void:
	if not _index.is_empty():
		RenderingServer.canvas_item_add_triangle_array(_to, _index, _points, _colours)
	_points.clear()
	_colours.clear()
	_index.clear()
	_texts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])  # Text of one font and size becomes one draw call.
	for text in _texts:
		text[1].call()
	_texts.clear()
	_written.clear()


func _over(rect: Rect2) -> void:
	var here := Rect2(rect.position + origin, rect.size)
	for one in _written:
		if one.intersects(here):
			done()
			return


func _point(at: Vector2, colour: Color) -> int:
	_points.append(at + origin)
	_colours.append(colour)
	return _points.size() - 1


static func _around(points: PackedVector2Array, room: float = 0.0) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for p in points:
		rect = rect.expand(p)
	return rect.grow(room)


func draw_colored_polygon(points: PackedVector2Array, colour: Color) -> void:
	var triangles := Geometry2D.triangulate_polygon(points)
	if triangles.is_empty():
		return
	_over(_around(points))
	var first := _points.size()
	for p in points:
		_point(p, colour)
	for i in triangles:
		_index.append(first + i)


func draw_frame(rect: Rect2, colour: Color, width: float) -> void:
	draw_polyline(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]), colour, width)


func draw_rect(rect: Rect2, colour: Color) -> void:
	_over(rect)
	var first := _points.size()
	for p: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		_point(p, colour)
	for i: int in [0, 1, 2, 0, 2, 3]:
		_index.append(first + i)


func draw_line(from: Vector2, to_: Vector2, colour: Color, width: float) -> void:
	draw_polyline(PackedVector2Array([from, to_]), colour, width)


## Every two points are a line.
func draw_multiline(points: PackedVector2Array, colour: Color, width: float) -> void:
	for i in range(0, points.size() - 1, 2):
		draw_polyline(PackedVector2Array([points[i], points[i + 1]]), colour, width)


## A line along the points. With the same first and last point it is closed.
func draw_polyline(points: PackedVector2Array, colour: Color, width: float) -> void:
	var n := points.size()
	if n < 2:
		return
	_over(_around(points, width))
	var closed := n > 2 and points[0].is_equal_approx(points[n - 1])
	var clear := Color(colour, 0.0)
	var half := width / 2.0
	var before := -1
	for i in n:
		var a := (points[i] - points[i - 1 if i > 0 else n - 2]).normalized() if i > 0 or closed else Vector2.ZERO
		var b := (points[i + 1 if i < n - 1 else 1] - points[i]).normalized() if i < n - 1 or closed else Vector2.ZERO
		if a == Vector2.ZERO:
			a = b
		if b == Vector2.ZERO:
			b = a
		var side := (a + b).normalized().orthogonal()
		if side == Vector2.ZERO:
			side = b.orthogonal()
		side /= maxf(0.5, side.dot(b.orthogonal()))
		var first := _point(points[i] - side * (half + EDGE), clear)
		_point(points[i] - side * half, colour)
		_point(points[i] + side * half, colour)
		_point(points[i] + side * (half + EDGE), clear)
		if before >= 0:
			for k in 3:
				for j: int in [before + k, before + k + 1, first + k + 1, before + k, first + k + 1, first + k]:
					_index.append(j)
		before = first


func draw_arc(at: Vector2, radius: float, from: float, to_: float, steps: int, colour: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in steps + 1:
		points.append(at + Vector2.from_angle(lerpf(from, to_, float(i) / steps)) * radius)
	draw_polyline(points, colour, width)


func draw_circle(at: Vector2, radius: float, colour: Color, filled: bool = true, width: float = 2.0) -> void:
	var n := clampi(int(radius * 1.2), 12, 40)
	if not filled:
		draw_arc(at, radius, 0, TAU, n, colour, width)
		return
	_over(Rect2(at, Vector2.ZERO).grow(radius))
	var middle := _point(at, colour)
	var clear := Color(colour, 0.0)
	for i in n:
		var way := Vector2.from_angle(i * TAU / n)
		_point(at + way * radius, colour)
		_point(at + way * (radius + EDGE), clear)
	for i in n:
		var a := middle + 1 + i * 2
		var b := middle + 1 + (i + 1) % n * 2
		for j: int in [middle, a, b, a, a + 1, b + 1, a, b + 1, b]:
			_index.append(j)


## `at` is the left end on the base line. With a rim the text gets an edge of that colour.
func draw_text(font: Font, at: Vector2, text: String, size: int, colour: Color, rim: float = 0.0, rim_colour: Color = Color.WHITE) -> void:
	if text == "" or size < 1:
		return
	var place := at + origin
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	_written.append(Rect2(place - Vector2(0, size * 0.8), Vector2(wide.x, size)).grow(rim))
	var item := _to
	var sort := "%d %d %06d" % [font.get_instance_id(), size, _texts.size()]
	if rim > 0.0:
		_texts.append(["0 %d %s" % [rim, sort], func() -> void: font.draw_string_outline(item, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(rim), rim_colour)])
	_texts.append(["1 " + sort, func() -> void: font.draw_string(item, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)])
