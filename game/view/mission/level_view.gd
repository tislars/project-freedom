class_name LevelView
extends Node2D
## A drawn level (tools/draw/draw_level.py) that you move with one finger and zoom with two. Knows no rules.
## Order from the back: the level, open houses, `on_ground`, `people`, `above`. All three measure in pixels of the picture, see LevelProjection.

signal tapped(ground: Vector2, picture: Vector2)  ## A real tap, not the end of a pan or zoom. In centimetres, and in the picture.
signal moved  ## The view shows another part, or is zoomed.

const FOLDER := "res://view/mission/levels/"
const PAPER := {"day": Color("c9c79c"), "night": Color("35322d")}
const START_ZOOM := 0.62  ## About 27 metres wide.
const NEAR := 1.4  ## One room fills the screen.
const WHEEL := 1.15
const SLIP := 14.0  ## A finger that moves less than this has tapped.
const TAP_TIME := 0.45
const HOLD_TIME := 0.4  ## A finger that stays on its place for this long asks about it.
const FADE_TIME := 0.25
const PALE := 0.6

var index: Dictionary = {}
var time: String = "day"
var on_ground := Node2D.new()  ## Rings, paths and red dots, hidden behind what stands on the ground. Children set use_parent_material.
var people := Node2D.new()
var above := Node2D.new()  ## Never hidden: tags, ? and !

var _world := Node2D.new()
var _sheet := ShaderMaterial.new()
var _frame: Rect2
var _size: Vector2  ## Of the level, in centimetres.
var _roofs: Dictionary = {}  ## House id to {sprite, height, open, pale}
var _heights: Image
var _heights_texture: ImageTexture
var on_hold := Callable()  ## Asked once with a place on the ground, in centimetres, when a finger is held still on it. When it gives true, that finger is no tap any more.
var lifts: int = 0  ## How often the heights were put together, and how long that took last, in ms.
var lifted_in: float = 0.0
var _is_old: bool = false  ## A roof changed since.
var _fingers: Dictionary = {}
var _start: Vector2
var _pressed_at: int = 0
var _can_tap: bool = false
var _has_held: bool = false  ## That finger was held, and hasn't moved since.
var _held_for: float = 0.0
var _glide: Tween
var _zoom: float = START_ZOOM
var _centre: Vector2  ## The place in the picture that is in the middle of the screen.


func _init() -> void:
	add_child(_world)
	_sheet.shader = preload("res://view/mission/level.gdshader")
	_sheet.set_shader_parameter("paper", preload("res://view/mission/paper.png"))
	people.y_sort_enabled = true
	var ground_material := ShaderMaterial.new()
	ground_material.shader = preload("res://view/mission/on_ground.gdshader")
	on_ground.material = ground_material


func _ready() -> void:
	get_viewport().size_changed.connect(_apply)
	_apply()
	set_process(false)


## Only while a finger may be held.
func _process(delta: float) -> void:
	_held_for += minf(delta, 0.05)  # A frame that came late is not a finger that stayed.
	if not _can_tap or _held_for >= HOLD_TIME:
		set_process(false)
	if _can_tap and _held_for >= HOLD_TIME and on_hold.is_valid() and on_hold.call(LevelProjection.to_ground(to_picture(_start))):
		_can_tap = false
		_has_held = true


## Shows the level of data/levels/<id>.json. `with` are other pictures that will be needed, such as sheets of soldiers.
func show_level(id: String, with: Array[String] = []) -> void:
	for child in _world.get_children():
		_world.remove_child(child)
		if child not in [on_ground, people, above]:
			child.queue_free()
	_roofs.clear()
	index = read_index(id)
	time = index.time
	var folder := FOLDER + id + "/"
	Pictures.need(pictures(id) + with)
	_frame = Rect2(index.x, index.y, index.w, index.h)
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/%s.json" % id))
	_size = Vector2(80 + 160 * int(level.cols), 160 + 139 * (int(level.rows) - 1))
	var paper := Polygon2D.new()
	var wide := _frame.grow(_frame.size.x)
	paper.polygon = PackedVector2Array([wide.position, Vector2(wide.end.x, wide.position.y), wide.end, Vector2(wide.position.x, wide.end.y)])
	paper.color = PAPER[time]
	paper.material = _sheet
	_world.add_child(paper)
	for tile: Dictionary in index.tiles:
		_world.add_child(_picture(folder + tile.file, tile))
	_heights = (load(folder + index.height.file) as Texture2D).get_image()
	_heights.convert(Image.FORMAT_L8)
	_heights_texture = ImageTexture.create_from_image(_heights)
	for house: Dictionary in index.houses:
		var sprite := _picture(folder + house.file, house)
		sprite.modulate.a = 0.0
		sprite.hide()
		_world.add_child(sprite)
		var at := Vector2i(int(house.x), int(house.y)) * int(index.height.ppm) / int(index.ppm)
		_roofs[house.id] = {"sprite": sprite, "height": (load(folder + house.height) as Texture2D).get_image(), "at": at, "open": false, "pale": false}
	for layer: Node2D in [on_ground, people, above]:
		_world.add_child(layer)
	var ground_material := on_ground.material as ShaderMaterial
	ground_material.set_shader_parameter("heights", _heights_texture)
	ground_material.set_shader_parameter("frame", Vector4(_frame.position.x, _frame.position.y, _frame.size.x, _frame.size.y))
	for soldier: SoldierView in people.get_children():
		soldier.behind(_heights_texture, _frame)
	_centre = LevelProjection.to_picture(_size / 2)
	_apply()


