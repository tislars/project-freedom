class_name ForceScreen
extends Control
## Before a battle: choose your units, and put them where they start. The enemy does the same, unseen.

signal closed
signal chosen(force: Array)

const NAME := 24  ## Letters in the name of a favourite.

var scenario: Dictionary
var force: Array = []  ## [type, column, row] per unit.
var board: Board

var _battle: Battle  ## Only for what both sides know: the map, the conditions, the commander and the lists.
var _lens: Lens
var _area: Dictionary = {}  ## Hex to [column, row].
var _status: Label
var _about: Label  ## What the last chosen type is good for.
var _cells: Dictionary = {}  ## Type to its [minus, count, plus].
var _start: Button
var _menu: PanelContainer  ## The favourites, while they are open.
var _favourites := Favourites.new()


func start(id: String, seed_value: int, first: Array = []) -> void:
	scenario = Battle.load_data(id)
	force = first.map(func(e: Array) -> Array: return [e[0], int(e[1]), int(e[2])])  # A save has fractions.
	_battle = Force.battle(scenario, seed_value, [])
	for p: Array in Force.area(scenario):
		_area[_battle.map.at(p[0], p[1])] = p
	_build()
	_refresh()


## The Android back button.
func back() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
	else:
		closed.emit()


# --- Choosing and placing ---


func _types() -> Array:
	return Force.types_of(force)


func _change(type: String, more: bool) -> void:
	if more:
		force.append([type] + Force.post(scenario, 0, type, force))
	else:
		force.remove_at(_types().rfind(type))
	board.selected = -1
	_tell(type)
	_refresh()


func _tell(type: String) -> void:
	var t := UnitType.all[UnitType.index(type)]
	_about.text = "%s: %s" % [t.name, t.role]


## The unit that stands on this hex, as its place in the force, or -1.
func _at(h: int) -> int:
	return force.find_custom(func(e: Array) -> bool: return _battle.map.at(int(e[1]), int(e[2])) == h)


## Moves a unit to another hex of the area. A unit that is there already takes its place.
func _put(i: int, h: int) -> void:
	if i < 0 or not _area.has(h):
		return
	var other := _at(h)
	if other >= 0:
		force[other] = [force[other][0], force[i][1], force[i][2]]
	force[i] = [force[i][0]] + _area[h]


func _on_tapped(h: int, _offset: Vector2) -> void:
	var i := _at(h)
	if i >= 0:
		board.selected = -1 if board.selected == i else i
		_tell(force[i][0])
	elif board.selected >= 0:
		_put(board.selected, h)
		board.selected = -1
	_refresh()


func _on_drawn(from: int, path: PackedInt32Array, done: bool) -> void:
	board.arrows = []
	if path.is_empty():
		board.queue_redraw()
	elif done:
		_put(_at(from), path[-1])
		board.selected = -1
		_refresh()
	else:
		board.arrows = [{"path": PackedInt32Array([from, path[-1]]), "colour": Look.ORDER if _area.has(path[-1]) else Look.FOE, "width": 7.0, "dashed": true}]
		board.queue_redraw()


func _refresh() -> void:
	var types := _types()
	var left := int(Force.rules.supplies) - Force.cost(types)
	var problem := Force.problem(types)
	_status.text = "%d supplies left, %d units\n%s" % [left, types.size(), problem if problem != "" else "What you don't spend is lost"]
	for type: String in _cells:
		var cell: Array = _cells[type]
		cell[0].disabled = not type in types
		cell[1].text = str(types.count(type))
		cell[2].disabled = Force.price(type) > left or types.size() >= int(Force.rules.most)
	_start.disabled = problem != ""
	board.tokens = {}
	for i in force.size():
		board.tokens[i] = {"side": 0, "kind": UnitType.index(force[i][0]), "hex": _battle.map.at(int(force[i][1]), int(force[i][2])), "facing": 0,
			"strength": 10, "suppression": 0, "state": "Steady", "dug": false, "seen": true}
	board.entries = [{"hexes": PackedInt32Array(_area.keys()), "side": 0, "text": "Your starting area" if force.is_empty() else ""}]
	board.arrows = []
	board.queue_redraw()


