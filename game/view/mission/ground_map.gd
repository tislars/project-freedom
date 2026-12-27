class_name GroundMap
extends Polygon2D
## Areas on the ground: the red, where a soldier can go, and the hexes of an action. All in one draw call (ground_map.gdshader).
## It is given hexes by the rules and paints them into four small pictures, only when they change.

const CELL := 20  ## Centimetres for one pixel.

var _level: Level
var _wide: int
var _high: int
var _cells: Array[PackedInt32Array] = []  ## The pixels of each hex, never those on the other side of a house wall.
var _bytes: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray(), PackedByteArray(), PackedByteArray()]
var _textures: Array[ImageTexture] = []
var _shown: Array = [{}, {}, {}, {}]
var _lit: PackedInt32Array = []  ## Where light falls now.
var _unlit: PackedInt32Array = []  ## Where it did in the picture, and doesn't any more.
var _unseen: PackedInt32Array = []
var _sheet := ShaderMaterial.new()


func _init(level: Level, view: LevelView, level_data: Dictionary) -> void:
	_level = level
	_lit = level.lit
	var size := Vector2(Level.EDGE + Level.WIDE * level.cols, 2 * Level.EDGE + Level.DOWN * (level.rows - 1))
	_wide = ceili(size.x / CELL)
	_high = ceili(size.y / CELL)
	size = Vector2(_wide, _high) * CELL
	_find_cells(level_data.get("houses", []))
	var corners := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var points := PackedVector2Array()
	for corner: Vector2 in corners:
		points.append(LevelProjection.to_picture(corner))
	polygon = points
	uv = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	var white := Image.create(1, 1, false, Image.FORMAT_L8)
	white.fill(Color.WHITE)
	texture = ImageTexture.create_from_image(white)  # Without a texture a polygon has no UV.
	_sheet.shader = preload("res://view/mission/ground_map.gdshader")
	material = _sheet
	_sheet.set_shader_parameter("size", size)
	var ground := view.on_ground.material as ShaderMaterial
	for name_: String in ["heights", "frame"]:
		_sheet.set_shader_parameter(name_, ground.get_shader_parameter(name_))
	for part: Array in [["red", "theirs"], ["blue", "ours"], ["ink", "ink"]]:
		_sheet.set_shader_parameter(part[0], Paper.of(part[1]))
	for i in 4:
		_bytes[i].resize(_wide * _high * 4)
		_textures.append(ImageTexture.create_from_image(_image(i)))
		_sheet.set_shader_parameter(["danger", "marks", "rooms", "touching"][i], _textures[i])


## Which pixels belong to which hex: the nearest one that is on the same side of the walls of a house.
func _find_cells(houses: Array) -> void:
	_cells.resize(_level.count)
	for hex in _level.count:
		_cells[hex] = PackedInt32Array()
	var inside := PackedInt32Array()
	inside.resize(_wide * _high)
	inside.fill(-1)
	for h in houses.size():
		var d: Dictionary = houses[h]
		for y in range(maxi(0, int(d.y) / CELL), mini(_high, (int(d.y) + int(d.d)) / CELL)):
			for x in range(maxi(0, int(d.x) / CELL), mini(_wide, (int(d.x) + int(d.w)) / CELL)):
				inside[y * _wide + x] = h
	for y in _high:
		for x in _wide:
			var at := Vector2i(x * CELL + CELL / 2, y * CELL + CELL / 2)
			var hex := _level.hex_at(at)
			if hex < 0:
				continue
			var i := y * _wide + x
			if _level.house[hex] != inside[i]:
				var best := -1
				var least := 0x7fffffff
				for step: Vector2i in Level.ODD if _level.row(hex) & 1 else Level.EVEN:
					var other := _level.at(_level.column(hex) + step.x, _level.row(hex) + step.y)
					if other >= 0 and _level.house[other] == inside[i]:
						var far := (_level.centre(other) - at).length_squared()
						if far < least:
							least = far
							best = other
				hex = best
			if hex >= 0:
				_cells[hex].append(i)


## Shows these hexes: {"dark", "light", "near", "far"} for the red and where he can go. What isn't named isn't shown.
func show_danger(areas: Dictionary) -> void:
	_show(0, areas, ["dark", "light", "near", "far"])


## {"places", "touching", "shown", "lies"}: possible targets, those of them where it does something to an enemy you know, the lane or blast in the preview, and lanes that lie there. The light of a night is always there.
func show_marks(areas: Dictionary) -> void:
	var all := areas.duplicate()
	var touching: PackedInt32Array = all.get("touching", PackedInt32Array())
	all.erase("touching")
	_show(3, {"touching": touching} if not touching.is_empty() else {}, ["touching"])
	if not _lit.is_empty():
		all.lit = _lit
	_show(1, all, ["places", "shown", "lies", "lit"])


## The part of a room that nobody of yours sees, while one of them looks in or is about to.
func show_unseen(hexes: PackedInt32Array) -> void:
	_unseen = hexes
	var all := {}
	if not hexes.is_empty():
		all.unseen = hexes
	if not _unlit.is_empty():
		all.unlit = _unlit
	_show(2, all, ["unseen", "unlit"])


## Where light falls after a lamp was put out or lit again. What burns in the picture itself is darkened.
func show_light(lit: PackedInt32Array) -> void:
	if lit == _lit:
		return
	_lit = lit
	_unlit = PackedInt32Array(Array(_level.lit).filter(func(hex: int) -> bool: return hex not in lit))
	var marks: Dictionary = _shown[1].duplicate()
	marks.erase("lit")
	marks.touching = _shown[3].get("touching", PackedInt32Array())
	show_marks(marks)
	show_unseen(_unseen)


## What is painted now, for the tour.
func shown(layer: int) -> Dictionary:
	return _shown[layer]


func _show(layer: int, areas: Dictionary, names: Array) -> void:
	if areas == _shown[layer]:
		return
	_shown[layer] = areas.duplicate(true)
	visible = _shown.any(func(one: Dictionary) -> bool: return one.values().any(func(hexes: PackedInt32Array) -> bool: return not hexes.is_empty()))  # The sheet lies over the whole level, also when it is empty.
	var bytes := _bytes[layer]
	bytes.fill(0)
	for channel in names.size():
		for hex: int in areas.get(names[channel], PackedInt32Array()):
			for i in _cells[hex]:
				bytes[i * 4 + channel] = 255
	_bytes[layer] = bytes
	_textures[layer].update(_image(layer))


func _image(layer: int) -> Image:
	return Image.create_from_data(_wide, _high, false, Image.FORMAT_RGBA8, _bytes[layer])
