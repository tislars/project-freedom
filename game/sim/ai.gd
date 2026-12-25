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
const MEN_WAY := 9  ## How long survivors may take to reach, in beats.
const LATE := 2  ## In the last turns new units would come too late.
const FORCE := {UnitType.RIFLES: 4, UnitType.MG: 2, UnitType.TANK: 2, UnitType.MORTAR: 1}  ## The mix it calls in units for.
const RIDE_GAIN := 2  ## The hexes that riding on a tank must save this turn.
const RIDE_WORTH := 2  ## How much better a plan must be with riders.
const RIDE_SHORT := 8  ## Riders get off at least this far from a place it has to take or keep. Closer, riding loses battles: enemies that nobody has seen wait there.
const CONTACT := 2  ## A unit with a known enemy this close is no reserve.
const OUT := 40  ## What it is worth to get a unit out, over keeping it.
const GUARD := "rear guard"
const SCOUT := "scout looks"
const LOOK := 5  ## What it is worth to look for a lost enemy.
const LOOK_FROM := 5  ## How far from where it was lost a scout does that.
const SNEAK := 12  ## Extra movement points for a hex that a known enemy sees, on the way to its back.
const FRONTAL := 10000  ## The same for the hexes in front of its target.
const HOPE := 8  ## What a creep is worth that has begun, or that only ends after the turns it looks ahead.
const CREEP_TARGETS := 5
const CREEP_TURNS := 4
const DECOY := 3  ## Scouts only make noise further than this from their friends.
const LANE_FEAR := 12  ## The extra movement points a hex in a known fire lane counts for: two open hexes.
const BLAST := 20  ## What the charge must do on average over the guesses before the AI sets the clock: a tank on the bridge in two of three.
const CUT := 12  ## What it is worth that a unit is cut off.
const EAGER := 10  ## Closing a bag pays off later than it looks ahead.
const GIVES_UP := 8  ## How much sooner it goes for an enemy that is cut off.
const TRIES := 4  ## Places it looks at to close the way home of the enemy.
const BAG := "Close the bag"
const REOPEN := "Reopen the way"
const OFFICER := 12  ## What it is worth that an enemy can't get an order, which the turns it plays ahead don't show.
const OFFICERS := 2  ## Places it tries for that.
const FORD_GAIN := 18  ## The movement points a ford must save.
const SCATTER := "Scatter"
const LINES := 3  ## Flights it tries.
const FLIGHT := 4  ## What a flight must be worth to ask for one, on top of its command points.
const WORTH := 20  ## What new orders halfway must gain, on top of their command points.
const POINT := 4  ## What a command point is worth at the start of the battle, to who has no character.
const NEAREST := 3  ## Units it then considers, besides mortars.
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
var _sent: Dictionary = {}  ## The unit that goes because of papers, by id to its order.
var _target: Unit
var _friends: Array[Unit]
var _foes: Array[Unit]
var _leader: Dictionary
var _crossing: PackedInt32Array  ## Where the specialist goes for a ford: [unit id, bank, river hex]. Empty when it saves nothing.
var _plane: Dictionary  ## The enemy's plane that it hears coming, on the line it fears. {} without one.
var _point: int  ## What a command point is worth to it now. Nothing at the end of the battle.
var _far_creep: bool  ## The storm of a creep comes after the turns it looks ahead.
var _ghost: Unit  ## The most dangerous lost enemy, where it would hurt most. null without one.
var _ghost_order: Order
var _ghost_from: int  ## Where that enemy was last.
var _expects: Dictionary  ## What the enemy commander is sure of about the player: line of his file to mark (HisFile).
var _aims: PackedInt32Array  ## The hexes this side goes for or stays close to.


func _take_in(view: Battle, side: int, leader: Dictionary) -> void:
	_v = view
	_leader = leader
	_point = int(leader.get("point", POINT)) * (view.last_turn() - view.turn) / view.last_turn()
	_side = side
	_expects = _v.data.get("expects", {}) if side == 1 else {}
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


