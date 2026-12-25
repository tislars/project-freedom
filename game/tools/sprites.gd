extends SceneTree
## Builds the units as 3D models and saves pictures of them for the game: view/miniatures.png, and crews and empty
## guns, which no longer fit in there, in view/miniatures_guns.png. With the place
## of every picture in data/miniatures.json. Not in the app. "-- --sheet" saves a quick look to out/ instead.

const SIZE := 328  ## Pixels of the whole view, before the empty edges are cut off.
const VIEW := 5.6  ## The same in the measure of the models. The base of a unit is 3.64 wide.
const SHARPER := 2
const TILT := deg_to_rad(54)  ## How far the camera looks down.
const WIDTH := 4096
const GAP := 6  ## Keeps the smaller versions of the atlas from mixing neighbours.
const SHADE := 0.5
const OUTLINE := 3  ## Pixels, just under one on the map: a dark edge keeps the figures apart from any ground.
const POSES: Array[String] = ["stand", "move", "fire", "pinned"]
const SIDES: Array[Dictionary] = [
	{"coat": "6d8596", "trousers": "566870", "helmet": "4d6270", "armour": "687b82", "dark": "4f6066"},
	{"coat": "8a6d48", "trousers": "75624a", "helmet": "6f5639", "armour": "87774f", "dark": "695c3e"},
	{"coat": "6f6d62", "trousers": "6f6d62", "helmet": "6f6d62", "armour": "6f6d62", "dark": "57554c"},
]
const NOBODY := 2  ## The colours of an empty gun.

## Joints of a man looking east: hip, chest, eyes, then knee and foot left and right, and the rifle or the hands.
const MEN := {
	"stand": {"h": [0, .95, 0], "c": [.03, 1.42, 0], "e": [.09, 1.72, 0], "l": [[.06, .5, -.16], [.05, .06, -.2]], "r": [[.02, .5, .16], [-.06, .06, .2]], "gun": [[.26, .82, .3], [.36, 1.78, -.26]]},
	"bare": {"h": [0, .95, 0], "c": [.05, 1.42, 0], "e": [.12, 1.7, 0], "l": [[.06, .5, -.16], [.05, .06, -.2]], "r": [[.02, .5, .16], [-.06, .06, .2]], "hands": [[.12, .82, -.36], [.12, .82, .36]]},
	"walk": {"h": [0, .95, 0], "c": [.2, 1.4, 0], "e": [.32, 1.68, 0], "l": [[.34, .52, -.13], [.42, .06, -.14]], "r": [[-.06, .5, .13], [-.46, .16, .14]], "gun": [[-.02, 1.08, .24], [1.12, 1.3, -.1]]},
	"haul": {"h": [0, .95, 0], "c": [.2, 1.4, 0], "e": [.32, 1.68, 0], "l": [[.34, .52, -.13], [.42, .06, -.14]], "r": [[-.06, .5, .13], [-.46, .16, .14]], "hands": [[.4, .98, -.24], [.4, .98, .24]]},
	"lift": {"h": [0, .95, 0], "c": [.16, 1.4, 0], "e": [.26, 1.66, 0], "l": [[.34, .52, -.13], [.42, .06, -.14]], "r": [[-.06, .5, .13], [-.46, .16, .14]], "hands": [[.3, 1.72, -.3], [.3, 1.72, .3]]},
	"push": {"h": [-.1, .85, 0], "c": [.32, 1.2, 0], "e": [.5, 1.44, 0], "l": [[.2, .48, -.13], [.12, .06, -.14]], "r": [[-.36, .48, .13], [-.8, .14, .14]], "hands": [[.8, .98, -.2], [.8, .98, .2]]},
	"aim": {"h": [-.12, .56, 0], "c": [.02, 1.02, 0], "e": [.14, 1.3, 0], "l": [[.38, .52, -.15], [.36, .05, -.15]], "r": [[-.02, .1, .16], [-.52, .08, .16]], "gun": [[-.02, 1.12, .17], [1.16, 1.17, .03]]},
	"serve": {"h": [-.12, .56, 0], "c": [.06, 1, 0], "e": [.2, 1.26, 0], "l": [[.36, .5, -.15], [.36, .05, -.15]], "r": [[-.02, .1, .16], [-.52, .08, .16]], "hands": [[.62, .86, -.1], [.6, .92, .12]]},
	"duck": {"h": [-.16, .52, 0], "c": [.12, .88, 0], "e": [.32, 1.02, 0], "l": [[.38, .5, -.15], [.34, .05, -.15]], "r": [[-.02, .1, .16], [-.52, .08, .16]], "hands": [[.34, 1.08, -.2], [.34, 1.08, .2]]},
	"prone": {"h": [-.62, .17, 0], "c": [-.1, .3, 0], "e": [.17, .4, 0], "l": [[-1.05, .1, -.16], [-1.48, .09, -.27]], "r": [[-1.05, .1, .16], [-1.48, .09, .27]], "gun": [[.1, .24, .2], [1.2, .28, .06]]},
	"cower": {"h": [-.62, .17, 0], "c": [-.1, .26, 0], "e": [.17, .28, 0], "l": [[-1.05, .1, -.16], [-1.48, .09, -.27]], "r": [[-1.05, .1, .16], [-1.48, .09, .27]], "hands": [[.2, .42, -.16], [.2, .42, .16]]},
	"sit": {"h": [-.1, .78, 0], "c": [.02, 1.24, 0], "e": [.1, 1.52, 0], "l": [[.38, .72, -.2], [.3, .32, -.22]], "r": [[.38, .72, .2], [.3, .32, .22]], "hands": [[.6, 1.06, -.24], [.6, 1.06, .24]]},
	"crouch": {"h": [-.2, .74, 0], "c": [.2, 1.02, 0], "e": [.42, 1.12, 0], "l": [[.38, .72, -.2], [.3, .32, -.22]], "r": [[.38, .72, .2], [.3, .32, .22]], "hands": [[.62, 1.0, -.24], [.62, 1.0, .24]]},
	"hatch": {"h": [0, .2, 0], "c": [0, .62, 0], "e": [.06, .92, 0], "hands": [[.3, .5, -.22], [.3, .5, .22]]},
}

