class_name Plans
extends RefCounted
## What each action would do, and why it can't be done. Previews and the actions themselves both ask here, so they always agree.
## Nothing here changes the mission or draws a number.
##
## A plan: {"problem", "tip", "stage", "chance", "why", "min", "max", "hits"}. `problem` is "" when it can be done, otherwise two words, and `tip` says what would help.
## `hits` is everyone it touches that the side knows of: {"id", "min", "max", "pins"}. `stage` is how far it came, to choose the best reason for the bar.

const BUILT: Array[String] = ["shoot", "suppress", "storm", "grenades", "lane", "takedown", "knock_out", "distract", "rescue", "charge", "open", "set_off", "work", "leave", "observe", "use",
		"knife", "pull", "climb", "trap", "smoke", "cut_down", "go", "fuse", "patch", "coat", "coat_off", "hold"]
const CLOSE: Array[String] = ["storm", "takedown", "knock_out", "pull"]  ## Close combat: only at someone next to him.
const FELLS: Array[String] = ["storm", "takedown", "knock_out", "knife", "pull"]  ## One surely goes down, and not everyone hears it. So it matters which friends of his see it.
const ON_GROUND: Array[String] = ["grenades", "lane", "distract", "charge", "open", "set_off", "work", "leave", "use", "climb", "trap", "smoke", "cut_down", "fuse", "coat", "coat_off", "hold"]
const ANYONE: Array[String] = ["work", "set_off", "leave", "use", "coat", "coat_off", "hold"]  ## What all of yours can do when there is reason to. The rest is in their type.
const ATTACKS: Array[String] = ["shoot", "suppress", "storm", "grenades", "cut_down"]  ## What gives you away.
const NAMES := {"shoot": "Shoot", "suppress": "Suppress", "storm": "Storm", "grenades": "Grenades", "lane": "Fire lane", "takedown": "Takedown", "knock_out": "Knock out", "distract": "Distract", "rescue": "Rescue", "charge": "Charge", "open": "Open", "set_off": "Set off", "work": "Big charge", "leave": "Leave", "observe": "Observe", "use": "Use",
		"knife": "Knife", "pull": "Pull in", "climb": "Climb", "trap": "Tripwire", "smoke": "Smoke", "cut_down": "Cut down", "go": "Go!", "fuse": "Time fuse", "patch": "Patch up", "coat": "Take his coat", "coat_off": "Coat off", "hold": "Hold them"}


static func why_no_action(m: Mission, s: Squad) -> String:
	if m.over != "":
		return "It's over"
	if s.is_out():
		return "Is down" if s.is_down() else "Is out"
	if s.side != m.side:
		return "Not now"
	return "Has acted" if s.acted else ""


static func why_no_move(m: Mission, s: Squad) -> String:
	var why := why_no_action(m, s)
	if why == "Has acted" and s.rang:
		why = ""  # The bell brings them to him, so he may still get out.
	return "Has moved" if why == "" and s.moved else why


static func move(m: Mission, s: Squad, hex: int) -> Dictionary:
	var why := why_no_move(m, s)
	if why != "":
		return {"problem": why, "tip": _tip(m, s, "move", why)}
	var way := m.reach(s.id)
	if not way.has(hex):
		return {"problem": "Too far", "tip": "%s can't get there this turn." % s.name}
	return {"problem": "", "tip": "", "pace": way.pace(hex), "path": _path(m, s, way, hex)}


## The way he takes: the straightest of the shortest, or when a known enemy would see or notice him on that, one round their red, if there is one at the same pace. The same for geese, but never through red.
static func _path(m: Mission, s: Squad, way: Reach, hex: int) -> PackedInt32Array:
	var path := way.path(hex)
	var pace := way.pace(hex)
	if not _eyes(m, s, path.slice(0, -1), pace).is_empty():
		var longer := _go_round(m, s, way, hex, PackedInt32Array())
		path = longer if not longer.is_empty() else path
	if s.side == Squad.OURS and not m.flocks.is_empty():
		var flocks := Geese.avoidable(m, hex, pace)
		if Geese.on_way(m, path, pace).any(func(one: Dictionary) -> bool: return one.at in flocks):
			var longer := _go_round(m, s, way, hex, flocks)
			path = longer if not longer.is_empty() else path
	return path


## A way at the same pace round the red of the enemies you know and round these geese. Empty when there is none.
static func _go_round(m: Mission, s: Squad, way: Reach, hex: int, flocks: PackedInt32Array) -> PackedInt32Array:
	var pace := way.pace(hex)
	var round_ := _round(m, s, way, pace, flocks)
	var best := hex if round_.has(hex) else -1
	if best < 0:  # He ends up in red, so just until there.
		for from: int in m.level.next.slice(hex * 6, hex * 6 + 6):
			if from >= 0 and round_.steps[from] >= 0 and round_.steps[from] < round_.speed and (best < 0 or round_.steps[from] < round_.steps[best]):
				best = from
	if best < 0:
		return PackedInt32Array()
	var longer := round_.path(best) if best != s.hex else PackedInt32Array([s.hex])
	if best != hex:
		longer.append(hex)
	return longer if (longer.size() - 1 <= way.sneaks) == (pace == "sneak") else PackedInt32Array()


