class_name Front
extends RefCounted
## The campaign: six regions, two armies in columns, one march a week. Give both sides' orders to march(), fight
## each battle in `fights`, and hand its result to settle(). After the last one the week ends by itself.
##
## A column is {id, side, at, from, road, units, caught, fate}. A unit is [type, name, strength, battles,
## path]: how many it has been in, and what it learns from them (see Skill), "" for nothing yet.
## Everything is in whole numbers and in a fixed order, so the same orders and battles always give the same campaign.

const STOOD := -1  ## The road of a column that was in its region already.
const NOBODY := -1
const LEAST := 2  ## Units in a column. One can be left over after a battle.

var data: Dictionary
var seed_value: int = 0
var week: int = 1
var winner: int = -1
var viewer: int = -1  ## The side whose view this is, -1 for the campaign itself.
var holders := PackedInt32Array()  ## Who was last alone in each region. Both sides know this.
var columns: Array[Dictionary] = []
var away: Array[Dictionary] = []  ## Columns that come to the railhead at the end of week `back`: reserves, those that were captured, and `hurt` ones, picked up after they were lost.
var fallen := PackedInt32Array([0, 0])  ## Per side: the weeks in a row that the enemy has held its railhead.
var recruited := PackedInt32Array([0, 0])  ## New units per side so far.
var fights := PackedInt32Array()  ## The regions where a battle has to be fought this week.
var about: Dictionary = {}  ## Region as text to [task, attacker], for this week's battles. All are fought at the same time, so one doesn't change another.
var sizes := PackedInt32Array()  ## Units per side. Both sides know this, because they meet in every battle.
var events: Array[Dictionary] = []  ## What happened in the last week.


static func load_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/front.json"))


static func create(setup: Dictionary, seed_number: int) -> Front:
	var f := Front.new()
	f.data = setup
	f.seed_value = seed_number
	for r: Dictionary in setup.regions:
		f.holders.append(int(r.holder))
	for side in 2:
		for c: Dictionary in setup.columns[side]:
			var units: Array = c.units.map(func(u: Array) -> Array: return [u[0], u[1], Unit.MAX_STRENGTH, int(u[2]) if u.size() > 2 else 0, ""])
			f._add(side, int(c.at), units)
			if c.has("week"):
				var late: Dictionary = f.columns.pop_back()
				late.back = int(c.week) - 1
				f.away.append(late)
	f._teach()
	f._count()
	return f


func copy() -> Front:
	var f := Front.new()
	f.data = data
	f.seed_value = seed_value
	f.week = week
	f.winner = winner
	f.viewer = viewer
	f.holders = holders.duplicate()
	f.columns = columns.duplicate(true)
	f.away = away.duplicate(true)
	f.fallen = fallen.duplicate()
	f.recruited = recruited.duplicate()
	f.fights = fights.duplicate()
	f.about = about.duplicate()
	f.sizes = sizes.duplicate()
	f.events = events.duplicate(true)
	return f


func to_dict() -> Dictionary:
	return {"seed": seed_value, "week": week, "winner": winner, "holders": Array(holders), "columns": columns.duplicate(true),
		"away": away.duplicate(true), "fallen": Array(fallen), "recruited": Array(recruited), "fights": Array(fights), "about": about.duplicate(), "events": events.duplicate(true)}


## Also from a dictionary that has been through JSON, where every number is a float.
static func from_dict(setup: Dictionary, saved: Dictionary) -> Front:
	var d: Dictionary = _whole(saved)
	var f := Front.new()
	f.data = setup
	f.seed_value = d.seed
	f.week = d.week
	f.winner = d.winner
	f.holders = PackedInt32Array(d.holders)
	f.columns.assign(d.columns)
	f.away.assign(d.away)
	f.fallen = PackedInt32Array(d.fallen)
	f.recruited = PackedInt32Array(d.recruited)
	f.fights = PackedInt32Array(d.fights)
	f.about = d.about
	f.events.assign(d.events)
	for c: Dictionary in f.columns + f.away:
		for u: Array in c.units:
			if u.size() == 3:  # Saved before units learned anything.
				u.append_array([0, ""])
	f._count()
	return f


