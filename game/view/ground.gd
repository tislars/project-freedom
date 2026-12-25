class_name Ground
extends Control
## The land. It is painted once into a picture, and a shader then lights that picture every frame: clouds,
## water, lamps and fire. Follows the season and the light of the conditions, but never changes a rule.

const W := 65.3  ## Width of a hex.
const TOP := 5.0
const SIGHT_PIXELS := 4  ## Per hex, in the picture of what the player sees.
const FLOW_CELL := 8.0  ## Field pixels per pixel of the picture of the current.
const MOST_PIXELS := 4096  ## A picture that is wider or higher doesn't fit on every graphics chip.
const LAMP_SCALE := 0.25  ## Light is soft, so its picture can be small.
const SEASONS := {
	"spring": {"a": "838d63", "b": "97966b", "c": "887a62", "hedge": "56603a", "wood": "46532f", "hill": "a39c6c", "tree": ["4d5c32", "66743f"], "top": ["7b8a4c", "90995c"]},
	"summer": {"a": "87895f", "b": "a59868", "c": "8d7d5d", "hedge": "565c38", "wood": "434d2d", "hill": "aa9f70", "tree": ["48522f", "5d6238"], "top": ["717648", "83814f"]},
	"autumn": {"a": "7f7a57", "b": "988759", "c": "74634a", "hedge": "57512f", "wood": "4b4128", "hill": "978a62", "tree": ["6a4e2a", "7d6a34"], "top": ["9c6b35", "a48a45"]},
	"winter": {"a": "8a8871", "b": "979078", "c": "777059", "hedge": "4f4f42", "wood": "4b4f47", "hill": "a19b86", "tree": ["323c35", "3f4a40"], "top": ["b9c2c8", "d5dbe0"]},
}

static var noise: ImageTexture = _noise(5, 0.02)
static var swell: ImageTexture = _noise(1, 0.03)  ## Without small bumps.
static var glow: GradientTexture2D = _glow()

var map: BattleMap
var zone: PackedInt32Array  ## Empty for a small picture, without the objective.
var places: Array = []  ## The places in the map data. Each names its landmark, one of Village.LANDMARKS.
var look: Dictionary
var houses: Array[Dictionary] = []  ## {at, angle, size, hex, roof, shape}
var lights: Array = []  ## [place, radius, colour]: what shines now, besides the windows.
var flash: float = 0.0  ## Lightning.
var fog: float = 0.0
var sight: PackedByteArray  ## Per hex, 1 where the player sees the ground. Empty: everywhere.
var _area: Rect2
var _surface: ShaderMaterial
var _picture: SubViewport
var _close: SubViewport  ## A second look at the same picture, made when the player first zooms in.
var _built: int  ## The number of frames drawn before the land was painted.
var _later: Rect2  ## The part to look closer at in the next frame.
var _lamps: Control
var _sight_hexes: PackedInt32Array  ## The hex under each pixel of the sight picture.
var _sight_picture: ImageTexture
var _sight_shown: PackedByteArray
var _sight_new: float = 1.0  ## How far the picture has changed from the last one to this one.
var _sun: Vector3
var _village: Village
var _roads: Array[PackedVector2Array] = []
var _used: Dictionary = {}  ## Cells of 16 pixels with a road, river or house on them.


static func _noise(octaves: int, frequency: float) -> ImageTexture:
	var f := FastNoiseLite.new()
	f.seed = 7
	f.frequency = frequency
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


