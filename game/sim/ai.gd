class_name AI
extends RefCounted
## Makes a plan for one side: draws up several, plays each against what the opponent may do with the real
## rules, and takes one that holds up well (ADR-007). It gets the side's view of the battle, never the battle.

const SOON := 2  ## Turns to look ahead.
const PATIENCE := 8  ## How much better a new plan must be before the AI drops the old one.
const WATCH := 4  ## How far from the objective attacking scouts stay.
const BRIDGE_GAIN := 24  ## The movement points a new bridge must save.
const FETCH := 15  ## How long a cache may take to reach: a turn is 6.
const GUN_WAY := 12  ## How long an empty gun may take to reach, in beats.
const LATE := 2  ## In the last turns new units would come too late.
const FORCE := {UnitType.RIFLES: 4, UnitType.MG: 2, UnitType.TANK: 2, UnitType.MORTAR: 1}  ## The mix it calls in units for.
const OUT := 40  ## What it is worth to get a unit out, over keeping it.
const LANE_FEAR := 12  ## The extra movement points a hex in a known fire lane counts for: two open hexes.
const BLAST := 20  ## What the charge must do on average over the guesses before the AI sets the clock: a tank on the bridge in two of three.
const CUT := 12  ## What it is worth that a unit is cut off.
const EAGER := 10  ## Closing a bag pays off later than it looks ahead.
const GIVES_UP := 8  ## How much sooner it goes for an enemy that is cut off.
const TRIES := 4  ## Places it looks at to close the way home of the enemy.
const BAG := "Close the bag"
const REOPEN := "Reopen the way"
const NOISE_GAIN := 6  ## What a noise must do on average over the guesses, because it works once.
const NOISES := 2  ## Enemies it tries a noise on.
const FORD_GAIN := 18  ## The movement points a ford must save.
const MARGIN := 6  ## Plans this close to the best are as good; the seed picks one.

var name: String = ""  ## The plan it chose.
var thought: int = 0  ## Turns it played to choose.
var _v: Battle
var _side: int
var _taken: Dictionary
var _floods: Dictionary = {}
var _ways: Dictionary = {}  ## Enemy id to its way to the nearest place or exit.
var _danger: PackedInt32Array
var _raked: PackedInt32Array  ## The same for units without armour: known fire lanes are worse for them.
var _target: Unit
var _friends: Array[Unit]
var _foes: Array[Unit]
var _leader: Dictionary
var _crossing: PackedInt32Array  ## Where the specialist goes for a ford: [unit id, bank, river hex]. Empty when it saves nothing.
var _aims: PackedInt32Array  ## The hexes this side goes for or stays close to.


## Orders for this side, unit id to Order. last_plan gets a small advantage, so the AI keeps to a plan.
## leader: the commander, whose character changes how plans are weighed.
func plan(view: Battle, side: int, seed_value: int, last_plan: String = "", leader: Dictionary = {}) -> Dictionary:
	_v = view
	_leader = leader
	_side = side
	_friends = []
	_foes = []
	for u in _v.units:
		if u.side == side:
			_friends.append(u)
		else:
			_foes.append(u)
	_aims = _v.zone
	if not _has_it() and _v.exits.is_empty():
		_aims = PackedInt32Array()
		for p in _v.places.size():
			if not _mine(p):
				_aims.append_array(_v.places[p])
	_danger = _threat(_foes)
	_raked = _with_lanes()
	for u in _friends:
		_floods[u.id] = _v.map.flood(u.hex, u.type.foot, _around_friends(u) if _stuck(u) else _risk(u))
	_crossing = _find_ford()
	var drafts := _drafts()
	if _is_over(last_plan):
		last_plan = ""
	if last_plan != "" and _friends.any(func(u: Unit) -> bool: return u.walking()):
		drafts.append([last_plan, _detours()])  # Carry on with the orders already given.
		_add_crews(drafts[-1][1], _man_guns(_fetch()))
	var guesses := _guesses()
	var scores := PackedInt32Array()
	var best := -(1 << 30)
	for d: Array in drafts:
		var total := 0
		var worst := 1 << 30
		for g: Dictionary in guesses:
			var b := _v.copy()
			var all: Dictionary = (d[1] as Dictionary).merged(g)
			for t in SOON:
				b.resolve(all if t == 0 else {})
				thought += 1
				if b.winner >= 0:
					break
			var s := _score(b)
			total += s
			worst = mini(worst, s)
		var fear := int(_leader.get("worst", 1))
		var score := (total / guesses.size() * (4 - fear) + worst * fear) / 4 + _likes(d[0]) + (PATIENCE if d[0] == last_plan else 0) + (EAGER if d[0] == BAG else 0)
		scores.append(score)
		best = maxi(best, score)
	var good: Array[int] = []
	for i in drafts.size():
		if scores[i] >= best - MARGIN:
			good.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 1000 + _v.turn
	var pick := good[rng.randi_range(0, good.size() - 1)]
	name = drafts[pick][0]
	var orders: Dictionary = drafts[pick][1]
	var wanted := _wanted()
	if not wanted.is_empty():
		orders[Battle.buyer(_side)] = Order.buy(wanted)
	if _v.charge != null and _side != _v.attacker():
		orders[Battle.fuser(_side)] = _fuse(orders, guesses)
	if _v.turn == 1 and not _crossing.is_empty() and not orders.has(Battle.helper(_side)):
		orders[Battle.helper(_side)] = _act(-1)
	if _v.specialists[_side] != null and _v.specialists[_side].act() == "noise":
		var noise := _noise(orders, guesses)
		if noise != null:
			orders[Battle.helper(_side)] = noise
	return orders


func _likes(plan_name: String) -> int:
	var likes: Dictionary = _leader.get("likes", {})
	for start: String in likes:
		if plan_name.begins_with(start):
			return int(likes[start])
	return 0