var _steel := _paint(Color("40434a"), 0.45, 0.35)
var _black := _paint(Color("26241f"), 0.95)
var _wood := _paint(Color("8a5f38"), 0.7)
var _plank := _paint(Color("b08a55"), 0.9)
var _skin := _paint(Color("c69a78"), 0.8)
var _leather := _paint(Color("4d3c2a"), 0.8)
var _rubber := _paint(Color("282623"), 0.95)
var _coat: StandardMaterial3D
var _trousers: StandardMaterial3D
var _helmet: StandardMaterial3D
var _armour: StandardMaterial3D
var _dark: StandardMaterial3D

var _view: SubViewport
var _floor: MeshInstance3D
var _fill: Array[Light3D] = []
var _world: Environment


func _initialize() -> void:
	_studio()
	_run()


func _run() -> void:
	var sheet := "--sheet" in OS.get_cmdline_user_args()
	var shots: Array[Dictionary] = []
	for t in UnitType.all.size():
		for side in 2:
			for pose in POSES.size():
				for facing in [0, 1, 3] if sheet else range(6):
					if sheet and facing != [0, 3][side]  and not (side == 0 and facing == 1):
						continue
					shots.append(await _shot("%s-%d-%s-%d" % [UnitType.all[t].id, side, POSES[pose], facing], UnitType.all[t].id, POSES[pose], side, facing, t == UnitType.CREW))
	for t in UnitType.all:
		if t.gun:
			for facing in 6:
				shots.append(await _shot("%s-empty-%d" % [t.id, facing], t.id, "empty", NOBODY, facing, true))
	if sheet:
		var wide := Image.create_empty(SIZE * 12, SIZE * ceili(shots.size() / 12.0), false, Image.FORMAT_RGBA8)
		wide.fill(Color("a39a78"))
		for i in shots.size():
			wide.blend_rect(shots[i].image, Rect2i(Vector2i.ZERO, shots[i].used.size), Vector2i(i % 12, i / 12) * SIZE + shots[i].used.position)
		wide.save_png("res://../out/sprites-sheet.png")
	else:
		var places := _pack(shots.filter(func(s: Dictionary) -> bool: return not s.more), WIDTH, "miniatures")
		var more := _pack(shots.filter(func(s: Dictionary) -> bool: return s.more), WIDTH / 2, "miniatures_guns")
		var f := FileAccess.open("res://data/miniatures.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"size": SIZE, "view": VIEW, "drop": 0.45 * cos(TILT) * SIZE / VIEW, "places": places, "more": more}, "", false).replace("],", "],\n") + "\n")
	quit()