static func _whole(v: Variant) -> Variant:
	if v is float:
		return int(v)
	if v is Array:
		return (v as Array).map(_whole)
	if v is Dictionary:
		var d := {}
		for k: String in v:
			d[k] = _whole(v[k])
		return d
	return v


# --- What there is ---


func links(r: int) -> PackedInt32Array:
	return PackedInt32Array(data.regions[r].links)


func region_name(r: int) -> String:
	return data.regions[r].name


func railhead(side: int) -> int:
	return int(data.railheads[side])


func column(id: int) -> Dictionary:
	for c in columns:
		if c.id == id:
			return c
	return {}


func columns_in(r: int, side: int) -> Array[Dictionary]:
	return columns.filter(func(c: Dictionary) -> bool: return c.at == r and c.side == side)


## How many units this side has in a region.
func units_in(r: int, side: int) -> int:
	return columns_in(r, side).reduce(func(n: int, c: Dictionary) -> int: return n + (c.units as Array).size(), 0)


static func strength(units: Array) -> int:
	return units.reduce(func(n: int, u: Array) -> int: return n + int(u[2]), 0)


## Links this column can go in a week: two when every unit has an engine.
static func reach(c: Dictionary) -> int:
	return 2 if (c.units as Array).all(func(u: Array) -> bool: return UnitType.all[UnitType.index(u[0])].engine) else 1


## The regions linked to this side's railhead through regions it holds. Only there its units recover.
func supplied(side: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	if holders[railhead(side)] == side:
		found.append(railhead(side))
	var i := 0
	while i < found.size():
		for r in links(found[i]):
			if holders[r] == side and not r in found:
				found.append(r)
		i += 1
	return found


## Where a beaten column can go from here: regions next to it that its side holds, without an enemy.
func ways_back(side: int, r: int) -> PackedInt32Array:
	return PackedInt32Array(Array(links(r)).filter(func(to: int) -> bool: return holders[to] == side and units_in(to, 1 - side) == 0))


func weather() -> String:
	return Conditions.all[_chance(1).randi_range(0, Conditions.all.size() - 1)].id


func prize(what: String) -> int:
	return range(holders.size()).filter(func(r: int) -> bool: return data.regions[r].get("prize", "") == what)[0]


## Chance that follows from the seed and the week alone. what keeps the different uses apart.
func _chance(what: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, week, what])
	return rng


func _add(side: int, at: int, units: Array, caught: int = 0) -> void:
	var id := side * 100
	while column(id) != {} or away.any(func(p: Dictionary) -> bool: return p.id == id):
		id += 1
	columns.append({"id": id, "side": side, "at": at, "from": at, "road": STOOD, "units": units, "caught": caught, "fate": ""})


func _count() -> void:
	sizes = PackedInt32Array([0, 0])
	for c in columns:
		sizes[c.side] += (c.units as Array).size()


func _say(what: String, more: Dictionary) -> void:
	more.t = what
	events.append(more)


# --- Splitting and joining ---


## Why these units can't leave their column for this one in the same region, or for a new one (to: -1), or "".
func regroup_problem(id: int, names: Array, to: int) -> String:
	var from := column(id)
	var other := column(to)
	if to >= 0 and (id == to or other.is_empty() or other.at != from.at or other.side != from.side):
		return "They have to be in the same region"
	var rest: int = (from.units as Array).size() - names.size()
	var there: int = names.size() + (0 if to < 0 else (other.units as Array).size())
	if to < 0 and rest == 0:
		return "Some units have to stay behind"
	if there > int(data.column):
		return "A column has at most %d units" % int(data.column)
	if names.is_empty() or there < LEAST or (rest > 0 and rest < LEAST):
		return "A column has at least %d units" % LEAST
	return ""


## Before the march. A column that has been captured before takes that along.
func regroup(id: int, names: Array, to: int) -> void:
	if regroup_problem(id, names, to) != "":
		return
	var from := column(id)
	var leaving: Array = from.units.filter(func(u: Array) -> bool: return u[1] in names)
	from.units = from.units.filter(func(u: Array) -> bool: return not u[1] in names)
	if to < 0:
		_add(from.side, from.at, leaving, from.caught)
	else:
		var other := column(to)
		other.units.append_array(leaving)
		other.caught = maxi(other.caught, from.caught)
	if from.units.is_empty():
		columns.erase(from)


