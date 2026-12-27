class_name TrackInk
extends Node2D
## The tracks that yours left in the crops in the rain (ADR-096). Over the crops, or nothing would be seen of them, and under everyone who stands there.

const HIGH := 45.0  ## Centimetres. Half as high as the crops.

var tracks: Array[Array] = []:  ## The hexes of each, in centimetres.
	set(value):
		if value != tracks:
			tracks = value
			queue_redraw()
var pen: Ink  ## Only while drawing.


func _draw() -> void:
	pen = Ink.on(self)
	for one in tracks:
		_track(one)
	pen.done()


## Trodden stalks, and the feet that did it.
func _track(hexes: Array) -> void:
	var feet := PackedVector2Array()
	for i in hexes.size():
		var at: Vector2 = hexes[i]
		pen.draw_colored_polygon(_trodden(at, i), Color(0.17, 0.13, 0.07, 0.42))
		var way: Vector2 = at - hexes[i - 1] if i > 0 else hexes[1] - at if hexes.size() > 1 else Vector2(Level.WIDE, 0)
		way = way.limit_length(Level.WIDE)
		for k in 4:
			var foot := at + way * (-0.42 + k * 0.25) + way.orthogonal().normalized() * (17.0 if k % 2 == 0 else -17.0)
			feet.append(LevelProjection.to_picture(foot, HIGH))
			feet.append(LevelProjection.to_picture(foot + way * 0.14, HIGH))
	pen.draw_multiline(feet, Paper.of("sheet"), 14.0)
	pen.draw_multiline(feet, Paper.of("ours"), 8.0)


func _trodden(at: Vector2, number: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 14:
		points.append(LevelProjection.to_picture(at + Vector2.from_angle(i * TAU / 14) * 66.0 * (1.0 + 0.14 * sin(number * 2.1 + i * 2.3)), HIGH))
	return points