## Orders for this side, unit id to Order. last_plan gets a small advantage, so the AI keeps to a plan.
## leader: the commander, whose character changes how plans are weighed.
func plan(view: Battle, side: int, seed_value: int, last_plan: String = "", leader: Dictionary = {}) -> Dictionary:
	_take_in(view, side, leader)
	last_plan = last_plan.get_slice(", ", 0)
	_crossing = _find_ford()
	_sent = _reserve()
	var drafts := _drafts()
	if _is_over(last_plan):
		last_plan = ""
	if last_plan != "" and _friends.any(func(u: Unit) -> bool: return u.walking()):
		drafts.append([last_plan, _detours()])  # Carry on with the orders already given.
		_add_errands(drafts[-1][1], _errands(_fetch()))
		drafts[-1][1].merge(_sent, true)
	var guesses := _guesses()
	_plane = _raid()
	_find_ghost()
	var results: Array[PackedInt32Array] = []
	var scores := PackedInt32Array()
	for d: Array in drafts:
		results.append(_ends(d[1], guesses))
		scores.append(_weigh(results[-1]) + _bonus(d[0], last_plan))
	var creep := _creep()
	if not creep.is_empty():
		# One unit of the best plan goes its own way.
		drafts.append(["Creep up on " + _target.name, (drafts[Array(scores).find(Array(scores).max())][1] as Dictionary).merged(creep, true)])
		results.append(_ends(drafts[-1][1], guesses))
		scores.append(_weigh(results[-1]) + _bonus(drafts[-1][0], last_plan))
	var dodge := _dodge()
	if not dodge.is_empty():
		var top: Array = drafts[Array(scores).find(Array(scores).max())]
		drafts.append([SCATTER, (top[1] as Dictionary).merged(dodge, true)])
		results.append(_ends(drafts[-1][1], guesses))
		scores.append(_weigh(results[-1]) + _bonus(top[0], last_plan) + _likes(SCATTER))
	if _ghost != null:
		_fear_the_lost(drafts, guesses, results, scores, last_plan)
	var best := Array(scores).max() as int
	var good: Array[int] = []
	for i in drafts.size():
		if scores[i] >= best - MARGIN:
			good.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 1000 + _v.turn
	var pick := good[rng.randi_range(0, good.size() - 1)]
	name = drafts[pick][0]
	var orders: Dictionary = drafts[pick][1]
	var ends := results[pick]
	if not name.get_slice(", ", 0) in ["Hold", "Trap", SCATTER]:
		var ride := _ride(orders)
		if not ride.is_empty():
			ride = orders.merged(ride, true)
			var rode := _ends(ride, guesses)
			if _weigh(rode) >= _weigh(ends) + RIDE_WORTH:
				orders = ride
				ends = rode
	for extra: Dictionary in [_swing(orders, guesses[-1]), _hide_in_smoke(orders)]:
		if extra.is_empty():
			continue
		extra = orders.merged(extra, true)
		var then := _ends(extra, guesses)
		if _weigh(then) > _weigh(ends):
			orders = extra
			ends = then
	orders.merge(_make_noise(orders), true)
	var papers := Satchel.draft(_v, _side, seed_value) if _leader.get("writes", false) else null
	var spare := _v.command[_side] - Command.cost(_v, _side, orders)
	if papers != null and spare < Command.price("satchel"):
		papers = null
	elif papers != null:
		spare -= Command.price("satchel")
	var flight := _flight(orders, guesses, Array(ends).reduce(func(sum: int, s: int) -> int: return sum + s, 0)) if spare >= Command.price("flight") else null
	if flight != null:
		orders[Battle.flyer(_side)] = flight
	var wanted := _wanted()
	if not wanted.is_empty():
		orders[Battle.buyer(_side)] = Order.buy(wanted)
	if _v.charge != null and _side != _v.attacker():
		orders[Battle.fuser(_side)] = _fuse(orders, guesses)
	if _v.turn == 1 and not _crossing.is_empty() and not orders.has(Battle.helper(_side)):
		orders[Battle.helper(_side)] = _act(-1)
	var helper := _v.specialists[_side]
	if helper != null and helper.act() == "officer":
		orders.merge(_officer(orders, guesses) if _v.turn > 1 else {Battle.helper(_side): _join()}, true)
	for u in _friends:
		if _v.leaderless(u):
			orders.erase(u.id)
	if papers != null:
		orders[Battle.satcheler(_side)] = papers
	return orders


func _ends(orders: Dictionary, guesses: Array[Dictionary]) -> PackedInt32Array:
	return PackedInt32Array(range(guesses.size()).map(func(i: int) -> int: return _play(orders, guesses[i], i)))


## Plays this plan against what the opponent may do, and says how good the end is. number: which guess that is.
func _play(orders: Dictionary, guess: Dictionary, number: int, haunted: bool = false) -> int:
	var b := _imagined(number)
	if haunted:
		b.units.append(_ghost.copy())
	var all := orders.merged(guess)
	for t in SOON:
		b.resolve(all if t == 0 else {})
		thought += 1
		if b.winner >= 0:
			break
	# The lost enemy counts in every plan, so only what becomes of it may differ.
	return _score(b) + (_ghost.type.worth * (4 + _ghost.strength) / 4 if haunted else 0)


## What a plan is worth besides how it ends in the turns it looks ahead.
func _bonus(what: String, last_plan: String) -> int:
	var hope := HOPE if what.begins_with("Creep") and (_far_creep or what == last_plan) else 0
	return _likes(what) + hope + (PATIENCE if what == last_plan else 0) + (EAGER if what == BAG else 0)


func _weigh(results: PackedInt32Array) -> int:
	var total := 0
	var worst := 1 << 30
	for s in results:
		total += s
		worst = mini(worst, s)
	var fear := int(_leader.get("worst", 1))
	return (total / results.size() * (4 - fear) + worst * fear) / 4