# --- A week ---


## Why this column can't go this way, or "" when it can. No regions: it stays.
func problem(c: Dictionary, path: PackedInt32Array) -> String:
	if path.size() > reach(c):
		return "Too far for one week"
	var from: int = c.at
	for r in path:
		if not r in links(from):
			return "There is no road"
		from = r
	return ""


## Moves both sides at once. orders: column id to the regions on its way. Columns without an order stay.
func march(orders: Dictionary) -> void:
	events.clear()
	about.clear()
	var ways := {}
	for c in columns:
		c.from = c.at
		c.road = STOOD
		c.fate = ""
		var path := PackedInt32Array(orders.get(c.id, PackedInt32Array()))
		if problem(c, path) == "":
			ways[c.id] = path
	for leg in 2:
		var goal := {}
		for c in columns:
			var path: PackedInt32Array = ways.get(c.id, PackedInt32Array())
			# Whoever meets the enemy halfway goes no further.
			if leg < path.size() and (leg == 0 or (c.at == path[0] and units_in(c.at, 1 - c.side) == 0)):
				goal[c.id] = path[leg]
		_meet_on_the_road(goal)
		for c in columns:
			if goal.has(c.id):
				c.road = c.at
				c.at = goal[c.id]
				_say("march", {"column": c.id, "from": c.road, "to": c.at})
	for r in holders.size():
		if units_in(r, 0) > 0 and units_in(r, 1) > 0:
			fights.append(r)
	for r in fights:
		about[str(r)] = [task(r), attacker(r)]
	if fights.is_empty():
		_finish()


## Where columns go through each other, the side with fewer units there is stopped before it leaves.
func _meet_on_the_road(goal: Dictionary) -> void:
	for a in holders.size():
		for b in links(a):
			var going: Array[Array] = [[], []]
			var count := [0, 0]
			for c in columns:
				if goal.get(c.id, -1) == (b if c.side == 0 else a) and c.at == (a if c.side == 0 else b):
					going[c.side].append(c.id)
					count[c.side] += (c.units as Array).size()
			if count[0] == 0 or count[1] == 0:
				continue
			var stopped := 0 if count[0] < count[1] or (count[0] == count[1] and _coin(a * 10 + b)) else 1
			for id: int in going[stopped]:
				goal.erase(id)


func _coin(what: int) -> bool:
	return _chance(100 + what).randi_range(0, 1) == 0


# --- Battles ---


## What the battle in this region is about: "take", "delay" for a defender with far fewer units, or "break out"
## for an attacker with far fewer, or a defender without a way back.
func task(r: int) -> String:
	if about.has(str(r)):
		return about[str(r)][0]
	var n := [units_in(r, 0), units_in(r, 1)]
	var few := 0 if n[0] < n[1] else 1
	if n[few] * int(data.fewer) >= n[1 - few]:
		return "take"
	return "break out" if few == _comer(r) or ways_back(few, r).is_empty() else "delay"


func attacker(r: int) -> int:
	if about.has(str(r)):
		return about[str(r)][1]
	if task(r) == "break out":
		return 0 if units_in(r, 0) < units_in(r, 1) else 1
	return _comer(r)


## Who comes to take this region: the side that doesn't hold it, or in nobody's region the larger one.
func _comer(r: int) -> int:
	if holders[r] != NOBODY:
		return 1 - holders[r]
	var more := units_in(r, 0) - units_in(r, 1)
	if more == 0:
		return 0 if _coin(r) else 1
	return 0 if more > 0 else 1


## This side's units in a battle by the road they came in on: [road, units]. The first is there from the start:
## whoever stood there already, or else the largest group. The others are late.
func groups(r: int, side: int) -> Array[Array]:
	var by_road := {}
	for c in columns_in(r, side):
		if not by_road.has(c.road):
			by_road[c.road] = []
		by_road[c.road].append_array(c.units)
	var list: Array[Array] = []
	for road: int in by_road:
		list.append([road, by_road[road]])
	list.sort_custom(func(x: Array, y: Array) -> bool:
		if x[0] == STOOD or y[0] == STOOD:
			return x[0] == STOOD
		return x[1].size() > y[1].size() if x[1].size() != y[1].size() else x[0] < y[0])
	return list


