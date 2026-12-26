class_name MissionBar
extends Control
## The bar at the bottom: one line of text, the soldiers, at most six actions that always have the same place, and End turn. Knows no rules.

signal soldier_pressed(id: int)
signal action_pressed(action: String)
signal end_pressed

const HIGH := 172.0
const LINE := 48.0  ## The line of text above the cards.
const CARD := 112.0
const ACTIONS := 6
const PLACES := {"shoot": 0, "distract": 1, "rescue": 2, "work": 5, "set_off": 5, "leave": 5}  ## The two that only he can do come at 3 and 4.

var line: String = "":
	set(value):
		if value != line:
			line = value
			queue_redraw()
var soldiers: Dictionary = {}  ## id -> BarCard
var actions: Dictionary = {}  ## action -> BarCard, of the chosen soldier
var end := BarCard.new()

var _slots: Array[BarCard] = []
var _names: Array[String] = ["", "", "", "", "", ""]


var pen: Ink  ## Only while drawing.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	for i in ACTIONS:
		var card := BarCard.new()
		card.pressed.connect(func() -> void:
			if _names[i] != "":
				action_pressed.emit(_names[i]))
		_slots.append(card)
		add_child(card)
	add_child(end)
	end.fill({"heading": "End turn"})
	end.pressed.connect(end_pressed.emit)
	resized.connect(_place)


func add_soldier(id: int, face: SoldierView, called: String, full: int) -> void:
	var card := BarCard.new()
	card.fill({"face": face, "heading": called, "full": full, "strength": full})
	card.pressed.connect(soldier_pressed.emit.bind(id))
	soldiers[id] = card
	add_child(card)
	_place()


## list: {"action", "heading", "below", "pale", "sure", "chosen"}. Empty when nobody is chosen.
func show_actions(list: Array[Dictionary]) -> void:
	actions.clear()
	_names.fill("")
	var own := 3
	for one in list:
		var at: int = PLACES.get(one.action, own)
		if not PLACES.has(one.action):
			own += 1
		_names[at] = one.action
		_slots[at].fill(one)
		actions[one.action] = _slots[at]
	for i in ACTIONS:
		if _names[i] == "":
			_slots[i].fill({"heading": "", "chosen": false})
		_slots[i].mouse_filter = MOUSE_FILTER_STOP if _names[i] != "" else MOUSE_FILTER_IGNORE


func _place() -> void:
	var y := LINE + 2
	var x := 12.0
	var last := size.x - 12.0
	var wide := 162.0 if soldiers.size() <= 4 else 134.0
	for id: int in soldiers:
		_put(soldiers[id], x, y, wide)
		x += wide + 6
	_put(end, last - 138, y, 138)
	last -= 138 + 18
	x += 12
	var each := (last - x - 5 * (ACTIONS - 1)) / ACTIONS
	for card in _slots:
		_put(card, x, y, each)
		x += each + 5
	queue_redraw()


func _put(card: Control, x: float, y: float, wide: float) -> void:
	card.position = Vector2(x, y)
	card.size = Vector2(wide, CARD)


func _draw() -> void:
	pen = Ink.on(self)
	var points := Paper.outline(Rect2(-6, 4, size.x + 12, size.y + 10), 2.0)
	pen.draw_colored_polygon(points, Paper.of("wash"))
	pen.draw_polyline(points, Paper.of("ink"), 3.0)
	var size_ := 27
	while Paper.wide(line, size_, Paper.plain) > size.x - 40:
		size_ -= 1
	Paper.write(pen, Vector2(20, 38), line, size_, Paper.of("ink"), Paper.plain)
	pen.done()
