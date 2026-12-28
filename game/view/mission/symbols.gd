class_name Symbols
extends RefCounted
## The small symbols of the game, drawn in ink. Each means one thing, everywhere: on the tags, in the bar, in the lamp and in the key of the menu.
## They can stand in a text as {name}, so "-3 to -5 {pin}" is a text with a symbol at its end.

## Each is made of strokes on a field from -12 to 12, y down: a line, a filled "area", a "ring" and a "dot" [x, y, radius].
const SHAPES := {
	# What kind of day it is.
	"rain": [["area", -10, 0, -8, -6, -3, -7, 0, -11, 6, -9, 7, -5, 11, -3, 10, 1], ["line", -5, 4, -8, 11], ["line", 1, 4, -2, 11], ["line", 7, 4, 4, 11]],
	"fog": [["line", -9, -8, 6, -8], ["line", -6, -3, 11, -3], ["line", -11, 2, 5, 2], ["line", -5, 7, 9, 7]],
	# What an action does.
	"shoot": [["ring", 0, 0, 7.5], ["line", 0, -12, 0, -4], ["line", 0, 4, 0, 12], ["line", -12, 0, -4, 0], ["line", 4, 0, 12, 0], ["dot", 0, 0, 1.6]],
	"suppress": [["line", -11, -7, 2, -7], ["area", 2, -10, 9, -7, 2, -4], ["line", -6, 0, 5, 0], ["area", 5, -3, 12, 0, 5, 3], ["line", -11, 7, 2, 7], ["area", 2, 4, 9, 7, 2, 10]],
	"storm": [["line", -10, -10, 7, 7], ["line", 10, -10, -7, 7], ["line", 2, 9, 9, 2], ["line", -2, 9, -9, 2], ["line", 7, 7, 11, 11], ["line", -7, 7, -11, 11]],
	"takedown": [["area", 11, -11, 1, 5, -5, -1], ["line", -8, -3, 3, 8], ["line", -4, 4, -11, 11]],
	"knife": [["area", 12, -6, 0, 6, -4, 1], ["line", -7, -1, 1, 9], ["line", -3, 4, -8, 9], ["line", -11, -8, -3, -8], ["line", -7, -12, 3, -12]],
	"knock_out": [["line", -11, -1, -1, -1, -11, 10, -1, 10], ["line", 2, -11, 10, -11, 2, -2, 10, -2]],
	"grenades": [["area", -7, -1, -3, -5, 4, -5, 8, -1, 8, 7, 4, 11, -3, 11, -7, 7], ["area", -3, -10, 4, -10, 4, -6, -3, -6], ["line", 4, -10, 11, -7, 11, 0]],
	"lane": [["dot", -9, 0, 3], ["line", -4, -2, 11, -10], ["line", -3, 0, 12, 0], ["line", -4, 2, 11, 10]],
	"distract": [["line", -11, 6, -8, -2, -3, -6, 1, -4, 3, 2], ["dot", 4, 7, 3.5], ["line", 9, 1, 11, 6, 9, 11]],
	"rescue": [["dot", -8, 6, 3.2], ["line", -4, 8, 11, 8], ["line", 3, 3, 3, -5], ["area", -2, -4, 3, -12, 8, -4]],
	"patch": [["area", -3.5, -11, 3.5, -11, 3.5, -3.5, 11, -3.5, 11, 3.5, 3.5, 3.5, 3.5, 11, -3.5, 11, -3.5, 3.5, -11, 3.5, -11, -3.5, -3.5, -3.5]],
	"charge": [["area", -9, -2, 5, -2, 5, 6, -9, 6], ["line", 5, 2, 9, 0, 8, -6], ["line", 8, -12, 8, -9], ["line", 3, -9, 5, -7], ["line", 13, -9, 11, -7]],
	"work": [["area", -10, -4, 6, -4, 6, 1, -10, 1], ["area", -10, 3, 6, 3, 6, 8, -10, 8], ["line", 6, 2, 10, 0, 9, -5], ["line", 9, -12, 9, -9], ["line", 4, -9, 6, -7]],
	"fuse": [["ring", 0, 1, 9.5], ["line", 0, -5, 0, 1, 5, 4], ["line", -3, -12, 3, -12]],
	"set_off": [["area", 0, -12, 3, -5, 10, -8, 6, -1, 12, 4, 5, 4, 4, 12, -1, 6, -8, 10, -6, 3, -12, 0, -6, -3, -8, -10, -2, -6]],
	"open": [["line", -8, 11, -8, -11, 8, -11, 8, 11], ["area", -8, -11, 3, -7, 3, 12, -8, 11]],
	"leave": [["line", 1, -10, -9, -10, -9, 10, 1, 10], ["line", -3, 0, 5, 0], ["area", 4, -6, 12, 0, 4, 6]],
	"observe": [["ring", -6, 4, 5], ["ring", 6, 4, 5], ["line", -9, 0, -6, -9, -2, -9, -1, 3], ["line", 9, 0, 6, -9, 2, -9, 1, 3]],
	"pull": [["dot", 9, 7, 3], ["line", 5, 8, -5, 8], ["line", 9, -10, 9, -5, 0, -5], ["area", 1, -10, 1, 0, -8, -5]],
	"climb": [["area", -3, 0, 3, 0, 3, 11, -3, 11], ["line", -10, 8, -9, -3, -4, -9, 3, -9, 8, -3], ["area", 4, -3, 12, -3, 9, 5]],
	"trap": [["line", -9, -4, -9, 11], ["line", 9, -4, 9, 11], ["line", -9, 3, 9, 3], ["area", 0, -11, 3, -5, 0, 0, -3, -5]],
	"smoke": [["line", -8, 6, -11, 3, -10, -2, -6, -3, -6, -8, -1, -11, 5, -9, 6, -4, 10, -3, 11, 2, 8, 6, -8, 6], ["line", -9, 11, -2, 11], ["line", 2, 11, 9, 11], ["line", -2, 1, -1, -3, 3, -3]],
	"cut_down": [["line", -9, -11, -9, 11], ["line", 9, -11, 9, 11], ["line", 0, 10, 0, -2], ["area", -5, -2, 0, -10, 5, -2]],
	"coat": [["area", -4, -11, -10, -7, -11, 3, -7, 3, -6, -2, -7, 12, 7, 12, 6, -2, 7, 3, 11, 3, 10, -7, 4, -11, 0, -4]],
	"coat_off": [["line", -4, -11, -10, -7, -11, 3, -7, 3, -6, -2, -7, 12, 7, 12, 6, -2, 7, 3, 11, 3, 10, -7, 4, -11, 0, -4, -4, -11]],
	"hold": [["dot", -7, 0, 4], ["area", -1, -11, 2, -11, 2, 11, -1, 11], ["line", 12, -6, 8, -6], ["area", 4, -6, 9, -10, 9, -2], ["line", 12, 6, 8, 6], ["area", 4, 6, 9, 2, 9, 10]],
	"go": [["line", -9, -9, 0, 0, -9, 9], ["line", 1, -9, 10, 0, 1, 9]],
	"use": [["area", -5, 1, -5, -9, -2, -9, -2, -1, 6, 1, 8, 4, 6, 11, -3, 11, -9, 4, -8, 2]],
	# What stands on the map and can be used.
	"bell": [["line", 0, -12, 0, -9], ["area", -10, 7, -7, 3, -6, -4, -3, -8, 3, -8, 6, -4, 7, 3, 10, 7], ["dot", 0, 9.5, 2.4]],
	"lamp": [["dot", 0, 2, 5.5], ["line", 0, -11, 0, -7], ["line", -9, -7, -6.5, -4], ["line", 9, -7, 6.5, -4], ["line", -12, 3, -8.5, 3], ["line", 12, 3, 8.5, 3], ["line", -3.5, 10.5, 3.5, 10.5]],
	"logs": [["ring", -6, 6, 4.6], ["ring", 6, 6, 4.6], ["ring", 0, -4, 4.6], ["dot", -6, 6, 1.5], ["dot", 6, 6, 1.5], ["dot", 0, -4, 1.5]],
	"hoist": [["line", -9, 11, -9, -10, 9, -10], ["line", -9, -3, -2, -10], ["line", 6, -10, 6, -2], ["area", 1, -2, 11, -2, 11, 5, 1, 5]],
	# What it brings, and how someone is.
	"pin": [["line", 0, -11, 0, 0], ["area", -7, -2, 7, -2, 0, 7], ["line", -10, 10, 10, 10]],
	"out": [["line", -5, 6, -9, 3, -10, -3, -7, -9, 0, -11.5, 7, -9, 10, -3, 9, 3, 5, 6, 5, 11, -5, 11, -5, 6], ["dot", -4, -2, 2.6], ["dot", 4, -2, 2.6], ["line", 0, 7, 0, 11]],
	"walk": [["area", -6, -11, 1, -11, 1, -1, 9, 3, 10, 7, -6, 7], ["line", -7, 10, 11, 10]],
	"back": [["line", 11, 0, -3, 0], ["area", -11, 0, -2, -7, -2, 7]],
	"to": [["line", -10, 0, 3, 0], ["area", 2, -6, 11, 0, 2, 6]],
	"on": [["dot", 0, 0, 7.5]],
	"off": [["ring", 0, 0, 6.5]],
	"alert": [["ring", 0, 0, 11], ["line", 0, -6, 0, 1], ["dot", 0, 5.5, 1.8]],
	"wonder": [["ring", 0, 0, 11], ["line", -3.5, -3.5, -1.5, -6.5, 2, -6.5, 4, -3.5, 0, 0, 0, 2], ["dot", 0, 6, 1.6]],
	"phone": [["area", -12, -2, -11, -8, -5, -11, 5, -11, 11, -8, 12, -2, 6, -2, 5, -6, -5, -6, -6, -2], ["area", -4, -4, 4, -4, 10, 10, -10, 10], ["line", 0, -4, 0, -7]],
	"talk": [["line", -11, -9, 11, -9, 11, 4, 0, 4, -6, 11, -6, 4, -11, 4, -11, -9], ["dot", -5, -2.5, 1.8], ["dot", 0, -2.5, 1.8], ["dot", 5, -2.5, 1.8]],
	"paw": [["area", 0, -1, 5, 2, 7, 7, 4, 10, 0, 9, -4, 10, -7, 7, -5, 2], ["dot", -8.5, -1, 2.7], ["dot", -3.5, -7, 3], ["dot", 3.5, -7, 3], ["dot", 8.5, -1, 2.7]],
	"bond": [["ring", -4.5, 0, 6.5], ["ring", 4.5, 0, 6.5]],
	"men": [["dot", -5, -6, 4], ["area", -11, 10, -10, 1, -5, -1, 0, 1, 1, 10], ["line", 7, -6, 7, 4], ["line", 2.5, -1, 11.5, -1]],
}
const ROOM := 1.12  ## How wide a symbol is in a text, as a part of the size of its letters.

