class_name RouteMap
extends Control
## The map of the way home: the land in pen lines, and the missions with the roads between them. Everything on it comes from Campaign.road(). Tap a place to read about it.

signal picked(id: String)

const PIN := Vector2(150, 96)  ## What a finger can hit of a place.
const WATER := Color("9fb4b8")

var _road: Array[Dictionary] = []
var _chosen: String = ""
var _pins: Dictionary = {}  ## Id -> Button
var _cell: Vector2
var _rows: Array = []
var _land := Control.new()  ## Drawn once.
var _signs := Control.new()


func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/theatre.json"))
	_rows = data.rows
	for layer: Control in [_land, _signs]:
		add_child(layer)
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_land.draw.connect(_draw_land)
	_signs.draw.connect(_draw_signs)
	resized.connect(_place)


func show_road(road: Array[Dictionary], chosen: String) -> void:
	_road = road
	_chosen = chosen
	for one in road:
		if not _pins.has(one.id):
			var b := Button.new()
			b.focus_mode = FOCUS_NONE
			for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
				b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
			b.pressed.connect(func() -> void: picked.emit(one.id))
			b.size = PIN
			add_child(b)
			_pins[one.id] = b
	_place()


## The button of a place, for the tour.
func pin(id: String) -> Button:
	return _pins[id]


func _place() -> void:
	_cell = Vector2(size.x / (_rows[0] as String).length(), size.y / _rows.size())
	for one in _road:
		(_pins[one.id] as Button).position = _spot(one) - Vector2(PIN.x / 2, 40)
	_land.queue_redraw()
	_signs.queue_redraw()


func _spot(one: Dictionary) -> Vector2:
	return Vector2(one.at) / 100.0 * size


# --- The land ---


func _kind(column: int, row: int) -> String:
	if row < 0 or row >= _rows.size() or column < 0 or column >= (_rows[row] as String).length():
		return ""
	return (_rows[row] as String)[column]


func _middle(column: int, row: int) -> Vector2:
	return Vector2(column + (0.75 if row % 2 == 1 else 0.25), row + 0.5) * _cell


static func _off(n: int) -> float:
	return fposmod(sin(n * 78.233) * 43758.5, 1.0) - 0.5


func _draw_land() -> void:
	var pen := Ink.on(_land)
	Paper.sheet(pen, Rect2(Vector2.ZERO, size - Vector2(4, 5)), Paper.of("sheet"), Paper.of("ink"), 3.0)
	var faint := Paper.of("faint", 0.75)
	var room := Rect2(Vector2.ZERO, size).grow(-18)
	_draw_river(pen)
	for row in _rows.size():
		for column in (_rows[row] as String).length():
			var at := _middle(column, row)
			var n := row * 40 + column
			match _kind(column, row):
				"f":
					for i in 3:
						var tree := at + Vector2(_off(n + i * 7) + (i - 1) * 0.55, _off(n + i * 13) * 0.7) * _cell * 0.8
						if room.has_point(tree):
							_tree(pen, tree, faint)
				"h":
					_hill(pen, at, faint)
	for row in _rows.size():  # Roads, each to the three neighbours below and to the right, so that none is drawn twice.
		for column in (_rows[row] as String).length():
			if _kind(column, row) not in ["=", "v", "b"]:
				continue
			var shift := 1 if row % 2 == 1 else 0
			for to: Vector2i in [Vector2i(column + 1, row), Vector2i(column + shift - 1, row + 1), Vector2i(column + shift, row + 1)]:
				if _kind(to.x, to.y) in ["=", "b"] or (_kind(to.x, to.y) == "v" and _kind(column, row) != "v"):
					pen.draw_line(_middle(column, row), _middle(to.x, to.y), Paper.of("faint", 0.55), 2.5)
	for row in _rows.size():
		for column in (_rows[row] as String).length():
			if _kind(column, row) == "v":
				_house(pen, _middle(column, row) + Vector2(_off(row * 7 + column), _off(row + column * 5)) * 8.0, faint)
	pen.done()


func _draw_river(pen: Ink) -> void:
	var points := PackedVector2Array()
	for row in _rows.size():
		var sum := 0.0
		var n := 0
		for column in (_rows[row] as String).length():
			if _kind(column, row) in ["~", "b"]:
				sum += _middle(column, row).x
				n += 1
		if n > 0:
			points.append(Vector2(sum / n, (row + 0.5) * _cell.y))
	if points.size() < 2:
		return
	points.insert(0, Vector2(points[0].x, 4))
	points.append(Vector2(points[-1].x, size.y - 9))
	var smooth := PackedVector2Array()
	for i in points.size() - 1:
		for step in 4:
			smooth.append(points[i].cubic_interpolate(points[i + 1], points[maxi(0, i - 1)], points[mini(points.size() - 1, i + 2)], step / 4.0))
	smooth.append(points[-1])
	pen.draw_polyline(smooth, Paper.of("faint"), 19.0)
	pen.draw_polyline(smooth, WATER, 14.0)


static func _tree(pen: Ink, at: Vector2, colour: Color) -> void:
	pen.draw_arc(at, 7.0, 2.6, 6.9 + 1.4, 8, colour, 1.8)
	pen.draw_line(at + Vector2(0, 7), at + Vector2(0, 11), colour, 1.8)


static func _hill(pen: Ink, at: Vector2, colour: Color) -> void:
	pen.draw_arc(at + Vector2(0, 8), 17.0, PI + 0.35, TAU - 0.35, 8, colour, 2.0)
	for i in 3:
		pen.draw_line(at + Vector2(5 + i * 5, -5 + i * 3), at + Vector2(3 + i * 5, 3 + i * 2), colour, 1.5)


