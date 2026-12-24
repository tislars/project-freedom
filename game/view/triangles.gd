class_name Triangles
extends RefCounted
## Many small shapes as one drawing. Godot gives every polygon its own buffers on the graphics chip, and the
## thousands of leaves of a forest were too much for a tablet.

const SOFT := 1.25  ## Width of the soft edge of a shape.

var _points := PackedVector2Array()
var _colours := PackedColorArray()
var _indices := PackedInt32Array()


## A convex shape with one colour.
func polygon(points: PackedVector2Array, colour: Color) -> void:
	var first := _points.size()
	for p in points:
		_points.append(p)
		_colours.append(colour)
	for i in range(1, points.size() - 1):
		_indices.append(first)
		_indices.append(first + i)
		_indices.append(first + i + 1)


## A circle with a soft edge.
func circle(at: Vector2, radius: float, colour: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		points.append(at + Vector2.from_angle(i * TAU / 20) * (radius - SOFT / 2))
	polygon(points, colour)
	_band(points, at, 0.0, colour.a, SOFT, 0.0, colour)


## A line with soft edges.
func path(points: PackedVector2Array, width: float, colour: Color) -> void:
	var first := _points.size()
	for i in points.size():
		var out := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized().orthogonal()
		for side: float in [-width / 2 - SOFT, -width / 2, width / 2, width / 2 + SOFT]:
			_points.append(points[i] + out * side)
			_colours.append(Color(colour, colour.a if absf(side) <= width / 2 else 0.0))
	for i in points.size() - 1:
		for k in 3:
			var a := first + i * 4 + k
			_indices.append_array([a, a + 1, a + 5, a, a + 5, a + 4])


## A line around a shape, with soft edges.
func outline(points: PackedVector2Array, middle: Vector2, width: float, colour: Color) -> void:
	_band(points, middle, -width / 2 - SOFT, 0.0, -width / 2, colour.a, colour)
	_band(points, middle, -width / 2, colour.a, width / 2, colour.a, colour)
	_band(points, middle, width / 2, colour.a, width / 2 + SOFT, 0.0, colour)


## A ring that follows the shape, between two distances from it.
func _band(points: PackedVector2Array, middle: Vector2, near: float, near_alpha: float, far: float, far_alpha: float, colour: Color) -> void:
	var first := _points.size()
	var count := points.size()
	for p in points:
		var out := (p - middle).normalized()
		_points.append(p + out * near)
		_points.append(p + out * far)
		_colours.append(Color(colour, near_alpha))
		_colours.append(Color(colour, far_alpha))
	for i in count:
		var a := first + i * 2
		var b := first + (i + 1) % count * 2
		_indices.append_array([a, a + 1, b + 1, a, b + 1, b])


func draw(on: CanvasItem) -> void:
	if not _indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), _indices, _points, _colours)
