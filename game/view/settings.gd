class_name Settings
extends RefCounted
## The settings that hold for every battle, for the start screen and the menu in a battle.

const VOLUMES: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]  ## 0 mutes.


## Mute, then louder and louder. changed is called when the player picks a volume. Returns the buttons.
static func volume_row(box: VBoxContainer, changed: Callable = Callable()) -> Array[Button]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var buttons: Array[Button] = []
	for step in VOLUMES:
		var b := Look.button("Mute sound" if step == 0 else "%d%%" % (step * 100), 22)
		b.custom_minimum_size.y = Look.TOUCH
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		buttons.append(b)
	var show := func() -> void:
		for i in VOLUMES.size():
			Look.paint(buttons[i], Sound.muted if i == 0 else (VOLUMES[i] == Sound.volume and not Sound.muted))
	for i in VOLUMES.size():
		buttons[i].pressed.connect(func() -> void:
			if i == 0:
				Sound.set_muted(not Sound.muted)
			else:
				Sound.set_volume(VOLUMES[i])
				if changed.is_valid():
					changed.call()
			show.call())
	show.call()
	return buttons


static func effects_text() -> String:
	return "Effects: %s" % ("calm. Tap for full" if Weather.calm else "full. Tap for calm")