static var _parts: Dictionary = {}  ## Text -> its parts, as they come back every frame.


## Draws a symbol round `at`, `size` high.
static func draw(on: Ink, name: String, at: Vector2, size: float, colour: Color) -> void:
	match name:
		"hidden":
			Paper.eye(on, at - Vector2(0, size * 0.12), size * 0.75, colour, 0.0)
			return
		"seen":
			Paper.eye(on, at, size * 0.75, colour, 1.0)
			return
		"noticed":
			Paper.eye(on, at, size * 0.75, colour, 0.65)
			return
		"ear", "silent":
			Paper.ear(on, at, size, colour)
			if name == "silent":
				on.draw_line(at + Vector2(-0.45, 0.45) * size, at + Vector2(0.45, -0.45) * size, colour, maxf(2.0, size * 0.11))
			return
		"phone_cut", "lamp_out":
			draw(on, name.get_slice("_", 0), at, size, colour)
			for wide_: float in [0.3, 0.11]:  # On a rim of paper, or it is lost in the black.
				on.draw_line(at + Vector2(-0.5, 0.5) * size, at + Vector2(0.5, -0.5) * size, Paper.of("sheet") if wide_ > 0.2 else colour, maxf(2.0, size * wide_))
			return
	var k := size / 24.0
	var line := maxf(1.8, size * 0.1)
	for shape: Array in SHAPES[name]:
		if shape[0] in ["ring", "dot"]:
			on.draw_circle(at + Vector2(shape[1], shape[2]) * k, shape[3] * k, colour, shape[0] == "dot", line)
			continue
		var points := PackedVector2Array()
		for i in range(1, shape.size(), 2):
			points.append(at + Vector2(shape[i], shape[i + 1]) * k)
		if shape[0] == "area":
			on.draw_colored_polygon(points, colour)
		else:
			on.draw_polyline(points, colour, line)


