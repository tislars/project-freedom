class_name Bond
extends RefCounted
## Two who saved each other, ADR-107: once in a mission they may both go there first, and then strike together. The friend comes even if he has moved already. Who has a bond with whom comes from the campaign, see Bonds. The blows themselves are those of Together.
## `with` is who strikes along: {"id", "action", "target"}, and "from" and "mine": where he strikes from, and where the one who begins does. Who stands there already doesn't move. "again": the friend has moved, and comes once more.


## One of yours was saved by another: "rescued" when he was down, "freed" when they held him. The campaign asks for it afterwards. The order counts.
static func note(m: Mission, by: Squad, who: Squad, how: String) -> void:
	m.saved.append({"by": by.name, "who": who.name, "how": how})


## Who he can still do it with in this mission. null when nobody is there.
static func friend(m: Mission, s: Squad) -> Squad:
	if s.bond == "" or s.struck or s.is_out():
		return null
	for other in m.soldiers:
		if other.side == s.side and other != s and other.name == s.bond and other.bond == s.name:
			return null if other.is_out() or other.struck else other
	return null


## How they could, when he strikes from a hex. Empty when both stand in place, because that is what Together is for.
## Only when nobody you know notices anything on either way, so that what was shown is what happens, unless there is someone you don't know.
static func find(m: Mission, s: Squad, action: String, target: int, mine: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var other := friend(m, s)
	if other == null or other.acted or mine < 0 or not _can(m, s, action, target, mine):
		return list
	var stays := mine == s.hex
	var again := _comes_again(other)
	_as_if_there(m, s, mine, func() -> void:
		var way := m.reach(other.id)
		for how in Together.SILENT:
			if not other.can(how):
				continue
			for foe in m.foes(other):
				if foe.id == target:
					continue
				for hex in _spots(m, other, how, foe, way):
					if _can(m, other, how, foe.id, hex):
						if hex != other.hex or not stays:
							list.append({"id": other.id, "action": how, "target": foe.id, "from": hex, "mine": mine, "again": again and hex != other.hex})
						break)
	return list


## Whether he would need a second move. Like after Go!, nobody gets a third, and who is pinned gets none.
static func _comes_again(s: Squad) -> bool:
	return s.moved and s.again == 0 and not s.pinned


## Where he could strike him from: where he stands, or else the nearest first. He doesn't go anywhere to throw a knife.
static func _spots(m: Mission, s: Squad, action: String, foe: Squad, way: Reach) -> PackedInt32Array:
	var list := PackedInt32Array([s.hex])
	if action in Plans.CLOSE:
		for hex in way.hexes:
			if m.level.distance(hex, foe.hex) == 1:
				list.append(hex)
	return list


## Whether he can do this from there, in silence and unseen, and gets there without anyone noticing something, and without setting off geese. As far as you know.
static func _can(m: Mission, s: Squad, action: String, target: int, from: int) -> bool:
	if action not in Together.SILENT or s.side != Squad.OURS or Plans.of(m, s, action, target, from).problem != "" or not Plans._hides(m, s, from, true):
		return false
	var it := Plans.preview(m, s, action, target, from)
	return it.problem == "" and it.eyes.is_empty() and it.hears.is_empty() and it.smelled_by.is_empty() and it.cackles.is_empty() and it.watchers.is_empty()


## The same as Together.preview(), with how each gets there.
static func preview(m: Mission, s: Squad, action: String, target: int, with: Dictionary) -> Dictionary:
	if with not in find(m, s, action, target, with.get("mine", -1)):
		return {"problem": "Not together", "tip": "Both must get there without being noticed, and each at another enemy. Once in a mission.", "first": {}, "second": {}, "seen_by": []}
	var first := Plans.preview(m, s, action, target, with.mine)
	var there := []
	_as_if_there(m, s, with.mine, func() -> void: there.append(Plans.preview(m, m.soldiers[with.id], with.action, with.target, with.from)))
	return {"problem": "", "tip": "", "first": first, "second": there[0], "seen_by": Together.witnesses(first, there[0], [target, with.target])}


## First the one goes, then the other, by the ordinary rules, and then both strike. When something comes in between on the way they don't: whoever hasn't gone yet stays where he is, both keep their action, and they can still do it later. Unless the friend had begun a second move: that is what they have once.
static func do(m: Mission, s: Squad, action: String, target: int, with: Dictionary) -> void:
	var other := m.soldiers[with.id]
	var promised: Array = preview(m, s, action, target, with).seen_by
	for who: Squad in [s, other]:
		var to: int = with.mine if who == s else with.from
		if who.hex == to:
			continue
		if who == other and not _is_as_shown(m, s, action, target, with, promised):
			return
		if who == other and with.again:
			_spend(s, other)
			Skills.move_again(other)
		m.move_now(who, to)
		m._check_end()
		if m.over != "" or who.hex != to:
			return
	var now := Together.preview(m, s, action, target, {"id": with.id, "action": with.action, "target": with.target})
	if now.problem != "" or not _is_no_worse(now.seen_by, promised):
		return
	_spend(s, other)
	Together.do(m, s, action, target, {"id": with.id, "action": with.action, "target": with.target})


static func _spend(s: Squad, other: Squad) -> void:
	s.struck = true
	other.struck = true


static func _is_as_shown(m: Mission, s: Squad, action: String, target: int, with: Dictionary, promised: Array) -> bool:
	var now := preview(m, s, action, target, with)
	return now.problem == "" and _is_no_worse(now.seen_by, promised)


## Whether nobody would see it whom the preview didn't name.
static func _is_no_worse(seen_by: Array, promised: Array) -> bool:
	return seen_by.all(func(id: int) -> bool: return id in promised)


## Asks something as if he had gone to that hex already, and his friend, who may have to come again, had his move. Everything is as it was afterwards.
static func _as_if_there(m: Mission, s: Squad, hex: int, ask: Callable) -> void:
	var other := friend(m, s)
	var again := _comes_again(other)
	if hex == s.hex and not again:
		ask.call()
		return
	var before := [s.hex, s.pace, s.steps, s.moved, other.again, other.moved]
	if hex != s.hex:
		var way := m.reach(s.id)
		s.pace = way.pace(hex)
		s.steps += way.steps[hex]
		s.moved = true
		s.hex = hex
	if again:
		Skills.move_again(other)
	m.apart(ask)
	s.hex = before[0]
	s.pace = before[1]
	s.steps = before[2]
	s.moved = before[3]
	other.again = before[4]
	other.moved = before[5]
