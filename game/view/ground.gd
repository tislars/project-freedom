class_name Ground
extends Control
## The land. It is painted once into a picture, and a shader then lights that picture every frame: clouds,
## water, lamps and fire. Follows the season and the light of the conditions, but never changes a rule.

const W := 65.3  ## Width of a hex.
const TOP := 5.0
const SIGHT_PIXELS := 4  ## Per hex, in the picture of what the player sees.
const LAMP_SCALE := 0.25  ## Light is soft, so its picture can be small.
const SEASONS := {
	"spring": {"a": "879160", "b": "9a9868", "c": "7b8a58", "hedge": "56603a", "wood": "46532f", "hill": "a39c6c", "tree": ["4d5c32", "66743f"], "top": ["7b8a4c", "90995c"]},
	"summer": {"a": "868a5c", "b": "9d9465", "c": "b0a06a", "hedge": "565c38", "wood": "434d2d", "hill": "aa9f70", "tree": ["48522f", "5d6238"], "top": ["717648", "83814f"]},
	"autumn": {"a": "857d56", "b": "94845a", "c": "75674a", "hedge": "57512f", "wood": "4b4128", "hill": "978a62", "tree": ["6a4e2a", "7d6a34"], "top": ["9c6b35", "a48a45"]},
	"winter": {"a": "8a8871", "b": "979078", "c": "7d7864", "hedge": "4f4f42", "wood": "4b4f47", "hill": "a19b86", "tree": ["323c35", "3f4a40"], "top": ["b9c2c8", "d5dbe0"]},
}

static var noise: ImageTexture = _noise(5, true)
static var swell: ImageTexture = _noise(1, false)  ## Without small bumps.
static var glow: GradientTexture2D = _glow()

var map: BattleMap
var zone: PackedInt32Array  ## Empty for a small picture, without the objective.
var look: Dictionary
var houses: Array[Dictionary] = []  ## {at, angle, size, hex, roof}
var lights: Array = []  ## [place, radius, colour]: what shines now, besides the windows.
var flash: float = 0.0  ## Lightning.
var fog: float = 0.0
var sight: PackedByteArray  ## Per hex, 1 where the player sees the ground. Empty: everywhere.
var _area: Rect2
var _surface: ShaderMaterial
var _lamps: Control
var _sight_hexes: PackedInt32Array  ## The hex under each pixel of the sight picture.
var _sight_picture: ImageTexture
var _sight_shown: PackedByteArray
var _sight_new: float = 1.0  ## How far the picture has changed from the last one to this one.
var _sun: Vector3
var _used: Dictionary = {}  ## Cells of 16 pixels with a road, river or house on them.


static func _noise(octaves: int, fine: bool) -> ImageTexture:
	var f := FastNoiseLite.new()
	f.seed = 7
	f.frequency = 0.02 if fine else 0.03
	f.fractal_octaves = octaves
	var image := f.get_seamless_image(256, 256)
	return ImageTexture.create_from_image(image)


static func _glow() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = Gradient.new()
	t.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	t.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


static func centre(h: int, width: int) -> Vector2:
	var r := h / width
	return Vector2((h % width + 0.5 + (r & 1) * 0.5) * W, (r * 0.8660 + 0.5774) * W + TOP)