static func read_index(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FOLDER + id + "/index.json"))


static func pictures(id: String) -> Array[String]:
	var level := read_index(id)
	var files: Array[String] = []
	for one: Dictionary in level.tiles + level.houses:
		files.append(FOLDER + id + "/" + one.file)
	return files


## Over the level and under everything that is drawn on it, so that all of that stays clear.
func add_weather(weather: Weather) -> void:
	weather.cover(_frame.grow(_frame.size.x))
	_world.add_child(weather)
	_world.move_child(weather, on_ground.get_index())


## Over the crops, and under everyone.
func add_tracks(tracks: TrackInk) -> void:
	_world.add_child(tracks)
	_world.move_child(tracks, people.get_index())


func add_soldier(soldier: SoldierView) -> void:
	people.add_child(soldier)
	soldier.behind(_heights_texture, _frame)


## A row of smoke stands among the soldiers, and is hidden by what stands in front of it.
func add_smoke(row: Node2D) -> void:
	var sheet := ShaderMaterial.new()
	sheet.shader = preload("res://view/mission/smoke.gdshader")
	sheet.set_shader_parameter("heights", _heights_texture)
	sheet.set_shader_parameter("frame", Vector4(_frame.position.x, _frame.position.y, _frame.size.x, _frame.size.y))
	sheet.set_shader_parameter("foot", row.position.y)
	row.material = sheet
	people.add_child(row)


## Takes the roof off a house, or puts it back.
func open_roof(house: String, open: bool) -> void:
	if _roofs[house].open == open:
		return
	_roofs[house].open = open
	_fade(house)


## Makes a roof see-through, for someone you know of behind or under it.
func pale_roof(house: String, pale: bool) -> void:
	if _roofs[house].pale == pale:
		return
	_roofs[house].pale = pale
	_fade(house)


func _fade(house: String) -> void:
	var roof: Dictionary = _roofs[house]
	var sprite: Sprite2D = roof.sprite
	if roof.has("tween"):
		(roof.tween as Tween).kill()
	sprite.show()
	var to := 1.0 if roof.open else PALE if roof.pale else 0.0
	roof.tween = create_tween()
	(roof.tween as Tween).tween_property(sprite, "modulate:a", to, FADE_TIME)
	if to == 0.0:
		(roof.tween as Tween).tween_callback(sprite.hide)
	if not _is_old:
		_is_old = true
		_lift.call_deferred()


## Puts the heights together again: an open or pale house no longer hides who is in it. Once for all the roofs that change in one frame, because the whole picture goes to the graphics chip.
func _lift() -> void:
	_is_old = false
	var began := Time.get_ticks_usec()
	var now := _heights.duplicate() as Image
	for roof: Dictionary in _roofs.values():
		if roof.open or roof.pale:
			var mask: Image = roof.height
			var part := mask.duplicate() as Image
			part.convert(Image.FORMAT_L8)
			now.blit_rect_mask(part, mask, Rect2i(Vector2i.ZERO, mask.get_size()), roof.at)
	_heights_texture.update(now)
	lifts += 1
	lifted_in = (Time.get_ticks_usec() - began) / 1000.0


## Brings a place on the ground, in centimetres, to the middle of the screen.
func look_at_ground(ground: Vector2, seconds: float = 0.0) -> void:
	_go(LevelProjection.to_picture(ground), _zoom, seconds)


## 1 shows the pictures as they were drawn.
func zoom_to(zoom: float, seconds: float = 0.0) -> void:
	_go(_centre, zoom, seconds)


func zoom() -> float:
	return _zoom


## The zoom at which the whole level fits.
func far() -> float:
	var view := get_viewport_rect().size
	return minf(view.x / _frame.size.x, view.y / _frame.size.y)


## The place on the ground in the middle of the screen, in centimetres.
func looks_at() -> Vector2:
	return LevelProjection.to_ground(_centre)


