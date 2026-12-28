class_name BarCard
extends Button
## One button in the bar, drawn as a card: a soldier with his face and strength, or an action with what it promises or why it can't be done.

var face: SoldierView  ## Only for a soldier.
var heading: String
var below: String  ## Can have symbols in it, as {name}.
var symbol: String = ""  ## Of an action, above its name.
var more: String  ## A third line, on a card that is high enough.
var note: String = ""  ## A few lines below all that, on a card that is higher than `top`.
var top: float = 0.0  ## How high the part above the note is. 0: there is none.
var scars: int = 0  ## How often he came home wounded.
var bond: bool = false  ## Strikes as one with a friend, see Bonds.
var strength: int = 0
var full: int = 0
var chosen: bool = false
var pale: bool = false  ## Can't be used, or is done.
var warn: bool = false  ## `below` is about danger.
var hidden_now: bool = false
var sure: bool = false


var by: CanvasItem  ## Who draws it together with its neighbours, or null. That saves draw calls.
var pen: Ink  ## Only while drawing.


func _init() -> void:
	focus_mode = FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)


func fill(values: Dictionary) -> void:
	for key: String in values:
		set(key, values[key])
	queue_redraw()


func _draw() -> void:
	if by:
		by.queue_redraw()
	else:
		BarCard.draw_all([self], self)


## Three layers, each for all cards at once: the paper, the faces, and what is written.
static func draw_all(cards: Array, on: CanvasItem) -> void:
	var it := Ink.on(on)
	for card: BarCard in cards:
		card.pen = it
		it.origin = card.position if card.by else Vector2.ZERO
		card._draw_paper()
	it.done()
	for card: BarCard in cards:
		if card.face and card.heading != "":
			var into := card._portrait()
			card.face.draw_face(on, Rect2(into.position + (card.position if card.by else Vector2.ZERO), into.size), 0.45 if card.strength <= 0 else 1.0)
	for card: BarCard in cards:
		it.origin = card.position if card.by else Vector2.ZERO
		if card.heading == "":  # A place that is kept free.
			continue
		if card.face:
			card._write_soldier()
		else:
			card._write_action()
	it.done()


func _sheet() -> Rect2:
	return Rect2(Vector2(4, 5) if is_pressed() else Vector2(2, 2), size - Vector2(5, 7))


func _portrait() -> Rect2:
	var rect := _sheet()
	return Rect2(rect.position + Vector2(5, 6), Vector2(minf(56, rect.size.x * 0.36), (minf(rect.size.y, top) if top > 0.0 else rect.size.y) - 12))


func _paper() -> Color:
	return Paper.of("ours" if face else "dark") if chosen else Paper.of("wash" if pale else "sheet")


func _ink() -> Color:
	if chosen:
		return Paper.of("on_dark" if not face or Paper.colours == Paper.NIGHT else "sheet")
	return Paper.of("faint").lerp(Paper.of("ink"), 0.35) if pale else Paper.of("ink")


func _draw_paper() -> void:
	if heading == "":
		return
	Paper.sheet(pen, _sheet(), _paper(), Paper.of("ink", 0.55 if pale and not chosen else 1.0), 4.0 if chosen else 2.5, not is_pressed())
	if face and chosen:  # So that he doesn't drown in his own colour.
		pen.draw_rect(_portrait(), Paper.of("wash"))