static func hex_shape(at: Vector2, shrink: float = 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 6:
		p.append(at + Vector2.from_angle(PI / 3 * k + PI / 6) * (W / sqrt(3.0) - shrink))
	return p


static func hex_at(p: Vector2, map: BattleMap) -> int:
	var best := W * 0.62
	var found := -1
	var row := int((p.y - TOP) / (W * 0.866))
	for r in range(maxi(0, row - 1), mini(map.height, row + 2)):
		var c0 := int(p.x / W)
		for c in range(maxi(0, c0 - 1), mini(map.width, c0 + 2)):
			var d := centre(r * map.width + c, map.width).distance_to(p)
			if d < best:
				best = d
				found = r * map.width + c
	return found


## Paints the land. screen: the size of the whole screen in field pixels, so wide screens have no empty edges.
## sharp: picture pixels per field pixel, 0 to follow the screen.
func build(screen: Vector2, sharp: float = 0.0) -> void:
	var width := maxf(screen.x, map.width * W) + 80
	_area = Rect2(((map.width + 0.5) * W - width) / 2, -10, width, maxf(screen.y, 1068) + 20)
	var angle := deg_to_rad(look.sun_angle)
	_sun = Vector3(cos(angle), sin(angle), 1.15).normalized()
	var colours: Dictionary = SEASONS[look.season]
	_place_houses()
	fog = look.get("fog", 0.0)

	if sharp == 0:
		sharp = clampf(get_window().size.y / 1068.0, 1.0, 2.0)
	var picture := _canvas(_area.size * sharp, sharp)
	var base := ColorRect.new()
	base.position = _area.position
	base.size = _area.size
	var kinds := Image.create_empty(map.width, map.height, false, Image.FORMAT_RGB8)
	for h in map.count:
		var k := map.kinds[h]
		kinds.set_pixel(h % map.width, h / map.width, Color(1.0 if k == "h" else 0.0, 1.0 if k == "f" else 0.0, 1.0 if k == "v" else 0.0))
	var kind_map := ImageTexture.create_from_image(kinds)
	base.material = _shader("terrain", {
		"kinds": kind_map, "noise": noise, "cells": Vector2(map.width, map.height), "origin": _area.position, "area": _area.size,
		"sun": _sun, "field_a": Color(colours.a), "field_b": Color(colours.b), "field_c": Color(colours.c), "hedge": Color(colours.hedge), "wood": Color(colours.wood), "hill_top": Color(colours.hill),
		"snow": look.get("snow", 0.0), "wet": look.get("wet", 0.0)})
	_layer(picture).add_child(base)
	var river := _layer(picture)
	var opaque := ShaderMaterial.new()
	opaque.shader = Shader.new()
	opaque.shader.code = "shader_type canvas_item; render_mode blend_disabled; void fragment() {}"
	river.material = opaque
	river.draw.connect(_draw_river.bind(river))
	var decor := _layer(picture)
	decor.draw.connect(_draw_decor.bind(decor, colours))
	(picture.get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

	var lamps := _canvas(_area.size * LAMP_SCALE, LAMP_SCALE)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.position = _area.position
	black.size = _area.size
	lamps.add_child(black)
	_lamps = _layer(lamps)
	_lamps.material = CanvasItemMaterial.new()
	(_lamps.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lamps.draw.connect(_draw_lamps)
	(lamps.get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var shown := TextureRect.new()
	shown.texture = (picture.get_parent() as SubViewport).get_texture()
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.position = _area.position
	shown.size = _area.size
	shown.mouse_filter = MOUSE_FILTER_IGNORE
	_surface = _shader("surface", {
		"lamps": (lamps.get_parent() as SubViewport).get_texture(), "noise": noise, "swell": swell, "kinds": kind_map, "cells": Vector2(map.width, map.height), "origin": _area.position, "area": _area.size,
		"ambient": Color(look.ambient), "sky": Color(look.sky), "sun_glint": look.sun, "clouds": look.clouds, "wind": look.wind,
		"wet": look.get("wet", 0.0), "ice": look.get("snow", 0.0)})
	shown.material = _surface
	add_child(shown)
	if zone.is_empty():
		_process(0)
		return
	_make_sight()
	var marks := Control.new()
	marks.mouse_filter = MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks.bind(marks))
	add_child(marks)
	_process(0)


## The size of the hexes together, in field pixels.
func _field() -> Vector2:
	return Vector2((map.width + 0.5) * W, (map.height - 1) * W * 0.866 + W * 1.1547 + TOP)


func _make_sight() -> void:
	var size := Vector2i(_field() / W * SIGHT_PIXELS)
	for y in size.y:
		for x in size.x:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * W / SIGHT_PIXELS
			var h := hex_at(p, map)
			while h < 0:
				p = p.move_toward(_field() / 2, 8)
				h = hex_at(p, map)
			_sight_hexes.append(h)
	_sight_shown.resize(map.count)
	_sight_shown.fill(1)
	_show_sight(_sight_shown)
	_sight_new = 1.0
	_surface.set_shader_parameter("sight", _sight_picture)
	_surface.set_shader_parameter("field", _field())
	_surface.set_shader_parameter("veil", look.get("veil", 0.5))


## Red is what was in sight before, green what is now. The shader goes softly from one to the other.
func _show_sight(now: PackedByteArray) -> void:
	var bytes := PackedByteArray()
	for h in _sight_hexes:
		bytes.append(_sight_shown[h] * 255)
		bytes.append(now[h] * 255)
	var size := Vector2i(_field() / W * SIGHT_PIXELS)
	var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RG8, bytes)
	# Smaller and larger again makes the edges soft.
	image.resize(size.x / 2, size.y / 2, Image.INTERPOLATE_BILINEAR)
	image.resize(size.x * 2, size.y * 2, Image.INTERPOLATE_CUBIC)
	if _sight_picture == null:
		_sight_picture = ImageTexture.create_from_image(image)
	else:
		_sight_picture.update(image)
	_sight_shown = now
	_sight_new = 0.0


func _process(delta: float) -> void:
	var now := sight
	if now.is_empty():
		now = PackedByteArray()
		now.resize(map.count)
		now.fill(1)
	if _sight_picture != null and now != _sight_shown:
		_show_sight(now)
	_sight_new = move_toward(_sight_new, 1.0, delta * 2.5)
	_surface.set_shader_parameter("sight_new", _sight_new)
	fog = move_toward(fog, look.get("fog_now", fog) if look.has("fog") else 0.0, delta * 0.4)
	_surface.set_shader_parameter("fog", fog)
	_surface.set_shader_parameter("flash", flash)
	_surface.set_shader_parameter("calm", 1.0 if Weather.calm else 0.0)
	_surface.set_shader_parameter("rain", 0.0 if Weather.calm else look.get("rain", 0.0))
	_lamps.queue_redraw()


## A picture to draw on, in field pixels.
func _canvas(pixels: Vector2, zoom: float) -> Control:
	var v := SubViewport.new()
	v.size = Vector2i(pixels.ceil())
	v.transparent_bg = true
	v.disable_3d = true
	v.gui_disable_input = true
	add_child(v)
	var c := Control.new()
	c.scale = Vector2.ONE * zoom
	c.position = -_area.position * zoom
	v.add_child(c)
	return c


func _layer(parent: Control) -> Control:
	var c := Control.new()
	parent.add_child(c)
	return c


static func _shader(file: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://view/%s.gdshader" % file)
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m


func _draw_lamps() -> void:
	if look.get("dark", 0.0) > 0:
		for h in houses:
			if h.roof > 0:  # Some people are asleep.
				_lamps.draw_texture_rect(glow, Rect2(h.at - Vector2(27, 27), Vector2(54, 54)), false, Color(0.95, 0.66, 0.32, 0.55))
	for l: Array in lights:
		_lamps.draw_texture_rect(glow, Rect2(l[0] - Vector2.ONE * l[1], Vector2.ONE * l[1] * 2), false, l[2])


func _place_houses() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for h in map.count:
		if map.kinds[h] == "v":
			for spot: Vector2 in [Vector2(-19, -18), Vector2(13, -21), Vector2(-21, 15), Vector2(17, 17)]:
				houses.append({"at": centre(h, map.width) + spot, "angle": rng.randf_range(-0.3, 0.3), "size": Vector2(rng.randf_range(18, 24), rng.randf_range(12, 15)), "hex": h, "roof": rng.randi() % 3})


func _use(line: PackedVector2Array, wide: float) -> void:
	for i in line.size() - 1:
		for s in 5:
			var p := line[i].lerp(line[i + 1], s / 4.0)
			for x in [-wide, 0.0, wide]:
				for y in [-wide, 0.0, wide]:
					_used[Vector2i(((p + Vector2(x, y)) / 16.0).floor())] = true


func _draw_river(on: Control) -> void:
	var white: bool = look.get("snow", 0.0) > 0
	var bank := Color("b9bfc2") if white else Color("8f8a63")
	var water := Color("6f8790") if white else Color("40565a")
	var lines := _curves("~b")
	# Alpha tells the shader how much water there is: none at the bank, all in the middle.
	for step: Array in [[42, bank.darkened(0.12), 1.0], [38, bank, 1.0], [34, water.lerp(bank, 0.5), 0.75], [32, water, 0.5], [30, water, 0.25], [28, water, 0.0], [12, water.lightened(0.12), 0.0]]:
		for line in lines:
			on.draw_polyline(line, Color(step[1], step[2]), step[0])
			on.draw_circle(line[0], step[0] / 2.0, Color(step[1], step[2]))
			on.draw_circle(line[-1], step[0] / 2.0, Color(step[1], step[2]))
	for line in lines:
		_use(line, 24)


func _draw_decor(on: Control, colours: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var white: bool = look.get("snow", 0.0) > 0
	var wet: float = look.get("wet", 0.0)
	var roads := _curves("=bv")
	var dirt := Color("a9a79c") if white else Color("c3b48c").lerp(Color("8d7c5c"), wet * 0.8)
	for step: Array in [[15, Color("5f573f", 0.35)], [12.5, Color("5f573f", 0.7)], [9, dirt], [2, dirt.darkened(0.16)]]:
		for line in roads:
			on.draw_polyline(line, step[1], step[0], true)
	for line in roads:
		_use(line, 9)
	for h in map.count:
		if map.kinds[h] == "b":
			draw_bridge(on, centre(h, map.width))
	var cast := -Vector2(_sun.x, _sun.y).normalized()
	for h in houses:
		_used[Vector2i((h.at / 16.0).floor())] = true
		on.draw_set_transform(h.at + cast * 6, h.angle)
		on.draw_rect(Rect2(-h.size / 2, h.size), Color(0, 0, 0, 0.38))
		on.draw_set_transform(h.at, h.angle)
		var roof: Color = [Color("8a5946"), Color("7a6656"), Color("94664e")][h.roof]
		if white:
			roof = roof.lerp(Color("d3dae0"), 0.8)
		on.draw_rect(Rect2(-h.size / 2, h.size), roof.lightened(0.06))
		on.draw_rect(Rect2(-h.size.x / 2, 0, h.size.x, h.size.y / 2), roof.darkened(0.25))
		on.draw_line(Vector2(-h.size.x / 2, 0), Vector2(h.size.x / 2, 0), roof.lightened(0.25), 1.2)
	on.draw_set_transform(Vector2.ZERO)
	var trees: Array[Array] = []
	for h in map.count:
		var forest := map.kinds[h] == "f"
		for i in (17 if forest else (1 + rng.randi() % 3 if map.kinds[h] == "." and rng.randf() < 0.3 else 0)):
			var p := centre(h, map.width) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * W * 0.58
			if not _used.has(Vector2i((p / 16.0).floor())):
				trees.append([p, rng.randf_range(7, 11) if forest else rng.randf_range(4, 6.5), rng.randf()])
	trees.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for t: Array in trees:
		on.draw_circle(t[0] + cast * t[1] * 0.75, t[1], Color(0.07, 0.08, 0.05, 0.5))
	for t: Array in trees:
		on.draw_circle(t[0], t[1], Color(colours.tree[0]).lerp(Color(colours.tree[1]), t[2]), true, -1, true)
		on.draw_circle(t[0] - cast * t[1] * 0.3, t[1] * 0.58, Color(colours.top[0]).lerp(Color(colours.top[1]), t[2]), true, -1, true)


static func draw_bridge(on: CanvasItem, at: Vector2, alpha: float = 1.0) -> void:
	on.draw_rect(Rect2(at.x - 27, at.y - 10, 54, 26), Color(0, 0, 0, 0.3 * alpha))
	on.draw_rect(Rect2(at.x - 27, at.y - 12, 54, 24), Color("4c4534", alpha))
	for i in 9:
		on.draw_rect(Rect2(at.x - 26.5 + i * 6, at.y - 9, 5, 18), Color("a89a78", alpha))


func _draw_marks(on: Control) -> void:
	# The objective.
	for z in zone:
		for d in 6:
			if not map.near[z * 6 + d] in zone:
				var a := -d * PI / 3
				var c := centre(z, map.width)
				on.draw_dashed_line(c + Vector2.from_angle(a - PI / 6) * W / sqrt(3), c + Vector2.from_angle(a + PI / 6) * W / sqrt(3), Color("1d1a10", 0.55), 6.0, 8.0, true, true)
				on.draw_dashed_line(c + Vector2.from_angle(a - PI / 6) * W / sqrt(3), c + Vector2.from_angle(a + PI / 6) * W / sqrt(3), Color("f6e7b4"), 3.0, 8.0, true, true)


## Whether a third hex already joins these two, so three neighbours do not become a triangle.
func _shortcut(a: int, b: int, letters: String) -> bool:
	for m in range(a + 1, b):
		if map.gap(a, m) == 1 and map.gap(m, b) == 1 and letters.contains(map.kinds[m]):
			return true
	return false


## Smooth lines through neighbours of these kinds, one piece per hex: roads and rivers.
func _curves(letters: String) -> Array[PackedVector2Array]:
	var links := {}
	for h in map.count:
		links[h] = [] as Array[Vector2]
	for h in map.count:
		if not letters.contains(map.kinds[h]):
			continue
		var at := centre(h, map.width)
		for d in 6:
			var to := map.near[h * 6 + d]
			if to > h and letters.contains(map.kinds[to]) and not (map.kinds[h] == "v" and map.kinds[to] == "v") and not _shortcut(h, to, letters):
				var middle := (at + centre(to, map.width)) / 2
				links[h].append(middle)
				links[to].append(middle)
			# Off the map, so rivers and roads do not stop at the edge.
			if to >= 0 or map.kinds[h] != letters[0]:
				continue
			var row := h / map.width
			if d == 1 and row == 0:
				links[h].append(at + Vector2(0, -80))
			elif d == 5 and row == map.height - 1:
				links[h].append(at + Vector2(0, 200))
			elif letters[0] == "=" and (d == 0 or d == 3):
				links[h].append(at + Vector2(600 if d == 0 else -600, 0))
	var lines: Array[PackedVector2Array] = []
	for h: int in links:
		var at := centre(h, map.width)
		var ends: Array[Vector2] = links[h]
		if ends.size() == 2:
			var line := PackedVector2Array()
			for i in 9:
				var t := i / 8.0
				line.append(ends[0].lerp(at, t).lerp(at.lerp(ends[1], t), t))
			lines.append(line)
		else:
			for e in ends:
				lines.append(PackedVector2Array([e, at]))
	return lines
