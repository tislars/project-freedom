class_name BarCard
extends Button
## One button in the bar, drawn as a card: a soldier with his face and strength, or an action with what it promises or why it can't be done.

var face: SoldierView  ## Only for a soldier.
var heading: String
var below: String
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
	pen.done()
	face.draw_face(self, Rect2(rect.position + Vector2(5, 6), Vector2(56, rect.size.y - 12)), 0.45 if strength <= 0 else 1.0)
	var x := rect.position.x + 65
	Paper.write(pen, Vector2(x, rect.position.y + 30), heading, 27, ink)
	var wide := (rect.end.x - x - 9) / maxi(full, 1)
	for i in full:
		var pip := Rect2(x + i * wide, rect.position.y + 42, wide - 1.8, 13)
		pen.draw_rect(pip, ink if i < strength else Color(ink, 0.22))
	var y := rect.position.y + 84
	if hidden_now:
		Paper.eye(pen, Vector2(x + 14, y - 13), 17, ink, 0.0)
		x += 34
	Paper.write(pen, Vector2(x, y), below, 22, ink, Paper.bold if warn else Paper.plain)


func _draw_action(rect: Rect2, ink: Color, paper: Color) -> void:
	var middle := rect.get_center().x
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
		Paper.write(pen, Vector2(middle, rect.position.y + 77), below, 22, ink, Paper.plain, true)