## A plan to drop: waiting while time runs out, or going for a unit that is gone or broken.
func _is_over(last_plan: String) -> bool:
	if last_plan == "Hold" or last_plan == "Trap":
		return _must_attack()
	if last_plan == "" or last_plan.begins_with("Advance") or last_plan == BAG:
		return false
	if last_plan == REOPEN:
		return _friends.all(func(u: Unit) -> bool: return u.cut == 0)
	return not _foes.any(func(e: Unit) -> bool: return not e.broken and e.name in last_plan)


## Did this unit want to go on, but not move at all last turn?
func _stuck(u: Unit) -> bool:
	return u.walking() and u.heading < 0 and not u.pinned() and not u.broken


## The usual extra costs, and more for hexes where a friend stands still.
func _around_friends(u: Unit) -> PackedInt32Array:
	var cost := _risk(u).duplicate()
	for f in _friends:
		if f != u and (not f.walking() or _stuck(f)):
			cost[f.hex] += 30
	return cost


## New routes to the same place for units that are stuck behind a friend.
func _detours() -> Dictionary:
	var orders := {}
	for u in _friends:
		if _stuck(u) and _v.unit_at(u.order.path[-1]) == null:
			orders[u.id] = _go(u, u.order.path[-1], -1, false)
	return orders


## Attacking scouts watch from a place where nobody else has to pass: off the road and off the routes in this plan.
func _keep_way_clear(orders: Dictionary) -> void:
	for u in _friends:
		if not _scouting(u) or u.broken:
			continue
		_taken = {}
		for h in _v.map.count:
			if _v.map.road[h] == 1:
				_taken[h] = true
		for f in _friends:
			if f == u:
				continue
			var o: Order = orders.get(f.id, f.order)
			_taken[f.hex] = true
			if o.moves():
				for h in o.path:
					_taken[h] = true
		var post := _nearest_free(u, WATCH)
		orders[u.id] = _go(u, post, _facing_from(post), false)


## What the opponent may do: stay, carry on in its direction, or come for the nearest place or exit. In a supply
## battle new tanks may then come in too, whatever this side has seen.
func _guesses() -> Array[Dictionary]:
	var stay := {}
	var on := {}
	var come := {}
	for e in _foes:
		stay[e.id] = e.order if e.order.type == Order.LANE else Order.hold()
		on[e.id] = carry_on(_v, e)
		var way := _come(e)
		come[e.id] = Order.along(way) if e.type.barrage == 0 and not way.is_empty() else Order.hold()
	if _v.pool[_side] >= 0:
		_v.suppose(1 - _side, UnitType.TANK)
		come[Battle.buyer(1 - _side)] = Order.buy(PackedInt32Array([UnitType.TANK]))
	if come.is_empty():
		return [stay]
	return [stay, on, come]


## The way of this enemy to the nearest place or exit.
func _come(e: Unit) -> PackedInt32Array:
	if _ways.has(e.id):
		return _ways[e.id]
	var flood := _v.map.flood(e.hex, e.type.foot)
	var to := _v.zone[0]
	for p in _v.places:
		if flood[0][p[0]] < flood[0][to]:
			to = p[0]
	for h in _v.exits:
		if flood[0][h] < flood[0][to]:
			to = h
	_ways[e.id] = BattleMap.route(flood[1], to)
	return _ways[e.id]


## A known enemy goes on as it was: straight ahead if it moved, otherwise it stays.
static func carry_on(b: Battle, u: Unit, dir: int = -1) -> Order:
	if dir < 0:
		if u.order.type == Order.LANE:
			return u.order
		dir = u.heading
	if dir < 0 or u.broken:
		return Order.hold()
	var way := PackedInt32Array()
	var h := u.hex
	for i in u.type.speed:
		var to := b.map.near[h * 6 + dir]
		if to < 0 or b.map.step_cost(h, to, u.type.foot) == 0:
			break
		way.append(to)
		h = to
	return Order.along(way) if not way.is_empty() else Order.hold()


func _drafts() -> Array:
	var list: Array = []
	# An enemy that broke off is on its way out, so waiting would let it go.
	if not _must_attack() and (_v.leaver != 1 - _side or _foes.all(func(e: Unit) -> bool: return e.kind == UnitType.SCOUTS)):
		list.append(["Hold", _hold_plan()])
		if _likes("Trap") > 0:
			list.append(["Trap", _trap_plan()])
	var targets := _foes.filter(func(e: Unit) -> bool: return e.kind != UnitType.SCOUTS)
	targets.sort_custom(func(a: Unit, b: Unit) -> bool: return _priority(a) < _priority(b))
	for i in mini(3, targets.size()):
		for swing: int in [1, -1]:
			list.append(["Flank %s %s" % [targets[i].name, "left" if swing > 0 else "right"], _flank_plan(targets[i], swing, false)])
		list.append(["All out on " + targets[i].name, _flank_plan(targets[i], 1, true)])
	for i in mini(2, targets.size()):
		var storm := _storm_plan(targets[i])
		if not storm.is_empty():
			list.append(["Storm " + targets[i].name, storm])
			var careful := _on_signal(targets[i], storm)
			if not careful.is_empty():
				list.append(["Storm %s on a signal" % targets[i].name, careful])
	if not targets.is_empty():
		var hidden := _flank_plan(targets[0], 1, false)
		if _smoke_order(targets[0], hidden):
			list.append(["Smoke and flank " + targets[0].name, hidden])
	if _side == _v.attacker() or not _has_it():
		list.append(["Advance", _advance_plan(false)])
		list.append(["Advance fast", _advance_plan(true)])
	for fast: bool in [false, true]:
		var waded := _ford_plan(fast)
		if not waded.is_empty():
			list.append(["Advance fast" if fast else "Advance", waded])
	for extra: Array in [[BAG, _bag_plan()], [REOPEN, _reopen_plan()]]:
		if not extra[1].is_empty():
			list.append(extra)
	var works := _bridge()
	works.merge(_fetch(), true)
	works.merge(_go_to_ford(works))
	var crews := _man_guns(works)
	for d: Array in list:
		_keep_way_clear(d[1])
		_soldiers_first(d[1])
		if not d[1].has(Battle.helper(_side)):
			d[1].merge(works, true)
		_add_crews(d[1], crews)
		var guards: Array[Unit] = []
		for p in _v.places.size():
			if _v.owners[p] == _side:
				_keep_garrison(d[1], _v.places[p], guards)
	if list[0][0] == "Hold":
		var idle := _lay_lanes(list[0][1], true)
		if not idle.is_empty():
			list[0][1] = idle
		var lanes := _lay_lanes(list[0][1], false)
		if not lanes.is_empty():
			list.append(["Hold", lanes])
	return list


