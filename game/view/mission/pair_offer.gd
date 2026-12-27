class_name PairOffer
extends RefCounted
## While a silent blow is shown: which other enemies a friend could strike in the same moment, and which of those the player chose. The rules are in Together, this only asks for them.

var chosen: Dictionary = {}  ## Who strikes along, one of Mission.pairs(). Empty while he strikes alone.
var plan: Dictionary = {}  ## Mission.preview_together() of that.

var _offers: Dictionary = {}  ## The other enemy -> who would strike him. One for each: what costs least.
var _mission: Mission


## Asks again for what is shown now. When he isn't there yet (`is_there`), it can't be together.
func look(m: Mission, soldier: int, action: String, target: int, is_there: bool) -> void:
	_mission = m
	_offers = {}
	plan = {}
	if is_there:
		var best := m.pairs(soldier, action, target)
		best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
		for one in best:
			if not _offers.has(one.target):
				_offers[one.target] = one
	if chosen not in _offers.values():
		chosen = {}
	if not chosen.is_empty():
		plan = m.preview_together(soldier, action, target, chosen)


static func _rank(one: Dictionary) -> int:
	return Together.SILENT.find(one.action) * 100 + int(one.id)


func clear() -> void:
	chosen = {}
	plan = {}
	_offers = {}


func has(enemy: int) -> bool:
	return _offers.has(enemy)


func choose(enemy: int) -> void:
	chosen = _offers[enemy]


## The tags on the other enemies, instead of what the one who is chosen could do to them himself.
func add_tags(tags: Array[Dictionary], views: Dictionary) -> Array[Dictionary]:
	var all := tags.filter(func(tag: Dictionary) -> bool: return not has(tag.id))
	for enemy: int in _offers:
		if chosen.is_empty() or chosen.target == enemy:
			all.append({"id": enemy, "view": views[enemy], "text": "Together", "more": _name(_offers[enemy]), "sure": not chosen.is_empty(), "back": ""})
	return all


## For the large tag: what the other does.
func also() -> String:
	return "" if chosen.is_empty() else "{%s} %s: %s" % [chosen.action, _name(chosen), Plans.NAMES[chosen.action]]


## The line of text. `line` is what it says without a friend, `seen_by` who would see the one enemy fall, and `called` gives the name of an enemy.
func words(line: String, seen_by: Array, striker: String, called: Callable) -> String:
	if _offers.is_empty():
		return line
	if chosen.is_empty():
		if seen_by.size() == 1 and has(seen_by[0]):
			return "%s sees him fall, and will know. Tap him too: %s strikes at the same moment." % [called.call(seen_by[0], true), _name(_offers[seen_by[0]])]
		var names := {}
		for one: Dictionary in _offers.values():
			names[_name(one)] = true
		return "%s Or tap the other: %s strikes at the same moment." % [line, " or ".join(PackedStringArray(names.keys()))]
	if plan.seen_by.is_empty():
		return "%s and %s strike at the same moment. Tap again to do it." % [striker, _name(chosen)]
	return "%s it, and will know. Tap again to do it anyway." % ("%s sees" % called.call(plan.seen_by[0], true) if plan.seen_by.size() == 1 else "%d of them see" % plan.seen_by.size())


func _name(one: Dictionary) -> String:
	return _mission.soldiers[one.id].name