static func _house(pen: Ink, at: Vector2, colour: Color) -> void:
	pen.draw_polyline(PackedVector2Array([at + Vector2(-9, 8), at + Vector2(-9, -2), at + Vector2(0, -9), at + Vector2(9, -2), at + Vector2(9, 8), at + Vector2(-9, 8)]), colour, 1.8)


# --- The way home ---


func _draw_signs() -> void:
	if _road.is_empty():
		return
	var pen := Ink.on(_signs)
	var spots := {}
	var words := {}  ## Where the two ways on are named, written over all the roads.
	for one in _road:
		spots[one.id] = one
	for one in _road:
		var done: bool = one.state in ["won", "failed"]
		var ways: Array = one.won + ([] if one.failed in one.won else [one.failed])
		for next: String in ways:
			var by_win: bool = next in one.won
			if next == one.id:
				continue
			var from := _spot(one)
			var to := _spot(spots[next]) if next != "" else Vector2(34, from.y - 60)
			var there: String = spots[next].state if next != "" else "ahead"
			var led: bool = done and (by_win if one.state == "won" else next == one.failed)
			var walked := led and there not in ["passed", "choice"]  # The road of an older save went past it.
			var open: bool = (led and there == "choice") or (one.state in ["now", "choice", "ahead"] and there in ["ahead", "now", "choice"])
			_way(pen, from, to, walked, open)
			if next == "":
				Paper.write_on_map(pen, to + Vector2(46, -22), "Our lines", Comfort.letters(26), Paper.of("ours"))
				pen.draw_colored_polygon(PackedVector2Array([to + Vector2(-16, 0), to + Vector2(8, -13), to + Vector2(8, 13)]), Paper.of("ours"))
			elif ways.size() > 1 and one.state == "now":  # Only where you stand now, or the words cover each other.
				words["if it fails" if not by_win else "either way" if next == one.failed else "if it works"] = from.lerp(to, 0.62) + (to - from).orthogonal() * 0.09 + Vector2(0, -24 if absf(to.y - from.y) < 40 else 34 if to.y > from.y else 8)
	for text: String in words:
		var wide := Paper.wide(text, Comfort.letters(23))
		pen.draw_rect(Rect2(words[text] - Vector2(wide / 2 + 3, 21 * Comfort.size()), Vector2(wide + 6, 27 * Comfort.size())), Paper.of("sheet"))
		Paper.write_on_map(pen, words[text], text, Comfort.letters(23), Paper.of("ink"), Paper.plain)
	for one in _road:
		_draw_place(pen, one)
	pen.done()


## Walked is a full line, still to come is dashes, and what is behind you for good is thin.
func _way(pen: Ink, from: Vector2, to: Vector2, walked: bool, open: bool) -> void:
	var side := (to - from).orthogonal() * 0.09
	var points := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		points.append(from.lerp(to, t) + side * sin(t * PI))
	if walked:
		pen.draw_polyline(points, Paper.of("sheet"), 11.0)
		pen.draw_polyline(points, Paper.of("ours"), 6.0)
	elif open:
		for i in range(2, 23, 2):
			pen.draw_line(points[i], points[i + 1], Paper.of("ink"), 4.5)


func _draw_place(pen: Ink, one: Dictionary) -> void:
	var at := _spot(one)
	var now: bool = one.state == "now"
	var passed: bool = one.state == "passed"
	var ink := Paper.of("faint" if passed else "ink")
	var choice: bool = one.state == "choice"  # You can go there instead.
	var radius := 21.0 if now or choice else 15.0
	pen.draw_circle(at, radius + 5, Paper.of("sheet"))
	pen.draw_circle(at, radius, Paper.of("ours") if now or one.state == "won" else Paper.of("sheet"))
	pen.draw_circle(at, radius, ink, false, 3.0 if not passed else 2.0)
	if now or choice:
		pen.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -10), at + Vector2(11, 0), at + Vector2(-5, 10)]), Paper.of("sheet" if now else "ours"))
	elif one.state == "won":
		pen.draw_polyline(PackedVector2Array([at + Vector2(-7, 0), at + Vector2(-2, 6), at + Vector2(8, -6)]), Paper.of("sheet"), 3.5)
	elif one.state == "failed":
		pen.draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), ink, 3.5)
		pen.draw_line(at + Vector2(6, -6), at + Vector2(-6, 6), ink, 3.5)
	var name_: String = one.name
	var wide := Paper.wide(name_, Comfort.letters(26)) + 24
	var tag := Rect2(clampf(at.x - wide / 2, 10, size.x - wide - 16), at.y + radius + 7, wide, 38 * Comfort.size())
	if one.id == _chosen or now or choice:
		Paper.sheet(pen, tag, Paper.of("dark") if one.id == _chosen else Paper.of("sheet"), Paper.of("ink"), 2.5, true)
		Paper.write(pen, Vector2(tag.position.x + 12, tag.position.y + 28 * Comfort.size()), name_, Comfort.letters(26), Paper.of("on_dark" if one.id == _chosen else "ink"))
	else:
		pen.draw_rect(tag.grow_individual(-8, -3, -8, -5), Paper.of("sheet"))  # No road or tree runs through a name.
		Paper.write_on_map(pen, Vector2(tag.get_center().x, tag.position.y + 26 * Comfort.size()), name_, Comfort.letters(25), ink, Paper.plain if passed else Paper.bold)