## Tests the best plans against the lost enemy too, which can only make them worse. So plans that are already too far
## behind need no test. Then adds the best one with a rear guard, and with a scout that looks for that enemy.
func _fear_the_lost(drafts: Array, guesses: Array[Dictionary], results: Array[PackedInt32Array], scores: PackedInt32Array, last_plan: String) -> void:
	var number := mini(1, guesses.size() - 1)
	var guess := guesses[number].merged({_ghost.id: _ghost_order})
	var order := range(drafts.size())
	order.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b] or (scores[a] == scores[b] and a < b))
	var best := -(1 << 30)
	var top: int = order[0]
	for i: int in order:
		if scores[i] < best - MARGIN:
			break
		scores[i] += mini(0, _weigh(results[i] + PackedInt32Array([_play(drafts[i][1], guess, number, true)])) - _weigh(results[i]))
		if scores[i] > best:
			best = scores[i]
			top = i
	var base: Array = drafts[top]
	for more: Array in [[GUARD, _rear_guard(base[1]), LOOK if _expects.get("groups", "") == "two" else 0], [SCOUT, _look_for_lost(), LOOK]]:
		if (more[1] as Dictionary).is_empty():
			continue
		var orders: Dictionary = (base[1] as Dictionary).merged(more[1], true)
		var ends := _ends(orders, guesses)
		var liked := _bonus(base[0], last_plan) + int(more[2])
		drafts.append(["%s, %s" % [base[0], more[0]], orders])
		results.append(ends)
		scores.append(liked + mini(_weigh(ends), _weigh(ends + PackedInt32Array([_play(orders, guess, number, true)]))))


## Finds the lost enemy that is worth most, and the place it can have reached from which it does most harm: in the
## back of our troops, or else as close as it can be to what the battle is about.
func _find_ghost() -> void:
	_ghost = null
	if _expects.get("groups", "") == "one" or _v.most_enemies(_side) <= _foes.size():
		return
	var worst: Sighting = null
	var worth := 0
	var ids: Array = _v.lost[_side].keys()
	ids.sort()
	for id: int in ids:
		var s: Sighting = _v.lost[_side][id]
		var w := UnitType.all[s.kind if s.kind >= 0 else UnitType.TANK].worth * s.strength
		if w > worth and s.kind != UnitType.SCOUTS and s.kind != UnitType.MORTAR:
			worth = w
			worst = s
	if worst == null:
		return
	var ghost := Battle._make(Battle.GHOST, 1 - _side, worst.kind if worst.kind >= 0 else UnitType.TANK)
	ghost.strength = worst.strength
	var victim: Unit = null
	var best := -(1 << 30)
	for h in _v.whereabouts(_side, worst):
		var s := -_zone_gap(h)
		var prey: Unit = null
		for u in _friends:
			var d := _v.map.gap(h, u.hex)
			if d > (ghost.type.speed if ghost.type.foot else ghost.type.range_max) or _v.map.in_front(u.hex, u.facing, h) or not _v.map.clear(h, u.hex, _v.smoke):
				continue
			var harm := 100 + u.type.worth * 2 - _zone_gap(h)
			if harm > s:
				s = harm
				prey = u
		if s > best:
			best = s
			ghost.hex = h
			victim = prey
	if best == -(1 << 30):
		return
	ghost.facing = _v.map.toward(ghost.hex, victim.hex if victim != null else _v.zone[0])
	_ghost_order = Order.hold(ghost.facing)
	if victim == null or ghost.type.foot:
		var to := victim.hex if victim != null else _v.zone[0]
		var way := BattleMap.route(_v.map.flood(ghost.hex, ghost.type.foot)[1], to)
		if not way.is_empty():
			_ghost_order = Order.along(way, Order.MOVE if victim == null else Order.ASSAULT)
	_ghost = ghost
	_ghost_from = worst.hex


## One unit looks to where the lost enemy may come from: the closest, and rather one that can stop it.
func _rear_guard(orders: Dictionary) -> Dictionary:
	var fit := [UnitType.ANTI_TANK, UnitType.TANK] if _ghost.type.vehicle else [UnitType.MG, UnitType.RIFLES]
	var best := 1 << 30
	var guard: Unit = null
	for u in _friends:
		if u.broken or u.type.barrage > 0 or u.kind == UnitType.SCOUTS or _sent.has(u.id):
			continue
		var s := _v.map.gap(u.hex, _ghost.hex) + (0 if u.kind in fit else 4)
		if s < best:
			best = s
			guard = u
	if guard == null:
		return {}
	var o: Order = orders.get(guard.id, guard.order)
	var to := _v.map.toward(guard.hex, _ghost.hex)
	return {} if o.type == Order.HOLD and o.facing == to else {guard.id: Order.hold(to)}


## A scout goes to a place from which it sees where the enemy was lost.
func _look_for_lost() -> Dictionary:
	for u in _friends:
		if u.kind != UnitType.SCOUTS or u.broken or u.pinned():
			continue
		var cost: PackedInt32Array = _floods[u.id][0]
		var best := UnitType.all[UnitType.SCOUTS].speed * Battle.BEATS * SOON
		var post := -1
		for h in _v.map.count:
			if cost[h] < best and _v.map.gap(h, _ghost_from) <= LOOK_FROM and _v.map.clear(h, _ghost_from, _v.smoke) and (h == u.hex or _v.unit_at(h) == null):
				best = cost[h]
				post = h
		if post >= 0 and post != _ghost_from:
			return {u.id: _go(u, post, _v.map.toward(post, _ghost_from), false)}
	return {}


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


# --- Planes ---


