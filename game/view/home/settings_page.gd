class_name SettingsPage
extends RefCounted
## The settings, for the home page and the menu of a mission: how loud it is, and what makes it easier for you.

const CHOICES := {"larger_text": "Larger text", "calm_picture": "Calm picture", "left_handed": "Left-handed"}


## Everything, as lines for a MissionPage. `changed` is called after a change, to draw the page again.
static func lines(changed: Callable) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for what: String in CHOICES:
		var on := Comfort.is_on(what)
		var b := PaperBox.paint(Button.new(), 26, on)
		b.text = "%s: %s" % [CHOICES[what], "on" if on else "off"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			Comfort.turn(what, not on)
			changed.call())
		row.add_child(b)
	return [volumes(changed), row]


## A row with the volumes, and the switch of the music. `changed` is called after another one was chosen, to draw the page again.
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
	var gap := Control.new()  # It is no volume.
	gap.custom_minimum_size.x = 8
	row.add_child(gap)
	var on := MissionMusic.is_on()
	var music := PaperBox.paint(Button.new(), 26, on)
	music.text = "Music: %s" % ("on" if on else "off")
	music.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music.pressed.connect(func() -> void:
		MissionMusic.turn(not on)
		changed.call())
	row.add_child(music)
	return row
