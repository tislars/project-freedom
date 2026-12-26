class_name Pictures
extends RefCounted
## The drawn pictures of levels and soldiers. The game carries them as WebP, a tenth of what they take on the graphics chip.
## Here they are read, and the graphics chip itself packs them as ASTC 4x4 (pictures.gdshader), see ADR-064.
## They stay until need() asks for others.

const AT_ONCE := 4  ## Pictures being read, so they aren't all unpacked in memory at the same time.

static var _all: Dictionary = {}  ## Path to texture.
static var _waiting: Array[String] = []
static var _reading: Dictionary = {}  ## Path to Reading.
static var _packs: int = -1  ## Whether this device packs well: -1 not tried yet since the start, 0 no, 1 yes.
static var _guard: PackGuard


class Reading:
	var task: int
	var picture: Image


## Has these ready when it returns, and lets go of all others.
static func need(paths: Array[String]) -> void:
	begin(paths)
	while go_on(true):
		pass


static func missing(paths: Array[String]) -> Array[String]:
	var those: Array[String] = []
	for path in paths:
		if not _all.has(path) and path not in those:
			those.append(path)
	return those


## Lets go of all others, and starts reading these. Call go_on() each frame, so the screen keeps moving. Then need() has little left to do.
static func begin(paths: Array[String]) -> void:
	for path: String in _all.keys():
		if path not in paths:
			_all.erase(path)
	_waiting.clear()
	for path in missing(paths):
		if not _reading.has(path):
			_waiting.append(path)
	for path: String in _reading.keys():
		if path not in paths:
			_finish(path)
			_all.erase(path)


## Packs the next picture that has been read. Returns false when all are there.
static func go_on(wait: bool = false) -> bool:
	while _reading.size() < AT_ONCE and not _waiting.is_empty():
		var path: String = _waiting.pop_front()
		var reading := Reading.new()
		reading.task = WorkerThreadPool.add_task(func() -> void: reading.picture = _read(path), true)
		_reading[path] = reading
	if _reading.is_empty():
		return false
	var first: String = _reading.keys()[0]
	if wait or WorkerThreadPool.is_task_completed(_reading[first].task):
		_finish(first)
	return true


static func one(path: String) -> Texture2D:
	if _reading.has(path):
		_finish(path)
	elif not _all.has(path):
		_waiting.erase(path)
		_all[path] = _texture(_read(path))
	return _all[path]


static func _finish(path: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_reading[path].task)
	_all[path] = _texture(_reading[path].picture)
	_reading.erase(path)


## Whether this device packs them. If not, they take more memory.
static func packs() -> bool:
	if _packs < 0:
		_packs = 0
		if OS.has_feature("astc"):
			_guard = PackGuard.new()
			if _guard.may_pack():
				_guard.begin()
				if _packs_well():
					_packs = 1
				else:
					_guard.went_wrong()
	return _packs == 1


## For the speed test.
static func how() -> String:
	if packs():
		return "as ASTC"
	return "NOT PACKED (%s)" % ("no ASTC here" if _guard == null else "it crashed before" if _guard.state == "crashed" else "it came back wrong")


static func _read(path: String) -> Image:
	var picture := Image.new()
	picture.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
	picture.generate_mipmaps()
	return picture


static func _texture(picture: Image) -> Texture2D:
	if packs():
		var packed := pack(picture)
		if packed:
			_guard.works()
			return ImageTexture.create_from_image(packed)
		_guard.went_wrong()
		_packs = 0
	# Without packing they take four times the memory. A computer has that, a tablet gets them at half the size.
	var size := picture.get_size()
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		picture.shrink_x2()
	var texture := ImageTexture.create_from_image(picture)
	texture.set_size_override(size)
	return texture


## Tries it on a small picture with every kind of block, and looks at what comes back.
static func _packs_well() -> bool:
	var small := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			small.set_pixel(x, y, Color8(x * 8, 255 - y * 6, 40, 255 if y < 12 else 0 if y > 27 else x * 8 if y < 20 else (x * 97) % 256))
	small.generate_mipmaps()
	var back := pack(small)
	if back == null or back.decompress() != OK:
		return false
	var wrong := 0.0
	for y in 32:
		for x in 32:
			var a := small.get_pixel(x, y)
			var b := back.get_pixel(x, y)
			wrong += absf(a.a - b.a) + a.a * (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b))
	if wrong / 1024 > 0.05:
		push_warning("This device can't pack pictures: off by %.3f" % (wrong / 1024))
		return false
	return true


## The same picture, with its smaller sizes, as ASTC 4x4. Both sides are drawn as a multiple of 4.
static func pack(picture: Image) -> Image:
	var size := picture.get_size()
	var bytes := Image.create_empty(size.x, size.y, true, Image.FORMAT_ASTC_4x4).get_data_size()
	var target := Vector2i(size.x, ceili(bytes / 4.0 / size.x))
	var source := ImageTexture.create_from_image(picture)
	var material := ShaderMaterial.new()
	material.shader = preload("res://view/mission/pictures.gdshader")
	material.set_shader_parameter("picture", source)
	material.set_shader_parameter("size", size)
	material.set_shader_parameter("wide", target.x)
	var viewport := RenderingServer.viewport_create()
	var canvas := RenderingServer.canvas_create()
	var item := RenderingServer.canvas_item_create()
	RenderingServer.viewport_set_size(viewport, target.x, target.y)
	RenderingServer.viewport_set_transparent_background(viewport, true)
	RenderingServer.viewport_set_update_mode(viewport, RenderingServer.VIEWPORT_UPDATE_ONCE)
	RenderingServer.viewport_attach_canvas(viewport, canvas)
	RenderingServer.viewport_set_active(viewport, true)
	RenderingServer.canvas_item_set_parent(item, canvas)
	RenderingServer.canvas_item_set_material(item, material.get_rid())
	RenderingServer.canvas_item_add_rect(item, Rect2(Vector2.ZERO, target), Color.WHITE)
	# Only this is drawn, not the screen as well.
	var screen := (Engine.get_main_loop() as SceneTree).root.get_viewport_rid()
	RenderingServer.viewport_set_active(screen, false)
	RenderingServer.force_draw(false)
	RenderingServer.viewport_set_active(screen, true)
	var drawn := RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(viewport))
	for rid: RID in [item, canvas, viewport]:
		RenderingServer.free_rid(rid)
	if drawn == null or drawn.get_format() != Image.FORMAT_RGBA8 or drawn.get_data_size() < bytes:
		return null
	return Image.create_from_data(size.x, size.y, true, Image.FORMAT_ASTC_4x4, drawn.get_data().slice(0, bytes))
