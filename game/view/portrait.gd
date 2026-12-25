class_name Portrait
extends RefCounted
## The face of a specialist in a small round frame, in the muted colours of the bases. Drawn from "face" in data/specialists.json.

const SKIN := Color("b9987a")


## r: the radius of the frame. alpha: lower when the act has been done.
static func draw(on: CanvasItem, p: Vector2, r: float, who: int, side: int, alpha: float = 1.0) -> void:
	var face: Dictionary = Specialist.all[who].face
	var hair := Color(Color(face.hair), alpha)
	var dark := Color(0.05, 0.05, 0.045, alpha)
	on.draw_circle(p, r, Color((Look.FOE_LIGHT if side == 1 else Look.MINE_LIGHT).lightened(0.5), alpha), true, -1, true)
	on.draw_circle(p, r * 0.9, dark, true, -1, true)
	on.draw_circle(p, r * 0.8, Color(Color("cbbf98"), alpha), true, -1, true)
	# The shoulders fill the bottom of the frame.
	var coat := PackedVector2Array()
	for i in 13:
		coat.append(p + Vector2.from_angle(PI * (0.12 + 0.76 * i / 12.0)) * r * 0.8)
	on.draw_colored_polygon(coat, Color(Color(face.coat), alpha))
	on.draw_circle(p + Vector2(0, r * 0.05), r * 0.38, Color(SKIN, alpha), true, -1, true)
	if face.beard:
		_half(on, p + Vector2(0, r * 0.12), r * 0.4, 0.0, hair)
	else:
		on.draw_line(p + Vector2(-r * 0.13, r * 0.24), p + Vector2(r * 0.13, r * 0.24), Color(dark, alpha * 0.6), r * 0.06, true)
	for x: float in [-1.0, 1.0]:
		on.draw_circle(p + Vector2(x * r * 0.15, r * 0.02), r * 0.05, dark, true, -1, true)
	var hat := Color(Color(face.band), alpha)
	match face.hat:
		"cap":
			_half(on, p + Vector2(0, -r * 0.12), r * 0.44, PI, hat)
			on.draw_line(p + Vector2(-r * 0.5, -r * 0.13), p + Vector2(r * 0.28, -r * 0.13), hat.darkened(0.35), r * 0.12, true)
		"scarf":
			on.draw_arc(p + Vector2(0, r * 0.05), r * 0.42, PI * 0.8, PI * 2.2, 20, hair, r * 0.16, true)
			_half(on, p + Vector2(0, -r * 0.1), r * 0.46, PI, hat)


static func _half(on: CanvasItem, p: Vector2, r: float, from: float, colour: Color) -> void:
	var shape := PackedVector2Array()
	for i in 13:
		shape.append(p + Vector2.from_angle(from + PI * i / 12.0) * r)
	on.draw_colored_polygon(shape, colour)


## A button with somebody's portrait and room for it.
static func button(b: Button, who: Callable) -> void:
	b.icon = ImageTexture.create_from_image(Image.create_empty(46, 24, false, Image.FORMAT_RGBA8))
	b.draw.connect(func() -> void:
		if who.call() >= 0:
			draw(b, Vector2(b.get_theme_stylebox("normal").content_margin_left + 20, b.size.y / 2), 22, who.call(), 0, 0.55 if b.disabled else 1.0))
