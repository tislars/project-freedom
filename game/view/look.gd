class_name Look
extends RefCounted
## Colours, fonts and small drawing helpers.

const INK := Color("231f18")
const PAPER := Color("d9d0b6")
const LINE := Color(0.36, 0.32, 0.23, 0.5)
const MINE := Color("1d4463")
const MINE_LIGHT := Color("dcebf3")
const FOE := Color("982c20")
const FOE_LIGHT := Color("f0b9a8")
const ORDER := Color("e8f0f2")
const AMBER := Color("e9a23b")
const FLARE := Color("c9f7a6")  ## The light of a signal, in nobody's colour.
const TOUCH := 62  ## Height of a button: 9 mm on the tablet.

static var body: Font = load("res://view/fonts/barlow-condensed-latin-600-normal.woff2")
static var plain: Font = load("res://view/fonts/barlow-condensed-latin-400-normal.woff2")
static var title: Font = load("res://view/fonts/spectral-latin-600-normal.woff2")
static var icons: Array[Texture2D] = _icons()


static func _icons() -> Array[Texture2D]:
	var list: Array[Texture2D] = []
	for t in UnitType.all:
		list.append(load("res://view/icons/%s.png" % t.id))
	return list


static func box(fill: Color, border: Color = Color.TRANSPARENT, pad: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	if border.a > 0:
		s.set_border_width_all(1)
		s.border_color = border
	s.set_content_margin_all(pad)
	return s


static func label(text: String, size: int, font: Font = plain, colour: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l


static func button(text: String, size: int = 21, font: Font = body) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	paint(b, false)
	return b


## A button that is on, or not.
static func paint(b: Button, on: bool, on_colour: Color = MINE) -> void:
	var fill := on_colour if on else Color(1, 1, 1, 0.16)
	var ink := Color("f3ecd6") if on else INK
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, box(fill if state != "pressed" else fill.darkened(0.15), LINE, 6))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, ink)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.35))


static func tag(on: CanvasItem, at: Vector2, text: String, fill: Color = Color("1b1813"), ink: Color = Color("f3ecd6"), size: int = 17) -> void:
	var w := body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14
	on.draw_rect(Rect2(at.x - w / 2, at.y - size * 0.68, w, size * 1.36), fill)
	on.draw_string(body, Vector2(at.x - w / 2 + 7, at.y + size * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


## The sign of a signal: a light with rays.
static func flare(on: CanvasItem, p: Vector2, size: float) -> void:
	for ink: Array in [[Color("1b1813"), 5.0], [FLARE, 2.0]]:
		for i in 8:
			var v := Vector2.from_angle(i * TAU / 8) * size
			on.draw_line(p + v * 6, p + v * (12 if i % 2 == 0 else 9), ink[0], ink[1] * size * 0.8, true)
		on.draw_circle(p, (5.5 if ink[1] > 2 else 4.0) * size, ink[0], true, -1, true)


## A pin in the map, for a command point. leans: it is about to be used.
static func pin(on: CanvasItem, p: Vector2, ink: Color, leans: bool) -> void:
	var v := Vector2(0.5 if leans else 0.0, -1).normalized()
	on.draw_line(p - v * 12, p + v * 4, INK, 2.5, true)
	on.draw_circle(p + v * 5, 7.5, INK, true, -1, true)
	on.draw_circle(p + v * 5, 5.5, ink, true, -1, true)


## The sign of the stopwatch: a watch with one button, stopped halfway.
static func watch(on: CanvasItem, p: Vector2, ink: Color) -> void:
	on.draw_line(p + Vector2(0, -19), p + Vector2(0, -12), ink, 5.0)
	on.draw_line(p + Vector2(-6, -20), p + Vector2(6, -20), ink, 4.0)
	on.draw_circle(p + Vector2(0, 3), 15, ink, false, 3.5, true)
	on.draw_line(p + Vector2(0, 3), p + Vector2(0, -6), ink, 3.0, true)
	on.draw_line(p + Vector2(0, 3), p + Vector2(0, 11), ink, 3.0, true)


## A smooth line through these points.
static func smooth(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in p.size() - 1:
		var a := p[maxi(0, i - 1)]
		var d := p[mini(p.size() - 1, i + 2)]
		for s in 8:
			out.append(p[i].cubic_interpolate(p[i + 1], a, d, s / 8.0))
	out.append(p[p.size() - 1])
	return out


static func arrow(on: CanvasItem, points: PackedVector2Array, colour: Color, width: float, dashed: bool = false) -> void:
	if points.size() < 2:
		return
	var line := smooth(points)
	while line.size() > 3 and line[0].distance_to(points[0]) < 27:
		line.remove_at(0)
	var tip := line[line.size() - 1]
	var dir := (tip - line[maxi(0, line.size() - 4)]).normalized()
	var head := width * 2.6
	while line.size() > 2 and line[line.size() - 1].distance_to(tip) < head * 0.75:
		line.remove_at(line.size() - 1)
	var side := dir.orthogonal()
	var shape := PackedVector2Array([tip, tip - dir * head + side * head * 0.55, tip - dir * head - side * head * 0.55])
	var dark := Color(0, 0, 0, 0.35)
	if dashed:
		for i in range(0, line.size() - 1, 4):
			on.draw_polyline(line.slice(i, mini(i + 3, line.size())), colour, width * 0.7, true)
	else:
		on.draw_polyline(line, dark, width + 4, true)
		on.draw_polyline(line, colour, width, true)
	on.draw_colored_polygon(shape, colour)