## Is this place ours? One we took doesn't count while a known enemy stands in it and can still fight.
func _mine(p: int) -> bool:
	return _v.owners[p] == _side and not _foes.any(func(e: Unit) -> bool: return not e.broken and e.hex in _v.places[p])


## Do we have what the battle is about?
func _has_it() -> bool:
	if _side != _v.attacker():
		return _v.owner == _side
	return range(_v.places.size()).filter(_mine).size() >= _v.need()


## Time is running out for the side that still has to take the objective: waiting would lose the battle.
func _must_attack() -> bool:
	return _side == _v.attacker() and not _has_it() and _v.turn > _v.last_turn() / 2


## Whoever holds a place always leaves someone in it: the foot unit that gets there first and guards no other place.
func _keep_garrison(orders: Dictionary, place: PackedInt32Array, guards: Array[Unit]) -> void:
	var best := BattleMap.FAR
	var guard: Unit = null
	var post := -1
	for u in _friends:
		if u.broken or not u.type.foot or u.type.barrage > 0 or u in guards:
			continue
		for z in place:
			var cost: int = _floods[u.id][0][z]
			if cost < best and _foe_on(z) == null:
				best = cost
				guard = u
				post = z
	if guard == null:
		return
	guards.append(guard)
	var o: Order = orders.get(guard.id)
	if guard.hex == post and o != null and not o.moves():
		return
	orders[guard.id] = _go(guard, post, _facing_from(post), true)


## Enemies near the objective and near our own troops come first.
func _priority(e: Unit) -> int:
	var own := 99
	for u in _friends:
		own = mini(own, _v.map.gap(u.hex, e.hex))
	return own * 2 + _zone_gap(e.hex) * 2 + (6 if e.kind == UnitType.MORTAR else 0) - (GIVES_UP if e.cut > 0 else 0) - (Unit.MAX_STRENGTH - e.strength)


func _zone_gap(h: int) -> int:
	var best := 99
	for z in _aims:
		best = mini(best, _v.map.gap(h, z))
	return best


## Extra cost for hexes in front of known enemies, so routes go around them.
func _threat(foes: Array[Unit]) -> PackedInt32Array:
	var cost := PackedInt32Array()
	cost.resize(_v.map.count)
	for e in foes:
		if e.broken or e.type.barrage > 0:
			continue
		for h in _v.map.count:
			if _v.map.gap(e.hex, h) <= e.type.range_max and _v.map.in_front(e.hex, e.facing, h) and _v.map.clear(e.hex, h, _v.smoke):
				cost[h] += 5
	return cost


## The extra costs for this unit.
func _risk(u: Unit) -> PackedInt32Array:
	return _danger if u.type.vehicle else _raked


func _with_lanes() -> PackedInt32Array:
	var cost := _danger.duplicate()
	for e in _foes:
		if e.order.type == Order.LANE:
			for h in e.order.path:
				cost[h] += LANE_FEAR
	return cost


# --- Kinds of plans ---


func _hold_plan() -> Dictionary:
	_taken = {}
	var orders := {}
	var claim := false
	for u in _friends:
		if u.broken:
			continue
		if u.type.barrage > 0:
			orders[u.id] = _shell_order(u, orders)
			continue
		var garrison := not claim and u.type.foot and u.kind == UnitType.RIFLES
		claim = claim or garrison
		var best := -(1 << 30)
		var spot := u.hex
		var cost: PackedInt32Array = _floods[u.id][0]
		for h in _v.map.count:
			var z := _zone_gap(h)
			if z > 5 or cost[h] > u.type.speed * 18 or _taken.has(h):
				continue
			var s := _v.map.cover[h] * 8 - cost[h] / 3 - absi(z - (0 if garrison else (WATCH if _scouting(u) else 2))) * 5
			if garrison and z == 0:
				s += 25
			if h == u.hex:
				s += 6
			if u.type.vehicle:
				s = -cost[h] / 4 - absi(z - 2) * 5
			if s > best:
				best = s
				spot = h
		_taken[spot] = true
		orders[u.id] = _go(u, spot, _facing_from(spot), true)
	return orders


func _advance_plan(fast: bool) -> Dictionary:
	_taken = {}
	var orders := {}
	for u in _friends:
		if u.broken:
			continue
		if u.type.barrage > 0:
			orders[u.id] = _shell_order(u, orders)
			if (orders[u.id] as Order).type == Order.HOLD and _zone_gap(u.hex) > 6:
				orders[u.id] = _go(u, _nearest_free(u, 5), -1, false)
			continue
		if u.kind == UnitType.ANTI_TANK:
			orders[u.id] = Order.hold(_facing_from(u.hex))
			continue
		var spot := _nearest_free(u, WATCH if _scouting(u) else (0 if u.kind == UnitType.RIFLES or fast or not _v.exits.is_empty() else 2))
		_taken[spot] = true
		orders[u.id] = _go(u, spot, -1, false, fast and u.type.foot)
	return orders