## Where he can go without a step in the red of an enemy you know, and without setting off these geese. Kept until something changes, because every hex of a preview asks for it.
static func _round(m: Mission, s: Squad, way: Reach, pace: String, flocks: PackedInt32Array) -> Reach:
	return m.recall(["round", s.id, pace, flocks], _find_round.bind(m, s, way, pace, flocks))


static func _find_round(m: Mission, s: Squad, way: Reach, pace: String, flocks: PackedInt32Array) -> Reach:
	var key: Array = [s.id, pace, s.steps, s.again, s.moved, s.acted, s.attacked, m.changes.size(), m.smokes.hash(), m.is_open, flocks]
	for other in m.soldiers:
		key.append_array([other.hex, other.facing, other.pinned, other.is_out(), other.is_down(), other.spotted, other.is_cold(), other.group.mark if other.group else ""])
	if m.round_key != key:
		m.round_key = key
		var shuns := PackedInt32Array(Array(way.hexes).filter(func(hex: int) -> bool: return not _eyes(m, s, PackedInt32Array([s.hex, hex]), pace).is_empty() or Array(flocks).any(func(flock: int) -> bool: return Geese.minds(m, flock, hex, pace))))
		m.round_way = m.reach(s.id, shuns)
	return m.round_way


static func preview(m: Mission, s: Squad, action: String, target: int, from: int) -> Dictionary:
	if action == "move":
		from = target
	elif from < 0:
		from = s.hex
	var result := {"problem": "", "tip": "", "from": from, "pace": s.pace, "path": PackedInt32Array([s.hex]),
			"hidden": 0, "if_unseen": 0, "noise": [], "track": PackedInt32Array(), "hears": [], "seen_by": [], "smelled_by": PackedInt32Array(), "notices": [], "cackles": [], "eyes": [], "watchers": [], "threats": []}
	if action == "move" or from != s.hex:
		result.merge(move(m, s, from), true)
		if result.problem != "":
			return result
		result.eyes = _eyes(m, s, result.path, result.pace)
		result.watchers = _watchers(m, s, result.path, result.pace)
		result.track = Tracks.of(m, result.path)
	var hides := _hides(m, s, from, true, s.coat and Coat.ends(action))
	result.hidden = 1 if hides else 0
	if result.path.size() > 1:
		result.smelled_by = Nose.at(m, s, from)
	if action != "move":
		result.merge(of(m, s, action, target, from), true)
		result.erase("stage")
	if action == "climb" and result.problem == "":  # He ends up on the other side.
		var step := PackedInt32Array([from, target])
		var pace: String = result.pace if result.pace != "" else "sneak"
		result.eyes = result.eyes + _eyes(m, s, step, pace)
		result.watchers = result.watchers + _watchers(m, s, step, pace)
		result.hidden = 1 if hides and result.eyes.is_empty() else 0
		from = target
		result.smelled_by = Nose.at(m, s, from)
	if result.problem == "" and (Works.breaks_telephone(m, target) if action in ["grenades", "charge", "trap", "fuse"] else Works.set_off_breaks(m, s, target) if action == "set_off" else action == "open" and Works.is_telephone(m, from, target)):
		result.telephone = 1
	var attacks := action in ATTACKS
	result.threats = threats(m, s, from, result.pace != "walk" and not s.attacked and not attacks)
	for one: Dictionary in result.threats:
		one.knows = 1 if _would_know(m, s, m.soldiers[one.id], action if attacks else "", target, from, result.eyes) else 0
	Geese.foretell(m, action, target, result)
	_noises(m, s, action, target, result)
	if result.problem == "" and action == "use":
		result.notices = Use.notices(m, s, target)
		result.hears = result.hears.filter(func(id: int) -> bool: return not result.hits.any(func(hit: Dictionary) -> bool: return hit.id == id and hit.min >= m.soldiers[id].strength))
	if result.problem == "" and action == "smoke":
		Smoke.foretell(m, s, target, from, result)
	if result.problem == "" and action in FELLS:
		result.seen_by = m.foes(s).filter(func(other: Squad) -> bool: return other.id != target and not other.is_cold() and other.group.mark != "!" and Notice.sees_fall(m, other, m.soldiers[target])).map(func(other: Squad) -> int: return other.id)
	return result


## Whether he would be hidden on a hex. With `known_only` as far as his side can know, and `bare` without the coat he wears.
static func _hides(m: Mission, s: Squad, hex: int, known_only: bool, bare: bool = false) -> bool:
	return m.recall(["hides", s.id, hex, known_only, bare], _would_hide.bind(m, s, hex, known_only, bare))


static func _would_hide(m: Mission, s: Squad, hex: int, known_only: bool, bare: bool) -> bool:
	if s.side != Squad.OURS:
		return false
	if hex == s.hex:
		return Senses.is_hidden(m, s, hex, s.is_still(), s.is_low(), known_only, {}, bare)
	var way := m.reach(s.id)
	if not way.has(hex):
		return false
	var pace := way.pace(hex)
	var low := pace == "sneak" and not s.attacked
	if _is_caught_there(m, s, hex, pace, low, bare):
		return false
	var path := _path(m, s, way, hex)
	var eyes := _eyes(m, s, path, pace)
	if eyes.any(func(eye: Dictionary) -> bool: return eye.sees == 1):
		return false
	return Senses.is_hidden(m, s, hex, false, low, known_only, _turned(m, s, hex, pace, eyes, path), bare)


