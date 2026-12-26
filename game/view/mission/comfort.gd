class_name Comfort
extends RefCounted
## What makes the game easier for one player: larger text, a calm picture, and the bar the other way round. Kept with the other settings.

const LARGER := 1.2

static var _known: Dictionary = {}


static func is_on(what: String) -> bool:
	if not _known.has(what):
		_known[what] = MissionSound.setting(what, false)
	return _known[what]


static func turn(what: String, on: bool) -> void:
	_known[what] = on
	MissionSound.keep(what, on)


## How much larger words and signs are.
static func size() -> float:
	return LARGER if is_on("larger_text") else 1.0


## The size of a letter. A title is large enough as it is.
static func letters(high: int) -> int:
	return high if high > 40 else roundi(high * size())


## No flashes, and nothing that jumps.
static func is_calm() -> bool:
	return is_on("calm_picture")


static func is_left_handed() -> bool:
	return is_on("left_handed")