## The same orders, but machine guns that stay where they are fire where known enemies will probably come. Empty
## when none of them can. idle: only those without a known enemy in range to aim at.
func _lay_lanes(plan_orders: Dictionary, idle: bool) -> Dictionary:
	var orders := plan_orders.duplicate()
	var traffic := PackedInt32Array()
	var shut := {}
	for f in _friends:
		var o: Order = orders.get(f.id, f.order)
		if f.type.vehicle:
			continue
		shut[f.hex] = true
		if o.moves():
			for h in o.path:
				shut[h] = true
	var found := false
	for u in _friends:
		var o: Order = orders.get(u.id, u.order)
		if u.type.lane == 0 or u.broken or o.moves() or o.type == Order.LANE:
			continue
		if idle and _foes.any(func(e: Unit) -> bool: return _v.map.gap(u.hex, e.hex) <= u.type.range_max):
			continue
		if traffic.is_empty():
			traffic = _traffic()
		var lane := FireLane.best(_v, u, traffic, shut)
		if lane != null:
			orders[u.id] = lane
			found = true
	return orders if found else {}


## Per hex, how many of the enemies this side knows of will probably pass on foot.
func _traffic() -> PackedInt32Array:
	var count := PackedInt32Array()
	count.resize(_v.map.count)
	for e in _foes:
		if e.broken or e.type.vehicle or e.type.barrage > 0:
			continue
		var way := _come(e)
		for h in way:
			count[h] += 1
	return count


## Everyone takes cover and waits in silence until the enemy is close.
func _trap_plan() -> Dictionary:
	var orders := _hold_plan()
	for u in _friends:
		var o: Order = orders.get(u.id)
		if o != null and o.type == Order.HOLD and u.type.barrage == 0 and not u.fired:
			orders[u.id] = Order.ambush(mini(2, u.type.range_max), o.facing)
	return orders


## Everyone fires at the target, and one unit storms it on the last beat. Empty when nobody can get there in time.
func _storm_plan(target: Unit) -> Dictionary:
	var best := Battle.BEATS + 1
	var stormer: Unit = null
	for u in _friends:
		if u.broken or u.pinned() or not u.kind in [UnitType.RIFLES, UnitType.TANK, UnitType.ENGINEERS]:
			continue
		var cost := 0
		var from := u.hex
		for h in BattleMap.route(_floods[u.id][1], target.hex):
			cost += _v.map.step_cost(from, h, u.type.foot)
			from = h
		var beats := ceili(float(cost) / u.type.speed)
		if cost > 0 and beats < best:
			best = beats
			stormer = u
	if stormer == null:
		return {}
	var orders := _flank_plan(target, 1, true)
	orders[stormer.id] = Order.along(BattleMap.route(_floods[stormer.id][1], target.hex), Order.ASSAULT, Battle.BEATS + 1 - best).manning(target.type.gun)
	return orders


## One unit goes where it closes the way home of two or more known enemies, and the others keep those busy. Empty when
## nobody can be there within two turns.
func _bag_plan() -> Dictionary:
	if _foes.any(func(e: Unit) -> bool: return e.cut > 0):
		return _keep_shut()
	var passing := {}
	var next := _v.map.next_home[(1 - _side) * 2 + 1]
	for e in _foes:
		var h := e.hex
		while next[h] >= 0:
			h = next[h]
			passing[h] = passing.get(h, 0) + 1
	var spots: Array = passing.keys().filter(func(h: int) -> bool: return passing[h] >= 2 and _foe_on(h) == null)
	var tries: Array[Array] = []
	for h: int in spots:
		for u in _friends:
			var time: int = _floods[u.id][0][h] / u.type.speed
			if u.type.watch == 2 and u.kind != UnitType.ANTI_TANK and not u.broken and not u.pinned() and u.cut == 0 and time <= SOON * Battle.BEATS:
				tries.append([-passing[h], time, h, u])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return a.slice(0, 3) < b.slice(0, 3) if a.slice(0, 3) != b.slice(0, 3) else a[3].id < b[3].id)
	var most := 1
	var orders := {}
	var best: Array = []
	var caught := {}
	for t: Array in tries.slice(0, TRIES):
		var b := _v.copy()
		var there := b.unit(t[3].id)
		there.hex = t[2]
		there.facing = _facing_from(t[2])
		var found := WayHome.cut_off(b, 1 - _side, WayHome.closed(b, 1 - _side))
		if found.size() > most:
			most = found.size()
			caught = found
			best = t
	if best.is_empty():
		return orders
	orders = _flank_plan(_first(_foes.filter(func(e: Unit) -> bool: return caught.has(e.id))), 1, true)
	orders[best[3].id] = _go(best[3], best[2], _facing_from(best[2]), false)
	return orders


## The way home of some enemies is closed: whoever is behind them stays there, and the others go for them.
func _keep_shut() -> Dictionary:
	var target := _first(_foes.filter(func(e: Unit) -> bool: return e.cut > 0))
	var orders := _flank_plan(target, 1, true)
	var home := _v.map.home[(1 - _side) * 2 + 1]
	for u in _friends:
		if u.broken or u.type.watch == 0 or home[u.hex] >= home[target.hex] or (orders[u.id] as Order).type == Order.ASSAULT:
			continue
		orders[u.id] = Order.hold(_facing_from(u.hex))
	return orders


func _first(foes: Array[Unit]) -> Unit:
	var best := foes[0]
	for e in foes:
		if _priority(e) < _priority(best):
			best = e
	return best