## Paints the land. part: all that can come into view, in field pixels, so no screen has empty edges.
## sharp: picture pixels per field pixel, 0 to follow the screen.
func build(part: Rect2, sharp: float = 0.0) -> void:
	_area = part.grow_individual(40, 10, 40, 10)
	var angle := deg_to_rad(look.sun_angle)
	_sun = Vector3(cos(angle), sin(angle), 1.15).normalized()
	var colours: Dictionary = SEASONS[look.season]
	_place_houses()
	fog = look.get("fog", 0.0)

	if sharp == 0:
		sharp = clampf(get_window().size.y / 1068.0, 1.0, 2.0)
	sharp = minf(sharp, (MOST_PIXELS - 1) / maxf(_area.size.x, _area.size.y))
	var picture := _canvas(_area.size * sharp, sharp)
	var base := ColorRect.new()
	base.position = _area.position
	base.size = _area.size
	var kinds := Image.create_empty(map.width, map.height, false, Image.FORMAT_RGBA8)
	for h in map.count:
		var k := map.kinds[h]
		var around := Array(map.near.slice(h * 6, h * 6 + 6)).filter(func(n: int) -> bool: return n < 0 or map.kinds[n] == "h").size()
		kinds.set_pixel(h % map.width, h / map.width, Color(1.0 if k == "h" else 0.0, 1.0 if k == "f" else 0.0, 1.0 if k == "v" else 0.0, 0.5 + around / 12.0 if k == "h" else 0.0))
	var kind_map := ImageTexture.create_from_image(kinds)
	base.material = _shader("terrain", {
		"kinds": kind_map, "noise": noise, "cells": Vector2(map.width, map.height), "origin": _area.position, "area": _area.size,
		"sun": _sun, "field_a": Color(colours.a), "field_b": Color(colours.b), "field_c": Color(colours.c), "hedge": Color(colours.hedge), "wood": Color(colours.wood), "hill_top": Color(colours.hill),
		"snow": look.get("snow", 0.0), "wet": look.get("wet", 0.0)})
	_layer(picture).add_child(base)
	var stream := _river()
	var banks := _layer(picture)
	banks.draw.connect(_draw_banks.bind(banks, stream))
	var river := _layer(picture)
	var opaque := ShaderMaterial.new()
	opaque.shader = Shader.new()
	opaque.shader.code = "shader_type canvas_item; render_mode blend_disabled; void fragment() {}"
	river.material = opaque
	river.draw.connect(_draw_river.bind(river, stream))
	var decor := _layer(picture)
	decor.draw.connect(_draw_decor.bind(decor, colours))
	_picture = picture.get_parent()
	_picture.render_target_update_mode = SubViewport.UPDATE_ONCE
	_built = Engine.get_frames_drawn()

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
		"lamps": (lamps.get_parent() as SubViewport).get_texture(), "flow": _flow(stream), "noise": noise, "swell": swell, "origin": _area.position, "area": _area.size,
		"ambient": Color(look.ambient), "sky": Color(look.sky), "sun_glint": look.sun, "clouds": look.clouds, "wind": look.wind,
		"shadows": Color(look.shadows), "lights": Color(look.lights), "colour": look.colour, "ice": look.get("snow", 0.0)})
	shown.material = _surface
	add_child(shown)
	if zone.is_empty():
		_process(0)
		return
	_make_sight()
	var marks := Control.new()
	marks.size = _area.size
	marks.mouse_filter = MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks.bind(marks))
	add_child(marks)
	_process(0)


## Paints this part of the land again, sharp enough to fill the screen. An empty part: only the whole picture.
func look_closer(part: Rect2) -> void:
	if not part.has_area():
		_surface.set_shader_parameter("close_at", Vector2(2, 2))
		return
	# Never in one frame with the whole picture: that is a lot at once for a tablet.
	_later = part if Engine.get_frames_drawn() == _built else Rect2()
	if _later.has_area():
		return
	if _close == null:
		_close = SubViewport.new()
		_close.transparent_bg = true
		_close.disable_3d = true
		_close.gui_disable_input = true
		_close.size = get_window().size
		_close.world_2d = _picture.find_world_2d()
		add_child(_close)
		_surface.set_shader_parameter("close", _close.get_texture())
	# The picture holds the land from the corner of the area, at its own scale.
	var sharp := _picture.size.x / _area.size.x
	var more := _close.size.x / part.size.x / sharp
	_close.canvas_transform = Transform2D(0, Vector2.ONE * more, 0, -(part.position - _area.position) * sharp * more)
	_close.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Drawn before the screen in the same frame, so the place and the picture change together.
	_surface.set_shader_parameter("close_at", (part.position - _area.position) / _area.size)
	_surface.set_shader_parameter("close_size", part.size / _area.size)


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
	if _later.has_area():
		look_closer(_later)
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


## A layer needs a size: without one, Godot drops what it draws as soon as the map is scaled.
func _layer(parent: Control) -> Control:
	var c := Control.new()
	c.size = _area.size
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
			if h.roof < 2:  # Some people are asleep.
				_lamps.draw_texture_rect(glow, Rect2(h.at - Vector2(27, 27), Vector2(54, 54)), false, Color(0.95, 0.66, 0.32, 0.5))
	for l: Array in lights:
		_lamps.draw_texture_rect(glow, Rect2(l[0] - Vector2.ONE * l[1], Vector2.ONE * l[1] * 2), false, l[2])


