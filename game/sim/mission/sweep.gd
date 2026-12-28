class_name Sweep
extends RefCounted
## How the reserve searches the houses near the place where you were last seen or heard (design, section 7), once one of them has been there. It only knows that place, never where you are.
## When the alarm is over they first finish that, and then go back. What is still to be looked at is in Alarm.unsearched: a hex is done once one of them stood where he would have found someone lying still there.


## They think you are somewhere else now: that is searched anew. With -1 nothing is.
static func plan(m: Mission, place: int) -> void:
	m.alarm.is_searching = false
	m.alarm.sought = place
	m.alarm.unsearched = around(m, place) if place >= 0 else PackedInt32Array()


## The alarm is over, but the houses aren't done. True when there are any.
static func go_on(m: Mission) -> bool:
	m.alarm.is_searching = not m.alarm.unsearched.is_empty()
	return m.alarm.is_searching


## Whether nothing is left after the alarm, or they have had enough of it.
static func is_done(m: Mission) -> bool:
	return not m.alarm.is_on() and m.alarm.sought >= 0 and (m.alarm.unsearched.is_empty() or m.turn - m.alarm.heard >= int(Alarm.numbers.calm) + int(Alarm.numbers.sweep_turns))


## Whether a hex is in a house that they search, as your side knows: near the flag, or where that was. Not whether they have been there.
static func is_due(m: Mission, hex: int) -> bool:
	return m.alarm != null and m.alarm.sought >= 0 and not is_done(m) and not Alarm.is_seen_lost(m) and m.level.house[hex] in _houses(m, m.alarm.sought)


## Every hex of the houses near a place that someone can walk to from there.
static func around(m: Mission, place: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	var near := _houses(m, place)
	for hex: int in [place] + Array(_way(m, place, PackedByteArray()).hexes):
		if m.level.house[hex] in near:
			list.append(hex)
	return list


static func _houses(m: Mission, place: int) -> PackedInt32Array:
	var near := PackedInt32Array()
	for hex in m.level.count:
		if m.level.house[hex] >= 0 and m.level.house[hex] not in near and m.level.distance(hex, place) <= int(Alarm.numbers.sweep):
			near.append(m.level.house[hex])
	return near


## Whether an enemy is searching: one of the reserve who knows of nobody, and has nothing better to look at.
static func is_on(m: Mission, s: Squad) -> bool:
	if m.alarm == null or not m.alarm.is_searching or m.alarm.unsearched.is_empty() or not Alarm.sends(m, s) or s.stays or s.type.is_tank or s.pinned:
		return false
	if not m.alarm.is_on():
		return s.group.mark != "!" and s.errand != "go"
	return not s.group.knows.keys().any(func(id: int) -> bool: return not m.soldiers[id].is_out() and not m.soldiers[id].spared)


## One turn of it. False when there is nothing left that he can get to.
static func go(m: Mission, s: Squad) -> bool:
	var way := path(m, s) if is_on(m, s) else PackedInt32Array()
	if way.is_empty():
		return false
	m.walk_now(s, way)
	if not s.is_out() and not s.pinned:
		_look(m, s)
	return true


## The way he goes this turn: to where he sees the most of what is nearest. Empty when there is nothing that he can get to. With `known_only` and `gone` as in Guards.next_step().
static func path(m: Mission, s: Squad, known_only: bool = false, gone: Dictionary = {}) -> PackedInt32Array:
	var taken := PackedByteArray()
	taken.resize(m.level.count)
	var others := PackedInt32Array()
	for other in m.soldiers:
		if other.is_down() or (other.side == s.side and other != s and not other.is_out() and (other.spotted or not known_only)):
			var at: int = gone.get(other.id, other.hex)
			taken[at] = 1
			if other.group and other.group.role == "reserve":
				others.append(at)
	Tank.take(m, taken)
	var way := _way(m, s.hex, taken)
	var goal := _best(m, s, way, others)
	if goal < 0:
		return PackedInt32Array()
	if goal == s.hex:
		return PackedInt32Array([s.hex])
	var all := way.path(goal).slice(0, s.type.speed + 1)
	while all.size() > 1 and _is_crowded(m, all[-1], others):
		all.remove_at(all.size() - 1)
	return all


## The nearest hex from which he sees any of it. Of those he reaches this turn, where he sees the most of that house. -1 when there is none.
static func _best(m: Mission, s: Squad, way: Reach, others: PackedInt32Array) -> int:
	var goal := -1
	var most := 0
	var house := -1  # One house at a time.
	for hex: int in [s.hex] + Array(way.hexes):
		if goal >= 0 and way.steps[hex] > s.type.speed:
			break
		if _is_crowded(m, hex, others):
			continue
		if house < 0:
			var any := _first_from(m, hex)
			if any < 0:
				continue
			house = m.level.house[any]
		var found := _found_from(m, hex, house)
		if found.size() > most:
			most = found.size()
			goal = hex
	return goal


## One burst must not pin both.
static func _is_crowded(m: Mission, hex: int, others: PackedInt32Array) -> bool:
	return Array(others).any(func(at: int) -> bool: return m.level.distance(at, hex) < int(Alarm.numbers.apart))


## He looks all round from where he stands, and what he saw is done.
static func _look(m: Mission, s: Squad) -> void:
	find_beside(m, s)
	m.look_about(s)
	var found := _found_from(m, s.hex)
	m.alarm.unsearched = PackedInt32Array(Array(m.alarm.unsearched).filter(func(hex: int) -> bool: return hex not in found))


## Who is right next to him doesn't stay hidden, in cover or not.
static func find_beside(m: Mission, s: Squad) -> void:
	for other in m.soldiers:
		if other.side == Squad.OURS and not other.is_out() and m.level.distance(s.hex, other.hex) == 1 and m.sees(s.hex, other.hex, true):
			m.hearsay.because(m, s.group, "seen", other.hex)
			Notice.expose(m, other)
			Notice.know(m, s.group, other.hex, other)


## Whether he would find someone who lies still on a hex.
static func finds(m: Mission, at: int, hex: int) -> bool:
	var far := m.level.distance(at, hex)
	return far == 0 or (far <= Senses.sight(m, hex) and m.sees(at, hex, true) and (far == 1 or m.level.cover(hex, at).cover == ""))


## The first unsearched hex on which he would, or -1.
static func _first_from(m: Mission, at: int) -> int:
	for hex in m.alarm.unsearched:
		if finds(m, at, hex):
			return hex
	return -1


## All of them, or only those of one house. That stays the same as long as the level and the list do, and is asked very often.
static func _found_from(m: Mission, at: int, house: int = -1) -> PackedInt32Array:
	var it := m.alarm
	var now := [m.level, it.unsearched, m.tanks.map(func(t: Squad) -> int: return t.hex), m.smokes.hash()]
	if it._seen_when != now:
		it._seen_when = now
		it._seen_from = {}
	var key := Vector2i(at, house)
	if not it._seen_from.has(key):
		it._seen_from[key] = PackedInt32Array(Array(it.unsearched).filter(func(hex: int) -> bool: return (house < 0 or m.level.house[hex] == house) and finds(m, at, hex)))
	return it._seen_from[key]


static func _way(m: Mission, from: int, taken: PackedByteArray) -> Reach:
	taken.resize(m.level.count)
	return Reach.find(m.level, from, m.level.count, 0, taken)
