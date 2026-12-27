extends SceneTree
## Measures what the borrowed coat brings (ADR-101): how soon Corin alone can stand at the shells of Corvane without anyone noticing or hearing him, when the others keep to their rounds.
## For each set of routes, start and man he takes first: in that man's coat, and in his own clothes. Any path counts, so no plan of a person does better without being noticed.
## And from the road, through the gate: on how many of the first 8 turns he can set off, and be in the yard two turns later at most.
## "day" as argument has it all happen by day, when they see twice as far. Not in 14 turns is "-".

const FAR := 14  ## Turns.
const NEVER := 99

const WIRE: Array[Vector2] = [Vector2(1560, 984), Vector2(4680, 984), Vector2(4680, 2791), Vector2(2360, 2791), Vector2(2360, 2235), Vector2(1560, 2235)]

var goals: PackedInt32Array = []
var yard: Dictionary = {}  ## The hexes inside the wire, without the houses.


func _init() -> void:
	var level := Level.named("corvane")
	if "day" in OS.get_cmdline_user_args():
		level.is_night = false
		level._dark.fill(0)
	goals = PackedInt32Array(range(21, 25).map(func(c: int) -> int: return level.at(c, 13)))
	for hex in level.count:
		if level.can_stand(hex) and level.house[hex] < 0 and Geometry2D.is_point_in_polygon(Vector2(level.centre(hex)), PackedVector2Array(WIRE)):
			yard[hex] = true
	print("the first turn in the yard, and at the shells")
	for of_set in 2:
		_gate(_alone(Mission.start("corvane", 1, {"start": "south", "set": of_set})), level.at(34, 14), of_set)
		for start: String in ["south", "north"]:
			var m := Mission.start("corvane", 1, {"start": start, "set": of_set})
			print("set %d, %s: nobody taken %s" % [of_set, start, _say(_run(_alone(m), {m.soldiers[0].hex: true}, false))])
			for one in _kills(_alone(m), m.soldiers[0].hex):
				var after: Mission = one.after
				print("  takes %-8s on turn %d: in the coat %s, without %s" % [one.name, one.turn, _say(_run(_copy(after), one.from, true)), _say(_run(_copy(after), one.from, false))])
	quit()


## From the road, before the gate. Nobody has been taken yet: this is only what the coat does to the gate itself.
func _gate(m: Mission, road: int, of_set: int) -> void:
	var found := {true: 0, false: 0}
	for turn in range(1, 9):
		for coat: bool in found:
			var it := _copy(m)
			var from := {road: true}
			for more in 2:
				from = _go(it, from, _safe(it, coat), coat)
				if from.keys().any(func(hex: int) -> bool: return yard.has(hex)):
					found[coat] += 1
					break
				it.end_turn()
		m.end_turn()
	print("set %d, from the road: in the coat on %d of 8 turns, without on %d" % [of_set, found[true], found[false]])


static func _say(turns: Array) -> String:
	return " ".join(turns.map(func(turn: int) -> String: return "-" if turn == NEVER else str(turn)))


static func _copy(m: Mission) -> Mission:
	return Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))


## Without anyone of yours in the way: they wait in a corner, and nobody of theirs can notice them there.
static func _alone(m: Mission) -> Mission:
	var it := _copy(m)
	for s in it.soldiers:
		if s.side == Squad.OURS and s.id > 0:
			s.hex = 0
			s.type = SquadType.all.scout
	it.soldiers[0].hex = 0
	return it


## Whether an enemy makes nothing of him on a hex.
static func _is_safe(m: Mission, who: Squad, hex: int, still: bool, low: bool, coat: bool, facing: int = -1, at: int = -1) -> bool:
	return Senses.perceives(m, who, hex, still, low, facing, at, coat) == Senses.NOTHING


