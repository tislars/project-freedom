class_name LoadInk
extends Node2D
## A load that can fall, drawn with the pen of the field sketch: the logs on their stand or the bricks under their hoist, and what lies there afterwards. The stand and the mast are in the picture of the level (tools/draw/things.py).
## It stands among the soldiers, and is only drawn again while it falls (ADR-086). Knows no rules.

const WOOD := Color("b4925f")
const CUT := Color("e6d6b0")
const BRICK := Color("be8a68")
const LINE := Color("33291f")
const THICK := 17.0  ## Of a log, from its middle, in centimetres.
const HALF := 74.0  ## Of its length.
const LOGS: Array[Vector2] = [Vector2(-44, 42), Vector2(-10, 33), Vector2(24, 24), Vector2(-27, 71), Vector2(7, 62)]  ## How far down the stand each lies, and how high. The last first, so what is on top is drawn last.
const RESTS: Array[Vector2] = [Vector2(-96, 0.12), Vector2(-46, -0.16), Vector2(-6, 0.05), Vector2(34, 0.22), Vector2(71, -0.09)]  ## Where each ends up, from the middle of the last hex, and how it has turned.
const HANGS := 232.0  ## How high the bricks hang.
const JIB := 412.0  ## Where their rope comes from.

var kind: String  ## As in Loads.
var stands: Vector2  ## In centimetres, like the next.
var hits: PackedVector2Array
var fallen: float = 0.0:  ## How far it has come, 0 to 1.
	set(value):
		fallen = value
		_settle()
		queue_redraw()

var _pen: Ink


func _init(what: String, at: Vector2, on: PackedVector2Array) -> void:
	kind = what
	stands = at
	hits = on
	_settle()


## Its feet decide who stands in front of it. What hangs is in front of who is under it, what lies there is behind him.
func _settle() -> void:
	var foot := stands if fallen == 0.0 and kind == "logs" else hits[-1]
	position.y = LevelProjection.to_picture(foot).y + (-70.0 if fallen > 0.0 else 30.0 if kind == "hoist" else 0.0)


func _at(ground: Vector2, height: float) -> Vector2:
	return LevelProjection.to_picture(ground, height) - position


func _draw() -> void:
	_pen = Ink.on(self)
	if kind == "logs":
		_logs()
	else:
		_bricks()
	_pen.done()


func _logs() -> void:
	var way := (hits[0] - stands).normalized()
	var far := stands.distance_to(hits[-1])
	var order: Array = range(LOGS.size())
	if fallen > 0.0:  # From the back to the front.
		order.sort_custom(func(a: int, b: int) -> bool: return RESTS[a].x < RESTS[b].x)
	for i: int in order:
		var t := clampf(fallen * 1.35 - (RESTS.size() - 1 - i) * 0.0875, 0.0, 1.0)
		var went := 1.0 - pow(1.0 - t, 1.7)
		var from := LOGS[i]
		var along := lerpf(from.x, far + RESTS[i].x, went)
		var high := lerpf(from.y, THICK, minf(1.0, went * 5.0)) + absf(sin(went * 9.0)) * 14.0 * (1.0 - went) * minf(1.0, t * 8.0)
		_log(_on_way(along, way), high, way.orthogonal().rotated(RESTS[i].y * went), along / THICK if t < 1.0 else 0.6 * i)


## So far along its way. That can bend.
func _on_way(along: float, way: Vector2) -> Vector2:
	var from := stands
	var left := along
	for to in hits:
		var long := from.distance_to(to)
		if left <= long or to == hits[-1]:
			return from + (from.direction_to(to) if left > 0.0 else way) * left
		left -= long
		from = to
	return from


func _log(middle: Vector2, height: float, side: Vector2, turned: float) -> void:
	var a := _at(middle - side * HALF, height)
	var b := _at(middle + side * HALF, height)
	if a.y > b.y:  # The end towards us shows its rings.
		var c := a
		a = b
		b = c
	var r := THICK * LevelProjection.METRE / 100.0
	for look: Array in [[LINE, r + 2.5], [WOOD, r]]:
		_pen.draw_circle(a, look[1], look[0])
		_pen.draw_line(a, b, look[0], look[1] * 2.0)
		_pen.draw_circle(b, look[1], look[0])
	var across := (b - a).normalized().orthogonal()
	for k in 3:  # The bark goes round with it.
		var round_ := sin(turned + k * TAU / 3.0)
		if cos(turned + k * TAU / 3.0) > -0.3:
			_pen.draw_line(a.lerp(b, 0.06 + 0.1 * k) + across * r * 0.75 * round_, a.lerp(b, 0.62 + 0.1 * k) + across * r * 0.75 * round_, Color(LINE, 0.55), 2.0)
	_pen.draw_circle(b, r * 0.86, CUT)
	_pen.draw_circle(b, r * 0.86, LINE, false, 2.0)
	_pen.draw_circle(b, r * 0.4, Color(LINE, 0.7), false, 1.8)


