class_name Patrols
extends RefCounted
## Proposes other sets of routes for a mission, for workshop.gd. The same men as in one of its sets, at other posts and on other rounds. The same number gives the same set.
## Their places are drawn near the ways that lead from where you start to the job, so that most of them matter. Then it checks the rules for a mission map (design, section 8).

const NEAR := 10  ## At most 3 groups stand this near to the job.
const GUARD := 6  ## Somebody stands this near to where the job is done, and sees it, in at least half of the turns.
const QUIET := 9  ## Nobody of them is this near to where you start, as it begins.

var id: String
var data: Dictionary
var level: Level
var number: int
var thrown: int = 0
var _drawn: int = 0
var _job: PackedInt32Array
var _starts: PackedInt32Array
var _place: int = -1  ## Where the job is done: the first hex beside it, or on it, that you come to.
var _ways: PackedInt32Array = []  ## The hexes around the ways to the job.


static func of(mission: String, with_number: int) -> Patrols:
	var it := Patrols.new()
	it.id = mission
	it.number = with_number
	it.data = Setup.read(mission)
	it.level = Level.named(it.data.level)
	var win: Dictionary = it.data.win
	for place: String in win.get("among", [win.get("place", win.get("edge", ""))]):
		it._job.append_array(it.level.places.get(place, it.level.edges.get(place, PackedInt32Array())))
	for start in Setup.starts(mission):
		it._starts.append_array(start.hexes)
	it._find_ways()
	return it


## A new set that keeps to the rules for a map. `thrown` is how many it threw away before that, and it gives up after 200.
func propose() -> Dictionary:
	var one := _draw_one()
	while not problems(one).is_empty() and thrown < 200:
		thrown += 1
		one = _draw_one()
	return one


## The same as one of the data, but for "enemies".
func _draw_one() -> Dictionary:
	var from: Dictionary = data.sets[number % data.sets.size()].duplicate(true)
	var enemies: Array = []
	for d: Dictionary in from.enemies:
		var it := {"name": d.name, "type": d.type}
		for key: String in ["role", "group", "slips", "stays"]:
			if d.has(key):
				it[key] = d[key]
		if d.get("role", "") == "reserve":
			_put(it, _spot(_all(), func(hex: int) -> bool: return _from_job(hex) in range(9, 20) and level.has_cover(hex), enemies, 5))
		elif d.has("stays") or not d.has("route") and _from_job(level.at(int(d.hex[0]), int(d.hex[1]))) <= 4:
			_put(it, _spot(_all(), func(hex: int) -> bool: return hex != _place and _is_guard(hex), enemies, 3))
			it.looks = _looks(it.facing)
		elif _draw(100) < (80 if d.has("route") else 35) and d.type != "enemy_gunner":
			_walk(it, enemies)
		else:
			_put(it, _spot(_ways, func(hex: int) -> bool: return _from_job(hex) > 4 and level.has_cover(hex), enemies, 6))
			if d.type != "enemy_gunner":
				it.looks = _looks(it.facing)
		enemies.append(it)
	from.enemies = enemies
	from.erase("learned")
	return from


## A round of 3 to 8 turns: there and back, or in a circle, with a look round at times.
func _walk(it: Dictionary, others: Array) -> void:
	var speed: int = SquadType.all[it.type].speed
	for again in 40:
		var from := _spot(_ways, func(_hex: int) -> bool: return true, others, 4)
		var turns := 1 + _draw(3)  # One way.
		var to := _spot(_ways, func(hex: int) -> bool: return level.distance(from, hex) in range(6, turns * speed + 1), [], 0)
		if to < 0:
			continue
		var there := _chunks(from, to, speed)
		var stops: Array = [there[0]]
		stops.append_array(there.slice(1))
		if stops.size() > 4:
			continue
		var by := -1
		if _draw(3) == 0:  # Another way back.
			by = _spot(_ways, func(hex: int) -> bool: return level.distance(to, hex) in range(5, speed + 1) and level.distance(from, hex) in range(5, speed + 1), [], 0)
		if by >= 0 and _steps(there[-1], by) <= speed and _steps(by, from) <= speed:
			stops.append(by)
		else:
			stops.append_array(_reversed(there.slice(1, -1)))
		var route: Array = stops.map(func(hex: int) -> Array: return [level.column(hex), level.row(hex)])
		if _draw(2) == 0:  # He stands there for a turn, and looks two ways.
			var i := _draw(route.size())
			var looks := _open_way(stops[i])
			route[i] = [route[i][0], route[i][1], looks]
			route.insert(i, [route[i][0], route[i][1], (looks + 2 + _draw(3)) % 6])
		if route.size() < 3:
			continue
		var first := _draw(route.size())
		route = route.slice(first) + route.slice(0, first)
		it.hex = route[0].slice(0, 2)
		it.facing = int(route[0][2]) if route[0].size() > 2 else level.direction(level.at(route[-1][0], route[-1][1]), level.at(route[0][0], route[0][1]))
		it.route = route
		var post := _spot(_all(), func(hex: int) -> bool: return _from_job(hex) in range(2, 13) and level.has_cover(hex), others, 4)
		it.alarm_post = [level.column(post), level.row(post), _open_way(post)]
		return
	_put(it, _spot(_ways, func(hex: int) -> bool: return level.has_cover(hex), others, 4))


