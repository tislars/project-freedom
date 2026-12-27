class_name SpeedTest
extends Control
## Does the tablet draw a mission fast enough (#224)? The village with 14 soldiers who walk, sneak and pose, roofs that open, the areas on the ground, the signs and the bar, and the numbers on screen.
## It draws every frame, also what stands still, because it measures the drawing.
## Starts in a build with the feature `speed_test`, or with `-- --speed-test`.

signal closed

const LEVEL := "village"
const OURS: Array[String] = ["rifleman", "gunner", "scout", "engineer"]
const THEIRS: Array[String] = ["rifleman", "rifleman", "gunner", "rifleman", "gunner", "rifleman", "rifleman", "rifleman", "gunner", "rifleman"]
const POSES: Array[String] = ["stand", "aim", "shoot", "throw", "work", "crouch", "pinned", "strike", "hit", "down"]
const WINDOW := 5.0  ## Seconds that count for the slowest frame.
const ROOF_EVERY := 3.0

var view := LevelView.new()
var map: GroundMap  ## Red, blue and the targets, as large as they get in a mission.
var ink := GroundInk.new()
var signs := Signs.new()
var mission_bar := MissionBar.new()

var _level: Level = Level.named(LEVEL)
var _random := RandomNumberGenerator.new()
var _soldiers: Array[SoldierView] = []
var _rest: PackedFloat32Array = []  ## Seconds until each does something else.
var _label := Label.new()
var _recent: Array[Vector2] = []  ## When, and how long that frame took.
var _frames: int = 0
var _seconds: float = 0.0
var _most_calls: int = 0
var _late: int = 0
var _roof_time: float = 0.0  ## The longest that a roof took to open, in ms.
var opening: int = 0  ## Milliseconds it took to read and pack the pictures, 0 if they were there already.
var _roof: int = -1
var _until_roof: float = ROOF_EVERY
var _max_fps: int = Engine.max_fps
var _rested: bool = OS.low_processor_usage_mode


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
	Paper.set_time("day")
	OS.low_processor_usage_mode = false
	DisplayServer.screen_set_keep_on(true)
	add_child(view)
	view.show_level(LEVEL, sheets())
	map = GroundMap.new(_level, view, JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/%s.json" % LEVEL)))
	view.on_ground.add_child(map)
	view.on_ground.add_child(ink)
	var over := CanvasLayer.new()
	add_child(over)
	over.add_child(signs)
	over.add_child(mission_bar)
	signs.view = view
	signs.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mission_bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	mission_bar.offset_top = -MissionBar.HIGH
	view.moved.connect(signs.queue_redraw)
	for i in OURS.size():
		_add("ours", OURS[i], _level.places.start[i])
	for i in THEIRS.size():
		var hex := _random.randi_range(0, _level.count - 1)
		while not _level.can_stand(hex) or _level.column(hex) < 14:
			hex = _random.randi_range(0, _level.count - 1)
		_add("enemy", THEIRS[i], hex)
	_fill()
	view.look_at_ground(Vector2(3400, 2000))
	view.tapped.connect(func(ground: Vector2, _picture: Vector2) -> void: _soldiers[0].place(ground, 1))
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 16)
	bar.grow_horizontal = GROW_DIRECTION_BEGIN
	over.add_child(bar)
	for button: Array in [["Everything", func() -> void: view.zoom_to(0.0, 0.6)], ["Close by", func() -> void: view.zoom_to(1.1, 0.6)],
			["Areas", func() -> void: _show_areas(not map.visible)], ["30 / free", func() -> void: _limit(0 if Engine.max_fps > 0 else 30)], ["Back", func() -> void: closed.emit()]]:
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
	over.add_child(panel)
	_label.add_theme_font_size_override("font_size", 22)
	panel.add_child(_label)
	_limit(30)


func _exit_tree() -> void:
	Engine.max_fps = _max_fps
	OS.low_processor_usage_mode = _rested
	DisplayServer.screen_set_keep_on(false)


