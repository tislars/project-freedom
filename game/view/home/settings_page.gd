class_name SettingsPage
extends RefCounted
## The settings of the new game, for the home page and the menu of a mission: how loud it is.


## A row with the volumes. `changed` is called after another one was chosen, to draw the page again.
static func volumes(changed: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(Paper.label("Sound", 30))
	for step: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var b := PaperBox.paint(Button.new(), 26, is_equal_approx(step, MissionSound.volume()))
		b.text = "Off" if step == 0.0 else "%d%%" % roundi(step * 100)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			MissionSound.set_volume(step)
			changed.call())
		row.add_child(b)
	return row
