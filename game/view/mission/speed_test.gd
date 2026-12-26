class_name SpeedTest
extends Control
## Does the tablet draw a level fast enough (#158)? The village with 14 soldiers who walk, sneak and pose, roofs that open, and the numbers on screen.
## Starts in a build with the feature `speed_test`, or with `-- --speed-test`.

signal closed

const LEVEL := "village"
const OURS: Array[String] = ["rifleman", "gunner", "scout", "engineer"]
const THEIRS: Array[String] = ["rifleman", "rifleman", "gunner", "rifleman", "gunner", "rifleman", "rifleman", "rifleman", "gunner", "rifleman"]
const POSES: Array[String] = ["stand", "aim", "shoot", "throw", "work", "crouch", "pinned", "strike", "hit", "down"]
const WINDOW := 5.0  ## Seconds that count for the slowest frame.
const ROOF_EVERY := 3.0

var view := LevelView.new()

var _level: Level = Level.named(LEVEL)
var _random := RandomNumberGenerator.new()
var _soldiers: Array[SoldierView] = []
var _rest: PackedFloat32Array = []  ## Seconds until each does something else.
var _label := Label.new()
var _recent: Array[Vector2] = []  ## When, and how long that frame took.
var _frames: int = 0
var _seconds: float = 0.0
var _most_calls: int = 0
var opening: int = 0  ## Milliseconds it took to read and pack the pictures, 0 if they were there already.
var _roof: int = -1
var _until_roof: float = ROOF_EVERY
var _max_fps: int = Engine.max_fps


static func wanted() -> bool:
	return OS.has_feature("speed_test") or "--speed-test" in OS.get_cmdline_user_args()


static func sheets() -> Array[String]:
	var files: Array[String] = []
	for kind in OURS:
		files.append(SoldierView.sheet("ours", kind, "day"))
	for kind in THEIRS:
		files.append(SoldierView.sheet("enemy", kind, "day"))
	return files


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_random.seed = 158
	add_child(view)
	view.show_level(LEVEL, sheets())
	view.on_ground.draw.connect(_draw_rings)
	for i in OURS.size():
		_add("ours", OURS[i], _level.places.start[i])
	for i in THEIRS.size():
		var hex := _random.randi_range(0, _level.count - 1)
		while not _level.can_stand(hex) or _level.column(hex) < 14:
			hex = _random.randi_range(0, _level.count - 1)
		_add("enemy", THEIRS[i], hex)
	view.look_at_ground(Vector2(3400, 2000))
	view.tapped.connect(func(ground: Vector2, _picture: Vector2) -> void: _soldiers[0].place(ground, 1))
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 16)
	bar.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(bar)
	for button: Array in [["Everything", func() -> void: view.zoom_to(0.0, 0.6)], ["Close by", func() -> void: view.zoom_to(1.1, 0.6)],
			["30 / free", func() -> void: _limit(0 if Engine.max_fps > 0 else 30)], ["Back", func() -> void: closed.emit()]]:
		var b := Button.new()
		b.text = button[0]
		b.custom_minimum_size = Vector2(130, 62)
		b.pressed.connect(button[1])
		bar.add_child(b)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("2a2724d0")
	paper.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", paper)
	panel.position = Vector2(16, 16)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(panel)
	_label.add_theme_font_size_override("font_size", 22)
	panel.add_child(_label)
	_limit(0)


func _exit_tree() -> void:
	Engine.max_fps = _max_fps


func _limit(fps: int) -> void:
	Engine.max_fps = fps
	_recent.clear()
	_frames = 0
	_seconds = 0.0


func _add(side: String, kind: String, hex: int) -> void:
	var soldier := SoldierView.new(side, kind, view.time)
	view.add_soldier(soldier)
	soldier.place(_level.centre(hex), _random.randi_range(0, 5))
	_soldiers.append(soldier)
	_rest.append(_random.randf_range(0.0, 1.5))


func _process(delta: float) -> void:
	_measure(delta)
	for i in _soldiers.size():
		if not _soldiers[i].walking():
			_rest[i] -= delta
			if _rest[i] <= 0.0:
				_next_act(i)
	_until_roof -= delta
	if _until_roof <= 0.0:
		_until_roof = ROOF_EVERY
		if _roof >= 0:
			view.open_roof(_level.houses[_roof], false)
		_roof = (_roof + 1) % _level.houses.size()
		view.open_roof(_level.houses[_roof], true)
	view.on_ground.queue_redraw()


## Two times out of three he goes somewhere, otherwise he takes a pose.
func _next_act(i: int) -> void:
	var soldier := _soldiers[i]
	_rest[i] = _random.randf_range(0.6, 2.0)
	if _random.randi_range(0, 2) == 0:
		soldier.turn(_random.randi_range(0, 5))
		soldier.take(POSES[_random.randi_range(0, POSES.size() - 1)])
		return
	var from := _level.hex_at(Vector2i(soldier.ground))
	if not _level.can_stand(from):
		from = _level.places.start[0]
	var nobody := PackedByteArray()
	nobody.resize(_level.count)
	var reach := Reach.find(_level, from, 14, 4, nobody)
	var path := PackedVector2Array()
	for hex in reach.path(reach.hexes[_random.randi_range(0, reach.hexes.size() - 1)]):
		path.append(_level.centre(hex))
	soldier.walk(path, soldier.side == "ours" and i % 2 == 0)


func _measure(delta: float) -> void:
	_frames += 1
	_seconds += delta
	_recent.append(Vector2(_seconds, delta))
	while _recent[0].x < _seconds - WINDOW:
		_recent.pop_front()
	var slowest := 0.0
	for frame in _recent:
		slowest = maxf(slowest, frame.y)
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_most_calls = maxi(_most_calls, calls)
	_label.text = "%d frames a second, %d on average over %d s%s\nslowest in 5 s: %d ms\n%d draw calls, at most %d\n%d MB of textures, zoom %.2f\nread and packed in %d ms, %s" % [
		Engine.get_frames_per_second(), roundi(_frames / _seconds), int(_seconds), ", held at 30" if Engine.max_fps == 30 else "", ceili(slowest * 1000), calls, _most_calls,
		roundi(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0), view.zoom(), opening, Pictures.how()]


## A thin ring under each of yours, on the ground.
func _draw_rings() -> void:
	for soldier in _soldiers:
		if soldier.side == "ours":
			view.on_ground.draw_set_transform(soldier.position, 0.0, Vector2(1.0, sin(LevelProjection.TILT)))
			view.on_ground.draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 40, Color("24528f"), 3.0, true)
