class_name FilePanel
extends ColorRect
## His file on you: a brown folder with what the enemy commander wrote down, and one sentence of his own.
## It covers the screen, and a tap beside it closes it.

const FOLDER := Color("a98a5b")
const SHEET := Color("e4dcc4")
const STAMP := Color("7d2a20")
const TYPED := {"pace": "Comes close", "groups": "Comes in", "lead": "In front"}
const WORDS := {"early": "EARLY", "late": "LATE", "one": "ONE GROUP", "two": "TWO GROUPS", "tanks": "TANKS", "infantry": "INFANTRY"}


func _init(file: HisFile, leader: Dictionary) -> void:
	color = Color(0, 0, 0, 0.35)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			queue_free())
	var folder := PanelContainer.new()
	folder.add_theme_stylebox_override("panel", Look.box(FOLDER, FOLDER.darkened(0.4), 20))
	folder.set_anchors_and_offsets_preset(PRESET_CENTER)
	folder.grow_horizontal = GROW_DIRECTION_BOTH
	folder.grow_vertical = GROW_DIRECTION_BOTH
	add_child(folder)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", Look.box(SHEET, Look.LINE, 24))
	folder.add_child(sheet)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 820
	box.add_theme_constant_override("separation", 14)
	sheet.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	head.add_child(_card(leader.name))
	var names := VBoxContainer.new()
	names.size_flags_vertical = SIZE_SHRINK_CENTER
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_child(Look.label("%s's file on you" % leader.name, 32, Look.title))
	var sure := file.surest()
	names.add_child(_text("\"%s\"" % leader.file[sure[0] if not sure.is_empty() else ""], 22, Look.title))
	head.add_child(names)
	box.add_child(head)
	for line: String in HisFile.LINES:
		box.add_child(_line(file, line))
	box.add_child(_text("One stamp per battle that you lead, and only for what his troops saw. He keeps the last five. With %d the same he is sure, and counts on it when you have to take a place. If he is then wrong twice in a row, he tears out the page. The file goes on in your next campaign against him." % HisFile.SURE, 18, Look.plain))
	var close := Look.button("Close the file", 22)
	close.custom_minimum_size.y = Look.TOUCH
	close.pressed.connect(queue_free)
	box.add_child(close)


func _line(file: HisFile, line: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 46
	row.add_theme_constant_override("separation", 10)
	var what := Look.label(TYPED[line], 23, Look.body)
	what.custom_minimum_size.x = 130
	row.add_child(what)
	for mark: String in file.pages[line]:
		var s := Look.label(WORDS[mark], 18, Look.body, STAMP)
		var edge := Look.box(Color.TRANSPARENT, STAMP, 5)
		edge.set_border_width_all(2)
		s.add_theme_stylebox_override("normal", edge)
		s.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(s)
	var sure := file.conviction(line)
	var end := Look.label("He is sure" if sure != "" else ("Nothing yet" if (file.pages[line] as Array).is_empty() else ""), 20, Look.body if sure != "" else Look.plain)
	end.size_flags_horizontal = SIZE_EXPAND_FILL
	end.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(end)
	return row


## Where his portrait would be: a card with his initial.
func _card(who: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Look.box(Look.PAPER.darkened(0.12), Look.LINE, 8))
	card.custom_minimum_size = Vector2(92, 112)
	var l := Look.label(who.get_slice(" ", 1).left(1), 60, Look.title, Color(Look.INK, 0.6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(l)
	return card


func _text(text: String, size: int, font: Font) -> Label:
	var l := Look.label(text, size, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