func _bricks() -> void:
	var at := hits[-1]
	var high := HANGS * (1.0 - fallen * fallen)
	if fallen >= 1.0:
		_pen.draw_line(_at(at, JIB), _at(at + Vector2(9, 0), JIB - 95.0), LINE, 3.5)
		for i in 15:  # A heap of them, from the back to the front.
			var turn := i * 2.4
			var off := Vector2(cos(turn), sin(turn)) * (12.0 + 5.2 * ((i * 7) % 15))
			off.y = -78.0 + i * 10.5
			_box(at + off, 24.0 if absf(off.x) < 30.0 and absf(off.y) < 40.0 else 0.0, Vector3(21, 12, 13), 0.7 * sin(i * 3.1), true)
		return
	var top := high + 74.0
	if fallen == 0.0:
		_pen.draw_line(_at(at, JIB), _at(at, top + 52.0), LINE, 3.5)
	_box(at, high, Vector3(56, 40, 5), 0.0, false)
	for row in 3:
		for k in 3:
			_box(at + Vector2(-34 + 34 * k, 0), high + 10.0 + 21.0 * row, Vector3(16, 34, 10), 0.0, true)
	for corner: Vector2 in [Vector2(-54, 38), Vector2(54, -38), Vector2(54, 38)]:
		_pen.draw_polyline(PackedVector2Array([_at(at + corner, high + 4.0), _at(at + corner * 0.92, top), _at(at, top + 52.0)]), LINE, 2.5)


## A box on `height`, half as wide and deep as `size`, and as high as twice its last. We see its top, its south and its east side.
func _box(middle: Vector2, height: float, size: Vector3, turn: float, is_brick: bool) -> void:
	var x := Vector2(size.x, 0).rotated(turn)
	var y := Vector2(0, size.y).rotated(turn)
	var up := height + size.z * 2.0
	var fill := BRICK if is_brick else WOOD
	var faces: Array = [[[middle - x + y, height], [middle + x + y, height], [middle + x + y, up], [middle - x + y, up], 0.12], [[middle + x + y, height], [middle + x - y, height], [middle + x - y, up], [middle + x + y, up], 0.28], [[middle - x - y, up], [middle + x - y, up], [middle + x + y, up], [middle - x + y, up], -0.14]]
	for face: Array in faces:
		var points := PackedVector2Array()
		for i in 4:
			points.append(_at(face[i][0], face[i][1]))
		_pen.draw_colored_polygon(points, fill.darkened(face[4]) if face[4] > 0.0 else fill.lightened(-face[4]))
		points.append(points[0])
		_pen.draw_polyline(points, LINE, 1.8)


## Lets it fall, in so many seconds.
func fall(seconds: float) -> void:
	fallen = 0.001
	await create_tween().tween_property(self, "fallen", 1.0, seconds).finished


## Puts all loads of a mission in its level, as they are now. `there` is hex -> LoadInk.
static func show_all(view: LevelView, m: Mission, there: Dictionary) -> void:
	var now := {}
	for hex: int in m.level.loads:
		now[hex] = [m.level.loads[hex].kind, m.level.loads[hex].stands, Array(m.level.loads[hex].hits), 0.0]
	for one: Dictionary in m.changes:
		if one.kind == "load":
			now[m.level.hex_at(Vector2i(int(one.x), int(one.y)))] = [one.what, Vector2i(int(one.x), int(one.y)), one.hexes, 1.0]
	for hex: int in now:
		if not there.has(hex):
			var on := PackedVector2Array()
			for to: int in now[hex][2]:
				on.append(Vector2(m.level.centre(to)))
			there[hex] = LoadInk.new(now[hex][0], Vector2(now[hex][1]), on)
			view.people.add_child(there[hex])
		if there[hex].fallen != now[hex][3]:
			there[hex].fallen = now[hex][3]
