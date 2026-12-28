class_name PairOffer
extends RefCounted
## While a silent blow is shown: which other enemies a friend could strike in the same moment, and which of those the player chose. The rules are in Together, this only asks for them.

var chosen: Dictionary = {}  ## Who strikes along, one of Mission.pairs() or pairs_as_one(). Empty while he strikes alone.
var plan: Dictionary = {}  ## Mission.preview_together() of that, or preview_as_one().

var _offers: Dictionary = {}  ## The other enemy -> who would strike him. One for each: what costs least.
var _mission: Mission


## Asks again for what is shown now. `ghost` is the place where he goes first, or -1. Then only who has a bond with him can strike along.
func look(m: Mission, soldier: int, action: String, target: int, ghost: int) -> void:
	_mission = m
	_offers = {}
	plan = {}
	var best := m.pairs_as_one(soldier, action, target, ghost)
	if ghost < 0:
		best.append_array(m.pairs(soldier, action, target))
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
	for one in best:
		if not _offers.has(one.target):
			_offers[one.target] = one
	if chosen not in _offers.values():
		chosen = {}
	if not chosen.is_empty():
		plan = m.preview_as_one(soldier, action, target, chosen) if is_as_one() else m.preview_together(soldier, action, target, chosen)


## As one can be done only once in a mission, so that comes last.
static func _rank(one: Dictionary) -> int:
	return (10000 if one.has("from") else 0) + Together.SILENT.find(one.action) * 100 + int(one.id)


## Whether somebody has to go there first.
func is_as_one() -> bool:
	return chosen.has("from")


## Whether the friend goes to another place.
func _goes(one: Dictionary) -> bool:
	return one.has("from") and one.from != _mission.soldiers[one.id].hex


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
			all.append({"id": enemy, "view": views[enemy], "text": "Together", "more": ("{walk} " if _goes(_offers[enemy]) else "") + _name(_offers[enemy]) + (" again" if _offers[enemy].get("again", false) else ""), "sure": not chosen.is_empty(), "back": ""})
	return all


## For the large tag: what the other does.
func also() -> String:
	return "" if chosen.is_empty() else "{%s} %s: %s" % [chosen.action, _name(chosen), Plans.NAMES[chosen.action]]


## For the large tag too: who goes there first. `is_there` is whether the one who is chosen doesn't have to.
func walks(is_there: bool) -> String:
	if chosen.is_empty() or not _goes(chosen):
		return "" if is_there else "{walk} Goes there first"
	if chosen.again:
		return "{walk} %s comes once more" % _name(chosen) if is_there else "{walk} Both go, %s again" % _name(chosen)
	return "{walk} %s goes there first" % _name(chosen) if is_there else "{walk} Both go there first"


## The line of text. `line` is what it says without a friend, `seen_by` who would see the one enemy fall, and `called` gives the name of an enemy.
func words(line: String, seen_by: Array, striker: String, called: Callable) -> String:
	if _offers.is_empty():
		return line
	if chosen.is_empty():
		if seen_by.size() == 1 and has(seen_by[0]):
			return "%s sees him fall, and will know. Tap him too: %s." % [called.call(seen_by[0], true), _does(_offers[seen_by[0]])]
		var names := {}
		for one: Dictionary in _offers.values():
			names[_name(one)] = true
		if names.size() == 1:
			return "%s Or tap the other: %s." % [line, _does(_offers.values()[0])]
		return "%s Or tap the other: %s strikes at the same moment." % [line, " or ".join(PackedStringArray(names.keys()))]
	if plan.seen_by.is_empty() and is_as_one():
		var goes: bool = chosen.mine != _mission.soldiers.filter(func(s: Squad) -> bool: return s.name == striker and s.side == Squad.OURS)[0].hex
		var way := "%s and %s go first" % [striker, _name(chosen)]
		if chosen.again:
			way = "%s%s comes once more" % [striker + " goes, " if goes else "", _name(chosen)]
		elif not goes or not _goes(chosen):
			way = "%s goes first" % (striker if goes else _name(chosen))
		return "%s, and they strike at the same moment.%s Tap again to do it." % [way, _risk(striker)]
	if plan.seen_by.is_empty():
		return "%s and %s strike at the same moment. Tap again to do it." % [striker, _name(chosen)]
	return "%s it, and will know. Tap again to do it anyway." % ("%s sees" % called.call(plan.seen_by[0], true) if plan.seen_by.size() == 1 else "%d of them see" % plan.seen_by.size())


func _name(one: Dictionary) -> String:
	return _mission.soldiers[one.id].name


func _does(one: Dictionary) -> String:
	if one.get("again", false):
		return "%s comes once more, and they strike at the same moment" % _name(one)
	return _name(one) + (" goes there first, and strikes at the same moment" if _goes(one) else " strikes at the same moment")


## What can still go wrong on one of the two ways, the worst first.
func _risk(striker: String) -> String:
	var own: Dictionary = _mission.risks(_mission.soldiers.filter(func(s: Squad) -> bool: return s.name == striker and s.side == Squad.OURS)[0].id, plan.first)
	var his: Dictionary = _mission.risks(chosen.id, plan.second)
	for one: Array in [["lost", " One you lost sight of was looking where %s goes."], ["near", " One you lost sight of was close to where %s goes."], ["later", " Later one comes by %s."], ["smells", " Later the dog comes by %s."], ["trail", " Later the dog finds the trail of %s."]]:
		for who: Array in [[own, striker], [his, _name(chosen)]]:
			if not who[0][one[0]].is_empty():
				return one[1] % who[1]
	return ""