## The hexes where nobody notices him: "walk" and "sneak" while he goes there, "waits" for who stays there, each in his turn and in theirs, and "heard".
func _safe(m: Mission, coat: bool) -> Dictionary:
	var it := {"walk": {}, "sneak": {}, "walk_ends": {}, "sneak_ends": {}, "waits": {}, "heard": {}, "taken": PackedByteArray()}
	it.taken.resize(m.level.count)
	var poses := []
	var gone := {}
	var theirs := Guards.order(m)
	for s in theirs:
		it.taken[s.hex] = 1
		var plan := Guards.next_step(m, s, false, gone)
		gone[s.id] = plan.path[-1]
		var mine := [[s.hex, s.facing]]
		for i in range(1, plan.path.size()):
			mine.append([plan.path[i], m.level.direction(plan.path[i - 1], plan.path[i])])
		for d in 6 if s.errand == "go" or plan.get("about", 0) == 1 else 0:
			mine.append([plan.path[-1], d])
		mine.append([plan.path[-1], plan.facing])
		poses.append([s, mine])
	for hex in m.level.count:
		if not m.level.can_stand(hex):
			continue
		for pace: String in ["walk", "sneak", "waits"]:
			var low := pace != "walk"
			var still := pace == "waits"
			if theirs.all(func(s: Squad) -> bool: return _is_safe(m, s, hex, still, low, coat)):
				it[pace][hex] = true
				if poses.all(func(one: Array) -> bool: return one[1].all(func(pose: Array) -> bool: return pose[0] != hex and _is_safe(m, one[0], hex, still, low, coat, pose[1], pose[0]))):
					it[pace if still else pace + "_ends"][hex] = true
				elif still:
					it.waits.erase(hex)
		if theirs.any(func(s: Squad) -> bool: return Senses.hears(m, s, 1, hex)):
			it.heard[hex] = true
	return it


## Where he can be at the end of his turn, from any of these hexes. `ends` is false for what he does before their turn, such as a takedown.
func _go(m: Mission, from: Dictionary, safe: Dictionary, coat: bool, ends: bool = true) -> Dictionary:
	var to := {}
	for hex: int in from:
		if safe.waits.has(hex) or not ends:
			to[hex] = true
		for pace: String in ["walk"] if coat else ["sneak", "walk"]:
			var taken: PackedByteArray = safe.taken.duplicate()
			for i in taken.size():
				if not safe[pace].has(i):
					taken[i] = 1
			var way := Reach.find(m.level, hex, 12 if pace == "walk" else 6, 6, taken)
			for one in way.hexes:
				if (pace == "sneak" or not safe.heard.has(one)) and (not ends or safe[pace + "_ends"].has(one)):
					to[one] = true
	return to


func _run(m: Mission, from: Dictionary, coat: bool) -> Array:
	var found := [NEVER, NEVER]
	while m.turn <= FAR and not from.is_empty() and not (m.alarm and m.alarm.is_on()):
		from = _go(m, from, _safe(m, coat), coat)
		if found[0] == NEVER and from.keys().any(func(hex: int) -> bool: return yard.has(hex)):
			found[0] = m.turn
		if Array(goals).any(func(hex: int) -> bool: return from.has(hex)):
			found[1] = m.turn
			break
		m.end_turn()
	return found


## Whom he can take down without anyone seeing it, the first turn he can: {"name", "turn", "from", "after"}. He puts the coat on in the turn after that, and goes on from the next.
func _kills(m: Mission, start: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var from := {start: true}
	var done := {}
	while m.turn <= 8 and not from.is_empty() and not m.alarm.is_on():
		var safe := _safe(m, false)
		var there := _go(m, from, safe, false, false)
		for s in Guards.order(m):
			if done.has(s.id) or Guards.order(m).any(func(o: Squad) -> bool: return o != s and Notice.sees_fall(m, o, s)):
				continue
			var next := {}
			for hex in m.level.next.slice(s.hex * 6, s.hex * 6 + 6):
				if hex >= 0 and there.has(hex):
					next[hex] = true
			if next.is_empty():
				continue
			done[s.id] = true
			var after := _copy(m)
			after.soldiers[s.id].strength = 0
			var turn := m.turn
			var wait := _safe(after, false)
			after.end_turn()
			next = _still(next, wait)
			wait = _safe(after, false)  # He puts it on.
			after.end_turn()
			next = _still(next, wait)
			if not next.is_empty():
				list.append({"name": s.name, "turn": turn, "from": next, "after": after})
		from = _go(m, from, safe, false)
		m.end_turn()
	return list


static func _still(from: Dictionary, safe: Dictionary) -> Dictionary:
	var left := {}
	for hex: int in from:
		if safe.waits.has(hex):
			left[hex] = true
	return left
