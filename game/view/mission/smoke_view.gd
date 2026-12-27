class_name SmokeView
extends RefCounted
## A cloud of smoke in the level, drawn with the pen of the field sketch: grey wash, and curls along its upper edges. It hangs still, so nothing is drawn again while it is there (ADR-086).
## It is made of a few rows that stand among the soldiers, so who is in it stands between them and can still be seen. Knows no rules.

const HIGH := 175.0  ## How high it stands, in centimetres.
const ROWS := 3
const DAY := {"wash": Color("dfd9ca"), "shade": Color("9c9484"), "line": Color("2a2621")}
const NIGHT := {"wash": Color("77716a"), "shade": Color("4d4843"), "line": Color("ece3cb")}

var thin: bool = false:  ## Its last turn.
	set(value):
		if value != thin:
			thin = value
			for row in rows:
				row.queue_redraw()
var rows: Array[Row] = []


## `hexes` are the places it covers, in centimetres.
func _init(view: LevelView, hexes: PackedVector2Array) -> void:
	var points: Array = Array(hexes).map(func(at: Vector2) -> Vector2: return LevelProjection.to_picture(at))
	points.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	var middle: float = points.reduce(func(sum: float, at: Vector2) -> float: return sum + at.x, 0.0) / points.size()
	for i in ROWS:
		var part := points.slice(ceili(points.size() * i / float(ROWS)), ceili(points.size() * (i + 1) / float(ROWS)))
		if part.is_empty():
			continue
		var row := Row.new()
		row.cloud = self
		row.position.y = part[-1].y + 6.0
		row.middle = middle
		row.full = 0.62 - 0.1 * i
		for at: Vector2 in part:
			row.points.append(at - row.position)
		rows.append(row)
		view.add_smoke(row)


func queue_free() -> void:
	for row in rows:
		row.queue_free()


func fade(to: float, seconds: float) -> void:
	for row in rows:
		if to > 0.0:
			row.modulate.a = 0.0
		row.create_tween().tween_property(row, "modulate:a", to, seconds)


class Row:
	extends Node2D
	## Puffs next to each other, all with their feet at about the same height on the screen.

	const PUFFS: Array[Vector3] = [Vector3(-44, -84, 50), Vector3(38, -92, 54), Vector3(-4, -46, 60), Vector3(-66, -26, 44), Vector3(62, -28, 46)]  ## Place and size of those of one hex.

	var cloud: SmokeView
	var points: PackedVector2Array = []
	var middle: float  ## Of the whole cloud: the curls run round its outside.
	var full: float  ## How thick it is, less in front.


	func _draw() -> void:
		var pen := Ink.on(self)
		var look := SmokeView.NIGHT if Paper.colours == Paper.NIGHT else SmokeView.DAY
		var wash := full * (0.55 if cloud.thin else 1.0)
		for i in points.size():
			for k in PUFFS.size():
				var n := int(points[i].x) * 3 + k * 5 + int(position.y)
				var at := points[i] + Vector2(PUFFS[k].x, PUFFS[k].y) + Vector2(sin(n * 1.7), cos(n * 2.3)) * 9.0
				var r := PUFFS[k].z * (1.0 + 0.1 * sin(n * 0.9))
				pen.draw_colored_polygon(_puff(at, r, n), Color(look.wash, wash))
				pen.draw_colored_polygon(_puff(at + Vector2(r * 0.12, r * 0.38), r * 0.62, n + 3), Color(look.shade, wash * 0.28))
				_curl(pen, at, r, 1.0 if at.x > middle else -1.0, Color(look.line, 0.38 if cloud.thin else 0.72))
		pen.done()


	static func _puff(at: Vector2, r: float, n: int) -> PackedVector2Array:
		var edge := PackedVector2Array()
		for i in 22:
			edge.append(at + Vector2.from_angle(i * TAU / 22) * r * (1.0 + 0.045 * sin(n + i * 1.9)))
		return edge


	## An open stroke over its top, that turns in at one end.
	static func _curl(pen: Ink, at: Vector2, r: float, side: float, colour: Color) -> void:
		var way := PackedVector2Array()
		for i in 15:
			var t := i / 14.0
			var angle := -PI / 2 + side * lerpf(-0.95, 2.15, t)
			way.append(at + Vector2.from_angle(angle) * r * (1.0 - 0.55 * smoothstep(0.62, 1.0, t)))
		pen.draw_polyline(way, colour, 3.0)
