class_name Geese
extends RefCounted
## Flocks of geese that cackle at whoever comes near (design, section 6). A mission has them in its data, as "geese". A flock fills its hex, never moves, and is no cover.
## They cackle at yours and at theirs. When yours set them off the enemy hears it as a stone, from where the flock is, so it never tells who came by. When theirs do, you hear it, and no more than that.
## They are in Mission.flocks: {"hex", "till"}, the turn at whose end they mind somebody again. Until then the flock is quiet, whoever comes.

const LANDS: Array[String] = ["distract", "smoke", "grenades"]  ## What can land among them.

static var numbers: Dictionary = SquadType.data.geese


## Puts them in a mission. Nobody can stand there, so the mission goes on with another level.
static func settle(m: Mission, flocks: Array) -> void:
	if flocks.is_empty():
		return
	m.flocks.assign(flocks)
	m.level = m.level.changed({"kind": "flock", "hexes": flocks.map(func(one: Dictionary) -> int: return one.hex)})


static func from_data(m: Mission, spots: Array) -> void:
	settle(m, spots.map(func(at: Array) -> Dictionary: return {"hex": m.level.at(int(at[0]), int(at[1])), "till": 0}))


static func is_flock(m: Mission, hex: int) -> bool:
	return m.flocks.any(func(one: Dictionary) -> bool: return one.hex == hex)


## The flocks that would cackle now.
static func ready(m: Mission) -> PackedInt32Array:
	return PackedInt32Array(m.flocks.filter(func(one: Dictionary) -> bool: return one.till < m.turn).map(func(one: Dictionary) -> int: return one.hex))


## Whether someone who comes on a hex at that pace sets off a flock. Only a wall of a house keeps him from it.
static func minds(m: Mission, flock: int, hex: int, pace: String) -> bool:
	return m.level.distance(flock, hex) <= int(numbers[pace]) and m.level.clear(flock, hex)


## Every hex where someone would set it off at that pace.
static func hexes(m: Mission, flock: int, pace: String) -> PackedInt32Array:
	return PackedInt32Array(range(m.level.count).filter(func(hex: int) -> bool: return minds(m, flock, hex, pace)))


## Whether the enemy comes to look. In the alarm they have something better to do, as with the bell.
static func is_heeded(m: Mission) -> bool:
	return not m.is_open and not (m.alarm and m.alarm.is_on())


# What it would do.


## The flocks he sets off on a way: {"at", "step"}, each once, at the first hex of the path where he does.
static func on_way(m: Mission, path: PackedInt32Array, pace: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for flock in ready(m):
		for i in range(1, path.size()):
			if minds(m, flock, path[i], pace):
				list.append({"at": flock, "step": i})
				break
	return list


## The flocks he could go round: those that don't cackle at where he ends.
static func avoidable(m: Mission, hex: int, pace: String) -> PackedInt32Array:
	return PackedInt32Array(Array(ready(m)).filter(func(flock: int) -> bool: return not minds(m, flock, hex, pace)))


## The ready flock among which something lands, or -1.
static func hit(m: Mission, action: String, target: int) -> int:
	if action in LANDS and target >= 0:
		for flock in ready(m):
			if m.level.distance(flock, target) <= int(numbers.lands) and m.level.clear(flock, target):
				return flock
	return -1


## The flock that is heard instead of what lands there, or -1. Nobody hears it above a bang, nor above an engine.
static func louder(m: Mission, action: String, target: int) -> int:
	var flock := hit(m, action, target)
	return flock if flock >= 0 and action != "grenades" and is_heeded(m) and not Tank.drowns(m, int(numbers.noise), flock) else -1


## All that a preview says of them: `cackles`, as on_way(), and with a step past the end of the path for what his action sets off.
static func foretell(m: Mission, action: String, target: int, result: Dictionary) -> void:
	if m.flocks.is_empty():
		return
	result.cackles = on_way(m, result.path, result.pace)
	if action == "move" or result.problem != "":
		return
	var done: Array = result.cackles.map(func(one: Dictionary) -> int: return one.at)
	var after: int = result.path.size()
	for flock in ready(m):
		var at := target if action == "climb" else m.soldiers[target].hex if action == "storm" else -1
		if flock not in done and (at >= 0 and minds(m, flock, at, "walk" if action == "storm" or result.pace == "walk" else "sneak") or hit(m, action, target) == flock):
			result.cackles.append({"at": flock, "step": after})


## The answer to a question as it is once these have cackled. Everything is as it was afterwards.
static func once_quiet(m: Mission, flocks: Array, ask: Callable) -> Variant:
	if flocks.is_empty():
		return ask.call()
	var before := m.flocks
	m.flocks = []
	for one in before:
		m.flocks.append({"hex": one.hex, "till": _till(m) if one.hex in flocks else int(one.till)})
	var answer: Variant = m.afresh(ask)
	m.flocks = before
	return answer


## Those of the enemies you know who turn to them after he has gone a way, and aren't better informed: id -> facing, added to `turned`. `places` are the groups that noticed something else.
static func turn(m: Mission, s: Squad, path: PackedInt32Array, pace: String, places: Dictionary, turned: Dictionary) -> void:
	if m.flocks.is_empty() or path.size() < 2 or not is_heeded(m):
		return
	var heard := {}
	for one in on_way(m, path, pace):
		for other in m.foes(s):
			if not places.has(other.group) and Senses.hears(m, other, int(numbers.noise), one.at, int(numbers.reach)) and not Senses.is_busy(m, other, true, s, path[-1], pace):
				heard[other.group] = one.at
	for other in m.foes(s):
		if heard.has(other.group) and not other.pinned and not other.type.is_tank and heard[other.group] != other.hex:
			turned[other.id] = m.level.direction(other.hex, heard[other.group])


# What it does.


static func _till(m: Mission) -> int:
	return m.turn + int(numbers.quiet) - 1


static func _cackle(m: Mission, flock: int) -> void:
	for one in m.flocks:
		if one.hex == flock:
			one.till = _till(m)
	m._say({"kind": "cackle", "at": flock})


## Someone has come on the hex where he is now. Who hears it reacts when he is done, see be_heard().
static func step(m: Mission, s: Squad, pace: String) -> void:
	for flock in ready(m):
		if minds(m, flock, s.hex, pace):
			_cackle(m, flock)
			if s.side == Squad.OURS:
				m._cackles.append(flock)


## Something has landed.
static func land(m: Mission, action: String, target: int) -> void:
	var flock := hit(m, action, target)
	if flock >= 0:
		_cackle(m, flock)


## The enemy hears what yours set off on their way. Theirs don't mind when a friend did.
static func be_heard(m: Mission, s: Squad) -> void:
	var all := m._cackles
	m._cackles = PackedInt32Array()
	if is_heeded(m):
		for flock in all:
			m.hearsay.geese()
			Notice.noise(m, int(numbers.noise), flock, s, true, int(numbers.reach))