func _shot(key: String, type: String, pose: String, side: int, facing: int, more: bool) -> Dictionary:
	var whole := await _shoot(_build(type, pose, side, facing))
	var used := whole.get_used_rect()
	return {"key": key, "image": whole.get_region(used), "used": used, "more": more}


## Saves these pictures together in one, and returns where each of them is.
func _pack(shots: Array[Dictionary], width: int, file: String) -> Dictionary:
	var order := shots.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.used.size.y > b.used.size.y if a.used.size.y != b.used.size.y else a.key < b.key)
	var x := GAP
	var y := GAP
	var tall := 0
	for s: Dictionary in order:
		if x + s.used.size.x + GAP > width:
			x = GAP
			y += tall + GAP
			tall = 0
		s.at = Vector2i(x, y)
		x += s.used.size.x + GAP
		tall = maxi(tall, s.used.size.y)
	var atlas := Image.create_empty(width, y + tall + GAP, false, Image.FORMAT_RGBA8)
	var places := {}
	for s in shots:
		atlas.blit_rect(s.image, Rect2i(Vector2i.ZERO, s.used.size), s.at)
		places[s.key] = [s.at.x, s.at.y, s.used.size.x, s.used.size.y, s.used.position.x, s.used.position.y]
	print("%s %s, %d pictures" % [file, atlas.get_size(), shots.size()])
	atlas.save_png("res://view/%s.png" % file)
	return places


# --- The studio ---