func battle_seed(r: int) -> int:
	return _chance(10 + r).randi_range(0, 99999)


## The battle in this region as data for Battle.create.
func scenario(r: int) -> Dictionary:
	var place: Dictionary = data.regions[r]
	var map := Battle.load_data(place.id)
	var what := task(r)
	var comes := attacker(r)
	var d := {"id": place.id, "name": place.name, "rows": map.rows, "attacker": comes, "turns": data.turns, "hold_turns": 2,
		"conditions": [weather()], "commander": seed_value / 3, "places": [], "reinforcements": [],
		"brief": (data.briefs[what][0 if comes == 0 else 1] as String).replace("$", place.name)}
	if what == "take":
		d.places = place.get("places", map.places)
	else:
		d.exits = place.exits[1 - comes]
		d.need = _must_get_out(r, comes)
	for side in 2:
		var inside := side != comes and (what == "break out" or holders[r] == side)
		var spots: Array = place.inside if inside else place.starts[side]
		var parts := groups(r, side)
		var line: Array = parts[0][1].duplicate()
		var late: Array = line.slice(spots.size())
		line = line.slice(0, spots.size())
		line.sort_custom(func(x: Array, y: Array) -> bool: return _rank(x) < _rank(y))
		d["player" if side == 0 else "enemy"] = [range(line.size()).map(func(i: int) -> Array: return [line[i][0], spots[i][0], spots[i][1]] + line[i].slice(1))]
		if not late.is_empty():
			parts.append([links(r)[0], late])
		for p in parts.slice(1):
			d.reinforcements.append({"side": side, "turn": data.late, "from": region_name(p[0]), "area": place.roads[links(r).find(p[0])], "units": [p[1]]})
	return d


## Half of the units that count, rounded up.
func _must_get_out(r: int, side: int) -> int:
	var n := 0
	for g in groups(r, side):
		n += g[1].filter(func(u: Array) -> bool: return u[0] != "scouts").size()
	return maxi(1, (n + 1) / 2)


## Foot units stand in front, and what must not be reached behind them.
static func _rank(u: Array) -> int:
	return ["rifles", "mg", "engineers", "tank", "atgun", "scouts", "mortar"].find(u[0]) * 100 + int((u[1] as String).get_slice(" ", 0))


## What each side has left after a battle: per side, name to strength. Whoever left the map or never came in lives.
## Strength 0: lost, but its own side picked up the survivors.
static func survivors(b: Battle) -> Array[Dictionary]:
	var left: Array[Dictionary] = [{}, {}]
	var all: Array[Unit] = b.units.duplicate()
	for g in b.coming:
		all.append_array(g.units)
	for u in all:
		if u.strength > 0 or u.saved:
			left[u.side][u.name] = u.strength
	return left


## The result of the battle in this region. left: see survivors().
func settle(r: int, won: int, left: Array[Dictionary]) -> void:
	var what := task(r)
	var comes := attacker(r)
	var lost: Array[Array] = [[], []]
	for c in columns:
		if c.at == r:
			lost[c.side].append_array(c.units.filter(func(u: Array) -> bool: return left[c.side].get(u[1], 0) == 0).map(func(u: Array) -> String: return u[1]))
	_say("battle", {"region": r, "won": won, "task": what, "attacker": comes, "lost": lost})
	# A side that breaks out saves itself, not the region.
	var keeps := 1 - comes if what == "break out" else won
	for c in columns.duplicate():
		if c.at != r:
			continue
		if viewer < 0:
			for u: Array in c.units:
				u[3] += 1
		_send_back(c, c.units.filter(func(u: Array) -> bool: return left[c.side].get(u[1], -1) == 0))
		c.units = c.units.filter(func(u: Array) -> bool: return left[c.side].get(u[1], 0) > 0)
		for u: Array in c.units:
			u[2] = left[c.side][u[1]]
		if c.units.is_empty():
			columns.erase(c)
		elif c.side != keeps:
			c.fate = "away" if won == c.side else "beaten"
	fights.remove_at(fights.find(r))
	if fights.is_empty():
		_finish()


