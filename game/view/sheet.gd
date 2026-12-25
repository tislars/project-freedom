class_name Sheet
extends PanelContainer
## Papers on the screen: one typed sentence, a cross in red pencil, and the warning that belongs on every satchel.

const WARNING := "Papers can lie"
const CROSS := 26.0  ## Half the size of the cross, in pixels.

var sentence: Label


func _init(text: String) -> void:
	add_theme_stylebox_override("panel", Look.box(Look.PAPER.lightened(0.6), Look.LINE, 18))
	var typed := FontVariation.new()
	typed.base_font = Look.title
	typed.spacing_glyph = 2
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	sentence = Look.label(text, 24, typed)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.custom_minimum_size = Vector2(380, 74)
	v.add_child(sentence)
	v.add_child(Look.label(WARNING, 19, Look.body, Look.FOE))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(v)
	var cross := Control.new()
	cross.custom_minimum_size = Vector2.ONE * CROSS * 2
	cross.size_flags_vertical = SIZE_SHRINK_CENTER
	cross.draw.connect(func() -> void:
		for s: float in [1.0, -1.0]:
			var from := Vector2(-s * CROSS, -CROSS * 0.9)
			var line := Look.smooth(PackedVector2Array([from, Vector2(-s * 4, 3), Vector2(s * CROSS * 0.9, CROSS)]))
			for i in 2:
				cross.draw_polyline(PackedVector2Array(Array(line).map(func(p: Vector2) -> Vector2: return p + cross.size / 2 + Vector2(i * 1.7, i))), Color(Look.FOE, 0.75), 3.0, true))
	row.add_child(cross)
	add_child(row)


## The small picture of it on a button.
static func icon(on: Control) -> void:
	var r := Rect2(on.size / 2 - Vector2(12, 16), Vector2(24, 32))
	on.draw_rect(r, Look.PAPER.lightened(0.6))
	on.draw_rect(r, Look.INK, false, 2.0)
	for y: int in [7, 12]:
		on.draw_line(r.position + Vector2(5, y), r.position + Vector2(19, y), Look.INK, 1.5)
	for s: int in [-1, 1]:
		on.draw_line(r.position + Vector2(12 - s * 6, 17), r.position + Vector2(12 + s * 6, 28), Look.FOE, 2.5, true)