## Everyone goes for whoever closes the way home of a friend, or to where it is closed when nobody is seen there.
func _reopen_plan() -> Dictionary:
	var at := -1
	for u in _friends:
		if u.cut > 0:
			at = u.shut
			break
	if at < 0:
		return {}
	var target: Unit = null
	for e in _foes:
		if not e.broken and _v.map.gap(e.hex, at) <= 3 and (target == null or _v.map.gap(e.hex, at) < _v.map.gap(target.hex, at)):
			target = e
	if target != null:
		return _flank_plan(target, 1, true)
	var orders := _hold_plan()
	var near := _friends.filter(func(u: Unit) -> bool: return not u.broken and not u.pinned() and u.type.barrage == 0 and _floods[u.id][0][at] < BattleMap.FAR)
	near.sort_custom(func(a: Unit, b: Unit) -> bool: return _floods[a.id][0][at] / a.type.speed * 1000 + a.id < _floods[b.id][0][at] / b.type.speed * 1000 + b.id)
	for u: Unit in near.slice(0, 2):
		orders[u.id] = _go(u, at, -1, false)
	return orders


## The same storm, but it waits until the nearest friend that sees the target gives the signal that it is pinned.
## Empty when nobody can, or when the target is pinned already.
func _on_signal(target: Unit, storm: Dictionary) -> Dictionary:
	if target.pinned():
		return {}
	var signaller: Unit = null
	for u in _friends:
		if not u.broken and (storm.get(u.id, u.order) as Order).type != Order.ASSAULT and _v.can_see(u, target):
			if signaller == null or _v.map.gap(u.hex, target.hex) < _v.map.gap(signaller.hex, target.hex):
				signaller = u
	if signaller == null:
		return {}
	var orders := storm.duplicate()
	for u in _friends:
		var o: Order = storm.get(u.id)
		if o != null and o.type == Order.ASSAULT:
			orders[u.id] = o.on_signal(signaller.id, Order.PINNED, target.id)
			return orders if _v.problem(u, orders[u.id]) == "" else {}
	return {}


## Engineers of an attack build a bridge where that saves soldiers a long way around.
func _bridge() -> Dictionary:
	var orders := {}
	if _side != _v.attacker():
		return orders
	for u in _friends:
		if not u.type.builds or u.broken:
			continue
		var there: PackedInt32Array = _floods[u.id][0]
		var beyond: PackedInt32Array = _v.map.flood(_v.zone[0], true)[0]
		var best := beyond[u.hex] - BRIDGE_GAIN
		var bank := -1
		var river := -1
		for h in _v.map.count:
			if _v.map.kinds[h] != "~":
				continue
			for d in 6:
				var a := _v.map.near[h * 6 + d]
				if a < 0 or _v.map.foot_cost[a] == 0 or _foe_on(a) != null:
					continue
				for e in 6:
					var b := _v.map.near[h * 6 + e]
					if b >= 0 and _v.map.foot_cost[b] > 0 and there[a] + beyond[b] < best:
						best = there[a] + beyond[b]
						bank = a
						river = h
		if bank == u.hex:
			orders[u.id] = Order.bridge(river)
		elif bank >= 0:
			orders[u.id] = _go(u, bank, -1, false)
	return orders


# --- Specialists ---


func _act(hex: int) -> Order:
	return Order.specialist(_v.specialists[_side].who, _crossing[0], hex)


## Where a ford saves soldiers of an attack the most. On turn 1 any foot unit can take the specialist along.
func _find_ford() -> PackedInt32Array:
	var s := _v.specialists[_side]
	if s == null or s.used or s.act() != "ford" or _side != _v.attacker():
		return PackedInt32Array()
	var best := 1 << 30
	var found := PackedInt32Array()
	var beyond: PackedInt32Array = _v.map.flood(_v.zone[0], true)[0]
	var builders: Array[Unit] = _friends.filter(func(u: Unit) -> bool: return u.type.builds)
	for u in _friends:
		if u.broken or not u.type.foot or u.type.gun or u.type.builds or (_v.turn > 1 and u.id != s.unit):
			continue
		var there: PackedInt32Array = _floods[u.id][0]
		for h in _v.map.count:
			if _v.map.kinds[h] != "~" or builders.any(func(b: Unit) -> bool: return _v.map.gap(b.hex, h) <= 1):
				continue
			for d in 6:
				var a := _v.map.near[h * 6 + d]
				if a < 0 or _v.map.foot_cost[a] == 0 or there[a] >= BattleMap.FAR or _foe_on(a) != null:
					continue
				for e in 6:
					var b := _v.map.near[h * 6 + e]
					if b < 0 or _v.map.foot_cost[b] == 0 or _foe_on(b) != null:
						continue
					var way := beyond[b] + Specialist.FORD_COST + _v.map.foot_cost[b]
					if way + FORD_GAIN <= beyond[a] and there[a] + way + _danger[b] < best:
						best = there[a] + way + _danger[b]
						found = PackedInt32Array([u.id, a, h])
	return found


## The specialist's unit goes to the bank, and the two rifles units that can be there first come along.
func _go_to_ford(busy: Dictionary) -> Dictionary:
	var orders := {}
	if _crossing.is_empty():
		return orders
	var guide := _v.unit(_crossing[0])
	if guide.hex == _crossing[1] or busy.has(guide.id):
		return orders
	orders[guide.id] = _go(guide, _crossing[1], -1, false)
	return orders


