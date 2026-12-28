class_name ReportPage
extends ColorRect
## What the enemy makes of a mission, as a typed sheet over the page it is opened from. Red and with a stamp, so it is clearly theirs. The words come from Campaign.

const WIDE := 860.0

static var typed: Font = load("res://view/fonts/courier-prime-latin-400-normal.woff2")
static var _now: ReportPage  ## The one that is open, or null.

var buttons: Dictionary = {}  ## Text -> Button
var sheet := PanelContainer.new()


## Over `on`, which it leaves as it is. `place` is where the mission was.
static func open(on: Control, place: String, report: Array) -> void:
	var it := ReportPage.new()
	it._fill(place, report)
	on.add_child(it)
	it.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_now = it


## Whether there was one to close. For the back button too.
static func shut() -> bool:
	if not is_instance_valid(_now) or _now.is_queued_for_deletion():
		return false
	_now.queue_free()
	return true


func _fill(place: String, report: Array) -> void:
	color = Color(0.1, 0.09, 0.07, 0.6)
	mouse_filter = MOUSE_FILTER_STOP
	var middle := CenterContainer.new()
	add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.add_theme_stylebox_override("panel", PaperBox.make(Paper.of("sheet"), Paper.of("theirs"), 44, 3.5))
	middle.add_child(sheet)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDE
	box.add_theme_constant_override("separation", 22)
	sheet.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(Paper.label("Their report", 44, Paper.title, "theirs"))
	titles.add_child(Paper.label("%s, to the staff" % place, 26, typed, "faint"))
	head.add_child(Stamp.new())
	var text := Paper.label(" ".join(PackedStringArray(report)), 30, typed)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", 12)
	box.add_child(text)
	var b := PaperBox.paint(Button.new(), 32, true)
	b.text = "Back"
	b.custom_minimum_size.y = 80
	b.pressed.connect(shut)
	box.add_child(b)
	buttons[b.text] = b


## The stamp of their army, never quite straight.
class Stamp extends Control:
	const SIZE := Vector2(210, 84)

	func _init() -> void:
		custom_minimum_size = SIZE
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var red := Paper.of("theirs", 0.8)
		draw_set_transform(SIZE / 2.0, -0.09)
		draw_rect(Rect2(-92, -30, 184, 60), red, false, 4.0)
		draw_rect(Rect2(-85, -23, 170, 46), red, false, 1.5)
		var wide := Paper.wide("DRAVERN", 34)
		draw_string(Paper.bold, Vector2(-wide / 2.0, 12), "DRAVERN", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, red)
