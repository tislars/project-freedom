class_name Quirks
extends RefCounted
## What sets someone apart from others of his type: one gift and one price (design, section 9). In the code a habit is what the enemy learns (Habits), so this has another word.
## They are in data/units.json, "quirks": "without" are actions of his type that he can't do, "numbers" replace those of an action. "hears", "sneak" and "guns_on" are gifts with a rule of their own, see Squad.

static var all: Dictionary = _load()  ## id -> what the data says


static func _load() -> Dictionary:
	var quirks := {}
	for d: Dictionary in SquadType.data.quirks:
		quirks[d.id] = d
	return quirks


static func of(id: String) -> Dictionary:
	return all.get(id, {})


## The gift and the price, for on a card. "" for who has none.
static func words(id: String) -> String:
	return of(id).get("text", "")