static func wide(text: String, size: int, font: Font = Paper.bold) -> float:
	var all := 0.0
	for part: String in _split(text):
		all += size * ROOM if part.begins_with("{") else Paper.wide(part, size, font)
	return all


## Writes a text with its symbols, with its left end or its middle at `at`, which is on the base line.
static func write(on: Ink, at: Vector2, text: String, size: int, colour: Color, font: Font = Paper.bold, centred: bool = false) -> void:
	if centred:
		at.x -= wide(text, size, font) / 2.0
	for part: String in _split(text):
		if part.begins_with("{"):
			draw(on, part.substr(1, part.length() - 2), at + Vector2(size * ROOM / 2, -size * 0.35), size * 0.88, colour)
			at.x += size * ROOM
		else:
			Paper.write(on, at, part, size, colour, font)
			at.x += Paper.wide(part, size, font)


static func _split(text: String) -> PackedStringArray:
	if not _parts.has(text):
		if _parts.size() > 500:
			_parts.clear()
		var parts: PackedStringArray = []
		var rest := text
		while rest != "":
			var from := rest.find("{")
			if from < 0:
				parts.append(rest)
				break
			if from > 0:
				parts.append(rest.left(from))
			var till := rest.find("}", from)
			parts.append(rest.substr(from, till - from + 1))
			rest = rest.substr(till + 1)
		_parts[text] = parts
	return _parts[text]