## Whether a finger is on the level now, so nothing else should move it.
func is_held() -> bool:
	return not _fingers.is_empty()


## From the screen to the picture, and back.
func to_picture(screen: Vector2) -> Vector2:
	return _world.get_global_transform_with_canvas().affine_inverse() * screen


func to_screen(picture: Vector2) -> Vector2:
	return _world.get_global_transform_with_canvas() * picture


func _go(centre: Vector2, zoom_: float, seconds: float) -> void:
	if _glide != null:
		_glide.kill()
	if seconds <= 0.0:
		_centre = centre
		_zoom = zoom_
		_apply()
		return
	var from := _centre
	var from_zoom := _zoom
	_glide = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glide.tween_method(func(f: float) -> void:
		_centre = from.lerp(centre, f)
		_zoom = lerpf(from_zoom, zoom_, f)
		_apply(), 0.0, 1.0, seconds)


## Keeps the view over the level, and moves everything to its place.
func _apply() -> void:
	if index.is_empty() or not is_inside_tree():
		return
	var view := get_viewport_rect().size
	_zoom = clampf(_zoom, far(), maxf(NEAR, far()))
	# The middle of the screen stays over the level, some way in from its edge, but never so far that the edge can't be reached.
	var ground := LevelProjection.to_ground(_centre)
	var room := view / _zoom / LevelProjection.METRE * 100.0 * 0.28
	var edge := Vector2(minf(room.x, _size.x / 2), minf(room.x, _size.y / 2))
	_centre = LevelProjection.to_picture(ground.clamp(edge, _size - edge))
	# Nor does it look past the picture, if that is larger than the screen.
	for axis in 2:
		var half := view[axis] / _zoom / 2.0
		var low := _frame.position[axis] + half
		var high := _frame.end[axis] - half
		_centre[axis] = clampf(_centre[axis], low, high) if low < high else _frame.get_center()[axis]
	_world.scale = Vector2.ONE * _zoom
	_world.position = (view / 2.0 - _centre * _zoom).round()
	var at := _world.get_global_transform()
	(on_ground.material as ShaderMaterial).set_shader_parameter("view", Vector3(at.origin.x, at.origin.y, at.get_scale().x))
	moved.emit()


func _unhandled_input(event: InputEvent) -> void:
	if index.is_empty():
		return
	if event is InputEventScreenTouch:
		_finger(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return  # The same finger again.
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_finger(0, event.position, event.pressed, false)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(event.position, WHEEL)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(event.position, 1.0 / WHEEL)
	elif event is InputEventMouseMotion:
		_drag(0, event.position)


func _finger(id: int, at: Vector2, down: bool, canceled: bool) -> void:
	if down:
		if _glide != null:
			_glide.kill()
		_fingers[id] = at
		_can_tap = _fingers.size() == 1
		_has_held = false
		_held_for = 0.0
		set_process(_can_tap)
		_start = at
		_pressed_at = Time.get_ticks_msec()
		return
	var known := _fingers.erase(id)
	if known and _can_tap and not canceled and at.distance_to(_start) <= SLIP and Time.get_ticks_msec() - _pressed_at <= TAP_TIME * 1000:
		var picture := to_picture(at)
		tapped.emit(LevelProjection.to_ground(picture), picture)
	_can_tap = false


func _drag(id: int, at: Vector2) -> void:
	if not _fingers.has(id):
		return
	if (_can_tap or _has_held) and at.distance_to(_start) <= SLIP:
		return
	_can_tap = false
	_has_held = false
	var was: Vector2 = _fingers[id]
	if _fingers.size() == 1:
		_centre -= (at - was) / _zoom
	elif _fingers.size() == 2:
		var other: Vector2 = _fingers.values()[1] if _fingers.keys()[0] == id else _fingers.values()[0]
		_centre -= (at - was) / 2.0 / _zoom
		_apply()
		if was.distance_to(other) > 1.0:
			_zoom_at((at + other) / 2.0, at.distance_to(other) / was.distance_to(other))
	_fingers[id] = at
	_apply()


func _zoom_at(screen: Vector2, by: float) -> void:
	if _glide != null:
		_glide.kill()
	var before := to_picture(screen)
	_zoom = clampf(_zoom * by, far(), maxf(NEAR, far()))
	_centre = before + (get_viewport_rect().size / 2.0 - screen) / _zoom
	_apply()


func _picture(path: String, at: Dictionary) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = Pictures.one(path)
	sprite.centered = false
	sprite.offset = Vector2(at.x, at.y) + _frame.position  # Not the position: the grain runs on from tile to tile.
	sprite.material = _sheet
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return sprite