## Units that were lost and picked up come to the railhead a week later, so they miss the next battle.
func _send_back(from: Dictionary, units: Array) -> void:
	if units.is_empty():
		return
	for u: Array in units:
		u[2] = int(data.picked_up)
	_add(from.side, from.at, units, from.caught)
	var hurt: Dictionary = columns.pop_back()
	hurt.back = week + 1
	hurt.hurt = true
	away.append(hurt)
	_say("picked_up", {"side": from.side, "names": units.map(func(u: Array) -> String: return u[1]), "back": hurt.back})


# --- The end of a week ---


func _finish() -> void:
	for r in holders.size():
		for side in 2:
			if columns_in(r, side).any(func(c: Dictionary) -> bool: return c.fate == ""):
				if holders[r] != side:
					_say("taken", {"region": r, "side": side})
				holders[r] = side
	_retreat()
	for side in 2:
		_supply(side)
	_bring_in()
	_join_remnants()
	_count()
	var over := week >= int(data.weeks)
	for side in 2:
		fallen[side] = fallen[side] + 1 if holders[railhead(side)] == 1 - side else 0
	var lost := [0, 1].map(func(side: int) -> bool: return fallen[side] >= (1 if over else int(data.hold_weeks)) or _hopeless(side))
	if lost[0] != lost[1]:
		winner = 1 if lost[0] else 0
	elif over:
		winner = 0 if ahead() == 0 else 1
	else:
		week += 1
	if viewer < 0:
		_teach()


## Who holds more, then who has more units, then more strength. -1 when all are equal, and then the enemy wins.
func ahead() -> int:
	var marks: Array[int] = [Array(holders).count(0) - Array(holders).count(1), sizes[0] - sizes[1], 0]
	for c in columns:
		marks[2] += strength(c.units) * (1 if c.side == 0 else -1)
	for m in marks:
		if m != 0:
			return 0 if m > 0 else 1
	return -1


## Can this side no longer win? It has nothing left, or too little against what the other has. Prisoners who come
## back in time count.
func _hopeless(side: int) -> bool:
	var n := [sizes[0], sizes[1]]
	for p in away:
		if p.back <= int(data.weeks):
			n[p.side] += (p.units as Array).size()
	return n[side] * int(data.hopeless) < n[1 - side] or n[side] == 0


## Why it is over: "railhead", "hopeless" for a side that had too few units left, or "count" after the last week.
func reason() -> String:
	if fallen[1 - winner] >= (1 if week >= int(data.weeks) else int(data.hold_weeks)):
		return "railhead"
	return "hopeless" if _hopeless(1 - winner) else "count"


func _retreat() -> void:
	for c in columns.duplicate():
		if c.fate == "":
			continue
		var to := _refuge(c)
		c.fate = ""
		if to >= 0:
			_say("retreat", {"column": c.id, "from": c.at, "to": to})
			c.at = to
			continue
		_say("captured", {"column": c.id, "side": c.side, "region": c.at, "units": (c.units as Array).size()})
		columns.erase(c)
		if c.caught == 0:
			c.caught = 1
			c.back = week + int(data.prison)
			away.append(c)


## Where a column goes that has to leave: where it came from, else the way back closest to its railhead, or -1.
## Who broke out reaches the nearest region of its own, whatever lies in between.
func _refuge(c: Dictionary) -> int:
	var options := ways_back(c.side, c.at)
	if c.fate == "away" and options.is_empty():
		options = PackedInt32Array(range(holders.size()).filter(func(r: int) -> bool: return r != c.at and holders[r] == c.side))
	if c.from in options:
		return c.from
	var best := -1
	var least := 0
	for r in options:
		var cost := distance(r, c.at) * 10 + distance(r, railhead(c.side))
		if best < 0 or cost < least:
			best = r
			least = cost
	return best


## Links between two regions.
func distance(a: int, b: int) -> int:
	var seen := PackedInt32Array([a])
	var steps := 0
	while not b in seen:
		for r in seen.duplicate():
			for to in links(r):
				if not to in seen:
					seen.append(to)
		steps += 1
	return steps


func _bring_in() -> void:
	for p in away.duplicate():
		if p.back > week or holders[railhead(p.side)] != p.side:
			continue
		away.erase(p)
		if p.caught > 0 and not p.has("hurt"):
			for u: Array in p.units:
				u[2] = int(data.back_at)
		p.at = railhead(p.side)
		p.erase("back")
		p.erase("hurt")
		columns.append(p)
		_say("arrived", {"column": p.id, "side": p.side, "region": p.at})


