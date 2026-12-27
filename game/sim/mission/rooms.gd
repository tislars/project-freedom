class_name Rooms
extends RefCounted
## Which rooms your side can look into, and what it doesn't see of them (design, section 4). It changes nothing, and tells nothing about who is inside.


const NEAR := 2  ## How many hexes from a door or window someone looks in. From farther he may see a strip of floor, but that isn't looking.


## The houses that one of yours is in or looks into: {"house", "unseen"}, the hexes where someone could stand that nobody of yours sees now.
## With `who` and `hex` as if he stood there.
static func looked_into(m: Mission, who: Squad = null, hex: int = -1) -> Array[Dictionary]:
	var from := PackedInt32Array()
	for s in m.soldiers:
		if s.side == Squad.OURS and not s.is_out():
			from.append(hex if s == who and hex >= 0 else s.hex)
	var insides := {}
	for h in m.level.count:
		if m.level.house[h] >= 0 and m.level.can_stand(h):
			insides.get_or_add(m.level.house[h], PackedInt32Array()).append(h)
	var list: Array[Dictionary] = []
	for house: int in insides:
		var inside: PackedInt32Array = insides[house]
		if Array(from).any(func(at: int) -> bool: return _looks_in(m.level, at, house, inside)):
			list.append({"house": house, "unseen": PackedInt32Array(Array(inside).filter(func(h: int) -> bool:
				return not Array(from).any(func(at: int) -> bool: return at == h or (m.level.clear(at, h) and m.level.distance(at, h) <= m.day.sight))))})
	return list


static func _looks_in(level: Level, at: int, house: int, inside: PackedInt32Array) -> bool:
	return level.house[at] == house or Array(inside).any(func(h: int) -> bool: return level.distance(at, h) <= NEAR and level.clear(at, h))