func _place_houses() -> void:
	_village = Village.new(map)
	_roads = _curves("=bv")
	_village.settle(_roads, places)
	houses = _village.houses


func _use(line: PackedVector2Array, wide: float) -> void:
	for i in line.size() - 1:
		for s in 5:
			var p := line[i].lerp(line[i + 1], s / 4.0)
			for x in [-wide, 0.0, wide]:
				for y in [-wide, 0.0, wide]:
					_used[Vector2i(((p + Vector2(x, y)) / 16.0).floor())] = true


## The pieces of the river as one line, from north to south: the way the water flows.
func _river() -> PackedVector2Array:
	var pieces := _curves("~b")
	pieces.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return minf(a[0].y, a[-1].y) < minf(b[0].y, b[-1].y))
	var line := PackedVector2Array()
	for piece in pieces:
		if piece[0].y > piece[-1].y:
			piece.reverse()
		line.append_array(piece if line.is_empty() else piece.slice(1))
	return line


## Soft land at the waterside.
func _draw_banks(on: Control, line: PackedVector2Array) -> void:
	var bank := Color("a9b0b3") if look.get("snow", 0.0) > 0 else Color("6d6d48").darkened(0.25 * look.get("wet", 0.0))
	_ribbon(on, line, [[33.0, Color(bank, 0.0)], [18.0, Color(bank, 0.9)]])


## Alpha tells the light how deep the water is: 1 is land, 0 the middle of the river.
func _draw_river(on: Control, line: PackedVector2Array) -> void:
	var white: bool = look.get("snow", 0.0) > 0
	var bank := Color("a9b0b3") if white else Color("6d6d48").darkened(0.25 * look.get("wet", 0.0))
	var sand := Color("b4babc") if white else Color("9a9166")
	var shallow := Color("7f939a") if white else Color("66705a")
	var deep := Color("6f8790") if white else Color("34494c")
	_ribbon(on, line, [[20.0, bank], [18.5, sand], [16.8, sand.darkened(0.15)], [15.5, Color(shallow, 0.7)], [11.5, Color(shallow.lerp(deep, 0.6), 0.35)], [6.0, Color(deep, 0.05)], [0.0, Color(deep, 0.0)]])
	_use(line, 24)


