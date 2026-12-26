class_name BigTag
extends Control
## The large tag after the first tap: chance, damage, one reason, noise. It is itself the button that makes it happen.
## Who would hit a friend must hold it for half a second.

signal pressed

const HOLD := 0.5
const PAD := 16.0

var ask: Dictionary = {}  ## {"chance", "damage", "action", "why", "noise", "level", "sure", "unseen", "friends", "first"}

var _held: float = -1.0
var _age: float = 1.0


var pen: Ink  ## Only while drawing.


func _init() -> void:
	hide()


func open(values: Dictionary) -> void:
	if values != ask:
		_age = 0.0
	ask = values
	_held = -1.0
	size = _measure()
	pivot_offset = size / 2
	show()
	queue_redraw()


func close() -> void:
	ask = {}
	_held = -1.0
	hide()


func _lines() -> Array[Array]:
	var list: Array[Array] = []
	if ask.first != "":
		list.append([ask.first, 25, Paper.bold, "ours"])
	if ask.why != "":
		list.append([ask.why + (", if unseen" if ask.unseen else ""), 27, Paper.plain, "ink"])
	list.append([ask.noise, 25, Paper.plain, "ink"])
	if not ask.friends.is_empty():
		list.append([ask.get("hold", "Hits %s too: hold" % " and ".join(ask.friends)), 27, Paper.bold, "theirs"])
	return list


func _measure() -> Vector2:
	var wide := Paper.wide(ask.chance, 56) + 18 + maxf(Paper.wide(ask.damage, 30), Paper.wide(ask.action, 24))
	var high := 72.0
	for one in _lines():
		wide = maxf(wide, Paper.wide(one[0], one[1], one[2]) + (34 if one[0] == ask.noise else 0))
		high += 32
	return Vector2(maxf(wide, 170) + PAD * 2, high + PAD)


func _process(delta: float) -> void:
	if not visible:
		return
	if _age < 0.14:
		_age += delta
		scale = Vector2.ONE * Comfort.size() * lerpf(1.0 if Comfort.is_calm() else 0.8, 1.0, minf(1.0, _age / 0.14))
	if _held >= 0.0:
		_held += delta
		queue_redraw()
		if _held >= HOLD:
			_held = -1.0
			pressed.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not ask.friends.is_empty():
			_held = 0.0 if event.pressed else -1.0
			queue_redraw()
		elif not event.pressed and Rect2(Vector2.ZERO, size).grow(10).has_point(event.position):
			pressed.emit()


func _draw() -> void:
	pen = Ink.on(self)
	if ask.is_empty():
		return
	var rect := Rect2(Vector2.ZERO, size)
	Paper.sheet(pen, rect, Paper.of("sheet"), Paper.of("ink"), 3.5)
	if _held > 0.0:
		pen.draw_rect(Rect2(6, 6, (size.x - 12) * _held / HOLD, size.y - 12), Paper.of("theirs", 0.3))
	var x := PAD
	var chance := Paper.wide(ask.chance, 56)
	if ask.sure:
		Paper.sheet(pen, Rect2(x - 6, 10, chance + 14, 58), Paper.of("dark"), Paper.of("ink"), 2.0, false)
		var inner := Paper.outline(Rect2(x - 2, 14, chance + 6, 50), 0.8)
		inner.append(inner[0])
		pen.draw_polyline(inner, Paper.of("on_dark"), 1.6)
	Paper.write(pen, Vector2(x + (1 if ask.sure else 0), 58), ask.chance, 56, Paper.of("on_dark" if ask.sure else "ink"))
	x += chance + 18
	Paper.write(pen, Vector2(x, 34), ask.action, 24, Paper.of("ink"))
	Paper.write(pen, Vector2(x, 63), ask.damage, 30, Paper.of("ink"))
	var y := 72.0
	for one in _lines():
		y += 32
		var left := PAD
		if one[0] == ask.noise:
			if ask.level > 0:
				Paper.waves(pen, Vector2(left + 5, y - 9), 26, Paper.of("ink"), ask.level)
			else:
				Paper.eye(pen, Vector2(left + 10, y - 12), 20, Paper.of("ink"), 0.0)
			left += 34
		Paper.write(pen, Vector2(left, y), one[0], one[1], Paper.of(one[3]), one[2])
	pen.done()