func _write_soldier() -> void:
	var rect := _sheet()
	var ink := _ink()
	var into := _portrait()
	for i in mini(scars, 4):  # Each a stitched cut, below his face.
		var at := Vector2(into.position.x + 9, into.end.y - 12 - i * 15)
		pen.draw_line(at, at + Vector2(26, -5), Paper.of("wash"), 12.0)
		pen.draw_line(at, at + Vector2(26, -5), Paper.of("ink"), 2.0)
		for k in 3:
			pen.draw_line(at + Vector2(5 + k * 8, -6 - k * 1.6), at + Vector2(7 + k * 8, 4 - k * 1.6), Paper.of("ink"), 1.6)
	if bond:  # Two links, on a piece of paper above his face.
		var at := into.position + Vector2(17, 13)
		pen.draw_rect(Rect2(into.position, Vector2(34, 26)), Paper.of("sheet"))
		pen.draw_frame(Rect2(into.position, Vector2(34, 26)), Paper.of("ink"), 2.0)
		Symbols.draw(pen, "bond", at, 27, Paper.of("ink"))
	var x := into.end.x + 5
	var room := rect.end.x - x - 7
	_fit(Vector2(x, rect.position.y + 30), heading, 27, ink, Paper.bold, room)
	var wide := (room - 2) / maxi(full, 1)
	for i in full:
		var pip := Rect2(x + i * wide, rect.position.y + 42, wide - 1.8, 13)
		pen.draw_rect(pip, ink if i < strength else Color(ink, 0.22))
	var y := rect.position.y + 84
	var left := x
	if hidden_now:
		var eye := 17.0 if room > 80 else 13.0
		Paper.eye(pen, Vector2(x + eye * 0.8, y - 13), eye, ink, 0.0)
		left += eye * 1.9
	_fit(Vector2(left, y), below, 22, ink, Paper.bold if warn else Paper.plain, room - left + x)
	if more != "":
		_fit(Vector2(x, y + 32), more, 22, ink, Paper.bold, room)
	if note != "":
		_write_note(Rect2(rect.position + Vector2(12, top), rect.size - Vector2(22, top + 8)), ink)


## As large as fits, a line for as many words as it holds.
func _write_note(into: Rect2, ink: Color) -> void:
	var high := Comfort.letters(26)
	var lines := _lines(high, into.size.x)
	while lines.size() * high * 1.25 > into.size.y and high > 14:
		high -= 1
		lines = _lines(high, into.size.x)
	for i in lines.size():
		Paper.write(pen, into.position + Vector2(0, high + i * high * 1.25), lines[i], high, ink, Paper.plain)


func _lines(high: int, room: float) -> PackedStringArray:
	var lines := PackedStringArray([""])
	for word in note.split(" "):
		var longer := (lines[-1] + " " + word).strip_edges()
		if lines[-1] != "" and Paper.wide(longer, high, Paper.plain) > room:
			lines.append(word)
		else:
			lines[-1] = longer
	return lines


## Writes as large as fits.
func _fit(at: Vector2, text: String, high: int, ink: Color, font: Font, room: float) -> void:
	while Symbols.wide(text, high, font) > room and high > 14:
		high -= 1
	Symbols.write(pen, at, text, high, ink, font)


func _write_action() -> void:
	var rect := _sheet()
	var ink := _ink()
	var middle := rect.get_center().x
	var small := 22
	while Paper.wide(below, small, Paper.plain) > rect.size.x - 8 and small > 14:
		small -= 1
	var size_ := 26
	while Paper.wide(heading, size_) > rect.size.x - 12:
		size_ -= 1
	if symbol != "":
		Symbols.draw(pen, symbol, Vector2(middle, rect.position.y + 23), 32, ink)
	var y := rect.position.y + (19.0 if symbol != "" else 0.0)  # Lower with a symbol above it.
	Paper.write(pen, Vector2(middle, y + (44 if symbol != "" else 40)), heading, size_, ink, Paper.bold, true)
	if sure:
		var w := Paper.wide(below, 25) + 18
		var box := Rect2(middle - w / 2, y + (52 if symbol != "" else 53), w, 30)
		pen.draw_rect(box, ink)
		Paper.write(pen, Vector2(middle, y + (76 if symbol != "" else 77)), below, 25, _paper(), Paper.bold, true)
	else:
		Paper.write(pen, Vector2(middle, y + (72 if symbol != "" else 77)), below, small, ink, Paper.plain, true)
