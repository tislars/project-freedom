class_name Lamp
extends Control
## The only panel over the map, top left: a lamp that says how much they know, the turn, and the job. The alarm gets its place here.

var state: String = "quiet":  ## quiet, wonder or alert
	set(value):
		state = value
		queue_redraw()
var words: String = "":
	set(value):
		words = value
		_fit()
var day: String = "":  ## Its symbol and its name, when it isn't an ordinary one.
	set(value):
		day = value
		_fit()
var goal: String = "":
	set(value):
		goal = value
		_fit()


var facts: String = "":  ## Only with an alarm: what is missed, when they report, when reinforcements come.
	set(value):
		facts = value
		_fit()
var _age: float = 1.0
var pen: Ink  ## Only while drawing.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _fit() -> void:
	size = Vector2(maxf(maxf(Paper.wide(words, 30) + (Symbols.wide(day, 30) + 30 if day != "" else 0.0), Paper.wide(goal, 23, Paper.plain)), Symbols.wide(facts, 25)) + 84, 78 if facts == "" else 108)
	queue_redraw()


## Something in it changed: it jumps up.
func pop() -> void:
	_age = 0.0


func _process(delta: float) -> void:
	if _age < 1.0:
		_age = minf(1.0, _age + delta * 2.2)
		scale = Vector2.ONE * Comfort.size() * (1.0 + (0.0 if Comfort.is_calm() else 0.16) * (1.0 - _age))


func _draw() -> void:
	pen = Ink.on(self)
	Paper.sheet(pen, Rect2(Vector2.ZERO, size), Paper.of("sheet"), Paper.of("ink"))
	var at := Vector2(35, 39 if facts == "" else 50)
	pen.draw_circle(at, 18, Paper.of("theirs") if state == "alert" else Color("f2c14b") if state == "wonder" else Paper.of("wash"))
	pen.draw_circle(at, 18, Paper.of("ink"), false, 3.0)
	if state != "quiet":
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8)
			pen.draw_line(at + way * 22, at + way * (28 if i % 2 == 0 else 26), Paper.of("ink"), 2.5)
		Paper.write(pen, at + Vector2(0, 10), "!" if state == "alert" else "?", 28, Paper.of("sheet" if state == "alert" else "ink"), Paper.title, true)
	Paper.write(pen, Vector2(68, 34), words, 30, Paper.of("ink"))
	if day != "":
		Symbols.write(pen, Vector2(98 + Paper.wide(words, 30), 34), day, 30, Paper.of("ours"))
	Paper.write(pen, Vector2(68, 62), goal, 23, Paper.of("ink"), Paper.plain)
	if facts != "":
		Symbols.write(pen, Vector2(68, 93), facts, 25, Paper.of("theirs" if state == "alert" else "ink"))
	pen.done()
