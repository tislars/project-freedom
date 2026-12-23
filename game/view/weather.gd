class_name Weather
extends ColorRect
## Weather and glow over the battlefield, and the setting that turns them off.

const SETTINGS := "user://settings.cfg"

static var calm: bool = setting("calm", false)  ## No weather, glow, clouds or flashes.

var look: Dictionary
var flash: float = 0.0  ## Lightning far away. Rare and soft on purpose: some people can't stand flashes.
var _next: float = 12.0


static func setting(key: String, otherwise: Variant) -> Variant:
	var f := ConfigFile.new()
	f.load(SETTINGS)
	return f.get_value("view", key, otherwise)


## Saves one setting, and leaves the others as they are.
static func keep(key: String, value: Variant) -> void:
	var f := ConfigFile.new()
	f.load(SETTINGS)
	f.set_value("view", key, value)
	f.save(SETTINGS)


static func set_calm(on: bool) -> void:
	calm = on
	keep("calm", on)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	material = Ground._shader("weather", {"rain": look.get("rain", 0.0), "snow": look.get("snow", 0.0), "dark": look.get("dark", 0.0), "wind": look.wind})


func _process(delta: float) -> void:
	visible = not calm
	flash = move_toward(flash, 0.0, delta * 0.5)
	if calm:
		flash = 0.0
	elif look.get("rain", 0.0) > 0:
		_next -= delta
		if _next < 0:
			_next = randf_range(14, 32)
			flash = 0.3
	(material as ShaderMaterial).set_shader_parameter("flash", flash)
	(material as ShaderMaterial).set_shader_parameter("area", size)