func _put(it: Dictionary, hex: int) -> void:
	it.hex = [level.column(hex), level.row(hex)]
	it.facing = _open_way(hex)


## One of these hexes, so far from where the others begin. When no place fits it gives any, and the rules find it.
func _spot(from: PackedInt32Array, fits: Callable, others: Array, apart: int) -> int:
	var fit := PackedInt32Array()
	for hex in from:
		if fits.call(hex) and others.all(func(d: Dictionary) -> bool: return level.distance(level.at(d.hex[0], d.hex[1]), hex) >= apart) \
				and (apart == 0 or Array(_starts).all(func(at: int) -> bool: return level.distance(at, hex) >= QUIET)):
			fit.append(hex)
	return fit[_draw(fit.size())] if not fit.is_empty() else (-1 if apart == 0 else from[_draw(from.size())])


## Most of the time one way, and once back or aside.
func _looks(facing: int) -> Array:
	var looks: Array = [facing, facing, facing]
	looks.insert(1 + _draw(3), (facing + 2 + _draw(3)) % 6)
	return looks


## Where there is most to see from a hex, one of the best two.
func _open_way(hex: int) -> int:
	var sees: Array = []
	for d in 6:
		var count := 0
		for other in _all():
			if level.distance(hex, other) in range(1, 9) and level.in_front(hex, d, other) and level.clear(hex, other):
				count += 1
		sees.append([-count, d])
	sees.sort()
	return sees[_draw(2)][1]


func _chunks(from: int, to: int, speed: int) -> Array:
	var way := _reach(from).path(to)
	var list: Array = [from]
	var legs := ceili((way.size() - 1) / float(speed))
	for i in range(1, legs + 1):
		@warning_ignore("integer_division")
		list.append(way[(way.size() - 1) * i / legs])
	return list


func _reversed(list: Array) -> Array:
	list.reverse()
	return list


func _find_ways() -> void:
	var found := {}
	var least := 999
	for start in _starts:
		var reach := _reach(start)
		for hex in _job:
			var to := hex
			for next in level.next.slice(hex * 6, hex * 6 + 6):
				if not level.can_stand(to) and next >= 0:
					to = next
			if level.can_stand(to) and reach.steps[to] >= 0 and reach.steps[to] < least:
				least = reach.steps[to]
				_place = to
			for step in reach.path(to) if level.can_stand(to) else PackedInt32Array():
				found[step] = true
	for hex in _all():
		if Array(_starts).all(func(at: int) -> bool: return level.distance(at, hex) >= 7) and found.keys().any(func(at: int) -> bool: return level.distance(at, hex) <= 6):
			_ways.append(hex)


## Everywhere you can walk to.
func _all() -> PackedInt32Array:
	if _everywhere.is_empty():
		_everywhere = _reach(_starts[0]).hexes
	return _everywhere


var _everywhere: PackedInt32Array = []


func _reach(from: int) -> Reach:
	var nobody := PackedByteArray()
	nobody.resize(level.count)
	return Reach.find(level, from, level.count, 0, nobody)


func _steps(from: int, to: int) -> int:
	return _reach(from).steps[to] if from != to else 0


func _from_job(hex: int) -> int:
	return Array(_job).map(func(at: int) -> int: return level.distance(at, hex)).min()


func _draw(below: int) -> int:
	_drawn += 1
	return Odds.draw(7000 + number, _drawn) % below


## Whether who stands here can keep an eye on where the job is done.
func _is_guard(hex: int) -> bool:
	return hex == _place or level.distance(hex, _place) <= GUARD and level.clear(hex, _place)