## The enemy's plane that it hears coming, on the line that would hurt most if everyone goes on as they were, or {}.
## It knows only the edge, so this is a guess.
func _raid() -> Dictionary:
	if _v.engines(_side) == "":
		return {}
	var worst := Flight.worst([_v], _side, _v.engines(_side))
	return worst[0].merged(_v.flights[1 - _side]) if not worst.is_empty() else {}


## The battle at the start of this guess. A careful commander reckons with that plane in more of them.
func _imagined(guess: int) -> Battle:
	var b := _v.copy()
	if guess < int(_leader.get("worst", 1)):
		b.flights[1 - _side] = _plane
	return b


## A plane for next turn, if one of a few lines does enough on top of this plan. total: what the plan scores without.
func _flight(orders: Dictionary, guesses: Array[Dictionary], total: int) -> Order:
	if _foes.is_empty() or _v.grounded(_side) != "":
		return null
	var moments: Array[Battle] = []
	for i in guesses.size():
		var b := _imagined(i)
		b.resolve(orders.merged(guesses[i]))
		thought += 1
		if b.winner >= 0:
			total -= _score(b)
		else:
			moments.append(b)
	var best := (FLIGHT + Command.price("flight") * _point) * guesses.size() - 1
	var found: Order = null
	for line in Flight.worst(moments, 1 - _side).slice(0, LINES):
		var gain := -total
		for m in moments:
			var b := m.copy()
			b.flights[_side] = line
			b.resolve({})
			thought += 1
			gain += _score(b)
		if gain > best:
			best = gain
			found = Order.flight(line.mark, line.dir)
	return found


## Whoever the plane would catch in the open goes to the nearest cover, while the others carry on with the best plan.
## Empty without a plane, and for a commander who goes on regardless.
func _dodge() -> Dictionary:
	if _plane.is_empty() or _likes(SCATTER) < 0:
		return {}
	var struck := Flight.struck(_v.map, _plane.mark, _plane.dir)
	var beat := Flight.beat(_v.map, _plane.mark, _plane.dir)
	_taken = {}
	for u in _friends:
		_taken[u.hex] = true
	var orders := {}
	for u in _friends:
		var at := Flight.places(_v.map, u, 0)[beat - 1]
		if u.broken or u.pinned() or _sent.has(u.id) or _v.map.cover[at] > 0 or not at in struck:
			continue
		var cost: PackedInt32Array = _floods[u.id][0]
		var best := u.type.speed * beat + 1
		var spot := -1
		for h in _v.map.count:
			var s := cost[h] - _v.map.cover[h]
			if s < best and _v.map.cover[h] > 0 and not h in struck and not _taken.has(h) and _foe_on(h) == null:
				best = s
				spot = h
		if spot >= 0:
			_taken[spot] = true
			orders[u.id] = _go(u, spot, _facing_from(spot), false)
	return orders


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
	# Whoever is sure which kind comes first takes the others to follow later.
	var first: String = _expects.get("lead", "")
	var only := first != "" and _foes.any(func(e: Unit) -> bool: return e.type.foot == (first == "infantry"))
	for e in _foes:
		stay[e.id] = e.order if e.order.type == Order.LANE else Order.hold()
		on[e.id] = carry_on(_v, e)
		var way := _come(e) if not only or e.type.foot == (first == "infantry") else PackedInt32Array()
		come[e.id] = Order.along(way) if e.type.barrage == 0 and not way.is_empty() else Order.hold()
	if _v.pool[_side] >= 0:
		_v.suppose(1 - _side, UnitType.TANK)
		come[Battle.buyer(1 - _side)] = Order.buy(PackedInt32Array([UnitType.TANK]))
	if come.is_empty():
		return [stay]
	if not _expected_now():
		return [stay, on]
	return [stay, on, come]


## Could they come now? Whoever is sure that they come early or late doesn't count on it at another time.
func _expected_now() -> bool:
	match _expects.get("pace", ""):
		"early":
			return _v.turn <= _v.last_turn() / 2
		"late":
			return _v.turn > Habits.EARLY
	return true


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
	var targets := _foes.filter(func(e: Unit) -> bool: return e.kind != UnitType.SCOUTS and e.on < 0)
	targets.sort_custom(func(a: Unit, b: Unit) -> bool: return _priority(a) < _priority(b))
	for i in mini(3, targets.size()):
		for swing: int in [1, -1]:
			list.append(["Flank %s %s" % [targets[i].name, "left" if swing > 0 else "right"], _flank_plan(targets[i], swing, false)])
		list.append(["All out on " + targets[i].name, _flank_plan(targets[i], 1, true)])
	for i in mini(2, targets.size()):
		var storm := _storm_plan(targets[i])
		if not storm.is_empty():
			list.append(["Storm " + targets[i].name, storm])
			var onward := _storm_onward(targets[i], storm)
			if not onward.is_empty():
				list.append(["Storm %s and go on" % targets[i].name, onward])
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
	var errands := _errands(works)
	for d: Array in list:
		_keep_way_clear(d[1])
		_soldiers_first(d[1])
		if not d[1].has(Battle.helper(_side)):
			d[1].merge(works, true)
		_add_errands(d[1], errands)
		d[1].merge(_sent, true)
		var guards: Array[Unit] = []
		guards.assign(_sent.keys().map(_v.unit))
		for p in _v.places.size():
			if _v.owners[p] == _side:
				_keep_garrison(d[1], _v.places[p], guards)
		_keep_post(d[1])
	if list[0][0] == "Hold":
		var idle := _lay_lanes(list[0][1], true)
		if not idle.is_empty():
			list[0][1] = idle
		var lanes := _lay_lanes(list[0][1], false)
		if not lanes.is_empty():
			list.append(["Hold", lanes])
	return list


