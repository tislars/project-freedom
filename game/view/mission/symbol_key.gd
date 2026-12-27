class_name SymbolKey
extends Control
## The page in the menu with every sign that comes without a word beside it, and what it means.

const HIGH := 39.0
const MEANS: Array[Array] = [
	["near", "Dark blue: he sneaks there", "ours"], ["hatched", "Red lines: they see you here", "theirs"],
	["far", "Light blue: he walks there", "ours"], ["dotted", "Red dots: they notice you here", "theirs"],
	["hidden", "Hidden: nobody sees him", "ours"], ["seen", "They see him on this step", "theirs"],
	["silent", "Silent: nobody hears it", "ink"], ["noticed", "They notice him on this step", "theirs"],
	["ring", "How far it can be heard", "ink"], ["ear", "This enemy hears it", "theirs"],
	["walk", "He can still move", "ink"], ["wonder", "Suspicious: comes to look", "theirs"],
	["shoot", "He can still act", "ink"], ["alert", "Alarmed: knows where you are", "theirs"],
	["sure", "Dark tag: it can't fail", "ink"], ["back", "Their chance to hit you", "theirs"],
	["pips", "Strength he will and may lose", "ink"], ["flag", "They think you are here", "theirs"],
	["out", "A hit puts him out for good", "ink"], ["round", "His round, a dot for each turn", "theirs"],
	["pin", "Pinned: crawls, hardly hits", "ink"], ["next", "Pale: where he goes next", "theirs"],
	["knock_out", "Out cold: he will wake up", "ink"], ["last", "Pale in a ring: last seen here", "theirs"],
	["phone_cut", "Cut: no reinforcements can come", "ink"], ["phone", "Telephone: calls reinforcements", "theirs"],
	["leave", "Done, hidden: can slip away", "ours"], ["line", "Inside it: too near to slip away", "theirs"],
	["observe", "A scout can observe an enemy", "ink"], ["talk", "Observe him near by: he talks", "theirs"],
	["prints", "He walked here: a dog follows it", "ours"], ["paw", "Inside its line a dog smells you", "theirs"]]
const TRACK := ["track", "Your track: who sees it comes to look", "ours"]  ## In the rain, in the place of the trail that only a dog follows.

var _means: Array = MEANS


## With `tracks` the sign that only the rain has.
func _init(tracks: bool = false) -> void:
	if tracks:
		_means = MEANS.map(func(one: Array) -> Array: return TRACK if one[0] == "prints" else one)
	custom_minimum_size = Vector2(1000, HIGH * Comfort.size() * ceili(_means.size() / 2.0))


func _draw() -> void:
	var pen := Ink.on(self)
	var high := HIGH * Comfort.size()
	for i in _means.size():
		var at := Vector2(32 + (i % 2) * size.x / 2, high * (floori(i / 2.0) + 0.5))
		_sign(pen, _means[i][0], at, Paper.of(_means[i][2]))
		Paper.write(pen, at + Vector2(44, 10), _means[i][1], Comfort.letters(28), Paper.of("ink"), Paper.plain)
	pen.done()


## What isn't one of the Symbols is drawn as it is in the level, only smaller.
func _sign(pen: Ink, name_: String, at: Vector2, colour: Color) -> void:
	match name_:
		"near", "far":
			var area := Rect2(at - Vector2(20, 14), Vector2(40, 28))
			pen.draw_rect(area, Color(colour, 0.5 if name_ == "near" else 0.18))
			if name_ == "near":
				pen.draw_frame(area, colour, 2.5)
			else:
				for x: float in [-20.0, -4.0, 12.0]:
					for y: float in [-14.0, 14.0]:
						pen.draw_line(at + Vector2(x, y), at + Vector2(x + 8, y), colour, 2.5)
		"hatched":
			for k in 4:
				pen.draw_line(at + Vector2(-17, -12 + k * 8), at + Vector2(17, -12 + k * 8), colour, 3.5)
		"dotted":
			for k in 9:
				pen.draw_circle(at + Vector2(-12 + (k % 3) * 12, -11 + floori(k / 3.0) * 11), 3.4, colour)
		"ring":
			_ring(pen, at, Vector2(20, 15), colour)
		"sure":
			Paper.sheet(pen, Rect2(at - Vector2(27, 16), Vector2(54, 32)), Paper.of("dark"), colour, 2.0, false)
			Paper.write(pen, at + Vector2(0, 8), "100%", 23, Paper.of("on_dark"), Paper.bold, true)
		"pips":
			for k in 4:
				var pip := Rect2(at + Vector2(-20 + k * 10, -8), Vector2(8, 16))
				pen.draw_rect(pip, colour if k == 3 else Paper.of("faint", 0.35) if k == 2 else Paper.of("theirs"))
				if k == 2:
					pen.draw_line(pip.position + Vector2(0, 16), pip.position + Vector2(8, 0), colour, 2.0)
		"flag":
			pen.draw_line(at + Vector2(-14, 18), at + Vector2(-14, -17), Paper.of("ink"), 3.0)
			var cloth := PackedVector2Array([at + Vector2(-14, -17), at + Vector2(16, -15), at + Vector2(14, 6), at + Vector2(-14, 5)])
			cloth.append(cloth[0])
			pen.draw_polyline(cloth, colour, 2.5)
			Paper.write(pen, at + Vector2(1, 3), "?", 22, colour, Paper.title, true)
		"line":
			pen.draw_polyline(PackedVector2Array([at + Vector2(-20, 8), at + Vector2(-12, 8), at + Vector2(-6, -4), at + Vector2(6, -4), at + Vector2(12, 8), at + Vector2(20, 8)]), colour, 3.5)
		"prints":
			for k in 4:
				pen.draw_line(at + Vector2(-19 + k * 10, 5 if k % 2 == 0 else -5), at + Vector2(-12 + k * 10, 5 if k % 2 == 0 else -5), colour, 5.0)
		"track":
			for k in 4:
				pen.draw_line(at + Vector2(-17 + k * 11, 6 - (k % 2) * 11), at + Vector2(-10 + k * 11, 4 - (k % 2) * 11), colour, 5.0)
		"round":
			pen.draw_line(at + Vector2(-9, 6), at + Vector2(9, -6), colour, 3.0)
			for end: float in [-1.0, 1.0]:
				pen.draw_circle(at + Vector2(16, -10) * end, 6.5, colour)
		"next", "last":
			pen.draw_circle(at + Vector2(0, -10), 5, Color(colour, 0.45))
			pen.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, -4), at + Vector2(7, -4), at + Vector2(5, 14), at + Vector2(-5, 14)]), Color(colour, 0.45))
			if name_ == "last":
				_ring(pen, at + Vector2(0, 10), Vector2(19, 8), colour)
		_:
			Symbols.draw(pen, name_, at, 32, colour)


static func _ring(pen: Ink, at: Vector2, far: Vector2, colour: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		points.append(at + Vector2.from_angle(i * TAU / 20) * far)
	pen.draw_multiline(points, colour, 2.5)