# --- Favourites ---


func _on_favourites() -> void:
	if is_instance_valid(_menu):
		_menu.queue_free()
		return
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 28))
	# At the top, out from under the keyboard.
	_menu.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_menu.grow_horizontal = GROW_DIRECTION_BOTH
	_menu.offset_top = 16
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 680
	box.add_theme_constant_override("separation", 10)
	_menu.add_child(box)
	add_child(_menu)
	box.add_child(Look.label("Your favourite forces", 32, Look.title))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var text := LineEdit.new()
	text.max_length = NAME
	text.placeholder_text = "A name for the units you have now"
	text.custom_minimum_size.y = Look.TOUCH
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_theme_font_override("font", Look.plain)
	text.add_theme_font_size_override("font_size", 24)
	text.add_theme_color_override("font_color", Look.INK)
	text.add_theme_color_override("caret_color", Look.INK)
	text.add_theme_color_override("font_placeholder_color", Color(Look.INK, 0.55))
	for state: String in ["normal", "focus"]:
		text.add_theme_stylebox_override(state, Look.box(Look.PAPER.lightened(0.55), Look.LINE, 12))
	row.add_child(text)
	var keep := Look.button("Keep", 22)
	keep.custom_minimum_size = Vector2(110, Look.TOUCH)
	keep.disabled = true
	text.text_changed.connect(func(now: String) -> void: keep.disabled = now.strip_edges() == "" or force.is_empty())
	keep.pressed.connect(func() -> void:
		_favourites.keep(text.text.strip_edges(), _types())
		_reopen())
	row.add_child(keep)
	box.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = int(Board.SLOP)
	scroll.custom_minimum_size.y = mini(4, _favourites.names().size()) * 88
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for name: String in _favourites.names():
		list.add_child(_favourite(name))
	var done := Look.button("Close", 22)
	done.custom_minimum_size.y = Look.TOUCH
	done.pressed.connect(_menu.queue_free)
	box.add_child(done)


func _favourite(name: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var use := Look.button("%s\n%s" % [name, Force.text(_favourites.of(name))], 20)
	use.alignment = HORIZONTAL_ALIGNMENT_LEFT
	use.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	use.custom_minimum_size.y = 80
	use.size_flags_horizontal = SIZE_EXPAND_FILL
	use.pressed.connect(func() -> void:
		force = Force.placed(scenario, 0, _favourites.of(name))
		board.selected = -1
		_menu.queue_free()
		_refresh())
	var gone := Look.button("Remove", 20)
	gone.custom_minimum_size.x = 100
	gone.pressed.connect(func() -> void:
		_favourites.remove(name)
		_reopen())
	for b: Button in [use, gone]:
		b.mouse_filter = MOUSE_FILTER_PASS  # So a drag that starts here scrolls the list.
		row.add_child(b)
	return row


func _reopen() -> void:
	_menu.queue_free()
	_menu = null
	_on_favourites()


# --- Building the screen ---


func _build() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var map := _battle.map
	var look := _battle.conditions.look
	var field := Control.new()
	field.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	field.size = Vector2((map.width + 0.5) * Ground.W, map.height * Ground.W * 0.87 + 20)
	field.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(field)
	_lens = Lens.new(field)
	var ground := Ground.new()
	ground.map = map
	ground.places = scenario.places
	ground.zone = _battle.zone
	ground.look = look.duplicate()
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	field.add_child(ground)
	ground.build(_lens.land())
	board = Board.new()
	board.map = map
	board.look = look
	board.places = _battle.places
	board.names = scenario.places.map(func(p: Dictionary) -> String: return p.name)
	board.owners = _battle.owners
	board.marks = BattleScreen._marks(_battle)
	board.size = field.size
	board.tapped.connect(_on_tapped)
	board.drawn.connect(_on_drawn)
	board.slid.connect(func(from: Vector2, to: Vector2, done: bool) -> void:
		_lens.move(_lens.zoom, from, to)
		if done:
			_lens.rest())
	field.add_child(board)
	_lens.took_over.connect(func() -> void:
		board.let_go()
		_refresh())
	_lens.settled.connect(ground.look_closer)
	add_child(_lens)

	var facts := _panel(PRESET_TOP_LEFT, Vector2(18, 16), 290)
	facts.add_child(Look.label(scenario.name, 25, Look.title))
	_status = _text(facts, 21, Look.body)
	_text(facts, 18).text = "%s. %s" % [_battle.conditions.name, _battle.conditions.note]
	_about = _text(facts, 18)
	_about.text = "Drag a unit to where it starts."

	var enemy := _panel(PRESET_TOP_RIGHT, Vector2(-18, 94), 330)
	enemy.add_child(Look.label(_battle.commander.name, 25, Look.title))
	_text(enemy, 18).text = "%s.\nThe enemy chooses at the same time, one of these. Most of them are still marching up." % _battle.commander.style
	for list: Array in _battle.data.enemy:
		enemy.add_child(_icons(list))

	var corner := HBoxContainer.new()
	corner.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	corner.grow_horizontal = GROW_DIRECTION_BEGIN
	corner.position += Vector2(-18, 16)
	corner.add_theme_constant_override("separation", 8)
	for item: Array in [["Favourites", _on_favourites], ["Back", func() -> void: closed.emit()]]:
		var b := Look.button(item[0], 20)
		b.custom_minimum_size.y = Look.TOUCH
		for s: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, Look.box(Look.PAPER, Look.LINE, 14))
		b.pressed.connect(item[1])
		corner.add_child(b)
	add_child(corner)
	_build_bar()