## The unit that he prepared for what his file says stays where it is ready, unless it storms.
func _keep_post(orders: Dictionary) -> void:
	var post: Dictionary = _v.data.get("post", {}) if _side == 1 else {}
	if post.is_empty() or _v.turn > int(post.until):
		return
	for u in _friends:
		if u.name == post.name and not u.broken and not _sent.has(u.id) and (orders.get(u.id, u.order) as Order).type != Order.ASSAULT:
			var h := _v.map.at(int(post.hex[0]), int(post.hex[1]))
			orders[u.id] = _go(u, h, _facing_from(h), true)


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


## Rifles and engineers with a long way to go climb on a tank beside them, if that takes them closer this turn. They
## get off before it comes in front of a known enemy. Gives only the orders that change.
func _ride(orders: Dictionary) -> Dictionary:
	var rides := {}
	for tank in _friends:
		var o: Order = orders.get(tank.id, tank.order)
		if not tank.type.vehicle or not o.moves() or o.type == Order.ASSAULT or o.path.is_empty():
			continue
		var places := _v.ahead(tank, o, true)
		var best := RIDE_GAIN - 1
		var who: Unit = null
		var ride: Order = null
		for u in _friends:
			var way: Order = orders.get(u.id)
			if not u.rides() or _sent.has(u.id) or _v.map.gap(u.hex, tank.hex) != 1 or way == null or not way.moves() or way.path.is_empty() or way.type == Order.ASSAULT:
				continue
			var to := way.path[-1]
			var walked := _v.map.gap(_v.ahead(u, way, false)[-1], to)
			for beat in range(2, Battle.BEATS + 1):
				if _danger[places[beat - 1]] > 0 or _zone_gap(places[beat - 1]) < RIDE_SHORT:
					break
				var gain := walked - maxi(0, _v.map.gap(places[beat - 1], to) - 1)
				if gain > best:
					best = gain
					who = u
					ride = Order.ride(tank.id, beat, to)
		if who != null and not rides.has(who.id) and _v.problem(who, ride, orders) == "":
			rides[who.id] = ride
	return rides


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


## Machine guns that learned it and stay in this plan swing round on the beat that an enemy comes into range outside
## their front, if none is in it. guess: what the enemy does.
func _swing(orders: Dictionary, guess: Dictionary) -> Dictionary:
	var guns := _friends.filter(func(u: Unit) -> bool: return u.can(Skill.SWING) and not u.broken and u.on < 0 and not _sent.has(u.id) and (orders.get(u.id, u.order) as Order).type in [Order.HOLD, Order.AMBUSH])
	var found := {}
	if guns.is_empty() or _foes.is_empty():
		return found
	var b := _v.copy()
	b.after_beat = func() -> void:
		for gun: Unit in guns:
			var u := b.unit(gun.id)
			var near := b.units.filter(func(e: Unit) -> bool: return e.alive and not e.broken and e.side != _side and b.map.gap(e.hex, u.hex) <= u.type.range_max)
			if found.has(u.id) or not u.alive or u.broken or near.is_empty() or near.any(func(e: Unit) -> bool: return b.map.in_front(u.hex, u.facing, e.hex)):
				continue
			found[u.id] = Order.swing(b.map.toward(u.hex, near[0].hex), b.beat)
	b.resolve(orders.merged(guess))
	b.after_beat = Callable()
	thought += 1
	return found


## Tanks that still have their smoke pots, and stay in front of an enemy that can hurt them.
func _hide_in_smoke(orders: Dictionary) -> Dictionary:
	for u in _friends:
		if not u.can(Skill.SMOKE_POTS) or u.smoked or u.broken or _sent.has(u.id) or (not u.pinned() and (orders.get(u.id, u.order) as Order).moves()):
			continue
		if _foes.any(func(e: Unit) -> bool: return e.type.hard > u.type.armour and not e.broken and _v.map.gap(e.hex, u.hex) <= e.type.range_max and _v.map.clear(e.hex, u.hex, _v.smoke)):
			return {u.id: Order.pots()}
	return {}


## Scouts that learned it, stay where they are and are out of sight make noise, away from the others and close enough
## to be heard.
func _make_noise(orders: Dictionary) -> Dictionary:
	var watched := PackedByteArray()
	for u in _friends:
		if not u.can(Skill.NOISE) or u.broken or (orders.get(u.id, u.order) as Order).type != Order.HOLD:
			continue
		if watched.is_empty():
			watched = _v.in_sight(1 - _side)
		var alone := _friends.all(func(f: Unit) -> bool: return f == u or _v.map.gap(f.hex, u.hex) > DECOY)
		if alone and watched[u.hex] == 0 and _foes.any(func(e: Unit) -> bool: return _v.map.gap(e.hex, u.hex) <= _v.conditions.hearing):
			return {u.id: Order.noise(2, (orders.get(u.id, u.order) as Order).facing)}
	return {}


