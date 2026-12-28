class_name GeeseView
extends Node2D
## A flock of geese in the level, from a drawn sheet (tools/draw/draw_geese.py). It stands still, and only moves while it cackles (ADR-086). Knows no rules.

const FOLDER := "res://view/mission/geese/"
const SHEET := FOLDER + "geese-day.webp"
const BODY := Rect2(-110, -115, 220, 165)  ## What it takes up in the picture, round its middle.

static var _data: Dictionary = {}

var look: String = "calm":  ## calm, up_1, up_2 or asleep.
	set(value):
		if value != look:
			look = value
			queue_redraw()
var is_awake: bool = true:  ## Not yet asleep after its cackle.
	set(value):
		is_awake = value
		rest()

var _sheet: Texture2D
var _right: float  ## Its place from the left. The node itself stays at 0, as a row of smoke does, because the shader counts from there.


## `at` in centimetres. Add it with LevelView.add_smoke, which also hides it behind what stands in front.
func _init(at: Vector2) -> void:
	var middle := LevelProjection.to_picture(at)
	position.y = middle.y
	_right = middle.x
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sheet = Pictures.one(SHEET)
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "geese.json"))


func rest() -> void:
	look = "calm" if is_awake else "asleep"


## Shows the flocks of a mission as they are now. `all` is hex -> GeeseView, and is filled here.
static func show_all(m: Mission, view: LevelView, all: Dictionary) -> void:
	var ready_ := Geese.ready(m)
	for one in m.flocks:
		if not all.has(one.hex):
			all[one.hex] = GeeseView.new(Vector2(m.level.centre(one.hex)))
			view.add_smoke(all[one.hex])
		(all[one.hex] as GeeseView).is_awake = one.hex in ready_


## In a preview the flocks that would cackle already have their wings up.
static func warn(all: Dictionary, cackles: Array) -> void:
	for flock: GeeseView in all.values():
		flock.rest()
	for one: Dictionary in cackles:
		if all.has(one.at):
			all[one.at].look = "up_1"


## The hex of the flock at a place in the picture, or -1.
static func touched(all: Dictionary, picture: Vector2) -> int:
	for hex: int in all:
		if Rect2(BODY.position + Vector2(all[hex]._right, all[hex].position.y), BODY.size).has_point(picture):
			return hex
	return -1


func _draw() -> void:
	var f: Array = _data.frames[look]
	var k: float = LevelProjection.METRE / _data.ppm
	draw_texture_rect_region(_sheet, Rect2(_right - 2 * k * f[10], -2 * k * f[11], 2 * k * f[8], 2 * k * f[9]), Rect2(f[6], f[7], f[8], f[9]))  # Their shadows.
	draw_texture_rect_region(_sheet, Rect2(_right - k * f[4], -k * f[5], k * f[2], k * f[3]), Rect2(f[0], f[1], f[2], f[3]))