## An advance on a map with the ford, for whoever can be in the river this turn. Empty when nobody would use it.
func _ford_plan(fast: bool) -> Dictionary:
	if _crossing.is_empty() or _v.specialists[_side].problem(_v, _crossing[2]) != "" and _v.turn > 1:
		return {}
	if _v.map.gap(_v.unit(_crossing[0]).hex, _crossing[2]) != 1:
		return {}
	var plain := _v.map
	var old := _floods.duplicate()
	_v.map = plain.with_ford(_crossing[2])
	for u in _friends:
		if u.type.foot and _floods[u.id][0][_crossing[2]] == BattleMap.FAR:
			var flood := _v.map.flood(u.hex, true, _risk(u))
			if flood[0][_crossing[2]] <= (u.type.speed + int(fast)) * Battle.BEATS:
				_floods[u.id] = flood
	var orders := _advance_plan(fast)
	_v.map = plain
	_floods = old
	if not orders.values().any(func(o: Order) -> bool: return o.moves() and _crossing[2] in o.path):
		return {}
	orders[Battle.helper(_side)] = _act(_crossing[2])
	return orders


## On turn 1 the specialist joins the foot unit that is closest to an enemy or else to what the battle is about. After
## that a noise, when it opens the side of an enemy to a friend and the plan goes better with it. Null for nothing.
func _noise(orders: Dictionary, guesses: Array[Dictionary]) -> Order:
	var s := _v.specialists[_side]
	if _v.turn == 1:
		var best := 1 << 30
		for u in _friends:
			var near: int = _foes.reduce(func(n: int, e: Unit) -> int: return mini(n, _v.map.gap(u.hex, e.hex)), 99)
			var rank := near * 100 + _zone_gap(u.hex)
			if u.type.foot and u.type.barrage == 0 and rank < best:
				best = rank
				s.unit = u.id
		return Order.specialist(s.who, s.unit)
	if s.used:
		return null
	var tries := PackedInt32Array()
	for h in s.works_on(_v):
		var to := s.turned(_v, h)
		var facing := _v.unit_at(h, 1 - _side).facing
		if _friends.any(func(u: Unit) -> bool: return _v.map.gap(u.hex, h) <= u.type.range_max and _v.map.in_front(h, facing, u.hex) and not _v.map.in_front(h, to, u.hex) and _v.map.clear(u.hex, h, _v.smoke)):
			tries.append(h)
	if tries.is_empty():
		return null
	var without := _worth_of(orders, guesses)
	var most := without + NOISE_GAIN * guesses.size()
	var best: Order = null
	for h in tries.slice(0, NOISES):
		var o := Order.specialist(s.who, s.unit, h)
		var worth := _worth_of(orders.merged({Battle.helper(_side): o}), guesses)
		if worth >= most:
			most = worth
			best = o
	return best


func _worth_of(orders: Dictionary, guesses: Array[Dictionary]) -> int:
	var total := 0
	for g in guesses:
		var b := _v.copy()
		for t in SOON:
			b.resolve(orders.merged(g) if t == 0 else {})
			thought += 1
			if b.winner >= 0:
				break
		total += _score(b)
	return total


## Sends the unit that can be there first to each cache and to the prize of the telegram, unless that takes too long or a
## known enemy is closer. For that prize some commanders always go, and others only out of the enemy's fire.
func _fetch() -> Dictionary:
	var orders := {}
	var prize := _v.prize_open()
	for h in _v.caches + (PackedInt32Array([prize]) if prize >= 0 else PackedInt32Array()):
		var how: String = _leader.get("prize", "") if h == prize else ""
		if how == "safe" and _danger[h] > 0:
			continue
		var best := FETCH if how != "always" else Battle.BEATS * (_v.last_turn() - _v.turn + 1)
		var who: Unit = null
		for u in _friends:
			var time: int = _floods[u.id][0][h] / u.type.speed
			if not u.broken and u.type.barrage == 0 and not orders.has(u.id) and time < best:
				best = time
				who = u
		if who != null and (how == "always" or not _foes.any(func(e: Unit) -> bool: return not e.broken and _v.map.gap(e.hex, h) * 6 / e.type.speed < best)):
			orders[who.id] = _go(who, h, -1, false)
	return orders


## Sends the unit that can be there first to each empty gun, in time to man it, unless a known enemy is closer.
func _man_guns(busy: Dictionary) -> Dictionary:
	var orders := {}
	for h: int in _v.guns:
		var best := mini(GUN_WAY, (_v.guns[h].until - _v.turn) * Battle.BEATS) + 1
		var who: Unit = null
		for u in _friends:
			var time: int = _floods[u.id][0][h] / u.type.speed
			if u.type.mans and not u.broken and (u.hex == h or not u.pinned()) and not busy.has(u.id) and not orders.has(u.id) and time < best:
				best = time
				who = u
		if who != null and not _foes.any(func(e: Unit) -> bool: return e.type.mans and not e.broken and _v.map.gap(e.hex, h) * 6 / e.type.speed < best):
			orders[who.id] = Order.man(_facing_from(h)) if who.hex == h else _go(who, h, -1, false)
	return orders


## Whoever storms an enemy in this plan does that first.
func _add_crews(orders: Dictionary, crews: Dictionary) -> void:
	for id: int in crews:
		if (orders.get(id, _v.unit(id).order) as Order).type != Order.ASSAULT:
			orders[id] = crews[id]


## The kinds of units to call in now: an answer to the tanks it has seen, else what it has least of for a balanced force.
func _wanted() -> PackedInt32Array:
	var list := PackedInt32Array()
	if _v.pool[_side] < 0 or _v.turn > _v.last_turn() - LATE:
		return list
	var have := PackedInt32Array()
	have.resize(UnitType.all.size())
	var count := 0
	for u in _friends:
		have[u.kind] += 1
		count += 1
	for g in _v.coming:
		for u: Unit in g.units:
			have[u.kind] += 1
			count += 1
	var tanks := _foes.filter(func(e: Unit) -> bool: return e.kind == UnitType.TANK).size()
	while count + list.size() < Battle.MOST_UNITS:
		var kind := UnitType.RIFLES
		if tanks > have[UnitType.TANK] + have[UnitType.ANTI_TANK] + have[UnitType.ENGINEERS]:
			kind = UnitType.TANK if _v.buy_problem(_side, list + PackedInt32Array([UnitType.TANK])) == "" else UnitType.ENGINEERS
		else:
			for k: int in FORCE:
				if have[k] * FORCE[kind] < have[kind] * FORCE[k]:
					kind = k
		if _v.buy_problem(_side, list + PackedInt32Array([kind])) != "":
			kind = UnitType.RIFLES
		if _v.buy_problem(_side, list + PackedInt32Array([kind])) != "":
			break
		have[kind] += 1
		list.append(kind)
	return list