func _supply(side: int) -> void:
	var safe := supplied(side)
	for c in columns:
		if c.side == side and c.at in safe:
			for u: Array in c.units:
				u[2] = mini(Unit.MAX_STRENGTH, u[2] + int(data.recovery))
	var have := (columns + away).reduce(func(n: int, c: Dictionary) -> int: return n + ((c.units as Array).size() if c.side == side else 0), 0) as int
	if not prize("railway") in safe or have >= int(data.most) or recruited[side] >= (data.recruits as Array).size():
		return
	var new: Array = [data.recruits[recruited[side]][0], data.recruits[recruited[side]][1], Unit.MAX_STRENGTH, 0, ""]
	recruited[side] += 1
	_say("recruit", {"side": side, "name": new[1], "region": railhead(side)})
	for c in columns_in(railhead(side), side):
		if (c.units as Array).size() < int(data.column) and reach(c) == 1:
			c.units.append(new)
			return
	_add(side, railhead(side), [new])


## A unit that is left alone joins another column in its region that has room.
func _join_remnants() -> void:
	for c in columns.duplicate():
		if (c.units as Array).size() > 1:
			continue
		for other in columns_in(c.at, c.side):
			if other != c and (other.units as Array).size() < int(data.column):
				other.units.append_array(c.units)
				columns.erase(c)
				break


# --- Veterans ---


## Who leads the enemy.
func leader() -> Dictionary:
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
	return all[posmod(seed_value / 3, all.size())]


## The units of this side that have been in enough battles to choose a path, but haven't yet.
func ready_to_learn(side: int) -> Array[Array]:
	var found: Array[Array] = []
	for c in columns + away:
		if c.side == side:
			found.append_array(c.units.filter(func(u: Array) -> bool: return u[4] == "" and u[3] >= int(Skill.rules.first) and not Skill.paths(u[0]).is_empty()))
	return found


## Every unit of this side that is ready takes the path of this commander for its type.
func follow(side: int, commander: Dictionary) -> void:
	for u in ready_to_learn(side):
		u[4] = commander.paths[u[0]]


func _teach() -> void:
	follow(1, leader())


# --- What each side knows ---


## The regions this side can look into: where it is or what it holds, and what is next to that.
func in_sight(side: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for r in holders.size():
		if ([r] + Array(links(r))).any(func(n: int) -> bool: return holders[n] == side or units_in(n, side) > 0):
			found.append(r)
	return found


## The campaign as one side knows it. The computer only ever gets this (ADR-006).
func view(side: int) -> Front:
	var f := copy()
	f.viewer = side
	f.seed_value = 0
	f.events.clear()
	var sight := in_sight(side)
	f.columns = f.columns.filter(func(c: Dictionary) -> bool: return c.side == side or c.at in sight)
	for c in f.columns:
		if c.side != side:
			c.merge({"from": c.at, "road": STOOD, "caught": 0, "units": c.units.map(func(u: Array) -> Array: return u.slice(0, 3))}, true)
	f.away = f.away.filter(func(p: Dictionary) -> bool: return p.side == side)
	f.recruited[1 - side] = 0
	return f


## What happened in the last week, as far as this side knows: every battle and who holds what, but of the other
## side's columns only a retreat to where it can see them.
func news(side: int) -> Array[Dictionary]:
	var sight := in_sight(side)
	return events.filter(func(e: Dictionary) -> bool:
		match e.t:
			"march": return int(e.column) / 100 == side
			"retreat": return int(e.column) / 100 == side or e.to in sight
			"arrived", "recruit", "picked_up": return e.side == side
		return true)


## What the radio post tells the side that holds it: where one enemy column stands and where it goes, or {}.
func radio(side: int, enemy_orders: Dictionary) -> Dictionary:
	var theirs := columns.filter(func(c: Dictionary) -> bool: return c.side != side)
	if holders[prize("radio")] != side or theirs.is_empty():
		return {}
	var c: Dictionary = theirs[_chance(2).randi_range(0, theirs.size() - 1)]
	return {"column": c.id, "at": c.at, "path": enemy_orders.get(c.id, PackedInt32Array())}