## Whether he isn't hidden there whichever way he comes: someone sees him on that hex, or hears or smells him there and then notices him. Much quicker than to find his way first.
static func _is_caught_there(m: Mission, s: Squad, hex: int, pace: String, low: bool, bare: bool) -> bool:
	var there: Array[Dictionary] = _eyes(m, s, PackedInt32Array([s.hex, hex]), pace)
	if there.any(func(eye: Dictionary) -> bool: return eye.sees == 1):
		return true
	var turned := _turned(m, s, hex, pace, [])
	return m.foes(s).any(func(other: Squad) -> bool: return turned.has(other.id) and Senses.perceives(m, other, hex, false, low, turned[other.id], -1, s.coat and not bare) != Senses.NOTHING)


## What a preview can't promise, see Mission.risks.
static func risks(m: Mission, s: Squad, plan: Dictionary) -> Dictionary:
	var found := {"lost": PackedInt32Array(), "near": PackedInt32Array(), "later": PackedInt32Array(), "smells": PackedInt32Array(), "trail": PackedInt32Array(), "tracked": PackedInt32Array()}
	if m.is_open or s.side != Squad.OURS or s.is_out() or (s.exposed and plan.is_empty()):
		return found
	var path: PackedInt32Array = plan.get("path", PackedInt32Array([s.hex]))
	var low: bool = plan.get("pace", s.pace) != "walk" and not s.attacked
	var still := s.is_still() and path.size() == 1
	if not still:
		for last in m.remembered():
			if Array(path).any(func(hex: int) -> bool: return Senses.would_catch(m, last.hex, last.facing, hex, low) and not (s.coat and not Coat.knows_faces(m.soldiers[last.id]) and m.level.distance(last.hex, hex) > Coat.near())):
				found.lost.append(last.id)
			elif m.level.distance(last.hex, path[-1]) <= int(Senses.numbers.dark):
				found.near.append(last.id)  # He may have turned since.
	if m.day.keeps_tracks:
		found.tracked = Tracks.seen_by(m, s, path, _turned(m, s, path[-1], plan.pace, plan.eyes, path) if path.size() > 1 else {})
	if plan.get("hidden", 1 if m.is_hidden(s.id) else 0) == 0:
		return found  # Then that is what you are told.
	var warned: Array = Array(plan.get("smelled_by", PackedInt32Array())) + plan.get("hears", []) + plan.get("notices", []) + plan.get("eyes", []).map(func(eye: Dictionary) -> int: return eye.id)
	var dogs := Nose.coming(m, s, path, path.size() > 1 and plan.get("pace", "") == "walk", warned)
	found.smells = dogs.him
	found.trail = dogs.trail
	for next in m.ghosts():
		if next.id in warned:
			continue  # It won't do what its ghost shows.
		var other := m.soldiers[next.id]
		if Smoke.once_lifted(m, func() -> bool: return Senses.perceives(m, other, path[-1], still, low, next.facing, next.hex, s.coat) != Senses.NOTHING):
			found.later.append(next.id)
			continue
		var stops: Array = [[next.hex, next.facing]]
		for i in range(1, next.path.size()):
			stops.append([next.path[i], m.level.direction(next.path[i - 1], next.path[i])])
		for d in 6 if next.about == 1 else 0:
			stops.append([next.hex, d])
		if next.path.size() > 1 and Array(next.path).any(func(hex: int) -> bool: return m.level.distance(hex, path[-1]) <= Tank.wide(other) and other.type.is_tank) or (next.about == 1 and path[-1] in next.path) or stops.any(func(stop: Array) -> bool: return Senses.perceives(m, other, path[-1], still, low, stop[1], stop[0], s.coat) != Senses.NOTHING):
			found.later.append(next.id)
	return found


## Who would look another way after a move, because it noticed or heard something: id -> facing. With the `path` also the geese on it.
static func _turned(m: Mission, s: Squad, hex: int, pace: String, eyes: Array[Dictionary], path: PackedInt32Array = []) -> Dictionary:
	var places := {}
	for eye in eyes:
		places[m.soldiers[eye.id].group] = eye.at
	for id in Nose.at(m, s, hex):
		places[m.soldiers[id].group] = hex
	for other in m.foes(s):
		if Senses.hears(m, other, m.day.noise_of(pace), hex):
			places[other.group] = hex
	var turned := {}
	for other in m.foes(s):
		if places.has(other.group) and other.group.mark != "!" and not other.pinned and places[other.group] != other.hex:
			turned[other.id] = m.level.direction(other.hex, places[other.group])
	Geese.turn(m, s, path, pace, places, turned)
	return turned


## Whether an enemy knows of him after he did this, as far as you can tell.
static func _would_know(m: Mission, s: Squad, enemy: Squad, attack: String, target: int, from: int, eyes: Array) -> bool:
	if m.knows(enemy, s) or eyes.any(func(eye: Dictionary) -> bool: return eye.sees == 1 and m.soldiers[eye.id].group == enemy.group):
		return true
	return attack != "" and (target == enemy.id and attack not in ON_GROUND or Senses.hears(m, enemy, SquadType.number(attack, "noise"), from))


