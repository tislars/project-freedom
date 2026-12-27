class_name Senses
extends RefCounted
## What an enemy sees and hears (design, section 7). Nothing here changes the mission.

const NOTHING := 0
const NOTICED := 1
const SEEN := 2

static var numbers: Dictionary = SquadType.data.senses


## What an enemy makes of one of yours on a hex. `still` is who hasn't moved or attacked, `low` who sneaks or is still.
## `facing` is for if it looked another way, `at` for if it stood elsewhere, `coat` for who wears one of theirs.
static func perceives(m: Mission, watcher: Squad, hex: int, still: bool, low: bool, facing: int = -1, at: int = -1, coat: bool = false) -> int:
	if at < 0:
		at = watcher.hex
	var far := m.level.distance(at, hex)
	if watcher.is_cold():
		return NOTHING
	if far == 0 or far > sight(m, hex) or not m.level.in_front(at, facing if facing >= 0 else watcher.facing, hex) or not m.sees(at, hex, low, watcher):
		return NOTHING
	if coat:
		return Coat.seems(watcher, far, perceives(m, watcher, hex, still, low, facing, at))
	var dark := far <= _reach(m, hex, _dark(watcher))
	if m.level.cover(hex, at).cover == "":
		return SEEN if dark else NOTICED
	if not dark or (still and far > 1):
		return NOTHING
	return NOTICED


## Whether an enemy that stood on a hex and looked that way, and knows of nothing, would see or notice one of yours who isn't still.
static func would_catch(m: Mission, at: int, facing: int, hex: int, low: bool) -> bool:
	var far := m.level.distance(at, hex)
	if far == 0 or far > sight(m, hex) or not m.level.in_front(at, facing, hex) or not m.sees(at, hex, low):
		return false
	return m.level.cover(hex, at).cover == "" or far <= _reach(m, hex, int(numbers.dark))


## What it makes of one of yours as he is now.
static func perceives_now(m: Mission, watcher: Squad, s: Squad) -> int:
	return perceives(m, watcher, s.hex, s.is_still(), s.is_low(), -1, -1, s.coat)


## The hexes where it sees you in the open (dark) and notices you (light). `coat` is for who wears one of theirs.
static func red(m: Mission, watcher: Squad, coat: bool = false) -> Dictionary:
	var dark := PackedInt32Array()
	var light := PackedInt32Array()
	var far := int(numbers.light)
	var level := m.level
	if watcher.is_cold():
		return {"dark": dark, "light": light}
	for r in range(level.row(watcher.hex) - far, level.row(watcher.hex) + far + 1):
		for c in range(level.column(watcher.hex) - far, level.column(watcher.hex) + far + 1):
			var hex := level.at(c, r)
			if hex < 0 or hex == watcher.hex or not level.can_stand(hex):
				continue
			var away := level.distance(watcher.hex, hex)
			if away <= sight(m, hex) and level.in_front(watcher.hex, watcher.facing, hex) and m.sees(watcher.hex, hex, false) and Tank.at(m, hex) == null:
				var what := SEEN if away <= _reach(m, hex, _dark(watcher)) else NOTICED
				if coat:
					what = Coat.seems(watcher, away, what)
				if what == SEEN:
					dark.append(hex)
				elif what == NOTICED:
					light.append(hex)
	return {"dark": dark, "light": light}


## How far an enemy notices something on a hex.
static func sight(m: Mission, hex: int) -> int:
	return _reach(m, hex, int(numbers.light))


## In the dark they see half as far, rounded up, and never further than the day allows.
static func _reach(m: Mission, hex: int, far: int) -> int:
	@warning_ignore("integer_division")
	return mini((far + 1) / 2 if m.level.is_dark(hex) else far, m.day.sight)


## Once it knows, all its red is dark.
static func _dark(watcher: Squad) -> int:
	return int(numbers.light if watcher.group and watcher.group.mark == "!" else numbers.dark)


## How many hexes a noise of 0 to 3 carries.
static func carries(noise: int) -> int:
	return int(numbers.noise[noise])


## `far` is for a noise that carries further than others of its level.
static func hears(m: Mission, listener: Squad, noise: int, at: int, far: int = -1) -> bool:
	return noise > 0 and not listener.is_cold() and m.level.distance(listener.hex, at) <= (far if far >= 0 else carries(noise)) and not (listener.type.is_tank and noise < 3) and not Tank.drowns(m, noise, at)


## Whether his group knows of one of yours and has him in view. Then no stone makes them look away. With `known_only` as far as your side can know.
## `mover` is one of yours who would first go to the hex `to` at that pace.
static func is_busy(m: Mission, listener: Squad, known_only: bool = false, mover: Squad = null, to: int = -1, pace: String = "") -> bool:
	if listener.group.mark != "!":
		return false
	var eyes := m.soldiers.filter(func(o: Squad) -> bool: return o.group == listener.group and not o.is_out() and not o.is_cold() and (o.spotted or not known_only))
	return m.soldiers.any(func(o: Squad) -> bool:
		var goes := o == mover and to != o.hex
		var hex := to if goes else o.hex
		var low := pace != "walk" and not o.attacked if goes else o.is_low()
		return o.side == Squad.OURS and not o.is_out() and m.knows(listener, o) and eyes.any(func(eye: Squad) -> bool: return m.sees(eye.hex, hex, low)))


## Whether one of yours, on a hex, isn't exposed and in nobody's red. With `known_only` as far as your side can know.
## `turned` has the direction of who would look another way: id -> facing. `bare` is without the coat he wears.
static func is_hidden(m: Mission, s: Squad, hex: int, still: bool, low: bool, known_only: bool, turned: Dictionary = {}, bare: bool = false) -> bool:
	if m.is_open or s.exposed or s.side != Squad.OURS:
		return false
	for other in m.known(Squad.OURS) if known_only else m.soldiers:
		if other.side != s.side and not other.is_out() and perceives(m, other, hex, still, low, turned.get(other.id, -1), -1, s.coat and not bare) != NOTHING:
			return false
	return true
