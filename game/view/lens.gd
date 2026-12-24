class_name Lens
extends Node
## Looking closer at the field: pinch to zoom, one or two fingers to move.

signal took_over  ## A second finger came down, so the first one wasn't giving an order.

signal settled(part: Rect2)  ## What is in view now that the fingers are up. Empty for the whole map.

const MOST := 2.5

var field: Control
var zoom: float = 1.0
var _home: Vector2
var _fingers: Dictionary = {}  ## Index to place on the screen.
var busy: bool = false  ## From the second finger until all are up.


func _init(new_field: Control) -> void:
	field = new_field


func _ready() -> void:
	_home = field.position


func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_fingers[e.index] = e.position
			if _fingers.size() == 2:
				busy = true
				took_over.emit()
		else:
			_fingers.erase(e.index)
			if busy and _fingers.is_empty():
				busy = false
				rest()
	elif e is InputEventScreenDrag and _fingers.has(e.index):
		var before := _span()
		_fingers[e.index] = e.position
		if _fingers.size() == 2:
			var now := _span()
			var wanted: float = zoom * now[1] / maxf(1.0, before[1])
			move(wanted, before[0], now[0])
		elif busy and _fingers.size() == 1:
			move(zoom, before[0], e.position)


## The middle between two fingers, and how far apart they are.
func _span() -> Array:
	var p := _fingers.values()
	return [(p[0] + p[-1]) / 2, (p[0] as Vector2).distance_to(p[-1])]


## Zooms, and brings what was under one place on the screen to another. The edge of the map never comes into view.
func move(wanted: float, from: Vector2, to: Vector2) -> void:
	var under := (from - field.position) / zoom
	zoom = clampf(wanted, 1.0, MOST)
	var screen := field.get_viewport_rect().size
	field.scale = Vector2.ONE * zoom
	field.position = (to - under * zoom).clamp(screen - (screen - _home) * zoom, _home * zoom)


## The fingers are up: time for a sharp picture of what is in view.
func rest() -> void:
	settled.emit(Rect2(-field.position / zoom, field.get_viewport_rect().size / zoom) if zoom > 1 else Rect2())


func reset() -> void:
	zoom = 1.0
	field.scale = Vector2.ONE
	field.position = _home
	settled.emit(Rect2())
