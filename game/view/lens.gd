class_name Lens
extends Node
## Looking closer at the field: pinch to zoom, one or two fingers to move.

signal took_over  ## A second finger came down, so the first one wasn't giving an order.

signal settled(part: Rect2)  ## What is in view now that the fingers are up. Empty for the whole map.

const MOST := 2.5
const BAR := 138  ## Height of the bar with orders, which covers the bottom of the screen.
const HEAD := 240.0  ## How far the top of a large map can come down, out from under the panels there.
const GLIDE := 0.7  ## Seconds to another part of the map.

var field: Control  ## Its size is the size of the map.
var zoom: float = 1.0
var whole: float:  ## The zoom that shows the whole map: 1, or less for a large map.
	get:
		return minf(1.0, fit(field.size))
var guided: bool = false  ## The game chose this view, and the player hasn't moved it since.
var _glide: Tween
var _fingers: Dictionary = {}  ## Index to place on the screen.
var busy: bool = false  ## From the second finger until all are up.


func _init(new_field: Control) -> void:
	field = new_field


func _ready() -> void:
	reset()


## The part of the screen above the bar.
func _room() -> Vector2:
	return field.get_viewport_rect().size - Vector2(0, BAR)


## The zoom at which a part of this size just fits on the screen.
func fit(part: Vector2) -> float:
	var room := _room()
	return minf(room.x / part.x, room.y / part.y)


## What the screen shows with the whole map in view, in places on the field.
func land() -> Rect2:
	var screen := field.get_viewport_rect().size / whole
	return Rect2((field.size.x - screen.x) / 2, 0, screen.x, screen.y)


## What the screen shows above the bar, in places on the field.
func view() -> Rect2:
	return Rect2(-field.position / zoom, _room() / zoom)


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
	_stop()
	_put(wanted, (from - field.position) / zoom, to)


## Puts this place on the field there on the screen, as far as the edge of the map allows.
func _put(wanted: float, place: Vector2, there: Vector2) -> void:
	zoom = clampf(wanted, whole, MOST)
	var part := land()
	var head := HEAD * minf(1.0, (zoom - whole) / (1.0 - whole)) if whole < 1 else 0.0
	field.scale = Vector2.ONE * zoom
	field.position = (there - place * zoom).clamp(field.get_viewport_rect().size - part.end * zoom, -part.position * zoom + Vector2(0, head))


func _stop() -> void:
	guided = false
	if _glide != null:
		_glide.kill()


## Goes to this place, at once or calmly.
func show_place(place: Vector2, wanted: float, time: float = 0.0) -> void:
	_stop()
	if time == 0:
		_put(wanted, place, _room() / 2)
		rest()
		return
	var from := view().get_center()
	var was := zoom
	_glide = create_tween()
	_glide.tween_method(func(t: float) -> void: _put(lerpf(was, wanted, t), from.lerp(place, t), _room() / 2), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glide.tween_callback(rest)


## The view is still: time for a sharp picture of it.
func rest() -> void:
	settled.emit(Rect2(-field.position / zoom, field.get_viewport_rect().size / zoom) if zoom > whole else Rect2())


func reset() -> void:
	show_place(field.size / 2, whole)
