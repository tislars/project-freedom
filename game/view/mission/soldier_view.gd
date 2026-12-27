class_name SoldierView
extends Node2D
## One soldier in the level, from a sheet of drawn frames (tools/draw/draw_soldiers.py). He walks, turns and takes a pose. Knows no rules.
## Add him with LevelView.add_soldier, which also hides him behind what stands in front.

signal stepped(index: int)  ## He reached this point of his path.

const FOLDER := "res://view/mission/soldiers/"
const LYING: Array[String] = ["pinned", "down", "fallen"]
const WALK_PACE := 260.0  ## Centimetres in a second.
const SNEAK_PACE := 130.0
const WALK_STRIDE := 210.0  ## Centimetres in one round of eight frames, so his feet don't slide.
const SNEAK_STRIDE := 190.0
const TURN_TIME := 0.05  ## Seconds for each sixth of a turn.
const SHAPES := {"ours": Color("24528f66"), "enemy": Color("d64a3666")}

static var _data: Dictionary = {}

var side: String  ## ours or enemy
var kind: String  ## rifleman, gunner, scout, engineer or tank
var ground: Vector2:  ## Where he stands, in centimetres.
	set(value):
		ground = value
		position = LevelProjection.to_picture(value)
		_shader.set_shader_parameter("foot", position)
var facing: int = 0  ## One of the six directions.
var pose: String = "stand"
var speed: float = 1.0  ## Higher when the player hurries it along.

var _shader := ShaderMaterial.new()
var _sheet: Texture2D
var _frames: Dictionary
var _shown_facing: int = 0
var _turning: float = 0.0
var _path: PackedVector2Array
var _next: int = 0
var _sneaking: bool = false
var _walked: float = 0.0
var _burnt: float = 0.0


func _init(side_: String, kind_: String, time: String = "day") -> void:
	side = side_
	kind = kind_
	_sheet = Pictures.one(sheet(side, kind, time))
	_frames = data().sheets["%s-%s-%s" % [side, kind, time]]
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shader.shader = preload("res://view/mission/soldier.gdshader")
	_shader.set_shader_parameter("shape", SHAPES[side])
	material = _shader


## The file with his pictures, for Pictures.need().
static func sheet(side_: String, kind_: String, time: String) -> String:
	return FOLDER + "%s-%s-%s.webp" % [side_, kind_, time]


## Where every frame is on its sheet: x, y, width, height, and the feet in it. Then the same for his shadow, which is kept at half size.
static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "soldiers.json"))
	return _data


func place(at: Vector2, direction: int, pose_: String = "stand") -> void:
	_path.clear()
	ground = at
	facing = direction
	_shown_facing = direction
	take(pose_)


## Takes a pose and holds it. A tank has only a few.
func take(pose_: String) -> void:
	pose = pose_ if _frames.has(pose_) else "walk" if pose_ == "sneak" and _frames.has("walk") else "stand"
	_shader.set_shader_parameter("lying", 0.35 if pose in LYING and not is_tank() else -1.0)
	queue_redraw()


func is_tank() -> bool:
	return kind == "tank"


## How far before his middle his shots leave, in pixels of the picture.
func muzzle() -> float:
	return 170.0 if is_tank() else 40.0


func turn(direction: int) -> void:
	facing = direction


## Walks from point to point, in centimetres. Then he stands, or crouches if he sneaked.
func walk(path: PackedVector2Array, sneaking: bool = false) -> void:
	_path = path
	_next = 0
	_sneaking = sneaking
	_walked = 0.0
	if path.is_empty():
		_arrive()
	else:
		take("sneak" if sneaking else "walk")


func walking() -> bool:
	return not _path.is_empty()


## How many steps he has set in this walk. Sneaking doesn't count: nobody hears that.
func steps() -> int:
	return 0 if _sneaking or not walking() else int(_walked / WALK_STRIDE * 2.0)