## Some pin the target from the front, the others go around it. All-out sends everybody.
func _flank_plan(target: Unit, swing: int, all_out: bool) -> Dictionary:
	_taken = {}
	_target = target
	var orders := {}
	var pinning := 0
	var garrison := false
	for u in _friends:
		if u.broken:
			continue
		var near := _v.map.gap(u.hex, target.hex)
		if u.type.barrage > 0:
			orders[u.id] = _shell_order(u, orders)
			if (orders[u.id] as Order).type == Order.HOLD and near > u.type.range_max:
				orders[u.id] = _go(u, _nearest_free(u, 5), -1, false)
			continue
		if u.kind == UnitType.ANTI_TANK and near > u.type.range_max:
			orders[u.id] = Order.hold(_facing_from(u.hex))
			continue
		if _scouting(u):
			var post := _nearest_free(u, WATCH)
			_taken[post] = true
			orders[u.id] = _go(u, post, _v.map.toward(post, target.hex) if post != target.hex else -1, false)
			continue
		if not all_out:
			# Those who hold the objective stay, and those far away do something useful for the next plan.
			if u.hex in _v.zone and not garrison and near > 1:
				garrison = true
				orders[u.id] = Order.hold(_v.map.toward(u.hex, target.hex))
				continue
			if near > 9:
				var spot := _nearest_free(u, 1)
				_taken[spot] = true
				orders[u.id] = _go(u, spot, -1, false)
				continue
		if near == 1 and (target.pinned() or target.broken) and not u.pinned() and u.kind != UnitType.SCOUTS:
			orders[u.id] = Order.along(PackedInt32Array([target.hex]), Order.ASSAULT).manning(target.type.gun)
			continue
		var pins := u.kind == UnitType.MG or (u.kind == UnitType.RIFLES and pinning == 0)
		if pins:
			pinning += 1
		var spot := _spot(u, target, pins, swing)
		if spot < 0:
			spot = _nearest_free(u, 2)
		_taken[spot] = true
		orders[u.id] = _go(u, spot, _v.map.toward(spot, target.hex) if spot != target.hex else -1, false)
	return orders


## Scouts of an attack look at the objective from a distance, until the last turns need everyone. At an exit they
## would only be in the way.
func _scouting(u: Unit) -> bool:
	return u.kind == UnitType.SCOUTS and _side == _v.attacker() and (_v.turn < _v.last_turn() - 1 or not _v.exits.is_empty())


## Swaps the shells in this plan for smoke right in front of the target. False when no mortars can.
func _smoke_order(target: Unit, orders: Dictionary) -> bool:
	for u in _friends:
		if u.type.barrage == 0 or u.broken or u.pinned():
			continue
		var h := _v.map.near[target.hex * 6 + target.facing]
		if h < 0:
			continue
		h = _v.map.near[h * 6 + target.facing]
		if h < 0:
			continue
		var o := Order.shell(h, 1, Order.SMOKE)
		if _v.problem(u, o) == "":
			orders[u.id] = o
			return true
	return false


## A hex to fire at the target from: in front of it in cover, or from its side or rear.
func _spot(u: Unit, target: Unit, front: bool, swing: int) -> int:
	var cost: PackedInt32Array = _floods[u.id][0]
	var best := 1 << 30
	var spot := -1
	for h in _v.map.count:
		var d := _v.map.gap(h, target.hex)
		if d == 0 or d > u.type.range_max or cost[h] >= BattleMap.FAR or _taken.has(h) or not _v.map.clear(h, target.hex, _v.smoke):
			continue
		var flanks := not _v.map.in_front(target.hex, target.facing, h)
		var s := cost[h] - _v.map.cover[h] * 8
		if front:
			s += 0 if d == u.type.range_max else 6
		elif flanks:
			# Which way around: compare the sides of the target's front.
			var turn := posmod(_v.map.toward(target.hex, h) - target.facing, 6)
			s += 12 if (turn < 3) != (swing > 0) and turn != 3 else 0
		else:
			s += 40
		if s < best:
			best = s
			spot = h
	return spot


func _nearest_free(u: Unit, distance: int) -> int:
	var cost: PackedInt32Array = _floods[u.id][0]
	var best := 1 << 30
	var spot := u.hex
	for h in _v.map.count:
		if cost[h] < BattleMap.FAR and not _taken.has(h) and _foe_on(h) == null:
			var s := cost[h] + absi(_zone_gap(h) - distance) * 30 - _v.map.cover[h] * 4
			if s < best:
				best = s
				spot = h
	return spot


func _foe_on(h: int) -> Unit:
	for e in _foes:
		if e.hex == h:
			return e
	return null


## Where to look from here: at the nearest known enemy, else to where the enemy comes from.
func _facing_from(h: int) -> int:
	var best := 99
	var to := -1
	for e in _foes:
		if _v.map.gap(h, e.hex) < best and e.hex != h:
			best = _v.map.gap(h, e.hex)
			to = e.hex
	return _v.map.toward(h, to) if to >= 0 else (0 if _side == 0 else 3)


