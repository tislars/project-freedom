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
const PLACES := {"shoot": 0, "distract": 1, "rescue": 2, "knife": 2, "pull": 2, "climb": 2, "trap": 2, "smoke": 2, "cut_down": 2, "go": 2, "fuse": 2, "patch": 2, "knock_out": 5, "work": 5, "set_off": 5, "leave": 5, "use": 5, "coat": 5, "coat_off": 5, "hold": 5}  ## The two that only his type can do come at 3 and 4.
const YIELDS: Array[String] = ["rescue", "knock_out", "use", "hold", "leave", "coat", "coat_off", "set_off", "work"]  ## When two want one place and both can be done, the first of these goes to the map: a friend who is down, an enemy, a bell, the edge, a coat and the charge can be tapped there. One that can't be done now always gives way.

var line: String = "":
	set(value):
		if value != line:
			line = value
			queue_redraw()
var soldiers: Dictionary = {}  ## id -> BarCard
var actions: Dictionary = {}  ## action -> BarCard, of the chosen soldier
var on_map: Array[String] = []  ## Actions that had no place left, for a button on the map.
var end := BarCard.new()

var _slots: Array[BarCard] = []
var _names: Array[String] = ["", "", "", "", "", ""]


var pen: Ink  ## Only while drawing.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	for i in ACTIONS:
		var card := BarCard.new()
		card.by = self
		card.pressed.connect(func() -> void:
			if _names[i] != "":
				action_pressed.emit(_names[i]))
		_slots.append(card)
		add_child(card)
	end.by = self
	add_child(end)
	end.fill({"heading": "End turn"})
	end.pressed.connect(end_pressed.emit)
	resized.connect(arrange)


func add_soldier(id: int, face: SoldierView, called: String, full: int) -> void:
	var card := BarCard.new()
	card.by = self
	card.fill({"face": face, "heading": called, "full": full, "strength": full})
	card.pressed.connect(soldier_pressed.emit.bind(id))
	soldiers[id] = card
	add_child(card)
	arrange()


## list: {"action", "heading", "below", "pale", "sure", "chosen"}. Empty when nobody is chosen.
func show_actions(list: Array[Dictionary]) -> void:
	actions.clear()
	_names.fill("")
	var own := 3
	on_map.clear()
	for one in list:
		if PLACES.has(one.action) and list.any(func(other: Dictionary) -> bool: return _yields(one, other)):
			if not one.pale:
				on_map.append(one.action)
			continue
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


func _yields(one: Dictionary, other: Dictionary) -> bool:
	if one.action == other.action or PLACES.get(other.action, -1) != PLACES[one.action]:
		return false
	if one.pale != other.pale:
		return one.pale
	var mine := YIELDS.find(one.action)
	var its := YIELDS.find(other.action)
	return mine >= 0 and (its < 0 or mine < its)


## For a left hand End turn comes on the left, then the actions, then the soldiers. In each group the order stays.
func arrange() -> void:
	var y := LINE + 2
	var wide := 162.0 if soldiers.size() <= 4 else 134.0 if size.x > 1500 else 620.0 / soldiers.size()
	var crowd := soldiers.size() * (wide + 6)
	var each := (size.x - 24 - crowd - 12 - 138 - 18 - 5 * (ACTIONS - 1)) / ACTIONS
	var left := Comfort.is_left_handed()
	_put(end, 12.0 if left else size.x - 12 - 138, y, 138)
	var x := 12.0 + 138 + 18 if left else 12.0 + crowd + 12
	for card in _slots:
		_put(card, x, y, each)
		x += each + 5
	x = size.x - 12 - crowd + 6 if left else 12.0
	for id: int in soldiers:
		_put(soldiers[id], x, y, wide)
		x += wide + 6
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
	BarCard.draw_all(soldiers.values() + _slots + [end], self)