# --- Stopped halfway ---


## New orders for one or two units after something unexpected happened on these hexes, or none when going on is about
## as good. Near units can turn to it, fall back or go for it, and mortars can shell it.
func stop(view: Battle, side: int, near: PackedInt32Array, leader: Dictionary = {}) -> Dictionary:
	_take_in(view, side, leader)
	var gap := func(h: int) -> int: return Array(near).map(func(n: int) -> int: return _v.map.gap(h, n)).min()
	var able := _friends.filter(func(u: Unit) -> bool: return not u.broken and not u.pinned() and not _v.leaderless(u))
	able.sort_custom(func(a: Unit, b: Unit) -> bool: return gap.call(a.hex) * 10000 + a.id < gap.call(b.hex) * 10000 + b.id)
	var target: Unit = null
	for e in _foes:
		if target == null or gap.call(e.hex) < gap.call(target.hex):
			target = e
	var attack := _flank_plan(target, 1, true) if target != null else {}
	var tries: Array[Dictionary] = []
	for u: Unit in able.slice(0, NEAREST):
		if u.type.barrage > 0:
			continue
		if u.walking():
			tries.append({u.id: Order.hold(_facing_from(u.hex))})
		var back := _way_out(u)
		if not back.is_empty():
			tries.append({u.id: Order.along(back, Order.FALL_BACK)})
		if attack.has(u.id):
			tries.append({u.id: attack[u.id]})
	for u: Unit in able:
		if u.type.barrage > 0 and not u.fired and attack.has(u.id):
			tries.append({u.id: attack[u.id]})
	var guesses := _guesses().slice(0, 2)
	_plane = _raid()
	var now := _outlook({}, guesses)
	var best := {}
	var most := now
	for again in Battle.REDIRECTED:
		var first := best
		for t in tries:
			if first.has(t.keys()[0]):
				continue
			var both := first.merged(t)
			var score := _outlook(both, guesses)
			if score > most:
				most = score
				best = both
		if best == first:
			break
	return best if most >= now + WORTH else {}


## What comes of going on with these new orders, at the end of the next turn.
func _outlook(orders: Dictionary, guesses: Array[Dictionary]) -> int:
	var results := PackedInt32Array()
	for i in guesses.size():
		var b := _imagined(i)
		for e in _foes:
			b.give(b.unit(e.id), guesses[i][e.id])
		b.redirect(orders)
		b.play(Battle.BEATS)
		if b.winner < 0:
			b.resolve({})
		thought += 1
		results.append(_score(b))
	return _weigh(results)


## The way to the nearest hex this unit can reach soon that is out of the fire of known enemies, or empty.
func _way_out(u: Unit) -> PackedInt32Array:
	if _danger[u.hex] == 0:
		return PackedInt32Array()
	var cost: PackedInt32Array = _floods[u.id][0]
	var best := u.type.speed * Battle.BEATS
	var to := -1
	for h in _v.map.count:
		if _danger[h] == 0 and cost[h] - _v.map.cover[h] < best and _v.unit_at(h) == null:
			best = cost[h] - _v.map.cover[h]
			to = h
	return BattleMap.route(_floods[u.id][1], to) if to >= 0 else PackedInt32Array()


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
			elif _v.trenches.has(h):
				s += 8  # As good as cover.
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
			if u.can(Skill.WAIT_FOR_STEEL) and _foes.any(func(e: Unit) -> bool: return e.type.vehicle):
				orders[u.id] = Order.wait_for_steel(u.type.range_max, o.facing)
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


## The same storm by raiders or breakers, but early enough to walk on this turn to a hex that is closer to what this side is after.
## Empty when others storm, or when there is no such hex.
func _storm_onward(target: Unit, storm: Dictionary) -> Dictionary:
	for id: int in storm:
		var u := _v.unit(id)
		var o: Order = storm[id]
		if o.type != Order.ASSAULT or not (u.can(Skill.FOLLOW) or (u.can(Skill.ROLL_ON) and target.type.foot and not _v.map.kinds[target.hex] in ["f", "v"])):
			continue
		var best := _zone_gap(target.hex)
		var to := -1
		for h in _v.map.near.slice(target.hex * 6, target.hex * 6 + 6):
			if h >= 0 and _zone_gap(h) < best and _v.map.step_cost(target.hex, h, u.type.foot) > 0 and _v.unit_at(h) == null:
				best = _zone_gap(h)
				to = h
		if to < 0:
			return {}
		var beats := ceili(float(_v.map.step_cost(target.hex, to, u.type.foot)) / u.type.speed)
		return storm.merged({id: Order.along(o.path + PackedInt32Array([to]), Order.ASSAULT, maxi(1, o.start - beats))}, true)
	return {}


