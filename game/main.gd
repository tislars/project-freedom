extends Control
## The start screen, and the way in and out of a battle.

const HELP := [
	["Plan in secret", "Give orders to your units. The enemy has already made its plan. Then both happen at once, in six beats."],
	["Go around", "Fire from the front pins a unit. Only fire from the side or rear, or mortar shells, breaks it. The arc shows where a unit faces."],
	["Pin, then storm", "A pinned unit can't move. Drag your unit onto it to storm it. Never storm an enemy that isn't pinned."],
	["Tap to ask", "Tap a unit to see who it is good against, and what the forecast says will happen to it."],
]

var _screen: Control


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
	var page := MarginContainer.new()
	page.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		page.add_theme_constant_override("margin_" + side, 64)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(v)
	v.add_child(Look.label("Project Freedom", 58, Look.title, Color("f1ead6")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	for id: String in ["millbrook", "halden", "kestrel"]:
		row.add_child(_card(id))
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
	_swap(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _card(id: String) -> Control:
	var d := Battle.load_data(id)
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 28))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(Look.label(d.name, 38, Look.title))
	var t := Look.label("%s Your force: %d units." % [d.brief, (d.player[0] as Array).size()], 22)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.y = 66
	v.add_child(t)
	var b := Look.button("Play", 26)
	b.custom_minimum_size.y = 64
	Look.paint(b, true)
	b.pressed.connect(func() -> void: open(id, randi() % 1000))
	v.add_child(b)
	return p
