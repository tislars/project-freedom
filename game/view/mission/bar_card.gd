class_name BarCard
extends Button
## One button in the bar, drawn as a card: a soldier with his face and strength, or an action with what it promises or why it can't be done.

var face: SoldierView  ## Only for a soldier.
var heading: String
var below: String
var more: String  ## A third line, on a card that is high enough.
var scars: int = 0  ## How often he came home wounded.
var strength: int = 0
var full: int = 0
var chosen: bool = false
var pale: bool = false  ## Can't be used, or is done.
var warn: bool = false  ## `below` is about danger.
var hidden_now: bool = false
var sure: bool = false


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
	pen = Ink.on(self)
	var rect := Rect2(Vector2(2, 2), size - Vector2(5, 7))
	if heading == "":  # A place that is kept free.
		return
	var down := is_pressed()
	if down:
		rect.position += Vector2(2, 3)
	var fill_ := Paper.of("ours" if face else "dark") if chosen else Paper.of("wash" if pale else "sheet")
	var ink := Paper.of("on_dark" if not face or Paper.colours == Paper.NIGHT else "sheet") if chosen else Paper.of("faint" if pale else "ink")
	if pale and not chosen:
		ink = ink.lerp(Paper.of("ink"), 0.35)
	Paper.sheet(pen, rect, fill_, Paper.of("ink", 0.55 if pale and not chosen else 1.0), 4.0 if chosen else 2.5, not down)
	if face:
		_draw_soldier(rect, ink)
	else:
		_draw_action(rect, ink, fill_)
	pen.done()


func _draw_soldier(rect: Rect2, ink: Color) -> void:
	var into := Rect2(rect.position + Vector2(5, 6), Vector2(minf(56, rect.size.x * 0.36), rect.size.y - 12))
	if chosen:  # So that he doesn't drown in his own colour.
		pen.draw_rect(into, Paper.of("wash"))
	pen.done()
	face.draw_face(self, into, 0.45 if strength <= 0 else 1.0)
	for i in mini(scars, 4):  # Each a stitched cut, below his face.
		var at := Vector2(into.position.x + 9, into.end.y - 12 - i * 15)
		pen.draw_line(at, at + Vector2(26, -5), Paper.of("wash"), 12.0)
		pen.draw_line(at, at + Vector2(26, -5), Paper.of("ink"), 2.0)
		for k in 3:
			pen.draw_line(at + Vector2(5 + k * 8, -6 - k * 1.6), at + Vector2(7 + k * 8, 4 - k * 1.6), Paper.of("ink"), 1.6)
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


## Writes as large as fits.
func _fit(at: Vector2, text: String, high: int, ink: Color, font: Font, room: float) -> void:
	while Paper.wide(text, high, font) > room and high > 14:
		high -= 1
	Paper.write(pen, at, text, high, ink, font)


func _draw_action(rect: Rect2, ink: Color, paper: Color) -> void:
	var middle := rect.get_center().x
	var small := 22
	while Paper.wide(below, small, Paper.plain) > rect.size.x - 8 and small > 14:
		small -= 1
	var size_ := 26
	while Paper.wide(heading, size_) > rect.size.x - 12:
		size_ -= 1
	Paper.write(pen, Vector2(middle, rect.position.y + 40), heading, size_, ink, Paper.bold, true)
	if sure:
		var w := Paper.wide(below, 25) + 18
		var box := Rect2(middle - w / 2, rect.position.y + 53, w, 32)
		pen.draw_rect(box, ink)
		Paper.write(pen, Vector2(middle, rect.position.y + 78), below, 25, paper, Paper.bold, true)
	else:
		Paper.write(pen, Vector2(middle, rect.position.y + 77), below, small, ink, Paper.plain, true)