## Bands of colour along both sides of a line. steps: [distance to the line, colour], from the outside in.
func _ribbon(on: Control, line: PackedVector2Array, steps: Array) -> void:
	var out := PackedVector2Array()
	var width := PackedFloat32Array()
	for i in line.size():
		out.append((line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal())
		width.append(1.0 + 0.13 * sin(i * 0.31) * sin(i * 0.173 + 1.0))
	for i in line.size() - 1:
		for k in steps.size() - 1:
			for side: float in [-1.0, 1.0]:
				var a: float = steps[k][0] * side
				var b: float = steps[k + 1][0] * side
				on.draw_primitive([line[i] + out[i] * a * width[i], line[i + 1] + out[i + 1] * a * width[i + 1], line[i + 1] + out[i + 1] * b * width[i + 1], line[i] + out[i] * b * width[i]],
					[steps[k][1], steps[k][1], steps[k + 1][1], steps[k + 1][1]], PackedVector2Array())


## For every place near the river: how far along it lies, how far from the middle, and how much a bridge
## upstream stirs the water. Ripples drawn in those numbers follow the bends.
func _flow(line: PackedVector2Array) -> ImageTexture:
	var image := Image.create_empty(ceili(_area.size.x / FLOW_CELL), ceili(_area.size.y / FLOW_CELL), false, Image.FORMAT_RGBAH)
	var best := {}
	var along := -600.0  # Around zero these numbers are the most precise.
	var piers := PackedFloat32Array()
	for i in line.size() - 1:
		var step := line[i + 1] - line[i]
		var far := step.length()
		var box := Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(40)
		var from := ((box.position - _area.position) / FLOW_CELL).floor()
		var to := ((box.end - _area.position) / FLOW_CELL).ceil()
		for y in range(maxi(0, int(from.y)), mini(image.get_height(), int(to.y))):
			for x in range(maxi(0, int(from.x)), mini(image.get_width(), int(to.x))):
				var p := _area.position + Vector2(x + 0.5, y + 0.5) * FLOW_CELL
				var t := (p - line[i]).dot(step) / (far * far)
				var off := p.distance_to(line[i] + step * clampf(t, 0, 1))
				var key := Vector2i(x, y)
				if off < best.get(key, 40.0):
					best[key] = off
					image.set_pixelv(key, Color(along + t * far, off * signf(step.cross(p - line[i])), 0.0))
		for h in map.count:
			if map.kinds[h] == "b" and centre(h, map.width).distance_to(line[i]) < 1.0:
				piers.append(along)
		along += far
	for key: Vector2i in best:
		var c := image.get_pixelv(key)
		for pier in piers:
			c.b = maxf(c.b, clampf((c.r - pier) / 16.0, 0, 1) * clampf(1.0 - (c.r - pier) / 95.0, 0, 1))
		image.set_pixelv(key, c)
	return ImageTexture.create_from_image(image)


func _draw_decor(on: Control, colours: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var white: bool = look.get("snow", 0.0) > 0
	var wet: float = look.get("wet", 0.0)
	var dirt := Color("a9a79c") if white else Color("c3b48c").lerp(Color("8d7c5c"), wet * 0.8)
	var roads := Triangles.new()
	for step: Array in [[15, Color("5f573f", 0.35)], [12.5, Color("5f573f", 0.7)], [9, dirt], [5.5, dirt.lerp(Color(look.sky), wet * 0.4)], [2, dirt.darkened(0.16)]]:
		for line in _roads:
			roads.path(line, step[0], step[1])
	roads.draw(on)
	for line in _roads:
		_use(line, 9)
	for h in map.count:
		if map.kinds[h] == "b":
			draw_bridge(on, centre(h, map.width))
	var cast := -Vector2(_sun.x, _sun.y).normalized()
	_village.draw(on, -cast, white)
	for h in houses + _village.gardens:
		for corner: Vector2 in [Vector2.ZERO, Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
			_used[Vector2i(((h.at + (h.size * corner).rotated(h.angle)) / 16.0).floor())] = true
	_draw_reeds(on, rng, white)
	var trees: Array[Array] = []
	for h in map.count:
		var forest := map.kinds[h] == "f"
		for i in (17 if forest else (1 + rng.randi() % 3 if map.kinds[h] == "." and rng.randf() < 0.3 else 0)):
			var p := centre(h, map.width) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * W * 0.58
			if not _used.has(Vector2i((p / 16.0).floor())):
				trees.append([p, rng.randf_range(7, 11) if forest else rng.randf_range(4, 6.5), rng.randf()])
	trees.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	var wood := Triangles.new()
	for t: Array in trees:
		wood.circle(t[0] + cast * t[1] * 0.75, t[1], Color(0.07, 0.08, 0.05, 0.5))
	for t: Array in trees:
		_draw_tree(wood, t[0], t[1], Color(colours.tree[0]).lerp(Color(colours.tree[1]), t[2]), Color(colours.top[0]).lerp(Color(colours.top[1]), t[2]), -cast, rng)
	wood.draw(on)


## A crown with facets, bright on the side of the sun.
func _draw_tree(on: Triangles, at: Vector2, size: float, dark: Color, bright: Color, sun: Vector2, rng: RandomNumberGenerator) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var turn := rng.randf() * TAU
	for i in 7:
		var v := Vector2.from_angle(turn + i * TAU / 7) * size
		outer.append(at + v * rng.randf_range(0.88, 1.08))
		inner.append(at + v * 0.5 + sun * size * 0.22)
	on.outline(outer, at, 1.2, dark.darkened(0.1))
	for i in 7:
		var j := (i + 1) % 7
		var lit := Vector2.from_angle(turn + (i + 0.5) * TAU / 7).dot(sun) * 0.5 + 0.5
		on.polygon([outer[i], outer[j], inner[j], inner[i]], dark.darkened(0.3 * (1 - lit)).lerp(bright, lit * lit * 0.75))
	on.polygon(inner, dark.lerp(bright, 0.75))


func _draw_reeds(on: Control, rng: RandomNumberGenerator, white: bool) -> void:
	var line := _river()
	for i in range(1, line.size() - 1):
		var out := (line[i + 1] - line[i - 1]).normalized().orthogonal()
		for side: float in [-1.0, 1.0]:
			# In clumps, with open water in between.
			if sin(i * 0.37 + side * 1.7) + sin(i * 0.11) < 0.5 or map.kinds[maxi(0, hex_at(line[i], map))] == "b":
				continue
			for n in 4:
				var p := line[i] + out * side * rng.randf_range(14, 20) + Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5))
				var green := Color("8d8a6e") if white else Color("56632f").lerp(Color("8a8a4c"), rng.randf())
				on.draw_line(p + Vector2(1.5, 1), p + Vector2(3, -2), Color(0, 0, 0, 0.25), 1.6)
				on.draw_line(p, p + Vector2(rng.randf_range(-2, 2), -rng.randf_range(4, 7)), green, 1.5, true)


static func draw_bridge(on: CanvasItem, at: Vector2, alpha: float = 1.0) -> void:
	on.draw_rect(Rect2(at.x - 27, at.y - 10, 54, 26), Color(0, 0, 0, 0.3 * alpha))
	on.draw_rect(Rect2(at.x - 27, at.y - 12, 54, 24), Color("4c4534", alpha))
	for i in 9:
		on.draw_rect(Rect2(at.x - 26.5 + i * 6, at.y - 9, 5, 18), Color("a89a78", alpha))


## What is left of a bridge: both ends, and water in between.
static func draw_wreck(on: CanvasItem, at: Vector2) -> void:
	on.draw_rect(Rect2(at.x - 17, at.y - 13, 34, 30), Color("3f5450"))
	for side: float in [-1.0, 1.0]:
		on.draw_colored_polygon(PackedVector2Array([at + Vector2(27 * side, -12), at + Vector2(12 * side, -12), at + Vector2(17 * side, -4), at + Vector2(9 * side, 3), at + Vector2(16 * side, 12), at + Vector2(27 * side, 12)]), Color("241d15"))
		for i in 2:
			on.draw_rect(Rect2(at.x + side * (23.5 - i * 6) - 2.5, at.y - 9 + i * 2, 5, 18 - i * 5), Color("8a7d61"))
	for plank: Array in [[Vector2(-7, -6), 0.7], [Vector2(3, 7), -0.5], [Vector2(6, -5), 1.3], [Vector2(-4, 12), 0.2]]:
		on.draw_line(at + plank[0], at + plank[0] + Vector2.from_angle(plank[1]) * 13, Color("241d15"), 6.0, true)
		on.draw_line(at + plank[0], at + plank[0] + Vector2.from_angle(plank[1]) * 13, Color("8a7d61"), 4.0, true)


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
			if to > h and letters.contains(map.kinds[to]) and _village.joins(h, to) and (map.kinds[h] == "v" or map.kinds[to] == "v" or not _shortcut(h, to, letters)):
				var middle := (at + centre(to, map.width)) / 2
				links[h].append(middle)
				links[to].append(middle)
			# Off the map, so rivers and roads do not stop at the edge.
			if to >= 0 or map.kinds[h] != letters[0]:
				continue
			var row := h / map.width
			if d == 1 and row == 0:
				links[h].append(at + Vector2(0, _area.position.y - 70))
			elif d == 5 and row == map.height - 1:
				links[h].append(at + Vector2(0, maxf(200, _area.end.y + 10 - at.y)))
			elif letters[0] == "=" and (d == 0 or d == 3):
				links[h].append(at + Vector2(600 if d == 0 else -600, 0))
	var lines: Array[PackedVector2Array] = []
	for h: int in links:
		var at := centre(h, map.width)
		var ends: Array[Vector2] = links[h]
		# Each road runs on into the one most opposite to it, so junctions bend instead of break.
		var done := {}
		for i in ends.size():
			var other := -1
			for j in ends.size():
				if j != i and (other < 0 or (ends[i] - at).normalized().dot((ends[j] - at).normalized()) < (ends[i] - at).normalized().dot((ends[other] - at).normalized())):
					other = j
			if done.has(Vector2i(other, i)):
				continue
			done[Vector2i(i, other)] = true
			var line := PackedVector2Array()
			for k in 9:
				var t := k / 8.0
				line.append(ends[i].lerp(at, t).lerp(at.lerp(ends[other], t), t) if other >= 0 else ends[i].lerp(at, t))
			lines.append(line)
	return lines