func _build_bar() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 14))
	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	bar.grow_vertical = GROW_DIRECTION_BEGIN
	bar.custom_minimum_size.y = Lens.BAR
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(row)
	for type: String in Force.choices():
		var t := UnitType.all[UnitType.index(type)]
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		head.add_child(_icon(t.id, 32))
		head.add_child(Look.label("%s %d" % [t.name, Force.price(t.id)], 21, Look.body))
		cell.add_child(head)
		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override("separation", 6)
		var minus := Look.button("−", 30)
		var plus := Look.button("+", 30)
		for b: Button in [minus, plus]:
			b.custom_minimum_size = Vector2(Look.TOUCH, Look.TOUCH)
			b.pressed.connect(_change.bind(t.id, b == plus))
		var count := Look.label("0", 28, Look.body)
		count.custom_minimum_size.x = 30
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for c: Control in [minus, count, plus]:
			buttons.add_child(c)
		cell.add_child(buttons)
		row.add_child(cell)
		_cells[t.id] = [minus, count, plus]
	_start = Look.button("Start", 28)
	_start.size_flags_horizontal = SIZE_EXPAND_FILL
	Look.paint(_start, true)
	_start.add_theme_stylebox_override("disabled", Look.box(Color(1, 1, 1, 0.16), Look.LINE, 6))
	_start.pressed.connect(func() -> void: chosen.emit(force))
	row.add_child(_start)


func _panel(corner: LayoutPreset, away: Vector2, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 12))
	panel.set_anchors_and_offsets_preset(corner)
	panel.grow_horizontal = GROW_DIRECTION_BEGIN if corner == PRESET_TOP_RIGHT else GROW_DIRECTION_END
	panel.position += away
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	add_child(panel)
	return box


func _text(box: VBoxContainer, size: int, font: Font = Look.plain) -> Label:
	var l := Look.label("", size, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	return l


func _icon(type: String, size: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = Look.icons[UnitType.index(type)]
	icon.modulate = Look.INK
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(size, size)
	return icon


## A list as numbers and icons.
func _icons(types: Array) -> PanelContainer:
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", Look.box(Color(1, 1, 1, 0.16), Look.LINE, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	sheet.add_child(row)
	for t in UnitType.all:
		if t.id in types:
			row.add_child(Look.label(str(types.count(t.id)), 24, Look.body))
			row.add_child(_icon(t.id, 36))
	return sheet
