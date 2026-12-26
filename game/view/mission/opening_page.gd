class_name OpeningPage
extends ColorRect
## Shown while the pictures of a mission are read and packed, a little each frame, so the game keeps answering. Only back does something.

signal opened  ## All pictures are there.
signal closed

const FEW := 4  ## This many are read so fast that no page is needed.
const EACH_FRAME := 30  ## Milliseconds of work, and then the picture that was busy.

var took: int = 0  ## Milliseconds.

var _paths: Array[String]
var _began: int = 0
var _frames: int = 0


static func is_needed(paths: Array[String]) -> bool:
	return Pictures.missing(paths).size() > FEW


func _init(title: String, time: String, paths: Array[String]) -> void:
	_paths = paths
	Paper.set_time(time)
	color = Paper.of("wash")
	mouse_filter = MOUSE_FILTER_STOP
	var middle := CenterContainer.new()
	middle.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sheet := PanelContainer.new()
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.add_theme_stylebox_override("panel", PaperBox.make(Paper.of("sheet"), Paper.of("ink"), 48, 3.5))
	middle.add_child(sheet)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 560
	box.add_theme_constant_override("separation", 14)
	sheet.add_child(box)
	for line: Label in [Paper.label(title, 50, Paper.title), Paper.label("Unfolding the map", 30)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(line)
	closed.connect(set_process.bind(false))


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < 3:
		return  # First this page has to be on the screen.
	var now := Time.get_ticks_msec()
	if _began == 0:
		_began = now
		Pictures.begin(_paths)
	while Pictures.go_on(true):
		if Time.get_ticks_msec() - now >= EACH_FRAME:
			return
	took = Time.get_ticks_msec() - _began
	set_process(false)
	opened.emit()