## What a mission shows at its busiest: where one of yours can go, all the red, and the places of an action.
func _fill() -> void:
	var nobody := PackedByteArray()
	nobody.resize(_level.count)
	var reach := Reach.find(_level, _level.places.start[0], 14, 4, nobody)
	var areas := {"dark": PackedInt32Array(), "light": PackedInt32Array(), "near": PackedInt32Array(reach.hexes.slice(0, reach.hexes.size() / 2)), "far": PackedInt32Array(reach.hexes.slice(reach.hexes.size() / 2))}
	for hex in _level.count:
		var least := 99
		for soldier in _soldiers:
			if soldier.side == "enemy":
				least = mini(least, _level.distance(hex, _level.hex_at(Vector2i(soldier.ground))))
		if least <= 6:
			areas["dark" if least <= 3 else "light"].append(hex)
	map.show_danger(areas)
	map.show_marks({"places": areas.near, "touching": areas.near.slice(0, 6)})
	for i in OURS.size():
		mission_bar.add_soldier(i, _soldiers[i], ["Harker", "Brandt", "Corin", "Marek"][i], 6)
	var actions: Array[Dictionary] = []
	for one: Array in [["shoot", "Shoot"], ["distract", "Distract"], ["rescue", "Rescue"], ["observe", "Observe"], ["takedown", "Takedown"], ["knock_out", "Knock out"]]:
		actions.append({"action": one[0], "heading": one[1], "below": "100%", "symbol": "", "pale": false, "sure": true, "chosen": one[0] == "shoot"})
	mission_bar.show_actions(actions)
	mission_bar.line = "This draws what a mission draws. Nothing here is saved."
	show_people()


## The rings under yours, and the strength above everyone.
func show_people() -> void:
	ink.rings = []
	var people: Array[Dictionary] = []
	for i in _soldiers.size():
		var ours := _soldiers[i].side == "ours"
		if ours:
			ink.rings.append({"view": _soldiers[i], "look": "ours"})
		people.append({"id": i, "view": _soldiers[i], "ours": ours, "strength": 6, "full": 6, "sure": 0, "may": 0, "hidden": ours, "mark": "" if ours else "?", "hears": false, "pinned": false, "cold": false, "talks": false, "name": "", "down": 0, "way_home": ""})
	signs.people = people
	signs.queue_redraw()
	ink.queue_redraw()


func _show_areas(on: bool) -> void:
	map.visible = on
	_limit(Engine.max_fps)


func _limit(fps: int) -> void:
	Engine.max_fps = fps
	_recent.clear()
	_frames = 0
	_seconds = 0.0
	_late = 0
	_roof_time = 0.0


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
		var began := Time.get_ticks_usec()
		view.open_roof(_level.houses[_roof], true)
		_roof_time = maxf(_roof_time, (Time.get_ticks_usec() - began) / 1000.0)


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
	_late += int(Steadiness.is_late(delta * 1000000.0))
	_recent.append(Vector2(_seconds, delta))
	while _recent[0].x < _seconds - WINDOW:
		_recent.pop_front()
	var slowest := 0.0
	for frame in _recent:
		slowest = maxf(slowest, frame.y)
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_most_calls = maxi(_most_calls, calls)
	var hertz := DisplayServer.screen_get_refresh_rate()
	_label.text = "%d frames a second, %d on average over %d s%s\n%d of %d frames late, slowest in 5 s: %d ms\n%d draw calls, at most %d, areas %s\n%d MB of textures, zoom %.2f, a roof opens in %d ms\nwindow %d x %d, screen refreshes at %s\nread and packed in %d ms, %s" % [
		Engine.get_frames_per_second(), roundi(_frames / _seconds), int(_seconds), ", held at 30" if Engine.max_fps == 30 else "", _late, _frames, ceili(slowest * 1000), calls, _most_calls, "on" if map.visible else "off",
		roundi(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0), view.zoom(), ceili(_roof_time),
		DisplayServer.window_get_size().x, DisplayServer.window_get_size().y, "%d Hz" % roundi(hertz) if is_finite(hertz) and hertz > 0.0 else "an unknown rate", opening, Pictures.how()]