func _studio() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i.ONE * SIZE * SHARPER
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.positional_shadow_atlas_size = 2048
	RenderingServer.directional_shadow_atlas_set_size(4096, false)
	root.add_child(_view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW
	camera.far = 30  # The shadows are spread over this distance.
	_view.add_child(camera)
	camera.look_at_from_position(Vector3(0, 12 * sin(TILT) + 0.45, 12 * cos(TILT)), Vector3(0, 0.45, 0))
	_world = Environment.new()
	_world.background_mode = Environment.BG_CLEAR_COLOR
	_world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_world.ambient_light_color = Color("cfcdc4")
	_world.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	camera.environment = _world
	# From the same side as the sun over the map (sun_angle 218), but higher: shorter shadows stay on the base.
	var sun := DirectionalLight3D.new()
	_view.add_child(sun)
	sun.look_at_from_position(Vector3(-0.79, 1.9, -0.62) * 5, Vector3.ZERO)
	sun.light_color = Color("ffeccb")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_blur = 0.6
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 24
	var fill := DirectionalLight3D.new()
	_view.add_child(fill)
	fill.look_at_from_position(Vector3(3, 5, 8), Vector3.ZERO)
	fill.light_color = Color("dfe6ee")
	fill.light_energy = 0.3
	_fill = [fill]
	_floor = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	_floor.mesh = plane
	_floor.material_override = _paint(Color.WHITE, 1.0)
	_view.add_child(_floor)


## Two pictures: the model alone, and only its shadow on a white floor. Together they fit on any ground.
func _shoot(model: Node3D) -> Image:
	_view.add_child(model)
	_floor.hide()
	_fill[0].show()
	_world.ambient_light_energy = 0.5
	var own := await _picture()
	_floor.show()
	_fill[0].hide()
	_world.ambient_light_energy = 0.0
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var shade := await _picture()
	model.free()
	var lit := shade.get_pixel(shade.get_width() - 2, shade.get_height() - 2).r
	var whole := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var edge := whole.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			# A lit floor is not perfectly even, so a little less light is not a shadow yet.
			whole.set_pixel(x, y, Color(0, 0, 0, SHADE * clampf(1.08 - 1.16 * shade.get_pixel(x, y).r / lit, 0.0, 1.0)))
			edge.set_pixel(x, y, Color(0.05, 0.05, 0.045, own.get_pixel(x, y).a * 0.2))
	var all := Rect2i(0, 0, SIZE, SIZE)
	for i in 8:
		whole.blend_rect(edge, all, Vector2i((Vector2.from_angle(i * TAU / 8) * OUTLINE).round()))
	whole.blend_rect(own, all, Vector2i.ZERO)
	return whole


func _picture() -> Image:
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := _view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return image


# --- Parts ---


func _paint(colour: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	return m


func _add(to: Node3D, mesh: Mesh, paint: Material, at: Vector3, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = paint
	o.position = at
	o.rotation = turn
	to.add_child(o)
	return o


func _box(to: Node3D, size: Vector3, paint: Material, at: Vector3, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(to, m, paint, at, turn)


func _ball(to: Node3D, r: float, paint: Material, at: Vector3, half: bool = false) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r if half else r * 2
	m.is_hemisphere = half
	return _add(to, m, paint, at)


func _drum(to: Node3D, top: float, bottom: float, height: float, paint: Material, at: Vector3, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 24
	return _add(to, m, paint, at, turn)


func _wheel(to: Node3D, r: float, wide: float, at: Vector3) -> void:
	var m := TorusMesh.new()
	m.inner_radius = r - wide
	m.outer_radius = r + wide * 0.6
	_add(to, m, _rubber, at, Vector3(PI / 2, 0, 0))
	_drum(to, 0.09, 0.09, 0.14, _steel, at, Vector3(PI / 2, 0, 0))
	for i in 4:
		var v := Vector3(cos(i * PI / 4), sin(i * PI / 4), 0) * (r - wide / 2)
		_limb(to, at + v, at - v, 0.022, 0.022, _steel)


func _limb(to: Node3D, a: Vector3, b: Vector3, r1: float, r2: float, paint: Material) -> MeshInstance3D:
	var o := _drum(to, r2, r1, a.distance_to(b), paint, (a + b) / 2)
	o.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	_ball(to, r1, paint, a)
	_ball(to, r2, paint, b)
	return o


## A flat shape with a thickness, standing up along the x axis. z is its middle.
func _slab(to: Node3D, shape: PackedVector2Array, thick: float, paint: Material, z: float) -> MeshInstance3D:
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_smooth_group(-1)
	var put := func(p: Vector2, depth: float) -> void: s.add_vertex(Vector3(p.x, p.y, depth))
	var ends := Geometry2D.triangulate_polygon(shape)
	for i in range(0, ends.size(), 3):
		var t := [shape[ends[i]], shape[ends[i + 1]], shape[ends[i + 2]]]
		if (t[1] - t[0]).cross(t[2] - t[0]) < 0:
			t.reverse()
		for k in 3:
			put.call(t[2 - k], thick / 2)
		for k in 3:
			put.call(t[k], -thick / 2)
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		for q: Array in [[a, 1], [b, -1], [b, 1], [a, 1], [a, -1], [b, -1]]:
			put.call(q[0], q[1] * thick / 2)
	s.generate_normals()
	return _add(to, s.commit(), paint, Vector3(0, 0, z))


static func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


func _man(to: Node3D, pose: String, x: float, z: float, turn: float = 0.0, y: float = 0.0) -> Node3D:
	var g := Node3D.new()
	to.add_child(g)
	g.position = Vector3(x, y, z)
	g.rotation.y = turn
	var p: Dictionary = MEN[pose]
	var hip := _v(p.h)
	var chest := _v(p.c)
	var eyes := _v(p.e)
	for leg: Array in [["l", -1], ["r", 1]]:
		if not p.has(leg[0]):
			continue
		var knee := _v(p[leg[0]][0])
		var foot := _v(p[leg[0]][1])
		_limb(g, hip + Vector3(0, 0, leg[1] * 0.1), knee, 0.13, 0.1, _trousers)
		_limb(g, knee, foot, 0.1, 0.075, _leather)
		_box(g, Vector3(0.28, 0.11, 0.13), _leather, Vector3(foot.x + 0.06, maxf(0.055, foot.y - 0.02), foot.z))
	_limb(g, hip, chest, 0.18, 0.21, _coat).scale.z = 1.15
	var lying := pose in ["prone", "cower"]
	var back := chest.lerp(hip, 0.35)
	_box(g, Vector3(0.18, 0.34, 0.34), _leather, back + (Vector3(-0.05, 0.22, 0) if lying else Vector3(-0.25, 0, 0)), Vector3(0, 0, 1.4 if lying else -0.25))
	_ball(g, 0.13, _skin, eyes)
	_ball(g, 0.185, _helmet, eyes + Vector3(-0.01, 0.03, 0), true)
	_drum(g, 0.185, 0.25, 0.05, _helmet, eyes + Vector3(-0.01, 0.02, 0))
	var hands: Array = p.get("hands", [])
	if p.has("gun"):
		var a := _v(p.gun[0])
		var b := _v(p.gun[1])
		_limb(g, a, a.lerp(b, 0.58), 0.055, 0.042, _wood)
		_limb(g, a.lerp(b, 0.45), b, 0.032, 0.026, _steel)
		hands = [a.lerp(b, 0.52), a.lerp(b, 0.24)]
	for i in 2:
		var s := i * 2 - 1
		var shoulder := chest + Vector3(0, -0.02, s * 0.23)
		var hand: Vector3 = hands[i] if hands[i] is Vector3 else _v(hands[i])
		var elbow := (shoulder + hand) / 2 + Vector3(-0.08, -0.15, s * 0.1)
		elbow.y = maxf(0.1, elbow.y)
		_limb(g, shoulder, elbow, 0.095, 0.078, _coat)
		_limb(g, elbow, hand, 0.078, 0.055, _coat)
		_ball(g, 0.06, _skin, hand)
	return g


# --- Units ---


func _build(type: String, pose: String, side: int, facing: int) -> Node3D:
	var c := SIDES[side]
	_coat = _paint(Color(c.coat), 0.85)
	_trousers = _paint(Color(c.trousers), 0.85)
	_helmet = _paint(Color(c.helmet), 0.5, 0.15)
	_armour = _paint(Color(c.armour), 0.7, 0.1)
	_dark = _paint(Color(c.dark), 0.75, 0.1)
	var g := Node3D.new()
	call("_" + type, g, pose)
	g.rotation.y = facing * PI / 3
	return g


func _rifles(g: Node3D, pose: String) -> void:
	match pose:
		"stand":
			_man(g, "stand", 0.32, -0.25, 0.1)
			_man(g, "stand", -0.3, 0.55, -0.1)
		"move":
			_man(g, "walk", 0.22, -0.45, 0.05)
			_man(g, "walk", -0.3, 0.45, -0.08)
		"fire":
			_man(g, "aim", 0.1, -0.45)
			_man(g, "aim", -0.35, 0.45)
		"pinned":
			_man(g, "prone", 0.5, -0.42, 0.1)
			_man(g, "cower", 0.4, 0.42, -0.1)
	g.scale = Vector3.ONE * 1.5


func _mg(g: Node3D, pose: String) -> void:
	var gun := Node3D.new()
	g.add_child(gun)
	var kick := -0.08 if pose == "fire" else 0.0
	_limb(gun, Vector3(kick, 0.5, 0), Vector3(1.05 + kick, 0.56, 0), 0.1, 0.085, _steel)
	_limb(gun, Vector3(1 + kick, 0.557, 0), Vector3(1.35 + kick, 0.575, 0), 0.035, 0.035, _steel)
	_box(gun, Vector3(0.5, 0.2, 0.16), _steel, Vector3(-0.1 + kick, 0.5, 0))
	if pose == "move":
		# Two men carry it between them.
		gun.position = Vector3(-0.55, 0.45, 0)
		gun.scale = Vector3.ONE * 1.1
		_box(gun, Vector3(0.7, 0.07, 0.6), _black, Vector3(0.3, 0.4, 0))
		_man(g, "haul", 0.75, 0.0)
		_man(g, "haul", -1.2, 0.0)
	else:
		for foot: Vector3 in [Vector3(0.62, 0.03, -0.4), Vector3(0.62, 0.03, 0.4), Vector3(-0.42, 0.03, 0)]:
			_limb(gun, Vector3(0.1, 0.42, 0), foot, 0.04, 0.035, _steel)
		_box(gun, Vector3(0.34, 0.26, 0.2), _dark, Vector3(0.1, 0.14, -0.6))
		gun.position.x = 0.25
		gun.scale = Vector3.ONE * 1.15
		if pose != "empty":
			_man(g, "cower" if pose == "pinned" else "serve", 0.1 if pose == "pinned" else -0.62, 0.42 if pose == "pinned" else 0.06)
		if pose == "fire":
			_man(g, "duck", -0.35, -0.75, 0.3)
	g.scale = Vector3.ONE * 1.42


func _mortar(g: Node3D, pose: String) -> void:
	if pose == "move":
		_limb(g, Vector3(-0.95, 1.52, 0.18), Vector3(0.75, 1.62, 0.18), 0.13, 0.12, _steel)
		_man(g, "lift", 0.45, 0.0)
		var second := _man(g, "haul", -0.85, 0.0)
		_drum(second, 0.33, 0.35, 0.09, _steel, Vector3(-0.32, 1.15, 0), Vector3(0, 0, 1.35))
	else:
		var drop := -0.12 if pose == "fire" else 0.0
		_limb(g, Vector3(0, 0.1, 0), Vector3(0.62, 1.22 + drop, 0), 0.13, 0.12, _steel)
		_drum(g, 0.32, 0.35, 0.08, _steel, Vector3(-0.04, 0.05, 0))
		for z: float in [-0.38, 0.38]:
			_limb(g, Vector3(0.42, 0.86 + drop, 0), Vector3(0.9, 0.03, z), 0.042, 0.038, _steel)
		for z: float in [0.0, 0.17, 0.34]:
			_limb(g, Vector3(-0.75, 0.09, z - 0.85), Vector3(-0.4, 0.09, z - 0.85), 0.07, 0.05, _dark)
		match pose:
			"stand": _man(g, "serve", -0.62, 0.42, 0.3)
			"fire":
				_man(g, "duck", -0.6, 0.5, 0.3)
				_man(g, "duck", -0.75, -0.4, -0.2)
			"pinned": _man(g, "cower", 0.25, 0.62, 0.1)
	g.scale = Vector3.ONE * 1.4


func _scouts(g: Node3D, pose: String) -> void:
	for at: Vector3 in [Vector3(0.85, 0.36, 0.35), Vector3(-0.75, 0.36, 0.35), Vector3(-0.3, 0.36, -0.78)]:
		_wheel(g, 0.31, 0.085, at)
	var tank := _ball(g, 0.24, _armour, Vector3(0.2, 0.88, 0.35))
	tank.scale = Vector3(1.5, 0.75, 0.8)
	_box(g, Vector3(0.5, 0.35, 0.26), _steel, Vector3(0.08, 0.48, 0.35))
	_box(g, Vector3(0.45, 0.1, 0.3), _leather, Vector3(-0.35, 0.85, 0.35))
	_limb(g, Vector3(0.85, 0.36, 0.35), Vector3(0.6, 1.08, 0.35), 0.045, 0.045, _steel)
	_limb(g, Vector3(0.55, 1.1, 0.05), Vector3(0.55, 1.1, 0.65), 0.035, 0.035, _steel)
	_limb(g, Vector3(-0.75, 0.36, 0.35), Vector3(0.3, 0.6, 0.35), 0.045, 0.045, _armour)
	_ball(g, 0.13, _paint(Color("e6dfc2"), 0.3), Vector3(0.78, 1.0, 0.35))
	var car := CapsuleMesh.new()
	car.radius = 0.34
	car.height = 1.6
	_add(g, car, _armour, Vector3(0.1, 0.52, -0.38), Vector3(0, 0, PI / 2)).scale = Vector3(0.85, 1, 0.85)
	_box(g, Vector3(0.55, 0.16, 0.42), _black, Vector3(-0.12, 0.79, -0.38))
	match pose:
		"pinned":
			_man(g, "cower", 0.35, 1.0, 0.1)
			_man(g, "crouch", -0.25, -0.38, 0, -0.42)
		"move":
			_man(g, "crouch", -0.25, 0.35, 0, 0.1)
			_man(g, "sit", -0.2, -0.38, 0, -0.22)
		_:
			_man(g, "sit", -0.25, 0.35, 0, 0.1)
			_man(g, "crouch" if pose == "fire" else "sit", -0.2, -0.38, 0, -0.22)
	_limb(g, Vector3(0.2, 1, -0.38), Vector3(1.1, 1.02, -0.38), 0.05, 0.035, _steel)
	g.scale = Vector3.ONE * 1.32


## Two men without weapons, with a box of what they saved.
func _crew(g: Node3D, pose: String) -> void:
	var box := func(at: Vector3) -> void:
		_box(g, Vector3(0.6, 0.34, 0.36), _dark, at)
		_box(g, Vector3(0.64, 0.05, 0.4), _wood, at + Vector3(0, 0.18, 0))
	match pose:
		"stand":
			_man(g, "bare", 0.3, -0.5, 0.1)
			_man(g, "bare", -0.45, 0.35, -0.1)
			box.call(Vector3(0.5, 0.17, 0.55))
		"move":
			_man(g, "haul", 0.55, 0.0)
			_man(g, "haul", -0.95, 0.0)
			box.call(Vector3(0.25, 0.85, 0))
		"fire":
			_man(g, "serve", 0.0, -0.45)
			_man(g, "duck", -0.4, 0.45)
			box.call(Vector3(0.75, 0.17, 0.4))
		"pinned":
			_man(g, "cower", 0.5, -0.42, 0.1)
			_man(g, "cower", 0.3, 0.42, -0.1)
	g.scale = Vector3.ONE * 1.5


func _tank(g: Node3D, pose: String) -> void:
	var k := Node3D.new()
	g.add_child(k)
	for s: int in [-1, 1]:
		var z := s * 1.08
		var track := PackedVector2Array()
		for i in 9:
			track.append(Vector2(-1.9, 0.62) + Vector2.from_angle(PI / 2 + i * PI * 0.82 / 8) * 0.36)
		track.append_array([Vector2(-1.5, 0.0), Vector2(1.45, 0.0)])
		for i in 9:
			track.append(Vector2(1.9, 0.68) + Vector2.from_angle(-PI * 0.32 + i * PI * 0.82 / 8) * 0.34)
		_slab(k, track, 0.5, _rubber, z)
		for i in 6:
			_drum(k, 0.235, 0.235, 0.1, _dark, Vector3(-1.35 + i * 0.54, 0.3, z + s * 0.27), Vector3(PI / 2, 0, 0))
			_drum(k, 0.08, 0.08, 0.14, _steel, Vector3(-1.35 + i * 0.54, 0.3, z + s * 0.28), Vector3(PI / 2, 0, 0))
		for x: float in [-1.9, 1.9]:
			_drum(k, 0.24, 0.24, 0.1, _dark, Vector3(x, 0.65, z + s * 0.27), Vector3(PI / 2, 0, 0))
		for i in 20:
			_box(k, Vector3(0.09, 0.05, 0.5), _steel, Vector3(-1.85 + i * 0.195, 1.0, z))
		_box(k, Vector3(3.9, 0.07, 0.56), _armour, Vector3(-0.05, 1.1, z))
		_box(k, Vector3(0.7, 0.2, 0.36), _dark, Vector3(-1.2, 1.23, z))
	var hull := Node3D.new()
	k.add_child(hull)
	_limb(hull, Vector3(-0.3, 1.2, 1.08), Vector3(1.1, 1.2, 1.08), 0.05, 0.05, _wood)
	_box(hull, Vector3(3.7, 0.62, 1.75), _armour, Vector3(-0.05, 0.72, 0))
	_slab(hull, PackedVector2Array([Vector2(-1.9, 1), Vector2(1.85, 1), Vector2(1.05, 1.48), Vector2(-1.75, 1.42)]), 1.78, _armour, 0)
	for i in 6:
		_box(hull, Vector3(0.06, 0.06, 1.1), _black, Vector3(-1.65 + i * 0.14, 1.46, 0))
	_box(hull, Vector3(0.06, 0.2, 0.34), _black, Vector3(1.42, 1.29, -0.4), Vector3(0, 0, 0.55))
	var t := Node3D.new()
	hull.add_child(t)
	t.position = Vector3(-0.05, 1.46, 0)
	var ring := func(grow: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for v: Vector2 in [Vector2(-0.95, -0.62), Vector2(-0.7, -0.78), Vector2(0.45, -0.78), Vector2(0.92, -0.42), Vector2(0.92, 0.42), Vector2(0.45, 0.78), Vector2(-0.7, 0.78), Vector2(-0.95, 0.62)]:
			p.append(v * grow)
		return p
	for part: Array in [[1.08, 0.42, 0.25], [0.96, 0.16, 0.52]]:
		var plate := _slab(t, ring.call(part[0]), part[1], _armour, 0)
		plate.rotation.x = -PI / 2
		plate.position.y = part[2]
	_drum(t, 0.27, 0.3, 0.2, _dark, Vector3(-0.35, 0.68, 0.22))
	_drum(t, 0.22, 0.22, 0.05, _dark, Vector3(0.2, 0.62, -0.32))
	var recoil := -0.45 if pose == "fire" else 0.0
	_box(t, Vector3(0.32, 0.4, 0.6), _dark, Vector3(1, 0.33, 0))
	_limb(t, Vector3(1.1, 0.34, 0), Vector3(2.55 + recoil, 0.38, 0), 0.12, 0.095, _armour)
	_drum(t, 0.14, 0.14, 0.24, _steel, Vector3(2.55 + recoil, 0.38, 0), Vector3(0, 0, PI / 2))
	_box(t, Vector3(0.45, 0.3, 1.05), _dark, Vector3(-1.12, 0.32, 0))
	_limb(t, Vector3(-0.85, 0.6, -0.6), Vector3(-1.2, 1.9, -0.65), 0.022, 0.012, _steel)
	# The commander looks out, until it gets too hot.
	if pose in ["stand", "move"]:
		_man(t, "hatch", -0.35, 0.22, 0, 0.35).scale = Vector3.ONE * 1.25
	else:
		_drum(t, 0.24, 0.24, 0.06, _steel, Vector3(-0.35, 0.81, 0.22))
	if pose == "fire":
		hull.rotation.z = 0.05
	elif pose == "move":
		hull.rotation.z = 0.03
	elif pose == "pinned":
		t.rotation.y = 0.35
	k.scale = Vector3.ONE * 0.66  # Inside its base, so the dark rim stays whole.


func _atgun(g: Node3D, pose: String) -> void:
	var gun := Node3D.new()
	g.add_child(gun)
	var recoil := -0.35 if pose == "fire" else 0.0
	_limb(gun, Vector3(-0.35 + recoil, 0.62, 0), Vector3(1.75 + recoil, 0.68, 0), 0.085, 0.06, _steel)
	_drum(gun, 0.1, 0.1, 0.2, _steel, Vector3(1.75 + recoil, 0.68, 0), Vector3(0, 0, PI / 2))
	_box(gun, Vector3(0.4, 0.24, 0.24), _dark, Vector3(-0.3 + recoil, 0.62, 0))
	for s: int in [-1, 1]:
		# The shield is bent back at its sides.
		_box(gun, Vector3(0.07, 0.72, 0.58), _armour, Vector3(0.3, 0.72, s * 0.32), Vector3(0, s * 0.22, 0.12))
		_wheel(gun, 0.32, 0.09, Vector3(0.1, 0.36, s * 0.74))
		_limb(gun, Vector3(0, 0.34, s * 0.15), Vector3(-1.35, 0.08, s * (0.18 if pose == "move" else 0.55)), 0.06, 0.05, _dark)
	match pose:
		"stand":
			_man(g, "serve", -0.7, 0.3, 0.05)
			_man(g, "serve", -0.95, -0.55, 0.3)
		"move":
			_man(g, "push", -1.05, 0.42)
			_man(g, "push", -1.05, -0.42)
		"fire":
			_man(g, "duck", -0.65, 0.42, 0.05)
			_man(g, "duck", -0.95, -0.5, 0.3)
		"pinned":
			_man(g, "cower", -0.35, 0.36)
			_man(g, "cower", -0.45, -0.36)
	g.scale = Vector3.ONE * 1.3


func _engineers(g: Node3D, pose: String) -> void:
	# Long planks for the bridge tell them apart.
	var plank := func(at: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
		_box(g, Vector3(2.3, 0.07, 0.24), _plank, at, turn)
	match pose:
		"move":
			for i in 2:
				plank.call(Vector3(0, 1.8 + i * 0.09, i * 0.14 - 0.07))
			_man(g, "lift", 0.6, 0.0)
			_man(g, "lift", -0.75, 0.0)
		"stand":
			for i in 3:
				plank.call(Vector3(0.0, 0.06 + i * 0.08, -0.72 + i * 0.05), Vector3(0, i * 0.05 - 0.05, 0))
			var one := _man(g, "haul", 0.45, 0.1, 0.2)
			_limb(one, Vector3(0.42, 0.1, 0.1), Vector3(0.38, 1.35, 0), 0.035, 0.035, _wood)
			_box(one, Vector3(0.05, 0.34, 0.26), _steel, Vector3(0.42, 0.18, 0.1))
			_man(g, "stand", -0.5, 0.45, -0.1)
		"fire":
			for i in 3:
				plank.call(Vector3(0.0, 0.06 + i * 0.08, -0.85 + i * 0.05), Vector3(0, i * 0.05 - 0.05, 0))
			_man(g, "aim", 0.15, -0.2)
			_man(g, "aim", -0.35, 0.55)
		"pinned":
			for i in 3:
				plank.call(Vector3(0.0, 0.06 + i * 0.08, -0.85 + i * 0.05), Vector3(0, i * 0.05 - 0.05, 0))
			_man(g, "prone", 0.5, -0.2, 0.05)
			_man(g, "cower", 0.4, 0.5, -0.1)
	g.scale = Vector3.ONE * 1.45
