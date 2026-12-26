class_name Paper
extends RefCounted
## The look of everything on the mission screen that isn't the level: paper, pen lines, and the few colours. Day is ink on paper, night is chalk on slate.
## Red is only the enemy and danger, blue is only yours, and neither ever stands alone: there is always a shape or a word with it.

const TOUCH := 64.0  ## A button is at least this high: 9 mm on the tablet.
const DAY := {"sheet": Color("f1e8cf"), "ink": Color("2a2621"), "faint": Color("8b8069"), "ours": Color("24528f"), "theirs": Color("bb3323"), "wash": Color("dcd0b0"), "dark": Color("2a2621"), "on_dark": Color("f6eed8")}
const NIGHT := {"sheet": Color("37332f"), "ink": Color("ece3cb"), "faint": Color("9d937e"), "ours": Color("86bdf5"), "theirs": Color("f0705c"), "wash": Color("4b4640"), "dark": Color("ece3cb"), "on_dark": Color("2a2621")}

static var bold: Font = load("res://view/fonts/barlow-condensed-latin-600-normal.woff2")
static var plain: Font = load("res://view/fonts/barlow-condensed-latin-400-normal.woff2")
static var title: Font = load("res://view/fonts/spectral-latin-600-normal.woff2")
static var colours: Dictionary = DAY


static func set_time(time: String) -> void:
	colours = NIGHT if time == "night" else DAY


static func of(name: String, alpha: float = 1.0) -> Color:
	return Color(colours[name], (colours[name] as Color).a * alpha)


## The outline of a rectangle as a hand draws it: never quite straight, and the same every time for the same size.
static func outline(rect: Rect2, wobble: float = 1.6) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var n := int(rect.size.x * 7 + rect.size.y * 13)
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var steps := maxi(2, int(a.distance_to(b) / 60.0))
		for s in steps:
			points.append(a.lerp(b, float(s) / steps) + Vector2(_off(n + i * 31 + s * 7), _off(n + i * 17 + s * 11)) * wobble)
	return points


static func _off(n: int) -> float:
	return sin(n * 12.9898) * 1.0


## A sheet of paper with a pen line round it, and a shadow under it.
static func sheet(on: Ink, rect: Rect2, fill: Color, line: Color, width: float = 2.5, shadow: bool = true) -> void:
	var points := outline(rect)
	if shadow:
		var under := PackedVector2Array()
		for p in points:
			under.append(p + Vector2(3, 4))
		on.draw_colored_polygon(under, Color(0, 0, 0, 0.22))
	on.draw_colored_polygon(points, fill)
	if width > 0.0:
		points.append(points[0])
		on.draw_polyline(points, line, width)


static func wide(text: String, size: int, font: Font = bold) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Writes a line with its left end or its middle at `at`, which is on the base line.
static func write(on: Ink, at: Vector2, text: String, size: int, colour: Color, font: Font = bold, centred: bool = false) -> void:
	if centred:
		at.x -= wide(text, size, font) / 2.0
	on.draw_text(font, at, text, size, colour)


## Text with a rim of paper, for on the map.
static func write_on_map(on: Ink, at: Vector2, text: String, size: int, colour: Color, font: Font = bold) -> void:
	at.x -= wide(text, size, font) / 2.0
	on.draw_text(font, at, text, size, colour, 9, of("sheet"))


static func label(text: String, size: int, font: Font = plain, colour: String = "ink") -> Label:
	var it := Label.new()
	it.text = text
	it.add_theme_font_override("font", font)
	it.add_theme_font_size_override("font_size", Comfort.letters(size))
	it.add_theme_color_override("font_color", of(colour))
	return it


# Small drawings. Each is made round `at`, about `size` high.


## An open eye: he sees. Closed: nobody sees him. Half: he notices something.
static func eye(on: Ink, at: Vector2, size: float, colour: Color, open: float) -> void:
	var w := size * 0.8
	var lid := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 9:
		var x := lerpf(-w, w, i / 8.0)
		var bend := (1.0 - (x / w) * (x / w)) * size * 0.5
		lid.append(at + Vector2(x, -bend * (open * 2.0 - 1.0)))
		low.append(at + Vector2(x, bend))
	var line := maxf(2.0, size * 0.11)
	on.draw_polyline(low, colour, line)
	if open > 0.0:
		on.draw_polyline(lid, colour, line)
		on.draw_circle(at, size * 0.24, colour)
	else:
		for x: float in [-0.6, 0.0, 0.6]:
			var from := at + Vector2(x * w, (1.0 - x * x) * size * 0.5)
			on.draw_line(from, from + Vector2(x * size * 0.3, size * 0.3), colour, line)


static func ear(on: Ink, at: Vector2, size: float, colour: Color) -> void:
	var line := maxf(2.5, size * 0.11)
	on.draw_arc(at + Vector2(0, -size * 0.14), size * 0.34, PI, TAU + 0.6, 12, colour, line)
	on.draw_polyline(PackedVector2Array([at + Vector2(size * 0.29, size * 0.05), at + Vector2(size * 0.1, size * 0.28), at + Vector2(-size * 0.02, size * 0.46), at + Vector2(-size * 0.22, size * 0.42)]), colour, line)
	on.draw_arc(at + Vector2(0, -size * 0.12), size * 0.13, PI, TAU + 1.2, 8, colour, line)


## Rings of sound: one for each level of noise.
static func waves(on: Ink, at: Vector2, size: float, colour: Color, level: int) -> void:
	on.draw_circle(at, size * 0.1, colour)
	for i in level:
		on.draw_arc(at, size * (0.28 + 0.22 * i), -0.9, 0.9, 10, colour, maxf(2.0, size * 0.09))


## The way he looks who may shoot back: an arrow to you.
static func arrow_back(on: Ink, at: Vector2, size: float, colour: Color) -> void:
	on.draw_line(at + Vector2(size * 0.5, 0), at + Vector2(-size * 0.3, 0), colour, maxf(2.5, size * 0.16))
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-size * 0.6, 0), at + Vector2(-size * 0.1, -size * 0.36), at + Vector2(-size * 0.1, size * 0.36)]), colour)
