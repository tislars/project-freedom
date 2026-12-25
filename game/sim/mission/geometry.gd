class_name Geometry
extends RefCounted
## Lines and points in whole centimetres. Two lines that only touch count as crossing.


static func cross(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.y - a.y * b.x


static func dot(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.x + a.y * b.y


## The length of a line, rounded down.
static func length(v: Vector2i) -> int:
	return _root(dot(v, v))


## The square root, rounded down. The corrections make it exact on every machine.
static func _root(square: int) -> int:
	var root := int(sqrt(float(square)))
	while root * root > square:
		root -= 1
	while (root + 1) * (root + 1) <= square:
		root += 1
	return root


static func crosses(p: Vector2i, q: Vector2i, a: Vector2i, b: Vector2i) -> bool:
	if maxi(p.x, q.x) < mini(a.x, b.x) or maxi(a.x, b.x) < mini(p.x, q.x) \
			or maxi(p.y, q.y) < mini(a.y, b.y) or maxi(a.y, b.y) < mini(p.y, q.y):
		return false
	var a_side := cross(q - p, a - p)
	var b_side := cross(q - p, b - p)
	if (a_side > 0 and b_side > 0) or (a_side < 0 and b_side < 0):
		return false
	var p_side := cross(b - a, p - a)
	var q_side := cross(b - a, q - a)
	return not ((p_side > 0 and q_side > 0) or (p_side < 0 and q_side < 0))


## Whether the line from p to q crosses the line from a to b no further than `far` from p.
static func crosses_near(p: Vector2i, q: Vector2i, a: Vector2i, b: Vector2i, far: int) -> bool:
	if not crosses(p, q, a, b):
		return false
	var whole := absi(cross(q - p, b - a))
	if whole == 0:  # They lie along each other.
		return mini(length(a - p), length(b - p)) <= far
	return absi(cross(a - p, b - a)) * length(q - p) <= far * whole


## Where the line from p to q crosses the line from a to b. They must cross.
static func crossing(p: Vector2i, q: Vector2i, a: Vector2i, b: Vector2i) -> Vector2i:
	var whole := cross(q - p, b - a)
	return p + (q - p) * cross(a - p, b - a) / whole if whole != 0 else (p + q) / 2


## What is left of the line from a to b outside a circle: up to two lines, [from, to].
static func outside(a: Vector2i, b: Vector2i, middle: Vector2i, far: int) -> Array:
	var way := b - a
	var long := length(way)
	@warning_ignore("integer_division")
	var off := cross(way, middle - a) / maxi(long, 1)
	if absi(off) >= far or long == 0:
		return [[a, b]]
	var half := _root(far * far - off * off)
	@warning_ignore("integer_division")
	var foot := dot(way, middle - a) / long
	var parts: Array = []
	if foot + half < 0 or foot - half > long:
		return [[a, b]]
	if foot - half > 0:
		parts.append([a, a + way * (foot - half) / long])
	if foot + half < long:
		parts.append([a + way * (foot + half) / long, b])
	return parts


## Whether the line from p to q passes no further than `far` from a point beside it.
static func passes(p: Vector2i, q: Vector2i, point: Vector2i, far: int) -> bool:
	var way := q - p
	var along := dot(way, point - p)
	if along < 0 or along > dot(way, way):
		return false
	var off := cross(way, point - p)
	return off * off <= far * far * dot(way, way)


## Whether a point lies no further than `far` from the line from a to b.
static func near(point: Vector2i, a: Vector2i, b: Vector2i, far: int) -> bool:
	var from_a := point - a
	var from_b := point - b
	return dot(from_a, from_a) <= far * far or dot(from_b, from_b) <= far * far or (a != b and passes(a, b, point, far))


## Whether a point lies in a polygon, or on its edge.
static func inside(point: Vector2i, polygon: Array[Vector2i]) -> bool:
	var odd := false
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		if crosses(point, point, a, b):
			return true
		if (a.y > point.y) != (b.y > point.y):
			var side := cross(b - a, point - a)
			if (side > 0) == (b.y > a.y):
				odd = not odd
	return odd