## One foot unit storms a steady enemy from behind, within a few turns. It keeps out of sight as far as it can, and
## starts so late that nobody sees it when the last turn begins. Empty when nobody can.
func _creep() -> Dictionary:
	var watched := _v.in_sight(1 - _side)
	var least := CREEP_TURNS + 1
	var who: Unit = null
	var target: Unit = null
	var how: Order = null
	var targets := _foes.filter(func(e: Unit) -> bool: return e.fired and not e.pinned() and not e.broken and e.kind != UnitType.SCOUTS)
	targets.sort_custom(func(a: Unit, b: Unit) -> bool: return _priority(a) < _priority(b))
	for e: Unit in targets.slice(0, CREEP_TARGETS):
		var extra := PackedInt32Array()
		extra.resize(_v.map.count)
		for h in _v.map.count:
			extra[h] = watched[h] * SNEAK + (FRONTAL if _v.map.gap(h, e.hex) == 1 and _v.map.in_front(e.hex, e.facing, h) else 0)
		# From the target back to everyone at once.
		var flood := _v.map.flood(e.hex, true, extra)
		var able := _friends.filter(func(u: Unit) -> bool: return u.type.foot and u.type.barrage == 0 and not u.broken and not u.pinned() and not _sent.has(u.id) and flood[0][u.hex] < FRONTAL)
		able.sort_custom(func(a: Unit, b: Unit) -> bool: return flood[0][a.hex] < flood[0][b.hex])
		for u: Unit in able:
			var way := PackedInt32Array()
			var h: int = flood[1][u.hex]
			while h >= 0:
				way.append(h)
				h = flood[1][h]
			var when := _sneak(u, way, watched)
			if when.x > 0 and when.x < least:
				least = when.x
				who = u
				target = e
				how = Order.along(way, Order.ASSAULT, when.y).manning(e.type.gun)
	if who == null:
		return {}
	_target = target
	_far_creep = least > SOON
	return {who.id: how}


## In how many turns this unit can storm along this way without being noticed, and the beat to start on. Zero when it can't.
func _sneak(u: Unit, way: PackedInt32Array, watched: PackedByteArray) -> Vector2i:
	var turn := u.type.speed * Battle.BEATS
	var costs := PackedInt32Array([0])
	for h in way:
		costs.append(costs[-1] + _v.map.foot_cost[h])
	# A friend that is seen close by puts them on their guard too.
	var alert := func(h: int) -> bool: return watched[h] == 1 or _friends.any(func(f: Unit) -> bool: return f != u and watched[f.hex] == 1 and _v.map.gap(f.hex, h) <= Battle.WARY)
	if costs[-1] <= turn and not alert.call(u.hex):
		return Vector2i(1, 1)
	for turns in range(2, CREEP_TURNS + 1):
		for start in range(1, Battle.BEATS + 1):
			var done := costs.bsearch((Battle.BEATS * (turns - 1) + 1 - start) * u.type.speed, false) - 1
			if done < 1 or done >= way.size() or costs[-1] - costs[done] > turn:
				continue
			var h := way[done - 1]
			if not alert.call(h) and (watched[u.hex] == 0 or _v.map.gap(h, u.hex) > Battle.WARY):
				return Vector2i(turns, start)
	return Vector2i.ZERO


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


## The specialist's unit goes to the bank.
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


## On turn 1 the specialist joins the foot unit that is closest to an enemy or else to what the battle is about.
func _join() -> Order:
	var s := _v.specialists[_side]
	var best := 1 << 30
	for u in _friends:
		var near: int = _foes.reduce(func(n: int, e: Unit) -> int: return mini(n, _v.map.gap(u.hex, e.hex)), 99)
		var rank := near * 100 + _zone_gap(u.hex)
		if u.type.foot and u.type.barrage == 0 and rank < best:
			best = rank
			s.unit = u.id
	return Order.specialist(s.who, s.unit)


func _worth_of(orders: Dictionary, guesses: Array[Dictionary]) -> int:
	return Array(_ends(orders, guesses)).reduce(func(sum: int, s: int) -> int: return sum + s, 0)


## Sends the specialist's unit to the back of an enemy that it can reach in two turns without another one seeing it there,
## if that doesn't cost the plan more than it is worth. Empty for nothing.
func _officer(orders: Dictionary, guesses: Array[Dictionary]) -> Dictionary:
	var s := _v.specialists[_side]
	var u := _v.unit(s.unit)
	if s.used or u == null or u.broken or u.pinned() or u.on >= 0 or _sent.has(u.id):
		return {}
	var tries: Array[Array] = []
	for e in _foes:
		if not e.type.foot or e.broken or e.on >= 0:
			continue
		for h in _v.map.near.slice(e.hex * 6, e.hex * 6 + 6):
			if h < 0 or _v.map.in_front(e.hex, e.facing, h) or _floods[u.id][0][h] > u.type.speed * Battle.BEATS * SOON or (h != u.hex and _v.unit_at(h) != null):
				continue
			var there := u.copy()
			there.hex = h
			if not _foes.any(func(f: Unit) -> bool: return f != e and _v.can_see(f, there)):
				tries.append([_floods[u.id][0][h], h, e.hex, _v.map.toward(h, e.hex)])
	if tries.is_empty():
		return {}
	tries.sort()
	var most := _worth_of(orders, guesses) - OFFICER * guesses.size()
	var best := {}
	for t: Array in tries.slice(0, OFFICERS):
		var more := {u.id: _go(u, t[1], t[3], false)}
		if t[0] <= u.type.speed * Battle.BEATS and s.problem(_v, t[2]) == "":
			more[Battle.helper(_side)] = Order.specialist(s.who, s.unit, t[2])
		var worth := _worth_of(orders.merged(more, true), guesses)
		if worth >= most:
			most = worth
			best = more
	return best


