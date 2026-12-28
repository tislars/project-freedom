class_name DiaryPage
extends ColorRect
## The diary of the campaign, a page for each mission: a small drawing, and what happened in a few sentences. Everything on it comes from Campaign.diary().

const EDGE := 40.0
const TEXT := 480.0  ## How wide the words are.

var buttons: Dictionary = {}  ## Text -> Button
var map: DiaryMap  ## null when the mission has no level any more.
var at: int = 0  ## Which page.

var _pages: Array[Dictionary]
var _halves := HBoxContainer.new()
var _words := VBoxContainer.new()


## `close` is what its button does.
static func make(pages: Array[Dictionary], from: int, close: Callable) -> DiaryPage:
	var it := DiaryPage.new()
	it._pages = pages
	it.color = Color(0.1, 0.09, 0.07, 0.45)
	it.mouse_filter = MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(EDGE))
	it.add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", PaperBox.make(Paper.of("sheet"), Paper.of("ink"), 30, 3.5))
	margin.add_child(sheet)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	sheet.add_child(box)
	it._halves.add_theme_constant_override("separation", 30)
	it._halves.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(it._halves)
	it._words.custom_minimum_size.x = TEXT
	it._words.add_theme_constant_override("separation", 18)
	it._halves.add_child(it._words)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for item: Array in [["Earlier", it.turn.bind(-1)], ["Later", it.turn.bind(1)], ["Their report", it._open_report], ["Close", close]]:
		var b := PaperBox.paint(Button.new(), 32, item[0] == "Close")
		b.text = item[0]
		b.custom_minimum_size.y = 80
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(item[1])
		row.add_child(b)
		it.buttons[item[0]] = b
	it._show(from)
	return it


func turn(by: int) -> void:
	if at + by >= 0 and at + by < _pages.size():
		_show(at + by)


func _show(which: int) -> void:
	at = which
	var page := _pages[at]
	if map:  # The picture of the last page goes first.
		_halves.remove_child(map)
		map.queue_free()
		map = null
	if page.level != "":
		map = DiaryMap.make(page)
		map.size_flags_horizontal = SIZE_EXPAND_FILL
		map.turned.connect(turn)
		_halves.add_child(map)
		_halves.move_child(map, 0)
	for old in _words.get_children():
		_words.remove_child(old)
		old.queue_free()
	_words.add_child(Paper.label("%s. %s" % [page.place, "Won" if page.won else "Failed"], 26, Paper.bold, "faint"))
	_say(page.name, 46, Paper.title)
	for text: String in page.text:
		_say(text, 32)
	buttons["Their report"].visible = not page.report.is_empty()
	for one: Array in [["Earlier", at > 0], ["Later", at < _pages.size() - 1]]:
		buttons[one[0]].disabled = not one[1]
		buttons[one[0]].modulate.a = 1.0 if one[1] else 0.45


func _open_report() -> void:
	ReportPage.open(self, _pages[at].place, _pages[at].report)


func _say(text: String, high: int, font: Font = Paper.plain) -> void:
	var it := Paper.label(text, high, font)
	it.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.add_child(it)