## Ends his walk at once, at the end of his path.
func finish() -> void:
	if walking():
		ground = _path[-1]
		if _path.size() > 1:
			facing = LevelProjection.direction(_path[-2], _path[-1])
		_shown_facing = facing
		_arrive()


## Connects him to the heights of the level he is in.
func behind(heights: Texture2D, frame: Rect2) -> void:
	_shader.set_shader_parameter("heights", heights)
	_shader.set_shader_parameter("frame", Vector4(frame.position.x, frame.position.y, frame.size.x, frame.size.y))


## Whether a place in the picture is on him, with some room for a finger.
func touches(picture: Vector2, room: float = 24.0) -> bool:
	return body().grow(room).has_point(picture)


## What he takes up in the picture, without his shadow.
func body() -> Rect2:
	if is_tank():
		return Rect2(position.x - 180, position.y - 170, 360, 260)
	var high := 60.0 if pose in LYING else 110.0 if pose in ["crouch", "sneak", "work"] else 150.0
	var wide := 200.0 if pose in LYING else 150.0 if kind == "handler" else 84.0  # His dog is a part of him.
	return Rect2(position.x - wide / 2, position.y - high + 20, wide, high)


## His head and shoulders, for a card of paper.
func draw_face(on: CanvasItem, into: Rect2, alpha: float = 1.0) -> void:
	var f: Array = _frames["stand"][2 if kind == "engineer" else 1][0]  # From the front the hat of the engineer hides his face.
	var high := minf(f[3] * 0.62, f[2] * into.size.y / into.size.x)
	var wide := high * into.size.x / into.size.y
	var from := Rect2(f[0] + f[4] - wide / 2, f[1], wide, high)
	on.draw_texture_rect_region(_sheet, into, from, Color(1, 1, 1, alpha))


func _process(delta: float) -> void:
	delta *= speed
	if _shown_facing != facing:
		_turning += delta
		while _turning >= TURN_TIME and _shown_facing != facing:
			_turning -= TURN_TIME
			_shown_facing = posmod(_shown_facing + (1 if posmod(facing - _shown_facing, 6) <= 3 else -1), 6)
			queue_redraw()
	else:
		_turning = 0.0
	if is_tank() and pose == "fallen":  # It burns, in six pictures a second.
		var before := int(_burnt * 6.0)
		_burnt += delta
		if int(_burnt * 6.0) != before:
			queue_redraw()
	if walking():
		_walk(delta * (SNEAK_PACE if _sneaking else WALK_PACE))


func _walk(distance: float) -> void:
	_walked += distance
	while distance > 0.0 and _next < _path.size():
		var to := _path[_next]
		var left := ground.distance_to(to)
		if left > 1.0:
			facing = LevelProjection.direction(ground, to)
		if left > distance:
			ground = ground.move_toward(to, distance)
			distance = 0.0
		else:
			ground = to
			distance -= left
			_next += 1
			stepped.emit(_next - 1)
	queue_redraw()
	if _next >= _path.size():
		_arrive()


func _arrive() -> void:
	_path.clear()
	take("crouch" if _sneaking else "stand")


func _draw() -> void:
	var rounds: Array = _frames[pose][_shown_facing]
	var f: Array = rounds[int(_burnt * 6.0) % rounds.size()] if _burnt > 0.0 else rounds[int(_walked / (SNEAK_STRIDE if _sneaking else WALK_STRIDE) * 8.0) % rounds.size()]
	var k: float = LevelProjection.METRE / _data.ppm
	draw_texture_rect_region(_sheet, Rect2(-2 * k * f[10], -2 * k * f[11], 2 * k * f[8], 2 * k * f[9]), Rect2(f[6], f[7], f[8], f[9]))  # His shadow.
	draw_texture_rect_region(_sheet, Rect2(-k * f[4], -k * f[5], k * f[2], k * f[3]), Rect2(f[0], f[1], f[2], f[3]))
