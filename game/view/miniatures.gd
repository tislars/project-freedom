class_name Miniatures
extends RefCounted
## Pictures of the units as 3D models, made by tools/sprites.gd. All in one atlas, so drawing them stays cheap.

const SCALE := 15.5  ## Field pixels per measure of the models. A base is 3.64 wide.

static var atlas: Texture2D = load("res://view/miniatures.png")
static var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/miniatures.json"))


## Where a picture is in the atlas, and where it goes around the middle of the base: [source, target].
static func place(kind: int, side: int, pose: String, facing: int) -> Array[Rect2]:
	var r: Array = _data.places["%s-%d-%s-%d" % [UnitType.all[kind].id, side, pose, facing]]
	var zoom: float = SCALE * _data.view / _data.size
	var middle: Vector2 = Vector2(0.5, 0.5) * _data.size + Vector2(0, _data.drop)
	return [Rect2(r[0], r[1], r[2], r[3]), Rect2((Vector2(r[4], r[5]) - middle) * zoom, Vector2(r[2], r[3]) * zoom)]


static func draw(on: CanvasItem, p: Vector2, kind: int, side: int, pose: String, facing: int, alpha: float) -> void:
	var r := place(kind, side, pose, facing)
	on.draw_texture_rect_region(atlas, Rect2(p + r[1].position, r[1].size), r[0], Color(1, 1, 1, alpha))
