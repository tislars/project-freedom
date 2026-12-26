class_name TrialsPage
extends Control
## Missions on their own, that aren't saved, and the speed test of #158.

signal trial(id: String)
signal speed_test
signal closed

const TRIALS: Array[String] = ["bridge_guard", "village_fight"]  ## The easiest first.
const SPEED := "Speed test"
const WIDE := 440.0

var buttons: Dictionary = {}  ## Text -> Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Paper.set_time("day")
	var table := ColorRect.new()
	table.color = Paper.of("wash")
	add_child(table)
	table.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 32)
	margin.add_child(box)
	box.add_child(Paper.label("Trials", 72, Paper.title))
	for id in TRIALS:
		var mission := Setup.read(id)
		_row(box, mission.name, mission.briefing, trial.emit.bind(id))
	_row(box, SPEED, "Soldiers walk through a village by themselves. The numbers tell how fast this tablet draws it.", speed_test.emit)
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(space)
	box.add_child(_button("Back", closed.emit))


func _row(box: VBoxContainer, title: String, text: String, does: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	box.add_child(row)
	row.add_child(_button(title, does))
	var about := Paper.label(text, 28)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.size_flags_horizontal = SIZE_EXPAND_FILL
	about.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(about)


func _button(text: String, does: Callable) -> Button:
	var b := PaperBox.paint(Button.new(), 34)
	b.text = text
	b.custom_minimum_size = Vector2(WIDE, 92)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.pressed.connect(does)
	buttons[text] = b
	return b


func back() -> void:
	closed.emit()