## The known enemies whose red he goes through: {"at", "id", "sees"}, 1 when they see him and 0 when they only notice something.
static func _eyes(m: Mission, s: Squad, path: PackedInt32Array, pace: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if m.is_open or s.side != Squad.OURS:
		return list
	var coat := s.coat  # Once someone sees through it, the others do too, from there on.
	for hex in path.slice(1):
		for other in m.foes(s):
			var what := Senses.perceives(m, other, hex, false, pace != "walk" and not s.attacked, -1, -1, coat)
			coat = coat and what != Senses.SEEN
			if what != Senses.NOTHING:
				list.append({"at": hex, "id": other.id, "sees": 1 if what == Senses.SEEN else 0})
	return list


## What will be heard, and by which known enemies.
static func _noises(m: Mission, s: Squad, action: String, target: int, result: Dictionary) -> void:
	if m.is_open:
		return
	if result.path.size() > 1:
		_noise(m, s, m.day.noise_of(result.pace), result.from, result)
	for one: Dictionary in result.cackles if Geese.is_heeded(m) else []:
		if Geese.hit(m, action, target) != one.at or one.step < result.path.size():  # What lands among them is below.
			_noise(m, s, int(Geese.numbers.noise), one.at, result, true, int(Geese.numbers.reach))
	if action != "move" and result.problem == "":
		var quiet: Array = result.cackles.filter(func(one: Dictionary) -> bool: return one.step < result.path.size()).map(func(one: Dictionary) -> int: return one.at)
		var made: Array = Geese.once_quiet(m, quiet, func() -> Array: return [noise_of(m, action, target, result.from), is_lure(m, action, target), carries(m, action, target)])
		_noise(m, s, made[0].x, made[0].y, result, made[1], made[2])


## A stone for the hex next to him isn't thrown: he knocks there, softer, and also on the other side of a wall.
static func is_knock(m: Mission, action: String, target: int, from: int) -> bool:
	return action == "distract" and m.level.distance(from, target) == 1


## Whether an action makes them come to look, as a stone does.
static func is_lure(m: Mission, action: String, target: int) -> bool:
	return action == "distract" or (action == "use" and (Use.is_bell(m, target) or m.level.loads.has(target))) or Geese.louder(m, action, target) >= 0


## How far an action is heard when that isn't what its noise says, otherwise -1.
static func carries(m: Mission, action: String, target: int) -> int:
	if Geese.louder(m, action, target) >= 0:
		return int(Geese.numbers.reach)
	return SquadType.number("use", "reach_bell") if action == "use" and Use.is_bell(m, target) else -1


## How much noise an action makes, and on which hex.
static func noise_of(m: Mission, action: String, target: int, from: int) -> Vector2i:
	var flock := Geese.louder(m, action, target)
	if flock >= 0:
		return Vector2i(int(Geese.numbers.noise), flock)
	if action == "open" and Works.is_door(m, from, target):
		return Vector2i(SquadType.number("open", "noise_door"), from)
	if is_knock(m, action, target, from):
		return Vector2i(SquadType.number("distract", "noise_near"), target)
	if action == "use" and Use.is_bell(m, target):
		return Vector2i(SquadType.number("use", "noise_bell"), target)
	if action == "use" and m.level.loads.has(target):
		return Vector2i(SquadType.number("use", "noise_load"), Loads.place(m, target))
	return Vector2i(SquadType.number(action, "noise"), target if action in ["distract", "set_off", "climb", "smoke"] else from)


static func _noise(m: Mission, s: Squad, noise: int, at: int, result: Dictionary, lures: bool = false, far: int = -1) -> void:
	if noise == 0 or Tank.drowns(m, noise, at):
		return
	result.noise.append({"level": noise, "at": at, "reach": far if far >= 0 else Senses.carries(noise)})
	for other in m.foes(s):
		if Senses.hears(m, other, noise, at, far) and other.id not in result.hears and not (lures and Senses.is_busy(m, other, true, s, result.from, result.pace)):
			result.hears.append(other.id)


## What an action does from a hex. With `known_only` as far as the side of the soldier can know, otherwise as it is.
static func of(m: Mission, s: Squad, action: String, target: int, from: int, known_only: bool = true) -> Dictionary:
	var plan := {"problem": "", "tip": "", "stage": 0, "chance": 0, "why": "", "min": 0, "max": 0, "hits": []}
	var why := why_no_action(m, s)
	if why == "" and ((not s.can(action) and (action not in ANYONE or s.side != Squad.OURS)) or action not in BUILT):
		why = "Can't do"
	if why == "" and action == "suppress" and not _gun_is_ready(m, s, from):
		why = "Has moved"
	if why == "" and s.left(action) == 0:
		why = "None left"
	if why != "":
		return _no(plan, 0, why, _tip(m, s, action, why))
	if action in Tank.HARMLESS and target >= 0 and target < m.soldiers.size() and m.soldiers[target].type.is_tank:
		return _no(plan, 2, "Armoured", Tank.TIP)
	if action in Skills.ALL:
		return Skills.plan(m, s, action, plan, target, from)
	if action == "grenades":
		return _grenades(m, s, plan, target, from)
	if action == "lane":
		return _lane(m, s, plan, target, from)
	if action == "distract":
		return _distract(m, s, plan, target, from)
	if action == "charge":
		return Works.plan_charge(m, s, plan, target, from)
	if action == "open":
		return Works.plan_open(m, s, plan, target, from)
	if action == "set_off":
		return Works.plan_set_off(m, s, plan, target, from)
	if action == "work":
		return m.job.plan_work(m, s, plan, from)
	if action in ["coat", "coat_off"]:
		return Coat.plan(m, s, action, plan, target, from)
	if action == "use":
		return Use.plan(m, s, plan, target, from)
	if action == "hold":
		return Hold.plan(m, s, plan)
	if action == "leave":
		return Works._sure(plan) if from in Job.exits(m) else _no(plan, 1, "Not here", "Leave over the edge, where the arrows are.")
	for other in whom(m, s, action):
		if other.id == target:
			match action:
				"rescue":
					return _rescue(m, s, plan, other, from)
				"observe":
					return _observe(m, s, plan, other, from)
				"shoot":
					plan = shot(m, s, from, other, other.hex, other.is_low(), other.pinned != Squad.FREE)
					if plan.problem == "" and s.pinned == Squad.FREE and not s.coat and _hides(m, s, from, known_only):  # In their coat it is no ambush.
						_make_sure(plan)
					return plan
				"suppress":
					return _suppress(m, s, plan, other, from)
				"storm":
					return _storm(m, s, plan, other, from)
				"takedown":
					return _takedown(m, s, plan, other, from)
				"knock_out":
					return _knock_out(m, s, plan, other, from)
	return _no(plan, 1, "No target", _tip(m, s, action, "No target"))


## Whether his gun hasn't moved, or for who can do that only by sneaking.
static func _gun_is_ready(m: Mission, s: Squad, from: int) -> bool:
	if from != s.hex:
		var way := m.reach(s.id) if s.guns_on() else null
		return way != null and way.has(from) and way.pace(from) == "sneak"
	return s.steps == 0 or (s.guns_on() and s.pace == "sneak")


## The soldiers an action could be for: your enemies, or friends who are down.
static func whom(m: Mission, s: Squad, action: String) -> Array[Squad]:
	if action in Skills.FRIENDS:
		return m.soldiers.filter(func(other: Squad) -> bool: return other.side == s.side and other != s and not other.is_out())
	return m.soldiers.filter(func(other: Squad) -> bool: return other.side == s.side and other.is_down()) if action == "rescue" else m.foes(s)


## A shot of one soldier at another, from where they would stand, whoever's turn it is.
static func shot(m: Mission, s: Squad, from: int, other: Squad, at: int, is_low: bool, is_pinned: bool) -> Dictionary:
	var plan := {"problem": "", "tip": "", "stage": 0, "chance": 0, "why": "", "min": 0, "max": 0, "hits": []}
	if not _in_view(m, s, plan, from, at, is_low):
		return plan
	var behind := m.level.cover(at, from)
	var applies := PackedStringArray()
	if behind.cover != "":
		applies.append(behind.cover)
		plan.why = behind.words
	else:
		plan.why = "from the side" if m.level.has_cover(at) else "in the open"
	if is_pinned:
		applies.append("target_pinned")
		plan.why = "pinned, " + plan.why
	if s.pinned:
		applies.append("shooter_pinned")
		plan.why = "%s is pinned" % s.name
	plan.chance = Odds.chance(applies)
	_harm(plan, other, s.type.damage_min, s.type.damage_max, false)
	return plan


## From hiding a shot always hits, and pins. Not for who is pinned himself.
static func _make_sure(plan: Dictionary) -> void:
	plan.chance = int(Odds.numbers.shooter_hidden)
	plan.why = "hidden"
	plan.if_unseen = 1
	plan.pins = true
	for hit: Dictionary in plan.hits:
		hit.pins = 1


static func _in_view(m: Mission, s: Squad, plan: Dictionary, from: int, at: int, is_low: bool) -> bool:
	var far := m.level.distance(from, at)
	if far > s.type.reach:
		_no(plan, 2, "Too far", "%d away, range %d." % [far, s.type.reach])
	elif s.type.is_tank and not m.level.in_front(from, s.facing, at):
		_no(plan, 3, "Not in front", "It has to turn first.")
	elif far > m.day.sight:
		_no(plan, 2, "Too far", too_foggy(m))
	elif not m.sees(from, at, is_low):
		_no(plan, 3, "No view", "%s can't see him from there. Go round what is in between." % s.name)
	return plan.problem == ""


static func too_foggy(m: Mission) -> String:
	return "In the %s nobody sees further than %d hexes." % [m.day.name.to_lower(), m.day.sight]


static func _suppress(m: Mission, s: Squad, plan: Dictionary, other: Squad, from: int) -> Dictionary:
	if not _in_view(m, s, plan, from, other.hex, other.is_low()):
		return plan
	plan.chance = 100
	plan.why = "always"
	for one in burst(m, s, other.hex):
		if one in m.foes(s):
			plan.hits.append({"id": one.id, "min": 0, "max": 0, "pins": 1})
	return plan


## Everyone that Suppress pins: the enemies within its blast that no wall protects.
static func burst(m: Mission, s: Squad, hex: int) -> Array[Squad]:
	return blast(m, hex, SquadType.number("suppress", "blast")).filter(func(other: Squad) -> bool: return other.side != s.side and not other.spared and not other.type.is_tank)


## Everyone within so many hexes, except behind the wall of a house.
static func blast(m: Mission, hex: int, far: int) -> Array[Squad]:
	return m.soldiers.filter(func(s: Squad) -> bool: return not s.is_out() and m.level.distance(hex, s.hex) <= far and m.level.clear(hex, s.hex))


## Everyone a grenade hurts that someone throws from a hex.
static func grenade_hits(m: Mission, hex: int, from: int) -> Array[Squad]:
	return blast(m, hex, SquadType.number("grenades", "blast")).filter(func(other: Squad) -> bool: return not other.type.is_tank or Tank.is_open_to(m, other, from))


static func _storm(m: Mission, s: Squad, plan: Dictionary, other: Squad, from: int) -> Dictionary:
	var hides := other.pinned == Squad.FREE and _hides(m, s, from, true)
	if other.pinned == Squad.FREE and not hides:
		return _no(plan, 2, "Not pinned", "Storm needs a pinned enemy%s. %s" % ["" if m.is_open else ", or to sneak up on him", _who_can_pin(m, s, other)])
	if not m.level.is_next(from, other.hex):
		return _no(plan, 3, "Not near", "%s must stand next to him, with nothing in between." % s.name)
	plan.chance = 100
	plan.why = "hidden" if hides else "pinned"
	plan.if_unseen = 1 if hides else 0
	_harm(plan, other, SquadType.number("storm", "damage"), SquadType.number("storm", "damage"), false)
	return plan


## The first time he is out cold, and who is that already is finished with the same blow.
static func _knock_out(m: Mission, s: Squad, plan: Dictionary, other: Squad, from: int) -> Dictionary:
	if not other.is_cold() and not _hides(m, s, from, true):
		return _no(plan, 2, "Not hidden", _tip(m, s, "knock_out", "Not hidden"))
	if not m.level.is_next(from, other.hex):
		return _no(plan, 3, "Not near", "%s must sneak up next to him, out of his sight." % s.name)
	plan.chance = 100
	plan.why = "out cold" if other.is_cold() else "hidden"
	plan.if_unseen = 0 if other.is_cold() else 1
	var damage := SquadType.number("knock_out", "damage") if other.is_cold() else 0
	_harm(plan, other, damage, damage, not other.is_cold())
	return plan


static func _takedown(m: Mission, s: Squad, plan: Dictionary, other: Squad, from: int, pulls: bool = false) -> Dictionary:
	if not other.is_cold() and not _hides(m, s, from, true):
		return _no(plan, 2, "Not hidden", _tip(m, s, "takedown", "Not hidden"))
	if not (Skills.can_pull(m, from, other.hex) if pulls else m.level.is_next(from, other.hex)):
		return _no(plan, 3, "Not near", "%s must sneak up next to him, out of his sight.%s" % [s.name, " A window may be in between." if pulls else ""])
	plan.chance = 100
	plan.why = "out cold" if other.is_cold() else "hidden"
	plan.if_unseen = 0 if other.is_cold() else 1
	_harm(plan, other, SquadType.number("takedown", "damage"), SquadType.number("takedown", "damage"), false)
	return plan


static func _rescue(m: Mission, s: Squad, plan: Dictionary, other: Squad, from: int) -> Dictionary:
	if not m.level.is_next(from, other.hex):
		return _no(plan, 3, "Not near", "%s must come next to %s, with nothing in between." % [s.name, other.name])
	plan.chance = 100
	plan.why = "always"
	return plan


static func _observe(m: Mission, s: Squad, plan: Dictionary, other: Squad, from: int) -> Dictionary:
	var heard := Talk.is_heard(m, other, from)
	if other.group.observed and not heard:
		return _no(plan, 2, "Too far" if Talk.knows_something(m, other) else "Known already", "You know what he does." + (" Within %d hexes %s also hears what he knows." % [SquadType.number("observe", "near"), s.name] if Talk.knows_something(m, other) else ""))
	if not m.sees(from, other.hex, other.is_low()):
		return _no(plan, 3, "No view", "%s must see him." % s.name)
	plan.hears_it = 1 if heard else 0
	return Works._sure(plan)


static func _distract(m: Mission, s: Squad, plan: Dictionary, target: int, from: int) -> Dictionary:
	if not (m.level.can_stand(target) or Geese.is_flock(m, target)) or target == from:
		return _no(plan, 1, "No room", "A stone must land where someone can stand.")
	if m.level.distance(from, target) > s.number("distract", "range"):
		return _no(plan, 2, "Too far", "%s throws a stone up to %d hexes." % [s.name, s.number("distract", "range")])
	if not is_knock(m, "distract", target, from) and not m.level.clear(from, target):
		return _no(plan, 3, "No view", "A wall is in between. Throw through a window or a door, or knock on the wall from next to it.")
	plan.chance = 100
	plan.why = "always"
	return plan


static func _grenades(m: Mission, s: Squad, plan: Dictionary, target: int, from: int) -> Dictionary:
	if target < 0 or target >= m.level.count or m.level.distance(from, target) > s.number("grenades", "range"):
		return _no(plan, 2, "Too far", "%s throws up to %d hexes." % [s.name, s.number("grenades", "range")])
	if not m.level.clear(from, target):
		return _no(plan, 3, "No view", "A wall is in between. Throw through a window or a door.")
	plan.chance = 100
	plan.why = "always"
	for other in grenade_hits(m, target, from):
		if other == s:
			if m.level.distance(target, from) <= SquadType.number("grenades", "blast"):
				_harm(plan, s, SquadType.number("grenades", "damage"), SquadType.number("grenades", "damage"), false)
		elif other in m.known(s.side):
			_harm(plan, other, SquadType.number("grenades", "damage"), SquadType.number("grenades", "damage"), false)
	var tank := Tank.at(m, target)
	if plan.hits.is_empty() and tank and not tank.is_out():
		return _no(plan, 3, "Armoured", Tank.TIP)
	return plan


static func lane_hexes(m: Mission, target: int) -> PackedInt32Array:
	@warning_ignore("integer_division")
	return m.level.line(target / 6, target % 6, SquadType.number("lane", "length")) if target >= 0 and target < m.level.count * 6 else PackedInt32Array()


static func _lane(m: Mission, s: Squad, plan: Dictionary, target: int, from: int) -> Dictionary:
	var hexes := lane_hexes(m, target)
	if hexes.is_empty():
		return _no(plan, 1, "No room", "A fire lane is %d hexes long." % SquadType.number("lane", "length"))
	for hex in hexes:
		if m.level.distance(from, hex) > s.type.reach:
			return _no(plan, 2, "Too far", "All of the lane must lie within %d hexes." % s.type.reach)
	for hex in hexes:
		if hex == from or not m.sees(from, hex, false):
			return _no(plan, 3, "No view", "%s must see all of the lane." % s.name)
	plan.chance = 100
	plan.why = "always"
	plan.hexes = hexes
	return plan


## Where an action aimed at the ground can go: for a stone, a grenade or a lane everywhere it can come, so that it never tells whether someone is there.
## With `one` it stops at the first.
static func places(m: Mission, s: Squad, action: String, from: int, one: bool = false) -> PackedInt32Array:
	return m.recall(["places", s.id, action, from, one], _find_places.bind(m, s, action, from, one))


static func _find_places(m: Mission, s: Squad, action: String, from: int, one: bool) -> PackedInt32Array:
	var list := PackedInt32Array()
	if action in ["grenades", "distract"]:
		for hex in m.level.count:
			if hex != from and m.level.distance(from, hex) <= s.number(action, "range") and of(m, s, action, hex, from).problem == "":
				list.append(hex)
				if one:
					return list
	elif action == "lane" and why_no_action(m, s) == "" and s.can(action):
		var good := PackedByteArray()
		var length := SquadType.number("lane", "length")
		for hex in m.level.count:
			good.append(1 if hex != from and m.level.distance(from, hex) <= s.type.reach and m.sees(from, hex, false) else 0)
		for hex in m.level.count:
			if good[hex] == 0:
				continue
			for d in 6:
				var at := hex
				var long := 0  # As lane_hexes(), but it stops where it can't go on.
				while long < length and at >= 0 and good[at] == 1:
					at = m.level._neighbour(at, d)
					long += 1
				if long == length:
					list.append(m.lane_target(hex, d))
					if one:
						return list
	elif action == "coat":
		return PackedInt32Array(Array(Coat.places(m, s, from)).filter(func(hex: int) -> bool: return of(m, s, action, hex, from).problem == ""))
	elif action in ["work", "leave", "coat_off", "hold"]:
		return PackedInt32Array([from] if of(m, s, action, from, from).problem == "" else [])
	elif action in ["charge", "open", "set_off"]:
		return Works.places(m, s, action, from)
	elif action == "use":
		return Use.near(m, from) if why_no_action(m, s) == "" else list
	elif action in Skills.ALL:
		return Skills.places(m, s, action, from, one)
	return list


## Which of those places touch an enemy you know: a grenade that hits him, or a stone that he hears.
static func touching(m: Mission, s: Squad, action: String, from: int) -> PackedInt32Array:
	var foes := m.foes(s)
	if action == "distract":
		var pace := m.reach(s.id).pace(from) if from != s.hex else s.pace
		foes = foes.filter(func(other: Squad) -> bool: return not Senses.is_busy(m, other, true, s, from, pace))
	var list := PackedInt32Array()
	for hex in places(m, s, action, from):
		if action == "grenades" and Works.breaks_telephone(m, hex):
			list.append(hex)
			continue
		var noise := noise_of(m, action, hex, from)
		var far := carries(m, action, hex)
		for other in foes:
			if Senses.hears(m, other, noise.x, noise.y, far) if action == "distract" else m.level.distance(hex, other.hex) <= SquadType.number(action, "blast") and m.level.clear(hex, other.hex) and (not other.type.is_tank or Tank.is_open_to(m, other, from)):
				list.append(hex)
				break
	return list


## Whether an action has no place in the bar now, because there is nothing it could ever be for.
static func _is_off(m: Mission, s: Squad, action: String, from: int) -> bool:
	match action:
		"takedown", "knock_out", "distract", "observe", "knife", "pull":
			return m.is_open
		"rescue":
			return whom(m, s, action).is_empty()
		"work":
			return not m.job.needs_work(m)
		"leave":
			return from not in Job.exits(m)
		"use":
			return Use.near(m, from).is_empty()
		"set_off":
			return Works.charges_of(m, s).is_empty()
		"coat":
			return Coat.places(m, s, from).is_empty()
		"coat_off":
			return not s.coat
		"hold":
			return s.acted or not Hold.is_time(m, s)
	return action not in BUILT


static func bar(m: Mission, s: Squad, from: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for action: String in s.actions() + ([s.skill] if s.skill != "" else []) + ANYONE:
		if _is_off(m, s, action, from):
			continue
		var best := {"problem": "No target", "tip": _tip(m, s, action, "No target"), "stage": -1}
		if action in ON_GROUND:
			var some := from
			if action == "lane":
				some = m.lane_target(from, 0)
			elif action == "set_off":
				some = Works.charges_of(m, s)[0].hex
			elif action == "coat":
				some = Coat.places(m, s, from)[0]
			var plan := of(m, s, action, some, from)
			if plan.stage == 0 and plan.problem != "":
				best = plan
			elif not places(m, s, action, from, true).is_empty():
				best = {"problem": "", "tip": ""}
			elif action in ["work", "set_off", "coat"]:
				best = plan
		else:
			for target: int in [-1] + whom(m, s, action).map(func(other: Squad) -> int: return other.id):
				var plan := of(m, s, action, target, from)
				if plan.problem == "":
					best = plan
					break
				if plan.stage > int(best.stage):
					best = plan
		list.append({"action": action, "name": NAMES[action], "problem": best.problem, "tip": best.tip, "left": s.left(action)})
	return list


## The enemies it knows that can shoot at it on a hex in their next turn, the best chance first.
static func threats(m: Mission, s: Squad, hex: int, is_low: bool) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for other in m.foes(s):
		if other.cold > m.turn:
			continue  # He sleeps through their turn.
		# Who began this turn pinned gets up at its end.
		var plan := shot(m, other, other.hex, s, hex, is_low, s.pinned == Squad.PINNED)
		if plan.problem == "":
			list.append({"id": other.id, "chance": plan.chance, "why": plan.why, "min": plan.min, "max": plan.max})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chance > b.chance or (a.chance == b.chance and a.id < b.id))
	return list


## Who watches and would shoot at someone that comes to a hex: {"id", "at", "chance", "why", "min", "max"}.
static func watchers_at(m: Mission, s: Squad, hex: int, is_low: bool, by: Array[Squad]) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for other in by:
		if other.watching and m.level.in_front(other.hex, other.facing, hex):
			var plan := shot(m, other, other.hex, s, hex, is_low, s.pinned != Squad.FREE)
			if plan.problem == "":
				list.append({"id": other.id, "at": hex, "chance": plan.chance, "why": plan.why, "min": plan.min, "max": plan.max})
	return list


## The known watchers that shoot on the way, each once. They must know him, or see him on the way.
static func _watchers(m: Mission, s: Squad, path: PackedInt32Array, pace: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var low := pace != "walk" and not s.attacked
	var ready := m.foes(s).filter(func(other: Squad) -> bool: return other.watching)
	var aware := ready.filter(func(other: Squad) -> bool: return m.knows(other, s))
	for hex in path.slice(1):
		for eye in _eyes(m, s, PackedInt32Array([s.hex, hex]), pace):
			if eye.sees == 1:
				for other: Squad in ready:
					if other.group == m.soldiers[eye.id].group and other not in aware:
						aware.append(other)
		for one in watchers_at(m, s, hex, low, aware):
			ready.erase(m.soldiers[one.id])
			list.append(one)
		aware = aware.filter(func(other: Squad) -> bool: return other in ready)
	return list


static func _harm(plan: Dictionary, other: Squad, least: int, most: int, pins: bool) -> void:
	plan.min = mini(least, other.strength)
	plan.max = mini(most, other.strength)
	plan.hits.append({"id": other.id, "min": plan.min, "max": plan.max, "pins": 1 if pins else 0})


static func _no(plan: Dictionary, stage: int, problem: String, tip: String) -> Dictionary:
	plan.stage = stage
	plan.problem = problem
	plan.tip = tip
	return plan


static func _tip(m: Mission, s: Squad, action: String, problem: String) -> String:
	match problem:
		"It's over":
			return "The mission has ended."
		"Is down":
			return "%s needs a friend next to him." % s.name
		"Is out":
			return "%s is out of the fight." % s.name
		"Not now":
			return "Wait for your own turn."
		"Has acted":
			return "%s can act again next turn." % s.name
		"Can't do":
			return ("%s can't do that." if action in s.type.actions else "%s hasn't learnt that.") % s.name
		"None left":
			return "%s has used them all." % s.name
		"Has moved":
			if action == "suppress" and s.guns_on():
				return "%s can do it after a sneak, but not after a walk." % s.name
			return "The gun must stand still first. Next turn, before %s moves." % s.name if action == "suppress" else "%s can move again next turn." % s.name
		"Not hidden":
			return "%s only works unseen. %s must get out of their sight first." % ["A knock-out" if action == "knock_out" else "A takedown", s.name]
		"No target":
			if action in Skills.ALL:
				return Skills.tip(s, action)
			if action == "work":
				return "%s must stand next to it." % s.name
			if action == "charge":
				return "There is no room for a charge next to %s." % s.name
			if action == "open":
				return Works.tip_open(s)
			if action == "set_off":
				return "There is no charge that can go off."
			if action == "rescue":
				return "Nobody is down."
			if action == "lane":
				return "%s sees no line of %d hexes from here." % [s.name, SquadType.number("lane", "length")]
			return "%s knows of no enemy." % s.name
	return ""


## Only a friend who sees him from where he is now.
static func _who_can_pin(m: Mission, s: Squad, foe: Squad) -> String:
	var later := ""
	for other in m.soldiers:
		if other.side != s.side or other.is_out() or not other.can("suppress") or m.level.distance(other.hex, foe.hex) > other.type.reach or not m.sees(other.hex, foe.hex, foe.is_low()):
			continue
		if _gun_is_ready(m, other, other.hex) and not other.acted:
			return "%s can pin him." % other.name
		later = "%s can pin him next turn." % other.name
	return later if later != "" else "Nobody here can pin him now."