func _go(u: Unit, spot: int, facing: int, wait: bool, rush: bool = false) -> Order:
	if spot == u.hex:
		if wait and u.kind in [UnitType.MG, UnitType.ANTI_TANK] and not u.fired:
			return Order.ambush(2 if u.kind == UnitType.MG else u.type.range_max, facing)
		return Order.hold(facing)
	var way := BattleMap.route(_floods[u.id][1], spot)
	if way.is_empty():
		return Order.hold(facing)
	var foe := _foe_on(way[0])
	if foe != null:
		return Order.hold(_v.map.toward(u.hex, foe.hex))
	return Order.along(way, Order.RUSH if rush else Order.MOVE)


## The place where shells do most, on beat 2, without hitting friends who are there or pass by.
func _shell_order(u: Unit, _orders: Dictionary) -> Order:
	var best := 0
	var spot := -1
	for e in _foes:
		for d in range(-1, 6):
			var h := e.hex if d < 0 else _v.map.near[e.hex * 6 + d]
			if h < 0:
				continue
			var reach := _v.map.gap(u.hex, h)
			if reach < u.type.min_range or reach > u.type.range_max:
				continue
			var s := 0
			for x in _foes:
				if _v.map.gap(x.hex, h) <= 1:
					s += 6 + (4 if x == _target else 0) + (4 if x.pinned() else 0) - (4 if x.type.vehicle else 0) + (1 if x.hex == h else 0)
			for f in _friends:
				if _v.map.gap(f.hex, h) <= 1:
					s -= 20
			if s > best:
				best = s
				spot = h
	return Order.shell(spot, 2) if spot >= 0 else Order.hold()


# --- The charge ---


## The bridge for the charge, and the beat of this turn that catches the most. 0 when it pays to wait: too little on
## the bridge, or more next turn. It doesn't wait when they could pull the charge out before that.
func _fuse(orders: Dictionary, guesses: Array[Dictionary]) -> Order:
	var c := _v.charge
	var place := _busiest_bridge() if _v.turn == 1 else c.hex
	if not c.live or c.clock > 0:
		return Order.fuse(place, 0)
	var catch: Array[int] = []
	catch.resize(Charge.LONGEST + 1)
	catch.fill(0)
	var last := [Charge.LONGEST]
	for g in guesses:
		var b := _v.copy()
		b.charge.hex = place
		var n := [0]
		b.after_beat = func() -> void:
			n[0] += 1
			if n[0] <= last[0]:
				catch[n[0]] += _catch(b, place)
			if not b.charge.live:
				last[0] = mini(last[0], n[0])
		for t in SOON:
			b.resolve(orders.merged(g) if t == 0 else {})
			thought += 1
			if b.winner >= 0:
				break
	var best := 1
	for n in range(2, last[0] + 1):
		if catch[n] > catch[best]:
			best = n
	var least := 1 if last[0] <= Battle.BEATS else BLAST * guesses.size()
	return Order.fuse(place, best if best <= Battle.BEATS and catch[best] >= least else 0)


## What the charge would do now: enemies minus friends.
func _catch(b: Battle, place: int) -> int:
	var sum := 0
	for u in b.units:
		if u.alive and b.map.gap(u.hex, place) <= 1:
			var v := u.type.worth * Charge.LOSS / 4 + 10 if u.hex == place else (10 if u.pinned() else 3)
			sum += -v if u.side == _side else v
	return sum


## The bridge that the known enemies are closest to. The seed decides when that is the same.
func _busiest_bridge() -> int:
	var best := 1 << 30
	var place := -1
	for h in _v.charge.bridges:
		var sum := 0
		for e in _foes:
			sum += _v.map.gap(e.hex, h)
		if sum < best:
			best = sum
			place = h
	return place


## A careful attacker keeps its vehicles at a distance from a bridge that can have the charge, until its soldiers have
## looked under it or half of the battle is over.
func _soldiers_first(orders: Dictionary) -> void:
	if _v.charge == null or not _v.charge.live or _side != _v.attacker() or not _leader.get("careful", false) or _must_attack():
		return
	for h in _v.charge.suspects():
		for u in _friends:
			var o: Order = orders.get(u.id)
			if u.type.foot or o == null or not o.moves() or not h in o.path:
				continue
			var near := Array(o.path).find_custom(func(x: int) -> bool: return _v.map.gap(x, h) <= 1)
			orders[u.id] = Order.along(o.path.slice(0, near), o.type, o.start) if near > 0 else Order.hold()


# --- Judging ---


func _score(b: Battle) -> int:
	var s := 0
	if b.winner >= 0:
		s = 400 if b.winner == _side else -400
	var gaps: Array[int] = []
	for u in b.units:
		var v := 0
		if u.alive:
			v = u.type.worth * (4 + u.strength) / 4 - (10 if u.broken else (3 if u.pinned() else 0)) + (2 if u.dug_in else 0) - (CUT if u.cut > 0 else 0)
			if u.cut > 0 and u.broken:
				v = mini(v, 0)  # About to surrender.
		elif u.out:
			v = u.type.worth * 4 + OUT
			if u.side == _side:
				gaps.append(0)
		elif u.strength > 0:
			v = u.type.worth
		s += v if u.side == _side else -v
		if u.alive and u.side == _side and not u.broken and u.type.barrage == 0:
			gaps.append(_zone_gap(u.hex))
	gaps.sort()
	var close := 0
	for i in mini(4, gaps.size()):
		close += gaps[i]
	for p in b.places.size():
		if b.owners[p] == _side:
			s += 40 if b.units.any(func(u: Unit) -> bool: return u.alive and u.side == _side and not u.broken and u.hex in b.places[p]) else -40
	if b.owner == _side:
		s -= close
	else:
		# Pressure grows as time runs out.
		s -= close * (2 + 3 * b.turn / b.last_turn() + (maxi(0, b.turn - b.last_turn() / 2) if _side == b.attacker() else 0))
	return s
