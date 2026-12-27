class_name GroundMarks
extends Node2D
## What a fight leaves on the ground for the rest of the mission: soot where a grenade landed. Child of LevelView.on_ground, under GroundInk, and only drawn again when a mark comes.
## It only knows what was played on the screen. The rules don't have it, so it is gone once the mission is closed.

const MOST := 60  ## Then the oldest goes.
const FLAT := GroundInk.FLAT

var soot: Array[Vector2] = []  ## In centimetres.


var pen: Ink  ## Only while drawing.


func _init() -> void:
	use_parent_material = true


func add(at: Vector2) -> void:
	soot.append(at)
	if soot.size() > MOST:
		soot.pop_front()
	queue_redraw()


func _draw() -> void:
	pen = Ink.on(self)
	for at in soot:
		_star(LevelProjection.to_picture(at), int(at.x) + int(at.y) * 3)
	pen.done()


## A faint smudge with strokes flying out of it. No solid hole, so nobody takes it for the crater of a charge.
func _star(at: Vector2, number: int) -> void:
	for r: float in [46.0, 30.0]:
		var smudge := PackedVector2Array()
		for i in 14:
			smudge.append(at + Vector2.from_angle(i * TAU / 14) * Vector2(r, r * FLAT) * (1.0 + 0.16 * sin(number + i * 2.3)))
		pen.draw_colored_polygon(smudge, Color(0.13, 0.11, 0.09, 0.2))
	var colour := Paper.of("faint", 0.75) if Paper.colours == Paper.NIGHT else Paper.of("ink", 0.55)  # Chalk in full would look like a flash.
	for i in 13:
		var way := Vector2.from_angle(i * TAU / 13 + 0.2 * sin(number + i * 1.7)) * Vector2(1.0, FLAT)
		pen.draw_line(at + way * (26.0 + 8.0 * sin(number + i * 3.1)), at + way * (62.0 + 15.0 * sin(number + i * 2.1)), colour, 3.5)
