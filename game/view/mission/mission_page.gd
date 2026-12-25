class_name MissionPage
extends ColorRect
## A sheet of paper over the map: the briefing, the menu, and how it ended. One title, a few lines, and large buttons.

var buttons: Dictionary = {}  ## Text -> Button

var _box := VBoxContainer.new()


## lines: texts, or a Control. items: [text, what it does]; the first one is the main one.
static func make(title: String, lines: Array, items: Array, wide: float = 700.0) -> MissionPage:
	var page := MissionPage.new()
	page.color = Color(0.1, 0.09, 0.07, 0.45)
	page.mouse_filter = MOUSE_FILTER_STOP
	var middle := CenterContainer.new()
	page.add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", PaperBox.make(Paper.of("sheet"), Paper.of("ink"), 36, 3.5))
	middle.add_child(sheet)
	page._box.custom_minimum_size.x = wide
	page._box.add_theme_constant_override("separation", 16)
	sheet.add_child(page._box)
	page._box.add_child(Paper.label(title, 50, Paper.title))
	for line: Variant in lines:
		if line is Control:
			page._box.add_child(line)
			continue
		var text := Paper.label(line, 30)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page._box.add_child(text)
	var space := Control.new()
	space.custom_minimum_size.y = 6
	page._box.add_child(space)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	page._box.add_child(row)
	for item: Array in items:
		var b := PaperBox.paint(Button.new(), 32, item == items[0])
		b.text = item[0]
		b.custom_minimum_size = Vector2(170, 80)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(item[1])
		row.add_child(b)
		page.buttons[item[0]] = b
	return page