## Sends a unit to the place in papers that this side found and believes: the one that can be near it first, of those
## that no known enemy is close to and that don't guard a place alone.
func _reserve() -> Dictionary:
	if not Satchel.believed(_v, _side):
		return {}
	var s: Satchel = _v.finds[_side]
	var near := func(h: int) -> bool: return Satchel._gap(_v, h, s.place) <= Satchel.CLOSE
	var best := (s.found + Satchel.LASTS - _v.turn + 1) * Battle.BEATS
	var who: Unit = null
	var spot := -1
	for u in _friends:
		if u.broken or u.pinned() or u.type.barrage > 0 or u.kind == UnitType.SCOUTS or u.id in s.there:
			continue
		if near.call(u.hex):
			return {u.id: Order.hold(_facing_from(u.hex))}
		if _foes.any(func(e: Unit) -> bool: return not e.broken and _v.map.gap(e.hex, u.hex) <= CONTACT) or _guards_alone(u):
			continue
		var cost: PackedInt32Array = _floods[u.id][0]
		for h in _v.map.count:
			var time := cost[h] / u.type.speed
			if time < best and near.call(h) and _v.unit_at(h) == null:
				best = time
				who = u
				spot = h
	return {who.id: _go(who, spot, -1, false)} if who != null else {}


func _guards_alone(u: Unit) -> bool:
	return _v.places.any(func(p: PackedInt32Array) -> bool:
		return u.hex in p and not _friends.any(func(f: Unit) -> bool: return f != u and not f.broken and f.hex in p))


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


## What this commander does about survivors that it knows of, of either side. "fetch": the unit that can be there first
## goes to them, like to a cache. "wait": it lies in ambush right next to them. "leave": nothing.
func _go_to_survivors(busy: Dictionary) -> Dictionary:
	var orders := {}
	var way: String = _leader.get("survivors", "fetch")
	if way == "leave":
		return orders
	var hexes := {}
	for id: int in _v.wounded:
		hexes[_v.wounded[id].hex] = maxi(hexes.get(_v.wounded[id].hex, 0), _v.wounded[id].until)
	for h: int in hexes:
		var most := mini(MEN_WAY, (hexes[h] - _v.turn + 1) * Battle.BEATS)
		var best := BattleMap.FAR
		var who: Unit = null
		var spot := -1
		var time := 0
		for to: int in [h] if way == "fetch" else Array(_v.map.near.slice(h * 6, h * 6 + 6)):
			if to < 0 or _foe_on(to) != null:
				continue
			for u in _friends:
				var beats: int = _floods[u.id][0][to] / u.type.speed
				var cost := beats - (0 if way == "fetch" else _v.map.cover[to] * 2)
				if u.type.barrage == 0 and not u.broken and (u.hex == to or not u.pinned()) and not busy.has(u.id) and not orders.has(u.id) and beats <= most and cost < best:
					best = cost
					time = beats
					who = u
					spot = to
		if who == null:
			continue
		if way == "wait":
			var face := _v.map.toward(spot, h)
			orders[who.id] = _go(who, spot, face, false) if who.hex != spot or who.fired else Order.ambush(mini(2, who.type.range_max), face)
		elif not _foes.any(func(e: Unit) -> bool: return not e.broken and _v.map.gap(e.hex, h) * 6 / e.type.speed < time):
			orders[who.id] = _go(who, spot, -1, false)
	return orders


## Machine guns that learned it take over from a pinned friend next to them.
func _relieve(busy: Dictionary) -> Dictionary:
	var orders := {}
	for u in _friends:
		if not u.can(Skill.RELIEVE) or u.broken or u.pinned() or u.on >= 0 or busy.has(u.id):
			continue
		for f in _friends:
			if f.pinned() and f.on < 0 and _v.map.gap(u.hex, f.hex) == 1 and _v.problem(u, Order.relieve(f.hex)) == "":
				orders[u.id] = Order.relieve(f.hex)
				break
	return orders


## What units do on the side in every plan: man empty guns, relieve friends and go to survivors.
func _errands(busy: Dictionary) -> Dictionary:
	var orders := _man_guns(busy)
	orders.merge(_relieve(busy.merged(orders)))
	orders.merge(_go_to_survivors(busy.merged(orders)))
	return orders


## Whoever storms an enemy in this plan does that first.
func _add_errands(orders: Dictionary, errands: Dictionary) -> void:
	for id: int in errands:
		if (orders.get(id, _v.unit(id).order) as Order).type != Order.ASSAULT:
			orders[id] = errands[id]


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
		if e.hex == h and e.on < 0:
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
	else:
		s = (b.command[_side] - _v.command[_side]) * _point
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
