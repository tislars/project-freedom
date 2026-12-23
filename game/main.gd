extends Control
## The start screen, and the way in and out of a battle.

const HELP := [
	["Plan in secret", "Give orders to your units. The enemy has already made its plan. Then both happen at once, in six beats."],
	["Go around", "Fire from the front pins a unit. Only fire from the side or rear, or mortar shells, breaks it. The arc shows where a unit faces."],
	["Pin, then storm", "A pinned unit can't move. Drag your unit onto it to storm it. Never storm an enemy that isn't pinned."],
	["Tap to ask", "Tap a unit to see who it is good against, and what the forecast says will happen to it."],
]

const ORDER: Array[String] = ["millbrook", "halden", "kestrel", "orrin"]

var _screen: Control
var _weather: String = ""  ## The conditions to play in, "" for a surprise.
var _choices: Dictionary = {}
var _pictures: Dictionary = {}  ## Map id to the frame around its picture.
var _maps: Dictionary = {}  ## Map id to BattleMap, kept because working one out takes a moment.
var _painting: int = 0


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(Color("4d4f36"))
	get_tree().set_auto_accept_quit(true)
	home()


func _swap(to: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = to
	add_child(to)


func open(id: String, seed_value: int, saved: Dictionary = {}) -> void:
	var b := BattleScreen.new()
	_swap(b)
	b.closed.connect(home)
	b.again.connect(func(map_id: String, s: int) -> void: open(map_id, s))
	b.start(id, seed_value, saved)


func home() -> void:
	_pictures = {}
	var all := Control.new()
	var table := ColorRect.new()
	table.material = Ground._shader("table", {"noise": Ground.noise})
	table.set_anchors_preset(PRESET_FULL_RECT)
	table.resized.connect(func() -> void: (table.material as ShaderMaterial).set_shader_parameter("area", table.size))
	all.add_child(table)
	var page := MarginContainer.new()
	all.add_child(page)
	page.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 48)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(v)
	v.add_child(Look.label("Project Freedom", 58, Look.title, Color("f1ead6")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	for id: String in ORDER:
		row.add_child(_card(id))
	var sky := HBoxContainer.new()
	sky.add_theme_constant_override("separation", 8)
	sky.add_child(Look.label("Conditions  ", 24, Look.title, Color("f1ead6")))
	for id: String in [""] + Conditions.all.map(func(c: Conditions) -> String: return c.id):
		var b := Look.button("Surprise me" if id == "" else Conditions.named(id).name, 22)
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_choices[id] = b
		b.pressed.connect(_choose.bind(id))
		sky.add_child(b)
	v.add_child(sky)
	var saved := BattleScreen.saved_game()
	if not saved.is_empty():
		var c := Look.button("Continue %s, turn %d" % [Battle.load_data(saved.map).name, saved.turns.size() + 1], 26)
		c.custom_minimum_size.y = 72
		Look.paint(c, true)
		c.pressed.connect(func() -> void: open(saved.map, int(saved.seed), saved))
		v.add_child(c)
	elif BattleScreen.outdated_save():
		v.add_child(Look.label("The rules have changed since your last battle, so it can't be continued. Please start a new one.", 22, Look.plain, Color("f1ead6")))
	var help := HBoxContainer.new()
	help.add_theme_constant_override("separation", 30)
	v.add_child(help)
	for h: Array in HELP:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_child(Look.label(h[0], 25, Look.title, Color("f1ead6")))
		var t := Look.label(h[1], 20, Look.plain, Color("ddd6bf"))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(t)
		help.add_child(col)
	_swap(all)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_choose(_weather)


func _choose(id: String) -> void:
	_weather = id
	for key: String in _choices:
		Look.paint(_choices[key], key == id)
		if key != id:
			_choices[key].add_theme_color_override("font_color", Color("f1ead6"))
	_paint_maps()


## Paints the maps in the chosen conditions, one per frame so the screen keeps responding.
func _paint_maps() -> void:
	_painting += 1
	var job := _painting
	for id: String in ORDER:
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if job != _painting or not _pictures.has(id) or not is_instance_valid(_pictures[id]):
			return
		var frame: Control = _pictures[id]
		var d := Battle.load_data(id)
		if not _maps.has(id):
			_maps[id] = BattleMap.new(d.rows)
		var can := Battle.choices(d)
		var ground := Ground.new()
		ground.map = _maps[id]
		ground.landmark = d.landmark
		ground.look = Conditions.named(_weather if _weather in can else can[0]).look
		ground.mouse_filter = MOUSE_FILTER_IGNORE
		var wide: float = ground.map.width * Ground.W
		var zoom := frame.size.x / wide
		ground.scale = Vector2.ONE * zoom
		for old in frame.get_children():
			old.queue_free()
		frame.add_child(ground)
		ground.build(Vector2(wide, 0), zoom * get_window().size.y / 1068.0)


## A seed for this map with the chosen conditions. A map without them uses its own.
func _seed(id: String) -> int:
	var can := Battle.choices(Battle.load_data(id))
	var at := can.find(_weather)
	return (at if at >= 0 else randi() % can.size()) * 100 + randi() % 100


func _card(id: String) -> Control:
	var d := Battle.load_data(id)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 16))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	# The picture is a way in too.
	var picture := Button.new()
	picture.focus_mode = Control.FOCUS_NONE
	picture.clip_contents = true
	picture.custom_minimum_size.y = 221
	for state: String in ["normal", "hover", "pressed"]:
		picture.add_theme_stylebox_override(state, Look.box(Color("6d6a4c")))
	picture.pressed.connect(func() -> void: open(id, _seed(id)))
	v.add_child(picture)
	_pictures[id] = picture
	v.add_child(Look.label(d.name, 34, Look.title))
	var t := Look.label("%s Your force: %d units." % [d.brief, (d.player[0] as Array).size()], 22)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.y = 118
	t.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(t)
	var b := Look.button("Play", 26)
	b.custom_minimum_size.y = 64
	Look.paint(b, true)
	b.pressed.connect(func() -> void: open(id, _seed(id)))
	v.add_child(b)
	return p
