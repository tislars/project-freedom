class_name PaperBox
extends StyleBox
## A sheet of paper as background of a panel or button.

var fill: Color
var line: Color
var width: float = 2.5
var shadow: bool = true


static func make(fill_: Color, line_: Color, pad: float = 14.0, width_: float = 2.5, shadow_: bool = true) -> PaperBox:
	var it := PaperBox.new()
	it.fill = fill_
	it.line = line_
	it.width = width_
	it.shadow = shadow_
	it.set_content_margin_all(pad)
	return it


func _draw(to: RID, rect: Rect2) -> void:
	var pen := Ink.to(to)
	Paper.sheet(pen, rect, fill, line, width, shadow)
	pen.done()


## Paints a button as paper. The main one is dark.
static func paint(b: Button, size: int = 26, main_one: bool = false) -> Button:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Paper.bold)
	b.add_theme_font_size_override("font_size", Comfort.letters(size))
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, Paper.TOUCH)
	var fill := Paper.of("dark" if main_one else "sheet")
	for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, make(fill.darkened(0.12) if state == "pressed" else fill, Paper.of("ink"), 14))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Paper.of("on_dark" if main_one else "ink"))
	b.add_theme_color_override("font_disabled_color", Paper.of("faint"))
	return b
