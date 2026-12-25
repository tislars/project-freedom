class_name Odds
extends RefCounted
## Whether a shot hits: the chance, and the numbers drawn. The only place with luck.

static var numbers: Dictionary = SquadType.data.odds


## The chance of a shot in percent. `applies` names the rows of the table in the design that count, as in data/squads.json: "light", "heavy".
static func chance(applies: PackedStringArray) -> int:
	var sum := int(numbers.base)
	for row in applies:
		sum += int(numbers[row])
	return clampi(sum, int(numbers.least), int(numbers.most))


## The number with this place in the row that belongs to a seed, from 0 to 2^32 - 1. Nothing but whole numbers, so it is the same everywhere.
static func draw(seed_number: int, place: int) -> int:
	var h := 0x2545f491
	for part: int in [seed_number, seed_number >> 32, place, place >> 32]:
		h = _mix(h ^ (part & 0xffffffff))
	return h


static func _mix(x: int) -> int:
	x = (x + 0x1e3779b9) & 0xffffffff
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xffffffff
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xffffffff
	return x ^ (x >> 16)
