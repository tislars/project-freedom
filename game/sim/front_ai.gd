class_name FrontAI
extends RefCounted
## Gives one side its orders for a week of the campaign. It draws up plans, plays each against what the other side
## may do with the real rules of the campaign, and takes one that holds up well. It gets the side's view, never the
## campaign itself. Battles are only estimated.

const MARGIN := 12  ## Plans this close to the best are as good; the seed picks one.
const ROLLS: Array[int] = [50, 15, 85]  ## Each guess meets another kind of luck in battle.
const REGION := 25  ## What it is worth to hold a region.
const PRIZE := 15  ## And one with a prize.
const CUT := 20  ## For a column without supply.
const HOME := 40  ## For every enemy unit too many that can be at the railhead next week.
const FALLEN := 300  ## For a railhead in enemy hands.
const WON := 1000

var tried: int = 0  ## Weeks it played to choose.
var _side: int


## Column id to the regions on its way. tip: what the radio post said. leader: the commander.
func plan(view: Front, side: int, seed_number: int, tip: Dictionary = {}, leader: Dictionary = {}) -> Dictionary:
	_side = side
	var world := _suppose(view)
	var guesses := _guesses(world, tip)
	var fear := int(leader.get("worst", 1))
	var mine := world.columns.filter(func(c: Dictionary) -> bool: return c.side == side)
	var plans: Array[Dictionary] = _towards(world, side)
	var scores: Array[int] = []
	for p in plans:
		scores.append(_judge(world, p, guesses, fear))
	# The two best plans are made better one column at a time.
	var order := range(plans.size())
	order.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b] if scores[a] != scores[b] else a < b)
	for i: int in order.slice(0, 2):
		var best: Dictionary = plans[i]
		var score := scores[i]
		for c: Dictionary in mine:
			for path in options(world, c):
				if path == best.get(c.id, PackedInt32Array()):
					continue
				var other := best.duplicate()
				other[c.id] = path
				var s := _judge(world, other, guesses, fear)
				plans.append(other)
				scores.append(s)
				if s > score:
					best = other
					score = s
	var top: int = scores.max()
	var good := range(plans.size()).filter(func(i: int) -> bool: return scores[i] >= top - MARGIN)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_number, view.week, side])
	return plans[good[rng.randi_range(0, good.size() - 1)]]


## Every way this column can go in a week, staying first.
static func options(f: Front, c: Dictionary) -> Array[PackedInt32Array]:
	var list: Array[PackedInt32Array] = [PackedInt32Array()]
	for a in f.links(c.at):
		list.append(PackedInt32Array([a]))
		if Front.reach(c) > 1:
			for b in f.links(a):
				if b != c.at:
					list.append(PackedInt32Array([a, b]))
	return list


## Everybody stays, or everybody who can goes to the same region: all of them, or all but those at the railhead.
func _towards(f: Front, side: int) -> Array[Dictionary]:
	var plans: Array[Dictionary] = [{}]
	for r in f.holders.size():
		for guarded: bool in [true, false]:
			var p := {}
			for c in f.columns:
				if c.side != side or (guarded and c.at == f.railhead(side)):
					continue
				for path in options(f, c):
					if not path.is_empty() and path[-1] == r and not p.has(c.id):
						p[c.id] = path
			if not p.is_empty() and not p in plans:
				plans.append(p)
	return plans


## The view with the units it knows must exist somewhere: spread over the enemy's regions out of its sight.
func _suppose(view: Front) -> Front:
	var f := view.copy()
	var foe := 1 - _side
	var sight := view.in_sight(_side)
	var hidden := Array(range(f.holders.size())).filter(func(r: int) -> bool: return not r in sight)
	var n := view.sizes[foe] - f.columns.reduce(func(m: int, c: Dictionary) -> int: return m + ((c.units as Array).size() if c.side == foe else 0), 0) as int
	if hidden.is_empty():
		return f
	for i in hidden.size():
		var units: Array = []
		for j in range(i, n, hidden.size()):
			units.append([["rifles", "mg", "rifles", "tank"][j % 4], "Unseen %d" % j, Unit.MAX_STRENGTH])
		if not units.is_empty():
			f._add(foe, hidden[i], units)
	return f


func _guesses(f: Front, tip: Dictionary) -> Array[Dictionary]:
	var list := _towards(f, 1 - _side)
	if not tip.is_empty() and not f.column(tip.column).is_empty():
		for g in list:
			g[tip.column] = tip.path
	return list


func _judge(world: Front, orders: Dictionary, guesses: Array[Dictionary], fear: int) -> int:
	var total := 0
	var worst := 1 << 30
	for i in guesses.size():
		var f := world.copy()
		f.march(orders.merged(guesses[i]))
		tried += 1
		while not f.fights.is_empty():
			var r := f.fights[0]
			var end := guess(f, r, ROLLS[(i + r) % ROLLS.size()])
			f.settle(r, end.won, end.left)
		var s := _score(f)
		total += s
		worst = mini(worst, s)
	return (total / guesses.size() * (4 - fear) + worst * fear) / 4


func _score(f: Front) -> int:
	if f.winner >= 0:
		return WON if f.winner == _side else -WON
	var score := 0
	for r in f.holders.size():
		if f.holders[r] != Front.NOBODY:
			score += (1 if f.holders[r] == _side else -1) * (REGION + (PRIZE if f.data.regions[r].has("prize") else 0))
	for side in 2:
		var sign := 1 if side == _side else -1
		var safe := f.supplied(side)
		for c in f.columns:
			if c.side == side:
				score += sign * (Front.strength(c.units) - (0 if c.at in safe else CUT))
		score -= sign * FALLEN * mini(1, f.fallen[side])
		var home := f.railhead(side)
		var near := 0
		for c in f.columns:
			if c.side != side and f.distance(c.at, home) <= Front.reach(c):
				near += (c.units as Array).size()
		score -= sign * HOME * maxi(0, near - f.units_in(home, side)) / 2
	return score


## How a battle may end, by the odds in the data: {won, left}. roll: 0 to 99, a low one is good for the attacker.
static func guess(f: Front, r: int, roll: int) -> Dictionary:
	var odds: Dictionary = f.data.odds
	var about := f.task(r)
	var comes := f.attacker(r)
	var power := PackedInt32Array([0, 0])
	for side in 2:
		for c in f.columns_in(r, side):
			for u: Array in c.units:
				power[side] += UnitType.all[UnitType.index(u[0])].worth * int(u[2])
	var ratio := power[comes] * 100 / power[1 - comes]
	var won := comes if roll < _between(odds[about], ratio) else 1 - comes
	var left: Array[Dictionary] = [{}, {}]
	for side in 2:
		var units: Array = []
		for c in f.columns_in(r, side):
			units.append_array(c.units)
		var share := _between(odds.lost[about][0 if side == won else 1], power[1 - side] * 100 / power[side])
		var hits := Front.strength(units) * share / 100
		# Most of what is lost is whole units, so take them one by one.
		for u: Array in units:
			var hit := mini(u[2], hits)
			hits -= hit
			if u[2] > hit:
				left[side][u[1]] = u[2] - hit
	return {"won": won, "left": left}


## A value from a table of points [x, y], with a straight line in between.
static func _between(points: Array, x: int) -> int:
	for i in points.size():
		if x <= int(points[i][0]):
			if i == 0:
				return int(points[0][1])
			var a: Array = points[i - 1]
			return int(a[1]) + (int(points[i][1]) - int(a[1])) * (x - int(a[0])) / (int(points[i][0]) - int(a[0]))
	return int(points[-1][1])