# The rules.


## What is wrong with a set, by the rules for a mission map. Empty when it may be played.
func problems(one: Dictionary) -> PackedStringArray:
	var wrong := PackedStringArray()
	var it := Setup.fill(data, 1, {"set": 0})
	it.erase("learned")
	it.merge(one.duplicate(true), true)
	var m := Mission.from_data(it, 1)
	var theirs := m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS)
	if m.groups.size() > 9:
		wrong.append("more than 9 groups")
	if theirs.filter(func(s: Squad) -> bool: return _from_job(s.hex) <= NEAR).size() > maxi(3, _most_near()):
		wrong.append("too many near the job")
	var used := {}
	for s in m.soldiers:
		if used.has(s.hex) or not level.can_stand(s.hex):
			wrong.append("%s has no free hex" % s.name)
		used[s.hex] = true
	var held := level.at(int(one.guard.hex[0]), int(one.guard.hex[1])) if one.has("guard") else -1
	for s in theirs:
		if s.hex == held or s.route.any(func(stop: Vector2i) -> bool: return stop.x == held):
			wrong.append("%s stands in the way of the guard" % s.name)
		for i in s.route.size():
			if _steps(s.route[i].x, s.route[(i + 1) % s.route.size()].x) > s.type.speed:
				wrong.append("%s can't walk his round" % s.name)
	var reserve := theirs.filter(func(s: Squad) -> bool: return s.group.role == "reserve")
	for a: Squad in reserve:
		for b: Squad in reserve:
			if a != b and level.distance(a.hex, b.hex) < int(Alarm.numbers.apart):
				wrong.append("the reserve stands together")
	wrong.append_array(_at_the_start(it))
	if not _is_guarded(m):
		wrong.append("nobody guards the job")
	if _watched(m) < 0.25:
		wrong.append("they don't watch each other")
	return wrong


func _most_near() -> int:
	return data.sets.map(func(one: Dictionary) -> int: return one.enemies.filter(func(d: Dictionary) -> bool: return _from_job(level.at(int(d.hex[0]), int(d.hex[1]))) <= NEAR).size()).max()


## Nobody notices you before you have done anything, also not when you wait a turn. And nobody can hear a secret in the first turn.
func _at_the_start(it: Dictionary) -> PackedStringArray:
	var wrong := PackedStringArray()
	for start in Setup.starts(id):
		var with := it.duplicate(true)
		for i: int in with.soldiers.size():
			with.soldiers[i].merge({"hex": [level.column(start.hexes[i]), level.row(start.hexes[i])]}, true)
		var m := Mission.from_data(with, 1)
		var scout: Squad = m.soldiers.filter(func(s: Squad) -> bool: return s.can("observe"))[0]
		var way := m.reach(scout.id)
		for s in m.soldiers:
			if s.group != null and s.group.slips != "" and Array(way.hexes).any(func(hex: int) -> bool: return way.pace(hex) == "sneak" and Talk.is_near(m, s, hex) and m.sees(hex, s.hex, false)):
				wrong.append("%s is overheard in the first turn" % s.name)
		for t in 2:
			if m.soldiers.any(func(s: Squad) -> bool: return s.side == Squad.THEIRS and Array(start.hexes).any(func(hex: int) -> bool: return Senses.perceives(m, s, hex, t > 0, t > 0) != Senses.NOTHING)):
				wrong.append("someone looks at who starts in the " + start.id)
				break
			m.end_turn()
	return wrong


func _is_guarded(m: Mission) -> bool:
	var turns := 0
	for t in 12:
		turns += 1 if m._enemies().any(func(s: Squad) -> bool: return _is_guard(s.route[t % s.route.size()].x if not s.route.is_empty() else s.hex)) else 0
	return turns >= 6


## For how many of the stops of all patrols and posts another man has that place in view.
func _watched(m: Mission) -> float:
	var seen := 0
	var all := 0
	m.win = {}
	for s in m.soldiers:
		if s.side == Squad.OURS:
			s.fate = "home"
	for t in 6:
		var theirs := m._enemies()
		for s in theirs:
			all += 1
			if theirs.any(func(o: Squad) -> bool: return o != s and level.distance(o.hex, s.hex) <= int(Senses.numbers.light) and level.in_front(o.hex, o.facing, s.hex) and level.clear(o.hex, s.hex)):
				seen += 1
		m.end_turn()
	return seen / float(maxi(all, 1))
