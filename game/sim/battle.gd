class_name Battle
extends RefCounted
## A battle and its rules. Give both sides' orders to resolve(), and it plays the turn.
##
## Everything is in whole numbers and in a fixed order, so the same orders always give the same turn.

const BEATS := 6
const FRONT_CAP := 11  ## Fire from the front can pin, but not break, unless the unit is cut off.
const RECOVERY := 4
const ASSAULT_LOSS := 4
const AMBUSH_BONUS := 2
const MEMORY := 3  ## Turns before an old contact is forgotten.
const MOST_UNITS := 10  ## Per side on the map at once.
const MOST_WAITING := 2  ## Units per side that can wait for a signal at once.
const JOLT := 6  ## Suppression for whoever rides on a tank that is hit.
const STOP := 3  ## The beat after which a side can stop the turn and give new orders.
const REDIRECTED := 2  ## Units that get new orders then.
const GUN_TURNS := 3  ## After this many more turns an empty gun is junk.
const LIE_TURNS := 2  ## Survivors are lost after this many more turns.
const PICKED_UP := 2  ## The strength that a unit gets from survivors of its own side.
const TOLD := 2  ## Enemies that survivors of the other side give away.
const TRENCH_TURNS := 1  ## A trench that is left stays of use for this many more turns.
const GUESSED := -9  ## The id of a unit that the enemy may call in.
const GHOST := -10  ## The id of a lost enemy, where the AI fears it could be.
const WARY := 3  ## No surprise from this close to a contact.
const PRIZE := 300  ## Plus the side: the id of the unit that the prize of the telegram brings.

var map: BattleMap
var data: Dictionary
var conditions: Conditions = Conditions.all[0]
var commander: Dictionary = {}  ## Who leads the enemy, from data/commanders.json.
var bridges := PackedInt32Array()  ## Built during the battle.
var places: Array[PackedInt32Array] = []  ## The hexes of each location that is fought over.
var owners := PackedInt32Array()  ## Who holds each place: the last side to stand there alone.
var exits := PackedInt32Array()  ## Where units of the attacker leave the map, in a battle about that instead of places.
var out: int = 0  ## How many have left that way. Both sides know this number.
var zone := PackedInt32Array()  ## The hexes that the battle is about: all places together, or the exits.
var doors: Array[PackedInt32Array] = [[], []]  ## Per side: its entry areas and exits, which are a way home like its edge.
var units: Array[Unit] = []
var coming: Array[Dictionary] = []  ## Units on their way: {side, turn, from, area, units}. Never changed, only replaced.
var pool := PackedInt32Array([-1, -1])  ## Supplies per side. -1 without supplies, and for the enemy's in a view.
var caches := PackedInt32Array()  ## The hexes with supplies for whoever comes first. In a view, as that side last saw them.
var cache_seen: Array[Dictionary] = [{}, {}]  ## Per side: hex to the turn it last saw the cache there.
var guns: Dictionary = {}  ## Hex to the empty gun there: {kind, facing, side that left it, until: the last turn it is of use}. In a view, as that side last saw them.
var gun_seen: Array[Dictionary] = [{}, {}]  ## Per side: hex to the gun it last saw there, with "seen": on which turn.
var wounded: Dictionary = {}  ## Id of a unit that is lost to where its survivors lie: {hex, side, kind, name, until}.
var wounded_seen: Array[Dictionary] = [{}, {}]  ## Per side: the same as far as it knows, with "seen". The enemy's only while in sight.
var trenches: Dictionary = {}  ## Hex to {side, until}: what units that learned it left there when they were dug in. In a view, only its own.
var talkers: Array[Dictionary] = [{}, {}]  ## Per side: id of an enemy that it stormed and took men of, to the turn of that.
var _covering := PackedInt32Array()  ## The ids of the units that fire on this beat although they fall back.
var _prisoners: Array[Array] = []  ## This turn: [the side that has them, where they were taken].
var _ids: Array[PackedInt32Array] = [[], []]  ## Per side in a supply battle: the ids for its next units. Never changed, only replaced.
var flights: Array[Dictionary] = [{}, {}]  ## Per side: its plane that comes this turn, {edge, mark, dir}. In a view the enemy's has only the edge.
var booked: Array[Dictionary] = [{}, {}]  ## Per side: the plane asked for this turn, until the end of it. Only that side knows.
var _saw_strike := PackedByteArray([0, 0])  ## Per side: it saw the enemy's plane strike this turn. A view has it only for its own side.
var command := PackedInt32Array([0, 0])  ## Command points left per side, for everything special. In a view -1 for the enemy, whose number is a secret.
var _lights := PackedInt32Array()  ## The ids of the units that fired a signal on this beat.
var _stood: Dictionary = {}  ## Unit id to its hex when this turn began. In a view, of an enemy only where it was known.
var _knew: Array[Dictionary] = [{}, {}]  ## Per side: the contacts it had when this turn began, unit id to hex.
var prize: int = -1  ## Which of the objectives in the telegram is real. -1 until the telegram comes, and without one.
var prize_side: int = -1  ## Who got it. Both sides know, like who holds a place.
var _sealed: int = -1  ## The same as prize, but before the telegram. Only in the battle itself, never in a view.
var reports := PackedInt32Array([0, 0])  ## Per side the last turn on which the radio post reports the enemies that move.
var leaver: int = -1  ## The side that broke off the battle. It can't win any more.
var to_save: int = 0  ## How many of its units still have to get out over its own edge.
var withdrawn: bool = false  ## The battle is over, and the loser got them out: more than a defeat.
var turn: int = 1
var owner: int:  ## Who has what the battle is about: the attacker with all the places it needs, else the defender.
	get:
		return attacker() if owners.count(attacker()) >= need() else 1 - attacker()
var held: int = 0  ## Turns in a row the attacker has stood alone in as many places as it needs.
var winner: int = -1
var viewer: int = -1  ## The side whose view this is, -1 for the battle itself.
var charge: Charge  ## Under a bridge, on maps that have one. Else null.
var specialists: Array[Specialist] = [null, null]  ## Per side. Null without one.
var fords := PackedInt32Array([-1, -1])  ## Per side the river hex that its foot units can cross this turn.
var officers := PackedInt32Array([-1, -1])  ## Per side the id of the enemy whose officer it is after this turn.
var satchels: Array[Satchel] = [null, null]  ## The last papers that each side wrote. A view has only its own, without what became of them.
var finds: Array[Satchel] = [null, null]  ## Per side: the last papers of the other side that it found. A view has only its own.
var trust := PackedInt32Array([0, 0])  ## Per side, 0 to 4: how readily it believes papers. In a view, only its own.
var smoke: Dictionary = {}  ## Hex to the last turn there is smoke on it. Both sides see it.
var known: Array[Dictionary] = [{}, {}]  ## Per side: unit id to Sighting.
var lost: Array[Dictionary] = [{}, {}]  ## Per side: unit id to the last Sighting of an enemy that is no longer a contact. Never changed after that.
var fallen := PackedInt32Array([0, 0])  ## Per side: how many enemies it saw destroyed or fleeing the field.
var watching: bool = true  ## Whether to keep track of what the sides know.
var events: Array[Dictionary] = []
var beat: int = 0
var after_beat: Callable  ## Called after every beat, for the playback.
var _unnoticed := {}  ## The ids of the units that storm this turn, and that the other side knew nothing of at its start.
var _on: PackedInt32Array  ## Index of the unit on each hex, -1 if empty.


## The ids of all battles, in the order of the menu.
static func all() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/battles.json"))


static func load_data(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % id))


## The conditions this map can have, as ids.
static func choices(scenario: Dictionary) -> Array:
	return scenario.get("conditions", Conditions.all.map(func(c: Conditions) -> String: return c.id))


## The seed decides everything that differs between battles on a map: the hundreds the conditions, the rest
## the starting positions and the enemy commander. A scenario can fix the commander itself, and give a unit in
## `player`, `enemy` or `reinforcements` its own name and strength: [type, column, row, name, strength] or
## [type, name, strength]. A unit of the campaign also has its number of battles and its path there: see Skill.
static func create(scenario: Dictionary, seed_value: int) -> Battle:
	var b := Battle.new()
	b.data = scenario
	var weather := choices(scenario)
	b.conditions = Conditions.named(weather[posmod(seed_value / 100, weather.size())])
	b.map = BattleMap.new(scenario.rows, b.conditions)
	var leaders: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
	b.commander = leaders[posmod(int(scenario.get("commander", seed_value / 3)), leaders.size())]
	b.trust[1] = int(b.commander.trust)
	b.mark_places()
	b.command.fill(Command.start(b.last_turn()))
	for side in 2:
		var number := {}
		var setups: Array = scenario.player if side == 0 else scenario.enemy
		for e: Array in setups[posmod(seed_value, setups.size())]:
			var u := b.add(side, UnitType.index(e[0]), b.map.at(int(e[1]), int(e[2])), 0 if side == 0 else 3)
			u.dug_in = side == 1 and scenario.get("enemy_waits", false)
			_number(u, number)
			_enrol(u, e.slice(3))
			if side == 1 and scenario.has("post") and u.name == scenario.post.name:
				u.dug_in = u.type.foot and not b.conditions.no_digging
		var ids := 100 * (side + 1)  # Apart from the others, so they don't tell how many units the enemy has.
		for r: Dictionary in scenario.get("reinforcements", []):
			if int(r.side) != side:
				continue
			var group := {"side": side, "turn": int(r.turn), "from": r.from, "area": PackedInt32Array(), "units": [] as Array[Unit]}
			for a: Array in r.area:
				group.area.append(b.map.at(int(a[0]), int(a[1])))
			for e: Variant in r.units[posmod(seed_value, (r.units as Array).size())]:
				var entry: Array = e if e is Array else [e]
				var u := _make(ids, side, UnitType.index(entry[0]))
				_number(u, number)
				_enrol(u, entry.slice(1))
				group.units.append(u)
				ids += 1
			b.coming.append(group)
	if scenario.has("supplies"):
		b._stock(seed_value)
	elif scenario.get("shuffled", false):
		b._shuffle_ids(seed_value)
	if scenario.has("telegram"):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + 5000  # Not the dice of the codewords.
		b._sealed = rng.randi_range(0, (scenario.telegram.prizes as Array).size() - 1)
	for side in 2:
		var who := Specialist.choices(scenario, side, b.conditions)
		if not who.is_empty():
			b.specialists[side] = Specialist.new()
			b.specialists[side].who = who[0 if side == 0 else posmod(seed_value, who.size())]
			b.specialists[side].unit = b.units[b.units.find_custom(func(u: Unit) -> bool: return u.side == side and u.type.foot)].id
	b.coming.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.turn * 2 + x.side < y.turn * 2 + y.side)
	b.look()
	return b


## Gives a unit from outside this battle its own [name, strength], and perhaps [battles, path].
static func _enrol(u: Unit, own: Array) -> void:
	if not own.is_empty():
		u.name = own[0]
		u.strength = int(own[1])
	if own.size() > 2:
		u.skills = Skill.learned(int(own[2]), own[3])


## Names a unit after how many of its type this side has had. number: type to that count.
static func _number(u: Unit, number: Dictionary) -> void:
	var n: int = number.get(u.kind, 0) + 1
	number[u.kind] = n
	_name(u, n)


static func _name(u: Unit, n: int) -> void:
	var end := "th" if n % 100 in [11, 12, 13] else ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10] as String
	u.name = "%d%s %s" % [n, end, u.type.name]


## Gives both sides their supplies, and shows both the caches.
func _stock(seed_value: int) -> void:
	pool.fill(int(data.supplies.start))
	for c: Array in data.supplies.caches:
		caches.append(map.at(int(c[0]), int(c[1])))
	for side in 2:
		for h in caches:
			cache_seen[side][h] = turn
	_shuffle_ids(seed_value)


## Puts the ids and numbers of units in an order that follows from the seed, so they don't tell the enemy how many
## there are.
func _shuffle_ids(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for side in 2:
		var ids := PackedInt32Array(range(1000 * (side + 1), 1000 * (side + 1) + 99))
		for i in range(ids.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var id := ids[i]
			ids[i] = ids[j]
			ids[j] = id
		_ids[side] = ids
	for u in units:
		_enlist(u)


func _enlist(u: Unit) -> void:
	u.id = _ids[u.side][0]
	_ids[u.side] = _ids[u.side].slice(1)
	_name(u, u.id % 1000 + 1)


## Marks the places and exits from the data on the map. The defender holds all places at first.
func mark_places() -> void:
	for p: Dictionary in data.places:
		var hexes := PackedInt32Array()
		for z: Array in p.hexes:
			hexes.append(map.at(int(z[0]), int(z[1])))
		places.append(hexes)
		owners.append(1 - attacker())
		zone.append_array(hexes)
	for e: Array in data.get("exits", []):
		exits.append(map.at(int(e[0]), int(e[1])))
	zone.append_array(exits)
	if data.has("charge"):
		charge = Charge.new()
		for c: Array in data.charge:
			charge.bridges.append(map.at(int(c[1]), int(c[2])))
		charge.hex = charge.bridges[0]
	doors[attacker()].append_array(exits)
	for r: Dictionary in data.get("reinforcements", []):
		for a: Array in r.area:
			doors[int(r.side)].append(map.at(int(a[0]), int(a[1])))
	if data.has("supplies"):
		for side in 2:
			doors[side].append_array(entry(side).area)


func add(side: int, kind: int, hex: int, facing: int) -> Unit:
	var u := _make(units.size(), side, kind)
	u.hex = hex
	u.facing = facing
	units.append(u)
	return u


static func _make(id: int, side: int, kind: int) -> Unit:
	var u := Unit.new()
	u.id = id
	u.side = side
	u.kind = kind
	u.type = UnitType.all[kind]
	u.name = u.type.name
	return u


func copy() -> Battle:
	var b := Battle.new()
	b.map = map
	b.data = data
	b.conditions = conditions
	b.bridges = bridges.duplicate()
	b.places = places
	b.owners = owners.duplicate()
	b.exits = exits
	b.out = out
	b.zone = zone
	b.doors = doors
	b.coming = coming
	b.pool = pool.duplicate()
	b.caches = caches.duplicate()
	b.cache_seen = [cache_seen[0].duplicate(), cache_seen[1].duplicate()]
	b.guns = guns.duplicate()
	b.gun_seen = [gun_seen[0].duplicate(), gun_seen[1].duplicate()]
	b.wounded = wounded.duplicate()
	b.wounded_seen = [wounded_seen[0].duplicate(), wounded_seen[1].duplicate()]
	b.trenches = trenches.duplicate()
	b.talkers = [talkers[0].duplicate(), talkers[1].duplicate()]
	b._prisoners = _prisoners.duplicate()
	b._ids = _ids.duplicate()
	b.flights = flights.duplicate()
	b.booked = booked.duplicate()
	b._saw_strike = _saw_strike.duplicate()
	b.command = command.duplicate()
	b.beat = beat
	b._stood = _stood
	b._knew = _knew.duplicate()
	b._unnoticed = _unnoticed.duplicate()
	_copy_course(b)
	b._sealed = _sealed
	b.withdrawn = withdrawn
	b.turn = turn
	b.held = held
	b.viewer = viewer
	b.winner = winner
	b.charge = charge.copy() if charge != null else null
	for side in 2:
		b.specialists[side] = specialists[side].copy() if specialists[side] != null else null
	b.fords = fords.duplicate()
	b.officers = officers.duplicate()
	b.satchels.assign(satchels.map(func(s: Satchel) -> Satchel: return s.copy() if s != null else null))
	b.finds.assign(finds.map(func(s: Satchel) -> Satchel: return s.copy() if s != null else null))
	b.trust = trust.duplicate()
	b.smoke = smoke.duplicate()
	b.lost = [lost[0].duplicate(), lost[1].duplicate()]
	b.fallen = fallen.duplicate()
	b.watching = watching
	for u in units:
		b.units.append(u.copy())
	if watching:
		for side in 2:
			for id: int in known[side]:
				b.known[side][id] = (known[side][id] as Sighting).copy()
	return b


## What both sides know of the telegram and of breaking off.
func _copy_course(b: Battle) -> void:
	b.prize = prize
	b.prize_side = prize_side
	b.reports = reports.duplicate()
	b.leaver = leaver
	b.to_save = to_save


func unit(id: int) -> Unit:
	for u in units:
		if u.id == id:
			return u
	return null


## Who is on this hex. Whoever rides on a tank there doesn't count: see rider().
func unit_at(hex: int, side: int = -1) -> Unit:
	for u in units:
		if u.alive and u.on < 0 and u.hex == hex and (side < 0 or u.side == side):
			return u
	return null


func attacker() -> int:
	return int(data.get("attacker", 0))


## How many places the attacker needs, or how many units it must get out.
func need() -> int:
	return int(data.get("need", places.size()))


func place_name(p: int) -> String:
	return data.places[p].name


## The side that is alone in this place with units that aren't broken, or -1. Those who can't take a place only count
## for the side that has it.
func alone_in(p: int) -> int:
	var holds := [false, false]
	var takes := owners[p]
	for u in units:
		if u.alive and not u.broken and u.hex in places[p]:
			holds[u.side] = true
			if u.type.takes:
				takes = u.side
	if holds[1 - owners[p]] and takes == owners[p]:
		return -1
	return -1 if holds[0] == holds[1] else (0 if holds[0] else 1)


func last_turn() -> int:
	return int(data.get("turns", 8))


## Does the attacker win by holding what it needs for some turns, before the last turn?
func can_win_early() -> bool:
	return data.get("immediate", true)


## How many turns in a row the attacker must hold what it needs.
func hold_turns() -> int:
	return int(data.get("hold_turns", 1))


## Can the attacker still hold what it needs long enough, if it has that at the end of this turn?
func in_time() -> bool:
	return not can_win_early() or turn + hold_turns() - held - 1 <= last_turn()


# --- Orders ---


## Why this unit can't carry out this order, or "" when it can. orders: what the others are told this turn.
func problem(u: Unit, o: Order, orders: Dictionary = {}) -> String:
	if not u.alive:
		return "This unit is gone"
	if u.broken:
		return "Broken units do not listen to orders"
	if leaderless(u):
		return "Its officer is gone, so it can't get a new order this turn"
	if stopped() and orders.size() >= REDIRECTED and not orders.has(u.id):
		return "Only two units can get new orders now"
	if o.start < 1 or (o.start > BEATS) != o.waits():
		return "There is no such beat"
	if u.on >= 0 and (o.type != Order.RIDE or o.who != u.on):
		return "They are on a tank, and have to get off first"
	if stopped() and u.rode >= 0 and u.on < 0:
		return "They rode on a tank, and do nothing else this turn"
	if o.type == Order.RIDE and u.on < 0:
		return _ride_problem(u, o, orders)
	if o.type == Order.BARRAGE and o.who >= 0 and (unit(o.who) == null or unit(o.who).side == u.side):
		return "Scouts can only guide shells onto an enemy"
	if o.shells():
		if u.type.barrage == 0:
			return "Only mortars can do that"
		if stopped() and u.fired:
			return "These mortars have fired this turn already"
		if o.target < 0 or o.target >= map.count:
			return "There is no such place"
		var d := map.gap(u.hex, o.target)
		if d < u.type.min_range or d > u.type.range_max:
			return "Out of range"
	if o.type == Order.LANE:
		var no := FireLane.problem(map, u, o)
		if no != "":
			return no
	if o.type == Order.AMBUSH and u.type.barrage > 0:
		return "Mortars can't set an ambush"
	if o.steel and (o.type != Order.AMBUSH or not u.can(Skill.WAIT_FOR_STEEL)):
		return "Only tanks that learned it can wait for vehicles"
	if o.type == Order.NOISE and not u.can(Skill.NOISE):
		return "Only scouts that learned it can make noise"
	if o.type == Order.POTS:
		if not u.can(Skill.SMOKE_POTS):
			return "Only tanks that learned it have smoke pots"
		if u.smoked:
			return "These tanks have used their smoke pots"
	if o.type == Order.BRIDGE:
		if not u.type.builds:
			return "Only engineers can do that"
		if stopped():
			return "A bridge takes a whole turn"
		if o.target < 0 or o.target >= map.count or map.gap(u.hex, o.target) != 1 or not map.kinds[o.target] in ["~", "w"]:
			return "A bridge needs a river right next to this unit"
	if o.type == Order.SWING:
		if not u.can(Skill.SWING):
			return "Only machine guns that learned it can swing round"
		if o.facing < 0 or o.facing > 5:
			return "Choose a side to turn to"
	if o.type == Order.RELIEVE:
		var no := _relieve_problem(u, o)
		if no != "":
			return no
	if o.type == Order.MAN:
		if not u.type.mans:
			return "Only rifles, engineers or a crew without a gun can do that"
		if not guns.has(u.hex):
			return "There is no empty gun here"
		if stopped():
			return "Manning a gun takes a whole turn"
	if o.moves():
		var from := u.hex
		for h in o.path:
			if h < 0 or h >= map.count or map.gap(from, h) != 1 or (_cost(u, from, h) == 0 and not (u.type.foot and h == ford(u.side, orders))):
				return "There is no way through"
			from = h
	return _signal_problem(u, o, orders) if o.waits() else ""


## Can this side pay for a signal? In a stopped turn the new orders are paid first.
func can_signal(side: int) -> bool:
	return command[side] >= Command.price("signal") + (Command.price("stopwatch") if stopped() else 0)


func _signal_problem(u: Unit, o: Order, orders: Dictionary) -> String:
	var s := unit(o.signaller)
	if not o.moves() and not o.shells():
		return "Only a move or shells can wait for a signal"
	if s == null or s == u or s.side != u.side or not s.alive:
		return "Another of your units has to give the signal"
	if s.broken:
		return "A broken unit gives no signal"
	if not can_signal(u.side):
		return "You don't have the command points for a signal"
	var others: Array[Order] = []
	for x in units:
		var theirs: Order = orders.get(x.id, x.order)
		if x != u and x.alive and x.side == u.side and theirs.waits():
			others.append(theirs)
	if others.size() >= MOST_WAITING:
		return "%d units wait for a signal already" % MOST_WAITING
	return ""


func _relieve_problem(u: Unit, o: Order) -> String:
	if not u.can(Skill.RELIEVE):
		return "Only machine guns that learned it can relieve others"
	var f := unit_at(o.path[0], u.side) if o.path.size() == 1 else null
	if f == null or map.gap(u.hex, f.hex) != 1:
		return "Only a friend right next to them can swap places"
	if not _can_be_relieved(f) or map.step_cost(f.hex, u.hex, f.type.foot) == 0:
		return "Tanks, scouts and broken units can't be relieved"
	return ""


func _can_be_relieved(f: Unit) -> bool:
	return f.type.foot and not f.broken


func _ride_problem(u: Unit, o: Order, orders: Dictionary) -> String:
	var tank := unit(o.who)
	if not u.rides():
		return "Only rifles and engineers can ride on a tank"
	if tank == null or not tank.alive or tank.side != u.side or not tank.type.vehicle or map.gap(u.hex, tank.hex) != 1:
		return "Only a tank of yours right next to them can take them"
	if stopped():
		return "They can only climb on at the start of a turn"
	if tank.broken or tank.pinned():
		return "That tank can't go anywhere this turn"
	if u.pinned():
		return "Pinned units can't climb on a tank"
	if o.start == 1:
		return "They need beat 1 to climb on"
	for x in units:
		var theirs: Order = orders.get(x.id, x.order)
		if x != u and x.alive and (x.on == tank.id or (theirs.type == Order.RIDE and theirs.who == tank.id)):
			return "A tank takes one unit, and that one is full"
	return ""


func give(u: Unit, o: Order) -> void:
	if problem(u, o) != "":
		return
	o = timely(o)
	var same_way := u.walking() and o.moves() and not o.path.is_empty() and o.path[0] == u.order.path[u.step]
	if not same_way:
		u.points = 0
	# The same ambush again, perhaps with another target, doesn't get its first volley back.
	u.sprung = u.sprung and o.type == Order.AMBUSH and u.order.type == Order.AMBUSH and o.reach == u.order.reach and o.steel == u.order.steel and o.facing == u.order.facing
	u.order = o
	u.aim = o.aim
	u.step = 0
	if o.facing >= 0 and not o.moves() and o.type != Order.SWING:
		u.facing = o.facing
	elif o.shells() and o.target != u.hex:
		u.facing = map.toward(u.hex, o.target)


## Is the turn stopped after beat 3, so that units can get new orders?
func stopped() -> bool:
	return beat == STOP


## The same order, but never on a beat that has passed. One that waits for a signal keeps waiting.
func timely(o: Order) -> Order:
	return o.on_beat(STOP + 1) if stopped() and o.start <= STOP else o


## New orders halfway the turn, for at most two units of each side: unit id to Order. That side pays for its stopwatch,
## and the other side hears the radio of the first one, wherever it is.
func redirect(orders: Dictionary) -> void:
	var count := [0, 0]
	for id: int in orders:
		var u := unit(id)
		if u == null or command[u.side] < Command.price("stopwatch") or count[u.side] == REDIRECTED or problem(u, orders[id]) != "":
			continue
		count[u.side] += 1
		if count[u.side] == 1:
			_lights.append(u.id)
			_say("radio", {"unit": u.id, "side": u.side, "hex": u.hex})
		give(u, orders[id])
		_unnoticed.erase(id)  # Nobody storms by surprise on orders that came by radio.
		u.arrived = false
	for side in 2:
		if count[side] > 0:
			command[side] -= Command.price("stopwatch")
	if watching and count != [0, 0]:
		look()


# --- Supplies ---


## The key in a turn's orders under which this side calls in units.
static func buyer(side: int) -> int:
	return -1 - side


## Where the units that this side calls in, or gets from a depot, arrive: {from, area}.
func entry(side: int) -> Dictionary:
	var e: Dictionary = data["supplies" if data.has("supplies") else "telegram"].entries[side]
	return {"from": e.from, "area": PackedInt32Array(e.area.map(func(a: Array) -> int: return map.at(int(a[0]), int(a[1]))))}


## Why this side can't call in these kinds of units together, or "" when it can.
func buy_problem(side: int, kinds: PackedInt32Array) -> String:
	var sum := 0
	for kind in kinds:
		if kind < 0 or kind >= UnitType.all.size() or UnitType.all[kind].cost == 0:
			return "You can't call in this unit"
		sum += UnitType.all[kind].cost
	return "Not enough supplies" if sum > pool[side] else ""


## In a view: the enemy could call in one unit of this kind. A guess, because a view never says what the enemy has.
func suppose(side: int, kind: int) -> void:
	pool[side] = UnitType.all[kind].cost
	_ids[side] = PackedInt32Array([GUESSED])


## Pays for new units and puts them on their way. They arrive at the end of this turn.
func _buy(side: int, o: Order) -> void:
	if o == null or o.path.is_empty() or buy_problem(side, o.path) != "":
		return
	var group := entry(side)
	group.merge({"side": side, "turn": turn + 1, "units": [] as Array[Unit], "secret": true})
	for kind in o.path:
		var u := _make(0, side, kind)
		_enlist(u)
		pool[side] -= u.type.cost
		group.units.append(u)
	coming = coming.duplicate()
	coming.append(group)


## A cache goes to the first unit on its hex that isn't broken.
func _collect() -> void:
	for h in caches.duplicate():
		var u := unit_at(h)
		if u == null or u.broken:
			continue
		caches.remove_at(caches.find(h))
		cache_seen[u.side].erase(h)
		if pool[u.side] >= 0:
			pool[u.side] += int(data.supplies.cache)
		_say("cache", {"unit": u.id, "hex": h})


# --- Planes ---


## The key in a turn's orders under which this side asks for a plane.
static func flyer(side: int) -> int:
	return -11 - side


## Why no plane of this side can come next turn, or "" when one can.
func grounded(side: int) -> String:
	if stopped():
		return "A plane has to be asked for before the turn"
	if data.get("enemy_waits", false):
		return "There are no planes in this battle"
	if command[side] < Command.price("flight"):
		return "You don't have the command points for a plane"
	if turn >= last_turn():
		return "It would come after the last turn"
	return "" if conditions.flies(turn + 1) else "No plane flies in rain, in fog or at night"


## The edge from which this side still expects an enemy plane this turn, or "".
func engines(side: int) -> String:
	return "" if flights[1 - side].is_empty() or _saw_strike[side] == 1 else flights[1 - side].edge


## The plane that this order brings next turn, or {}. It is paid for when it comes, so a stopped turn tells nobody.
func _book(side: int, o: Order) -> Dictionary:
	if o == null or o.type != Order.FLIGHT or grounded(side) != "" or o.target < 0 or o.target >= map.count or o.facing < 0 or o.facing > 5:
		return {}
	return {"edge": Flight.edge(map, o.target, o.facing), "mark": o.target, "dir": o.facing}


## Moves the planes of this turn along, and adds their strikes to the hits of this beat.
func _fly(hits: Array) -> void:
	for side in 2:
		var f := flights[side]
		if not f.has("mark"):
			continue
		if watching:
			var pace := Flight.speed(map)
			var part := Flight.way(map, f.mark, f.dir).slice((beat - 1) * pace, beat * pace + 1)
			if not part.is_empty():
				_say("flight", {"side": side, "hexes": part, "dir": f.dir})
		if beat != Flight.beat(map, f.mark, f.dir):
			continue
		var hexes := Flight.struck(map, f.mark, f.dir)
		_say("strike", {"side": side, "hexes": hexes})
		if watching:
			var sight := in_sight(1 - side)
			_saw_strike[1 - side] = int(Array(hexes).any(func(h: int) -> bool: return sight[h] == 1))
		for h in hexes:
			guns.erase(h)
		for e in units:
			if e.alive and e.on < 0 and e.hex in hexes:
				hits.append([e, maxi(0, (Flight.HARD if e.type.vehicle else Flight.SOFT) - _shelter(e)), Flight.PRESS, false])


# --- The telegram ---


func prize_hex(i: int) -> int:
	var at: Array = data.telegram.prizes[i].hex
	return map.at(int(at[0]), int(at[1]))


## The hex of the real side objective, while nobody has it yet. -1 before the telegram, and without one.
func prize_open() -> int:
	return prize_hex(prize) if prize >= 0 and prize_side < 0 else -1


## At the end of a turn the prize goes to the unit on its hex, unless that is broken.
func _claim() -> void:
	var h := prize_open()
	var u := unit_at(h) if h >= 0 else null
	if u == null or u.broken:
		return
	var p: Dictionary = data.telegram.prizes[prize]
	prize_side = u.side
	_say("prize", {"unit": u.id, "side": u.side, "hex": h})
	if p.has("turns"):
		reports[u.side] = turn + int(p.turns)
		return
	var new := _make(PRIZE + u.side, u.side, UnitType.index(p.unit))
	new.strength = int(p.get("strength", Unit.MAX_STRENGTH))
	var number := 1
	for x: Unit in units + coming.reduce(func(all: Array, g: Dictionary) -> Array: return all + g.units, []):
		number += int(x.side == u.side and x.kind == new.kind)
	_name(new, number)
	var there := {"from": "the " + p.name, "area": PackedInt32Array(Array(map.near.slice(h * 6, h * 6 + 6)).filter(func(n: int) -> bool: return n >= 0 and map.step_cost(h, n, new.type.foot) > 0))}
	if p.kind == "depot":
		there = entry(u.side)
	coming = coming.duplicate()
	coming.append(there.merged({"side": u.side, "turn": turn + 1, "units": [new] as Array[Unit]}))


# --- Breaking off ---


## The key in a turn's orders under which this side breaks off the battle.
static func quitter(side: int) -> int:
	return -5 - side


## The first turn on which a side can break off.
func halfway() -> int:
	return last_turn() / 2 + 1


## Half of the units that this side has now.
func half(side: int) -> int:
	return (units.filter(func(u: Unit) -> bool: return u.alive and u.side == side).size() + 1) / 2


func _break_off(side: int, o: Order) -> void:
	if o != null and o.type == Order.BREAK_OFF and leaver < 0 and turn >= halfway():
		leaver = side
		to_save = half(side)


## The end for the side that broke off: enough units are out, or that can't happen any more.
func _end_retreat() -> void:
	var left := units.filter(func(u: Unit) -> bool: return u.alive and u.side == leaver).size()
	if to_save <= 0 or turn >= last_turn() or (left < to_save and viewer != 1 - leaver):
		winner = 1 - leaver
		withdrawn = to_save <= 0


# --- The charge ---


## The key in a turn's orders under which this side chooses the bridge for its charge, and sets the clock.
static func fuser(side: int) -> int:
	return -3 - side


func _set_charge(o: Order) -> void:
	if o != null and charge.problem(o, turn) == "":
		charge.hex = o.target
		charge.clock = o.start


## Blows up the bridge when it is time. Returns the hits, to count at the same moment as the fire of this beat.
func _blast() -> Array:
	var hits: Array = []
	if charge == null or charge.clock != beat:
		return hits
	for u in units:
		if u.alive and u.hex == charge.hex:
			hits.append([u, Charge.LOSS, Unit.BROKEN, false])
		elif u.alive and u.on < 0 and map.gap(u.hex, charge.hex) == 1:
			hits.append([u, 0, Charge.SHOCK, false])
	map = map.with_wreck(charge.hex)
	guns.erase(charge.hex)
	charge.wreck = charge.hex
	charge.live = false
	charge.clock = 0
	_say("blast", {"hex": charge.hex, "to": charge.hex})
	return hits


## The attacker's soldiers look under every bridge next to them, and pull out a charge that they have found.
func _search() -> void:
	if charge == null or not charge.live:
		return
	var busy := false
	for u in units:
		if not u.alive or u.broken or u.on >= 0 or u.side != attacker() or not u.type.foot:
			continue
		for h in charge.bridges:
			if map.gap(u.hex, h) <= 1 and not h in charge.searched:
				charge.searched.append(h)
				if h == charge.hex:
					_say("found", {"unit": u.id, "hex": h})
		busy = busy or (u.hex == charge.hex and not u.pinned())
	charge.pulling = charge.pulling + 1 if busy else 0
	if charge.pulling >= Charge.PULL:
		charge.live = false
		charge.clock = 0
		_say("pulled", {"hex": charge.hex})


## What this side knows of the charge. b: its view of the battle.
func _charge_for(side: int, b: Battle) -> Charge:
	var c := charge.copy()
	if side == attacker():
		c.clock = 0
		if charge.live and not charge.hex in charge.searched:
			c.hex = -1
	else:
		c.searched = PackedInt32Array()
		var u := b.unit_at(charge.hex, attacker())
		if u == null or not u.fired:
			c.pulling = 0
	return c


# --- The satchel ---


## The key in a turn's orders under which this side writes its papers.
static func satcheler(side: int) -> int:
	return -13 - side


# --- Empty guns ---


## A crew that breaks, is driven off or is lost leaves its gun where it stands. Whoever is left goes on without it.
func _leave_gun(u: Unit) -> void:
	if not u.type.gun:
		return
	guns[u.hex] = {"kind": u.kind, "facing": u.facing, "side": u.side, "until": turn + GUN_TURNS}
	gun_seen[u.side][u.hex] = guns[u.hex].merged({"seen": turn})
	_say("gun_left", {"unit": u.id, "hex": u.hex, "kind": u.kind})
	if u.alive:
		_become(u, UnitType.CREW)


func _become(u: Unit, kind: int) -> void:
	u.kind = kind
	u.type = UnitType.all[kind]


## At the end of a turn. Pinned men need a turn longer.
func _man(u: Unit) -> void:
	if guns.has(u.hex):
		if u.pinned():
			return
		var gun: Dictionary = guns[u.hex]
		_become(u, gun.kind)
		guns.erase(u.hex)
		_say("manned", {"unit": u.id, "hex": u.hex, "kind": gun.kind, "from": gun.side})
	u.order = Order.hold()


# --- Specialists ---


## The key in a turn's orders for the specialist of this side.
static func helper(side: int) -> int:
	return -15 - side


## The hex for which these orders ask an act of this kind from this side, or -1.
func _act_on(side: int, orders: Dictionary, act: String) -> int:
	var o: Order = orders.get(helper(side))
	if o == null or o.target < 0 or specialists[side] == null:
		return -1
	var s := specialists[side].after(self, side, o)
	return o.target if s.act() == act and s.problem(self, o.target) == "" else -1


## The ford that these orders give this side, or -1.
func ford(side: int, orders: Dictionary) -> int:
	return _act_on(side, orders, "ford")


func _use_specialist(side: int, orders: Dictionary) -> void:
	fords[side] = ford(side, orders)
	var e := unit_at(_act_on(side, orders, "officer"), 1 - side)
	officers[side] = e.id if e != null else -1
	if specialists[side] == null:
		return
	specialists[side] = specialists[side].after(self, side, orders.get(helper(side)))
	specialists[side].used = specialists[side].used or fords[side] >= 0
	if fords[side] >= 0:
		_say("ford", {"side": side, "hex": fords[side]})


## The movement points this unit needs for the next hex, or 0 when it can't go there.
func _cost(u: Unit, from: int, to: int) -> int:
	return Specialist.FORD_COST if u.type.foot and to == fords[u.side] else map.step_cost(from, to, u.type.foot)


## Did this unit lose its officer at the end of last turn?
func leaderless(u: Unit) -> bool:
	return specialists[1 - u.side] != null and specialists[1 - u.side].victim == u.id


## At the end of a turn, for both sides at the same moment. When it can't be done, it can be tried again later.
func _take_officers() -> void:
	var taken := {}
	for side in 2:
		var s := specialists[side]
		if s == null:
			continue
		s.victim = -1
		if officers[side] >= 0 and s.reaches(self, unit(officers[side])):
			taken[side] = unit(officers[side])
	for side: int in taken:
		var s := specialists[side]
		s.victim = taken[side].id
		s.used = true
		s.noticed = true
		s.shown = _is_seen(unit(s.unit))
		_say("officer", {"unit": s.victim, "side": side, "hex": taken[side].hex})
	officers.fill(-1)


## Whoever sees the ford knows that he did it, and also with which unit if that is in sight.
func _notice(side: int) -> void:
	var s := specialists[1 - side]
	if s == null or fords[1 - side] < 0:
		return
	s.noticed = s.noticed or _looks_at(side, fords[1 - side])
	s.shown = s.shown or (s.noticed and known[side].has(s.unit) and known[side][s.unit].seen)


# --- Survivors ---


## The survivors of a unit that is lost stay where it stood. One that was cut off falls into enemy hands at once.
func _leave_survivors(u: Unit, seen: bool) -> void:
	if u.cut > 0:
		if seen:
			_prisoners.append([1 - u.side, u.hex])
		_say("captured", {"unit": u.id, "hex": u.hex, "side": u.side, "seen": seen})
		return
	wounded[u.id] = {"hex": u.hex, "side": u.side, "kind": u.kind, "name": u.name, "until": turn + LIE_TURNS}
	wounded_seen[u.side][u.id] = wounded[u.id].merged({"seen": turn})


## At the end of a turn. Its own men make a unit stronger, and the enemy's talk.
func _pick_up(u: Unit) -> void:
	if u.broken or u.pinned() or u.on >= 0:
		return
	for id: int in wounded.keys():
		var men: Dictionary = wounded[id]
		if men.hex != u.hex:
			continue
		wounded.erase(id)
		var gain := 0
		if men.side == u.side:
			gain = mini(PICKED_UP, Unit.MAX_STRENGTH - u.strength)
			u.strength += gain
			var gone := unit(id)
			if gone != null:
				gone.saved = true
		else:
			_prisoners.append([u.side, u.hex])
		_say("picked_up", {"unit": u.id, "hex": u.hex, "lost": id, "from": men.side, "gain": gain})


## Prisoners give away where the nearest enemies are that this side has no trace of, but not what they are.
func _talk(side: int, hex: int) -> void:
	var hidden := units.filter(func(e: Unit) -> bool: return e.side != side and e.alive and e.on < 0 and not known[side].has(e.id))
	hidden.sort_custom(func(a: Unit, b: Unit) -> bool: return map.gap(a.hex, hex) * 10000 + a.id < map.gap(b.hex, hex) * 10000 + b.id)
	for e: Unit in hidden.slice(0, TOLD):
		var s := Sighting.new()
		s.id = e.id
		s.hex = e.hex
		s.turn = turn
		s.told = true
		s.prisoners = true
		known[side][e.id] = s
		lost[side].erase(e.id)


# --- A turn ---


## Plays one turn. orders is unit id to Order; units without one carry on with what they were doing. again: the new
## orders halfway, if any.
func resolve(orders: Dictionary, again: Dictionary = {}) -> void:
	begin(orders)
	play(STOP)
	redirect(again)
	play(BEATS)


## Gives the orders for a turn, but doesn't play it yet.
func begin(orders: Dictionary) -> void:
	events.clear()
	_prisoners.clear()
	beat = 0
	for side in 2:
		_buy(side, orders.get(buyer(side)))
		_break_off(side, orders.get(quitter(side)))
	for side in 2:
		_use_specialist(side, orders)
	_saw_strike = PackedByteArray([0, 0])
	booked = [_book(0, orders.get(flyer(0))), _book(1, orders.get(flyer(1)))]
	var noticed := [_contacts(0), _contacts(1)] if _storms(orders) else []
	if charge != null:
		_set_charge(orders.get(fuser(1 - attacker())))
	_stood = {}
	_knew = [{}, {}]
	for side in 2:
		for id: int in known[side]:
			_knew[side][id] = (known[side][id] as Sighting).hex
	for u in units:
		if not u.alive:
			continue
		if orders.has(u.id):
			give(u, orders[u.id])
		u.fired = false
		u.arrived = false
		u.stopped = false
		u.heading = -1
		u.rode = u.on
		_stood[u.id] = u.hex
	for side in 2:
		Satchel.write(self, side, orders.get(satcheler(side)))
	_find_unnoticed(noticed)


## Plays on, up to and including this beat. The last one ends the turn.
func play(until: int) -> void:
	for b in range(beat + 1, until + 1):
		beat = b
		_use_skills()
		_move()
		_roar()
		_slip_away()
		if b % 2 == 0:
			_volley(_stood)
		else:
			_land_shells(_blast())
		_search()
		Satchel.search(self)
		_signal(_stood)
		if watching:
			look()
		if after_beat.is_valid():
			after_beat.call()
	if until == BEATS:
		_finish(_stood)
		_pay_planes()


## A plane asked for this turn is paid now that it comes, or it stays away when signals and new orders took the points.
func _pay_planes() -> void:
	for side in 2:
		if booked[side].is_empty():
			continue
		if command[side] < Command.price("flight"):
			booked[side] = {}
			_say("no_plane", {"side": side})
		else:
			command[side] -= Command.price("flight")
	flights = booked
	booked = [{}, {}]


## At the start of a beat: guns swing round, tanks light their smoke pots, and whoever fires on the way gets ready.
func _use_skills() -> void:
	_covering.clear()
	for u in units:
		if u.skills.is_empty() or not u.alive or u.broken:
			continue
		if u.order.type == Order.SWING and beat >= u.order.start:
			u.facing = u.order.facing
			u.order = Order.hold()
		elif u.order.type == Order.FALL_BACK and beat == BEATS and u.can(Skill.LAST_OUT):
			_covering.append(u.id)
		elif u.order.type == Order.POTS and beat >= u.order.start:
			smoke[u.hex] = turn + 1
			u.smoked = true
			u.order = Order.hold()
			_say("smoke", {"unit": u.id, "from": u.hex, "to": u.hex})
		elif u.can(Skill.ON_THE_MOVE) and not u.fired and u.walking() and u.order.type in [Order.MOVE, Order.ASSAULT, Order.FALL_BACK]:
			_covering.append(u.id)


## Scouts that make noise count as an engine that came to this hex on this beat, in every way (ADR-006).
func _roar() -> void:
	for u in units:
		if u.alive and u.order.type == Order.NOISE and beat >= u.order.start:
			u.order = Order.hold()
			u.moved = true
			_say("move", {"unit": u.id, "from": u.hex, "to": u.hex})


## Scouts that stood still this turn go 2 hexes back, from the next beat, when an enemy that they see comes within 2.
func _slip_away() -> void:
	if beat == BEATS:
		return
	for u in units:
		if not u.can(Skill.SLIP_AWAY) or not u.alive or u.broken or u.pinned() or u.on >= 0 or u.heading >= 0 or u.walking():
			continue
		for e in units:
			if e.side != u.side and e.alive and e.moved and e.on < 0 and not e.broken and map.gap(u.hex, e.hex) <= 2 and can_see(u, e):
				var way := _way_back(u, e.hex)
				if not way.is_empty():
					u.order = Order.along(way, Order.MOVE, beat + 1)
					u.step = 0
					u.points = 0
				break


## Two free hexes that lead furthest from this place, and then closest to home. Empty if there are none.
func _way_back(u: Unit, from: int) -> PackedInt32Array:
	var home := map.home[u.side * 2 + (1 if u.type.foot else 0)]
	var best := map.gap(u.hex, from) * 1000
	var way := PackedInt32Array()
	for a in map.near.slice(u.hex * 6, u.hex * 6 + 6):
		if a < 0 or map.step_cost(u.hex, a, u.type.foot) == 0 or _on[a] >= 0:
			continue
		for b in map.near.slice(a * 6, a * 6 + 6):
			if b < 0 or map.step_cost(a, b, u.type.foot) == 0 or _on[b] >= 0:
				continue
			var s := map.gap(b, from) * 1000 - mini(home[b], 999)
			if s > best:
				best = s
				way = PackedInt32Array([a, b])
	return way


## Will a foot unit storm this turn? Only then does it matter who has noticed whom.
func _storms(orders: Dictionary) -> bool:
	return units.any(func(u: Unit) -> bool: return u.alive and u.type.foot and (orders.get(u.id, u.order) as Order).type == Order.ASSAULT)


## The hexes where this side has a contact of any age. A view only knows that of its own side. Of the other
## side it knows what the enemies in the view can see and hear now.
func _contacts(side: int) -> PackedInt32Array:
	var hexes := PackedInt32Array()
	if viewer < 0:
		for id: int in known[side]:
			hexes.append((known[side][id] as Sighting).hex)
		return hexes
	for e in units:
		if e.side == side or not e.alive or e.id == GHOST:
			continue
		if side == viewer or units.any(func(u: Unit) -> bool: return u.side == side and u.alive and (can_see(u, e) or _hears(u, e))):
			hexes.append(e.hex)
	return hexes


func _find_unnoticed(noticed: Array) -> void:
	_unnoticed = {}
	if noticed.is_empty():
		return
	for u in units:
		if u.alive and u.type.foot and u.order.type == Order.ASSAULT and not Array(noticed[1 - u.side]).any(func(h: int) -> bool: return map.gap(h, u.hex) <= WARY):
			_unnoticed[u.id] = true


## After beats 1 to 5: whoever sees what a friend waits for fires a signal, and the friend starts on the next beat.
func _signal(stood: Dictionary) -> void:
	_lights.clear()
	if beat == BEATS:
		return
	var up: Array[Order] = []
	for u in units:
		var o := u.order
		if not u.alive or not o.waits():
			continue
		if not up.any(o.waits_like):
			var s := unit(o.signaller)
			if command[u.side] < Command.price("signal") or not _gives_signal(s, o, stood):
				continue
			command[u.side] -= Command.price("signal")
			up.append(o)
			_lights.append(s.id)
			_say("signal", {"unit": s.id, "side": s.side, "hex": s.hex})
		u.order = o.on_beat(beat + 1)
		_say("starts", {"unit": u.id})


## Does this unit now see or do what the order waits for?
func _gives_signal(s: Unit, o: Order, stood: Dictionary) -> bool:
	if s == null or not s.alive or s.broken:
		return false
	match o.signal_for:
		Order.ARRIVED:
			return s.arrived
		Order.PINNED:
			var e := unit(o.signal_at)
			return e != null and e.alive and (e.pinned() or e.broken) and can_see(s, e)
	return units.any(func(e: Unit) -> bool:
		return e.side != s.side and e.alive and map.gap(e.hex, o.signal_at) <= 1 and map.gap(stood[e.id], o.signal_at) > 1 and can_see(s, e))


func _say(what: String, more: Dictionary) -> void:
	if watching:
		more.t = what
		more.beat = beat
		events.append(more)


func _move() -> void:
	if beat == 1:
		for u in units:
			if u.alive and u.on < 0 and u.order.type == Order.RIDE:
				u.on = u.order.who
				u.rode = u.on
				_carry(u, unit(u.on).hex)
	_on = PackedInt32Array()
	_on.resize(map.count)
	_on.fill(-1)
	for i in units.size():
		var u := units[i]
		if u.on < 0 or not u.alive:
			u.moved = false
		if u.alive and u.on < 0:
			_on[u.hex] = i
			if u.broken:
				u.points += u.type.speed
			elif not u.pinned() and u.walking() and _may_go(u):
				u.points += _pace(u)
	for again in 2:
		var went := _step()
		_collect()
		if not went:
			break
	if _get_off():
		_collect()


func _pace(u: Unit) -> int:
	if u.order.type == Order.FALL_BACK:
		return maxi(1, u.type.speed - 1)
	return u.type.speed + (1 if u.order.type == Order.RUSH else 0)


## Moves every unit that has the points for its next hex, all at the same moment.
func _step() -> bool:
	var goal := {}  # Unit index to hex.
	for i in units.size():
		var u := units[i]
		if not u.alive or u.on >= 0:
			continue
		var to := -1
		if u.broken:
			to = _fall_back(u)
			if to == -2:
				if u.points >= 6:
					_on[u.hex] = -1
					_fall(u, "left", _is_seen(u))
				continue
		elif u.walking() and not u.pinned() and _may_go(u):
			to = u.order.path[u.step]
		if to < 0:
			u.points = 0 if u.broken else u.points
			continue
		var cost := _cost(u, u.hex, to)
		if cost == 0:  # The bridge or the ford is gone.
			_stop(u)
			continue
		if u.points >= cost:
			u.points = mini(u.points, cost + u.type.speed)
			goal[i] = to
	if goal.is_empty():
		return false
	# Enemies who want the same free hex, or each other's, both stop.
	var stopped := {}
	for i: int in goal:
		for j: int in goal:
			if i < j and units[i].side != units[j].side:
				var swap: bool = goal[i] == units[j].hex and goal[j] == units[i].hex
				var free: bool = _on[goal[i]] < 0 or goal.has(_on[goal[i]])
				if (goal[i] == goal[j] and free) or swap:
					stopped[i] = true
					stopped[j] = true
	for i: int in stopped:
		goal.erase(i)
		_stop(units[i])
	# Of friends who want the same hex, the first goes and the others wait.
	var claimed := {}
	for i: int in goal.keys():
		var claim: int = goal[i] * 2 + units[i].side
		if claimed.has(claim):
			goal.erase(i)
		else:
			claimed[claim] = i
	# Nobody enters a hex whose unit stays. Repeat, because each unit that waits can hold up another.
	var assaults: Array[int] = []
	var reliefs: Array[int] = []
	var changed := true
	while changed:
		changed = false
		for i: int in goal.keys():
			var j := _on[goal[i]]
			if j < 0 or goal.has(j):
				continue
			goal.erase(i)
			changed = true
			if units[j].side != units[i].side:
				if units[i].order.type == Order.ASSAULT and not units[i].broken:
					assaults.append(i)
				else:
					_stop(units[i])
			elif units[i].order.type == Order.RELIEVE and _can_be_relieved(units[j]):
				reliefs.append(i)
			else:
				_say("blocked", {"unit": units[i].id, "by": units[j].id})
	for i: int in goal:
		_on[units[i].hex] = -1
	for i: int in goal:
		_enter(i, goal[i])
	reliefs.sort()
	for i in reliefs:
		_relieve(i)
	assaults.sort()
	for i in assaults:
		_assault(i)
	return true


## Swaps places with a friend that stays where it is, pinned or not. Each takes over the trench of the other, and the
## gun also the front.
func _relieve(i: int) -> void:
	var u := units[i]
	var to := u.order.path[u.step]
	var j := _on[to]
	if j < 0 or units[j].side != u.side or units[j].moved or u.moved:
		return
	var f := units[j]
	var from := u.hex
	var dug := [u.dug_in, f.dug_in]
	var front := f.facing
	_enter(i, to)
	u.dug_in = dug[1]
	u.facing = front
	f.order = Order.hold()
	f.step = 0
	f.points = 0
	f.hex = from
	f.heading = map.toward(to, from)
	f.moved = true
	f.dug_in = dug[0]
	_on[from] = j
	_say("move", {"unit": f.id, "from": to, "to": from})


func _enter(i: int, to: int) -> void:
	var u := units[i]
	var from := u.hex
	u.points -= _cost(u, from, to)
	u.heading = map.toward(from, to)
	if u.broken or u.order.type != Order.FALL_BACK:
		u.facing = u.heading
	u.hex = to
	u.moved = true
	if u.dug_in and u.can(Skill.TRENCH):
		trenches[from] = {"side": u.side, "until": turn + TRENCH_TURNS}
	u.dug_in = not u.broken and u.type.foot and trenches.has(to) and trenches[to].side == u.side
	if trenches.has(to) and trenches[to].side != u.side:
		trenches.erase(to)
	_on[to] = i
	_say("move", {"unit": u.id, "from": from, "to": to})
	var load := rider(u)
	if load != null:
		_carry(load, to)
	if u.broken:
		return
	u.step += 1
	if not u.walking():
		u.arrived = true
		var mans: bool = u.order.mans and u.type.mans and guns.has(to) and guns[to].until == turn + GUN_TURNS
		_stop(u)
		if mans:
			u.order = Order.man()


## Ends a unit's move. It turns to its chosen target if that is in range, else to the nearest enemy that its side
## sees and that it can see itself from here.
func _stop(u: Unit) -> void:
	u.stopped = not u.arrived
	u.order = Order.hold()
	u.step = 0
	u.points = 0
	var best := BattleMap.FAR
	var face := u.facing
	for e in units:
		if not e.alive or e.side == u.side:
			continue
		var d := map.gap(u.hex, e.hex)
		if e.id == u.aim and d <= u.type.range_max:
			d = -1
		if d < best and _could_see(u, e) and units.any(func(f: Unit) -> bool: return f.side == u.side and f.alive and can_see(f, e)):
			best = d
			face = map.toward(u.hex, e.hex)
	u.facing = face


## The next hex on the way back for a broken unit. Sideways if it must, but not back to where it came from. -1: nowhere to go, -2: off the map.
func _fall_back(u: Unit) -> int:
	if map.edge(u.side, u.hex):
		return -2
	var home := map.home[u.side * 2 + (1 if u.type.foot else 0)]
	var best := home[u.hex] + 1
	var to := -1
	for d in 6:
		var h := map.near[u.hex * 6 + d]
		if h >= 0 and home[h] == home[u.hex] and u.heading >= 0 and d == (u.heading + 3) % 6:
			continue
		if h >= 0 and _on[h] < 0 and home[h] < best and map.step_cost(u.hex, h, u.type.foot) > 0:
			best = home[h]
			to = h
	return to


func _assault(i: int) -> void:
	var u := units[i]
	if not u.alive or not u.walking():
		return
	var to := u.order.path[u.step]
	var j := _on[to]
	if j < 0:
		_on[u.hex] = -1
		_enter(i, to)
		return
	var e := units[j]
	if e.side == u.side:
		return
	var dir := map.toward(u.hex, to)
	var behind := u.type.foot and not map.in_front(to, e.facing, u.hex)
	var surprise := behind and not u.fired and _unnoticed.has(u.id) and not e.pinned() and not e.broken
	u.facing = dir
	u.fired = true
	if not e.pinned() and not e.broken and not surprise:
		_say("repelled", {"unit": u.id, "target": e.id, "hex": to, "noticed": behind})
		_hurt(u, ASSAULT_LOSS, i, true)
		if u.alive:
			_stop(u)
			u.facing = dir
		_jolt(rider(u))
		return
	var overrun := u.type.vehicle and (e.broken or (e.pinned() and u.can(Skill.ROLL_ON))) and e.type.foot and not map.kinds[to] in ["f", "v"]
	var follows := u.can(Skill.FOLLOW)
	var next: int = u.order.path[u.step + 1] if (overrun or follows) and u.step + 1 < u.order.path.size() else -1
	var back := -1
	for d: int in [dir, (dir + 1) % 6, (dir + 5) % 6]:
		var h := map.near[to * 6 + d]
		# It makes way for whoever goes on, if it can.
		if h >= 0 and _on[h] < 0 and map.step_cost(to, h, e.type.foot) > 0 and (back < 0 or back == next):
			back = h
	_say("stormed", {"unit": u.id, "target": e.id, "hex": to, "back": back, "surprise": surprise})
	_hurt(e, ASSAULT_LOSS if back >= 0 else Unit.MAX_STRENGTH, j, true)
	_on[to] = -1
	var load := rider(e)
	if load != null:
		if back < 0:
			_hurt(load, Unit.MAX_STRENGTH, -1, true)
		else:
			_carry(load, back)
	if e.alive:
		if u.can(Skill.PRISONERS):
			talkers[u.side][e.id] = turn
		_leave_gun(e)
		e.hex = back
		e.dug_in = false
		e.moved = true
		e.points = 0
		e.order = Order.hold()
		e.step = 0
		_on[back] = j
		_say("move", {"unit": e.id, "from": to, "to": back})
	_on[u.hex] = -1
	_enter(i, to)
	if not overrun and u.walking():
		if follows:
			u.order = Order.along(PackedInt32Array([u.order.path[u.step]]))
			u.step = 0
		else:
			_stop(u)
			u.stopped = false
	_jolt(load)


# --- Riding on a tank ---


## Who rides on this tank, or null.
func rider(tank: Unit) -> Unit:
	if tank.type.vehicle:
		for u in units:
			if u.on == tank.id and u.alive:
				return u
	return null


## Can this unit set off on this beat? A tank waits until its riders are on.
func _may_go(u: Unit) -> bool:
	return beat >= u.order.start and (beat > 1 or rider(u) == null)


func _carry(u: Unit, to: int) -> void:
	if u.hex != to:
		u.heading = map.toward(u.hex, to)
		u.facing = u.heading
		_say("move", {"unit": u.id, "from": u.hex, "to": to})
	u.hex = to
	u.moved = true
	u.dug_in = false


## A hit on a tank also shakes whoever rides on it. From the side it can break them, like any fire.
func _jolt(u: Unit, front: bool = true) -> void:
	if u != null and u.alive:
		_apply([[u, 0, JOLT, front]])


## Riders get off on their beat, when they are pinned, and when their tank is gone. All choose their hex at the same
## moment: enemies who want the same one both stay on, and of friends the second takes another.
func _get_off() -> bool:
	var goal := {}  # Hex to rider.
	var clash := {}
	for u in units:
		if not u.alive or u.on < 0:
			continue
		var tank := unit(u.on)
		if tank.alive and u.order.type == Order.RIDE and beat < u.order.start and not u.pinned():
			continue
		var h := u.hex if not tank.alive and _on[u.hex] < 0 else _beside(u, tank, goal)
		if h < 0:
			if not tank.alive:
				_hurt(u, Unit.MAX_STRENGTH, -1, _is_seen(u))
		elif goal.has(h):
			clash[h] = true
		else:
			goal[h] = u
	for h: int in goal:
		if clash.has(h):
			continue
		var u: Unit = goal[h]
		_carry(u, h)
		_on[h] = units.find(u)
		u.on = -1
		_stop(u)
		u.stopped = false
		_say("off", {"unit": u.id, "hex": h})
	return not goal.is_empty()


## The free hex beside the tank that is closest to where its rider wants to be, and then the one furthest behind it.
## In the way of the tank only if there is no other. -1 without a free hex.
func _beside(u: Unit, tank: Unit, goal: Dictionary) -> int:
	var best := BattleMap.FAR
	var to := -1
	for turn: int in [3, 2, 4, 1, 5, 0]:
		var h := map.near[tank.hex * 6 + (tank.facing + turn) % 6]
		if h < 0 or _on[h] >= 0 or map.step_cost(tank.hex, h, u.type.foot) == 0 or (goal.has(h) and goal[h].side == u.side):
			continue
		var far := map.gap(h, u.order.target) if u.order.type == Order.RIDE and u.order.target >= 0 else 0
		if h in tank.rest_of_path():
			far += map.count
		if far < best:
			best = far
			to = h
	return to


## The hex this unit is on after each beat with this order, if nothing gets in its way.
func ahead(u: Unit, o: Order, loaded: bool) -> PackedInt32Array:
	var places := PackedInt32Array()
	var at := u.hex
	var step := u.step if o == u.order else 0
	var points := u.points if stopped() else 0
	var pace: int = u.type.speed + (1 if o.type == Order.RUSH else (-1 if o.type == Order.FALL_BACK else 0))
	for b in range(1, BEATS + 1):
		if stopped() and b <= STOP:
			places.append(at)
			continue
		if b >= maxi(o.start, 2 if loaded else 1):
			points += pace
		for again in 2:
			if o.moves() and step < o.path.size() and points >= map.step_cost(at, o.path[step], u.type.foot):
				points -= map.step_cost(at, o.path[step], u.type.foot)
				at = o.path[step]
				step += 1
		places.append(at)
	return places


func _hurt(u: Unit, damage: int, index: int, seen: bool) -> void:
	u.strength = maxi(0, u.strength - damage)
	if u.strength == 0:
		if _on[u.hex] == index:
			_on[u.hex] = -1
		_fall(u, "destroyed", seen)
		_leave_gun(u)
		_leave_survivors(u, seen)


## Takes a unit off the map. Only an enemy that saw it at that moment knows. For others it stays an old contact.
func _fall(u: Unit, what: String, seen: bool) -> void:
	u.alive = false
	_say(what, {"unit": u.id, "hex": u.hex, "seen": seen})
	if seen:
		known[1 - u.side].erase(u.id)
		lost[1 - u.side].erase(u.id)
		fallen[1 - u.side] += 1


## Does the other side see this unit now? Only of use to whoever keeps track of what the sides know.
func _is_seen(u: Unit) -> bool:
	return watching and units.any(func(f: Unit) -> bool: return f.side != u.side and f.alive and can_see(f, u))


# --- Fire ---


## How far this unit sees now. fired: when it looks at a unit that fired this turn.
func sight(u: Unit, hidden: bool, fired: bool = false) -> int:
	if hidden:
		return u.type.sight_cover
	var far := u.type.sight - conditions.less
	if conditions.limits(turn) and not (fired and conditions.flash):
		far = mini(far, conditions.limit_scouts if u.kind == UnitType.SCOUTS else conditions.limit)
	return far


## Outside its front a unit only notices what is close, unless it stands on a hill or the other has fired.
func can_see_hex(u: Unit, h: int, hidden: bool, fired: bool = false) -> bool:
	var far := sight(u, hidden, fired)
	if not fired and _blind_to(u, h):
		far = mini(far, u.type.blind_cover if hidden else u.type.blind)
	return map.gap(u.hex, h) <= far and map.clear(u.hex, h, smoke)


func _blind_to(u: Unit, h: int) -> bool:
	return map.hill[u.hex] == 0 and not map.in_front(u.hex, u.facing, h)


## Would this unit see that enemy if it turned to it?
func _could_see(u: Unit, e: Unit) -> bool:
	return map.gap(u.hex, e.hex) <= sight(u, _hides(e.hex) and not e.fired, e.fired) and map.clear(u.hex, e.hex, smoke)


func _hears(u: Unit, e: Unit) -> bool:
	return e.type.engine and e.moved and map.gap(u.hex, e.hex) <= conditions.hearing


func can_see(u: Unit, e: Unit) -> bool:
	if e.on >= 0:
		e = unit(e.on)  # Riders are seen with their tank.
	if not e.skills.is_empty() and _lies_low(e) and map.gap(u.hex, e.hex) > 1:
		return false
	return can_see_hex(u, e.hex, _hides(e.hex) and not e.fired, e.fired)


func _lies_low(e: Unit) -> bool:
	return e.can(Skill.LIE_LOW) and _hides(e.hex) and not e.fired and not e.broken and e.heading < 0 and not e.walking()


## Is a quiet unit on this hex only seen from nearby?
func _hides(h: int) -> bool:
	return map.hill[h] == 0 and (map.blocks[h] == 1 or smoke.has(h))


## What e has between it and fire from this hex: 0 from the side or rear.
func protection(e: Unit, from: int) -> int:
	return _shelter(e) if map.in_front(e.hex, e.facing, from) else 0


func _shelter(e: Unit) -> int:
	if e.type.vehicle:
		return e.type.armour
	return 0 if e.broken else map.cover[e.hex] + (1 if e.dug_in else 0)


func attack(u: Unit, e: Unit) -> int:
	return maxi(0, (u.type.hard if e.type.vehicle else u.type.soft) - (1 if u.pinned() else 0))


## The suppression of a hit with this attack.
func pressure(u: Unit, e: Unit, power: int) -> int:
	return power + (0 if e.type.vehicle else u.type.press)


## What u does to e in one turn of fire from the front, in a word. The side is always better.
func match_up(u: Unit, e: Unit) -> String:
	var power := u.type.hard if e.type.vehicle else u.type.soft
	if e.cut > 0 and not e.broken and power > 0 and u.type.barrage == 0 and e.suppression + pressure(u, e, power) * BEATS / 2 >= Unit.BROKEN:
		return "Breaks"
	if power > _shelter(e):
		return "Hurts"
	if u.type.barrage > 0:
		return "Softens"
	if power == 0:
		return "No use"
	return "Pins" if pressure(u, e, power) * BEATS / 2 >= Unit.PINNED else "Weak"


func _volley(stood: Dictionary) -> void:
	var hits := _blast()  # [target, damage, suppression, from the front]
	var shooters: Array[Unit] = []
	for u in units:
		var covers := u.id in _covering
		if not u.alive or u.broken or (u.moved and not covers) or u.type.barrage > 0 or u.rode >= 0 or u.order.waits() or u.order.type == Order.RUSH or u.order.type == Order.BRIDGE or u.order.type in [Order.LANE, Order.MAN]:
			continue
		if u.walking() and beat >= u.order.start and not u.pinned() and not covers:
			continue
		var e := _target(u)
		if e == null:
			continue
		var power := attack(u, e)
		if u.order.type == Order.AMBUSH and not u.sprung:
			power += AMBUSH_BONUS
		var guard := protection(e, u.hex)
		var front := map.in_front(e.hex, e.facing, u.hex)
		shooters.append(u)
		hits.append([e, maxi(0, power - guard), pressure(u, e, power) * (1 if front else 2), front])
		_say("fire", {"unit": u.id, "target": e.id, "from": u.hex, "to": e.hex, "damage": maxi(0, power - guard), "flank": not front})
	_rake(stood, hits, shooters)
	for u in shooters:
		u.fired = true
		u.sprung = true
	_land_shells(hits)


## Fire lanes hit every unit without armour in them who changed hex this turn, or has nothing to hide behind.
## A unit in two lanes is hit once. stood: where each unit began the turn.
func _rake(stood: Dictionary, hits: Array, shooters: Array[Unit]) -> void:
	var struck := {}
	for u in units:
		if not u.alive or u.broken or u.order.type != Order.LANE:
			continue
		shooters.append(u)
		var caught := PackedInt32Array()
		for e in units:
			if not e.alive or e.on >= 0 or e.type.vehicle or not e.hex in u.order.path:
				continue
			if e.heading < 0 and e.hex == stood[e.id] and _shelter(e) > 0:
				continue
			caught.append(e.id)
			if not struck.has(e.id):
				struck[e.id] = true
				hits.append([e, 0, u.type.lane + (FireLane.FRESH if e.moved else 0), true])
		_say("lane", {"unit": u.id, "from": u.hex, "path": u.order.path, "hits": caught})


## The enemy this unit fires at: the one it was told to, then a tank with riders, then one that isn't broken, then the nearest, then
## the one it hurts most.
func _target(u: Unit) -> Unit:
	var reach := u.type.range_max
	if u.order.type == Order.AMBUSH and not u.sprung:
		reach = mini(reach, u.order.reach)
	var best: Unit = null
	var best_rank := BattleMap.FAR
	var best_damage := -1
	for e in units:
		if not e.alive or e.side == u.side or e.on >= 0:
			continue
		var d := map.gap(u.hex, e.hex)
		if u.order.steel and not u.sprung and not e.type.vehicle:
			continue
		if d > reach or not map.in_front(u.hex, u.facing, e.hex) or not can_see(u, e):
			continue
		var power := attack(u, e)
		if power == 0:
			continue
		var damage := maxi(0, power - protection(e, u.hex))
		var rank := -1 if e.id == u.aim else (0 if rider(e) != null else d + (100 if e.broken else 0))
		if rank < best_rank or (rank == best_rank and damage > best_damage):
			best = e
			best_rank = rank
			best_damage = damage
	return best


## Where these shells land: on the enemy they follow, if scouts that hold still see it, it is at most one hex from
## where it was and the mortars reach it. Otherwise where it was.
func landing(u: Unit, o: Order) -> int:
	var e := unit(o.who) if o.who >= 0 and o.type == Order.BARRAGE else null
	if e == null or not e.alive or map.gap(e.hex, o.target) > 1:
		return o.target
	var d := map.gap(u.hex, e.hex)
	return e.hex if d >= u.type.min_range and d <= u.type.range_max and guide(u.side, e) != null else o.target


## Scouts of this side that hold still and see this enemy, or null. orders: what they are told this turn.
func guide(side: int, e: Unit, orders: Dictionary = {}) -> Unit:
	for s in units:
		if s.side == side and s.alive and not s.broken and s.kind == UnitType.SCOUTS and s.heading < 0 and can_see(s, e):
			if not (orders[s.id].moves() if orders.has(s.id) else s.walking()):
				return s
	return null


## Adds the shells and planes of this beat to the volley, and applies everything at the same moment.
func _land_shells(hits: Array) -> void:
	var lands := {}  # Before any mortar gives itself away by firing.
	for u in units:
		if u.alive and u.order.shells() and u.order.start == beat:
			lands[u.id] = landing(u, u.order)
	_fly(hits)
	for u in units:
		if not u.alive or u.broken or u.moved or not u.order.shells() or u.order.start != beat:
			continue
		if u.pinned():
			continue
		u.fired = true
		if u.order.type == Order.SMOKE:
			_say("smoke", {"unit": u.id, "from": u.hex, "to": u.order.target})
			for h in map.count:
				if map.gap(h, u.order.target) <= 1:
					smoke[h] = turn + 1
			continue
		_say("barrage", {"unit": u.id, "from": u.hex, "to": lands[u.id]})
		for h: int in guns.keys():
			if map.gap(h, lands[u.id]) <= 1:
				guns.erase(h)
		for e in units:
			if e.alive and e.on < 0 and map.gap(e.hex, lands[u.id]) <= 1:
				var power := u.type.hard if e.type.vehicle else u.type.soft
				hits.append([e, maxi(0, power - _shelter(e)), u.type.barrage, false])
	for i in hits.size():
		var load := rider(hits[i][0])
		if load != null:
			hits.append([load, 0, JOLT, hits[i][3]])
	_apply(hits)


## Applies all these hits at the same moment.
func _apply(hits: Array) -> void:
	if hits.is_empty():
		return
	var damage := {}
	var front := {}
	var other := {}
	for h: Array in hits:
		var id: int = h[0].id
		damage[id] = damage.get(id, 0) + h[1]
		if h[3]:
			front[id] = front.get(id, 0) + h[2]
		else:
			other[id] = other.get(id, 0) + h[2]
	# Units that fall at the same moment still see each other.
	var seen := {}
	for u in units:
		if damage.has(u.id) and damage[u.id] >= u.strength:
			seen[u.id] = _is_seen(u)
	for i in units.size():
		var u := units[i]
		if not damage.has(u.id):
			continue
		var was := u.state_name()
		if other.has(u.id):
			u.suppression += front.get(u.id, 0) + other[u.id]
		else:
			u.suppression = maxi(u.suppression, mini(Unit.MOST_SUPPRESSION if u.cut > 0 else FRONT_CAP, u.suppression + front.get(u.id, 0)))
		u.suppression = mini(u.suppression, Unit.MOST_SUPPRESSION)
		if u.suppression >= Unit.BROKEN and not u.broken:
			u.broken = true
			u.dug_in = false
			u.order = Order.hold()
			u.step = 0
			u.points = 0
		_hurt(u, damage[u.id], i, seen.get(u.id, false))
		if u.alive and u.state_name() != was:
			_say("state", {"unit": u.id, "hex": u.hex, "state": u.state_name()})
		if u.alive and u.broken:
			_leave_gun(u)
	_get_off()


# --- The end of a turn ---


func _finish(stood: Dictionary) -> void:
	_take_officers()
	var rushing := {}
	for u in units:
		if not u.alive:
			continue
		if u.order.type == Order.RUSH or u.rode >= 0:
			rushing[u.id] = true
		var waits := u.order.type == Order.HOLD or u.order.type == Order.AMBUSH
		if u.type.foot and waits and u.hex == stood[u.id] and u.heading < 0 and not u.broken and not conditions.no_digging and map.foot_cost[u.hex] > 0:
			u.dug_in = true
		if u.order.type == Order.BRIDGE and not u.pinned():
			if map.kinds[u.order.target] in ["~", "w"]:
				map = map.with_bridge(u.order.target)
				bridges.append(u.order.target)
				_say("bridge", {"unit": u.id, "hex": u.order.target})
			u.order = Order.hold()
		if u.on >= 0:
			u.order = Order.ride(u.on, 1, u.order.target)
		if u.order.type == Order.MAN:
			_man(u)
		_pick_up(u)
		u.suppression = maxi(0, u.suppression - RECOVERY)
		if u.broken and u.suppression < Unit.PINNED:
			u.broken = false
		if u.order.waits():
			u.order = Order.hold()
			_say("waited", {"unit": u.id, "broke": command[u.side] < Command.price("signal")})
		elif u.order.shells():
			u.order = Order.hold()
		elif u.walking() and (u.order.type == Order.RUSH or u.order.start > 1 or u.step > 0):
			u.order = Order.along(u.rest_of_path(), Order.MOVE if u.order.type == Order.RUSH else u.order.type).manning(u.order.mans)
			u.step = 0
	fords.fill(-1)
	for h: int in smoke.keys():
		if smoke[h] <= turn:
			smoke.erase(h)
	if charge != null and charge.clock > 0:
		charge.clock -= BEATS
	for book: Dictionary in [guns, gun_seen[0], gun_seen[1], wounded, wounded_seen[0], wounded_seen[1], trenches]:
		for h: int in book.keys():
			if book[h].until <= turn:
				book.erase(h)
	var enough := 0
	for p in places.size():
		var side := alone_in(p)
		if side == attacker():
			enough += 1
		if side >= 0 and side != owners[p]:
			owners[p] = side
			_say("objective", {"place": p, "side": side})
	held = held + 1 if enough >= need() else 0
	_claim()
	_leave()
	var shut: Array[PackedByteArray] = [WayHome.closed(self, 0, rushing), WayHome.closed(self, 1, rushing)]
	_check_ways_home(shut)
	# Whoever still rode on a tank that left or surrendered stays behind on its hex.
	for u in units:
		if u.alive and u.on >= 0 and not unit(u.on).alive:
			u.on = -1
	if leaver >= 0:
		_end_retreat()
	elif not exits.is_empty() and (out >= need() or gone(attacker())):
		winner = attacker() if out >= need() else 1 - attacker()
	elif gone(0) or gone(1):
		winner = 1 if gone(0) else 0
	elif can_win_early() and held >= hold_turns():
		winner = attacker()
	elif turn >= last_turn():
		winner = 1 - attacker() if can_win_early() else owner
	turn += 1
	if _sealed >= 0 and turn >= int(data.telegram.turn):
		prize = _sealed
	if winner < 0:
		_arrive()
	if watching:
		look()
		for p in _prisoners:
			_talk(p[0], p[1])
		for side in 2:
			_judge_ways_home(side, shut[1 - side])
		Satchel.judge(self)


## Which units are cut off now. A broken one that already was surrenders, but not on the last turn.
func _check_ways_home(shut: Array[PackedByteArray]) -> void:
	var gave_up: Array[Unit] = []
	for side in 2:
		var found := WayHome.cut_off(self, side, shut[side])
		for u in units:
			if u.side != side or not u.alive:
				continue
			u.shut = found.get(u.id, -1)
			u.cut = u.cut + 1 if found.has(u.id) else 0
			if u.cut >= 2 and u.broken and turn < last_turn():
				gave_up.append(u)
	var seen := gave_up.map(_is_seen)
	for i in gave_up.size():
		gave_up[i].strength = 0
		if seen[i]:
			_prisoners.append([1 - gave_up[i].side, gave_up[i].hex])
		_fall(gave_up[i], "surrender", seen[i])


## What this side can tell about the enemies it knows of. shut: where its own units close their way.
func _judge_ways_home(side: int, shut: PackedByteArray) -> void:
	var found := WayHome.cut_off(view(side), 1 - side, shut)
	for id: int in known[side]:
		var s: Sighting = known[side][id]
		s.cut = s.cut + 1 if found.has(id) else 0


## The attacker's unbroken units on an exit leave the map. Scouts stay, or they would simply race through. After
## breaking off, any unbroken unit on its own edge leaves.
func _leave() -> void:
	for u in units:
		var home := u.side == leaver and map.edge(leaver, u.hex)
		if not u.alive or u.broken or not (home or (u.side == attacker() and u.kind != UnitType.SCOUTS and u.hex in exits)):
			continue
		u.alive = false
		u.out = true
		if home:
			to_save -= 1
		else:
			out += 1
		_say("out", {"unit": u.id, "hex": u.hex}.merged({"home": true} if home else {}))
		# Whoever saw it go knows that it is gone. For the others only the number changes.
		var s: Sighting = known[1 - u.side].get(u.id)
		if s != null and s.seen:
			known[1 - u.side].erase(u.id)


## Has this side no units left, and none on their way? In a view, no enemies only means none that are known.
func gone(side: int) -> bool:
	return viewer != 1 - side and not units.any(func(u: Unit) -> bool: return u.alive and u.side == side) and not coming.any(func(g: Dictionary) -> bool: return g.side == side)


## Brings in every unit in `coming` whose turn it is, each on the first free hex of its area. Without a free hex,
## or with the most units on the map already, it waits for the next turn.
func _arrive() -> void:
	var later: Array[Dictionary] = []
	for group in coming:
		if group.turn > turn:
			later.append(group)
			continue
		var waiting: Array[Unit] = []
		for new: Unit in group.units:
			var free := Array(group.area).filter(func(h: int) -> bool: return unit_at(h) == null)
			if free.is_empty() or units.reduce(func(n: int, u: Unit) -> int: return n + int(u.alive and u.side == group.side), 0) >= MOST_UNITS:
				waiting.append(new)
				continue
			var u := new.copy()
			u.hex = free[0]
			var to := zone[0]
			for z in zone:
				if map.gap(u.hex, z) < map.gap(u.hex, to):
					to = z
			u.facing = map.toward(u.hex, to)
			units.append(u)
			_say("arrive", {"unit": u.id, "hex": u.hex})
		if not waiting.is_empty():
			later.append(group.merged({"units": waiting}, true))
	coming = later


## The units on their way that this side knows of: all of its own. Of the enemy's only the turn and the place,
## and nothing any more once they are due. Units that the enemy calls in with supplies stay secret.
func expected(side: int) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for group in coming:
		if group.side == side:
			all.append(group)
		elif group.turn > turn and not group.get("secret", false):
			all.append(group.merged({"units": [] as Array[Unit]}, true))
	return all


# --- What each side knows ---


## Updates what both sides see and hear.
func look() -> void:
	for side in 2:
		var book := known[side]
		for e in units:
			if e.side == side:
				continue
			var seen := (e.id in _lights or (e.on >= 0 and e.on in _lights)) and e.alive
			var heard := false
			var told := e.alive and e.moved and e.on < 0 and turn <= reports[side]
			if e.alive and not seen:
				for u in units:
					if u.side == side and u.alive:
						if can_see(u, e):
							seen = true
							break
						if _hears(u, e):
							heard = true
			if seen or heard or told:
				var s: Sighting = book.get(e.id)
				if s == null:
					s = Sighting.new()
					s.id = e.id
					s.told = true
					book[e.id] = s
				lost[side].erase(e.id)
				s.told = s.told and not heard
				s.seen = seen
				s.prisoners = false
				s.hex = e.hex
				s.turn = turn
				if told:
					s.on = -1
				if seen:
					s.kind = e.kind
					s.name = e.name
					s.strength = e.strength
					s.suppression = e.suppression
					s.broken = e.broken
					s.dug_in = e.dug_in
					s.skills = e.able()
					s.facing = e.facing
					s.heading = e.heading
					s.on = e.on
					s.lane = e.order.path if e.order.type == Order.LANE and e.fired else PackedInt32Array()
			elif book.has(e.id):
				var s: Sighting = book[e.id]
				s.seen = false
				if turn - s.turn > MEMORY or _finds_empty(side, s, s.hex):
					book.erase(e.id)
					lost[side][e.id] = s
		for h: int in cache_seen[side].keys():
			if _looks_at(side, h):
				if h in caches:
					cache_seen[side][h] = turn
				else:
					cache_seen[side].erase(h)
		_remember(side, gun_seen[side], guns)
		_notice(side)
		_remember(side, wounded_seen[side], wounded)
		for id: int in wounded_seen[side].keys():
			if wounded_seen[side][id].side != side and not _looks_at(side, wounded_seen[side][id].hex):
				wounded_seen[side].erase(id)


## Updates what a side remembers of things that lie on the map: what it last saw there, and on which turn. The key is
## the hex, unless the thing says where it is.
func _remember(side: int, book: Dictionary, there: Dictionary) -> void:
	for h: int in book.keys():
		if not there.has(h) and _looks_at(side, book[h].get("hex", h)):
			book.erase(h)
	for h: int in there:
		if _looks_at(side, there[h].get("hex", h)):
			book[h] = there[h].merged({"seen": turn}, true)


## Per hex, 1 where this side, or only one unit of it, would see a quiet enemy. It follows only from its own units and
## the ground.
func in_sight(side: int, only: Unit = null) -> PackedByteArray:
	var all := PackedByteArray()
	all.resize(map.count)
	for u in units:
		if u.side != side or not u.alive or (only != null and u != only):
			continue
		var open := sight(u, false)
		var cover := sight(u, true)
		# On a large map most hexes are too far away, so only look at the rows and columns within reach.
		var far := maxi(open, cover)
		var column := u.hex % map.width
		var row := u.hex / map.width
		for r in range(maxi(0, row - far), mini(map.height, row + far + 1)):
			for h in range(r * map.width + maxi(0, column - far), r * map.width + mini(map.width, column + far + 1)):
				if all[h] == 1:
					continue
				var hidden := _hides(h)
				var reach := cover if hidden else open
				if _blind_to(u, h):
					reach = mini(reach, u.type.blind_cover if hidden else u.type.blind)
				if map.gap(u.hex, h) <= reach and map.clear(u.hex, h, smoke):
					all[h] = 1
	return all


func _looks_at(side: int, h: int) -> bool:
	for u in units:
		if u.side == side and u.alive and can_see_hex(u, h, _hides(h)):
			return true
	return false


## Does this side see that the enemy it knew of is not on this hex? Of one that can lie low there, only from the next hex,
## whether it is there or not.
func _finds_empty(side: int, s: Sighting, h: int) -> bool:
	if not (Skill.LIE_LOW in s.skills and _hides(h)):
		return _looks_at(side, h)
	return units.any(func(u: Unit) -> bool: return u.side == side and u.alive and map.gap(u.hex, h) <= 1)


## Where this enemy can be by now if it went as fast as it can: not where this side would see it.
func whereabouts(side: int, s: Sighting) -> PackedInt32Array:
	var type := UnitType.all[s.kind if s.kind >= 0 else UnitType.SCOUTS]
	var cost := map.flood(s.hex, type.foot)[0]
	var sight_now := in_sight(side)
	var hexes := PackedInt32Array()
	for h in map.count:
		if cost[h] <= (type.speed + 1) * BEATS * (turn - s.turn) and (sight_now[h] == 0 or (Skill.LIE_LOW in s.skills and not _finds_empty(side, s, h))):
			hexes.append(h)
	return hexes


## The most enemies that this side can still meet on the map. It follows from the map's data, which has the same
## for every start, the number that got out, who got the prize of the telegram, and what it saw fall. So it tells
## nothing about this battle.
func most_enemies(side: int) -> int:
	if data.has("supplies"):
		return MOST_UNITS
	var largest := func(groups: Array) -> int: return groups.map(func(g: Array) -> int: return g.size()).max()
	var n: int = largest.call(data.get("enemy" if side == 0 else "player", [[]]))
	for r: Dictionary in data.get("reinforcements", []):
		if int(r.side) != side and int(r.turn) <= turn:
			n += largest.call(r.units)
	if prize_side == 1 - side and data.telegram.prizes[prize].has("unit"):
		n += 1
	return mini(n - fallen[side] - (out if side != attacker() else 0), MOST_UNITS)


## The battle as one side believes it is: its own units and the enemies it knows of. The AI and the
## forecast only ever get this, never the battle itself (ADR-006).
func view(side: int) -> Battle:
	var b := Battle.new()
	b.map = map
	b.data = data
	b.conditions = conditions
	b.bridges = bridges.duplicate()
	b.places = places
	b.owners = owners.duplicate()
	b.exits = exits
	b.out = out
	b.zone = zone
	b.doors = doors
	b.coming = expected(side)
	b.pool[side] = pool[side]
	b.caches = PackedInt32Array(cache_seen[side].keys())
	b.cache_seen[side] = cache_seen[side].duplicate()
	b.guns = gun_seen[side].duplicate()
	b.gun_seen[side] = gun_seen[side].duplicate()
	b.wounded = wounded_seen[side].duplicate()
	b.wounded_seen[side] = wounded_seen[side].duplicate()
	for h: int in trenches:
		if trenches[h].side == side:
			b.trenches[h] = trenches[h]
	b.talkers[side] = talkers[side].duplicate()
	b._ids[side] = _ids[side]
	b.flights[side] = flights[side]
	b.booked[side] = booked[side]
	b._saw_strike[side] = _saw_strike[side]
	if not flights[1 - side].is_empty():
		b.flights[1 - side] = {"edge": flights[1 - side].edge}
	b.command = PackedInt32Array([-1, -1])
	b.command[side] = command[side]
	b.beat = beat
	b._knew[side] = _knew[side]
	_copy_course(b)
	b.turn = turn
	b.held = held
	b.viewer = side
	b.satchels[side] = Satchel.as_written(satchels[side])
	b.finds[side] = Satchel.as_found(finds[side])
	b.trust[side] = trust[side]
	b.lost[side] = lost[side].duplicate()
	b.fallen[side] = fallen[side]
	b.smoke = smoke.duplicate()
	b.watching = false
	for u in units:
		if u.side == side and u.alive:
			b.units.append(u.copy())
			b._stood[u.id] = _stood.get(u.id, u.hex)
	var ids: Array = known[side].keys()
	ids.sort()
	# Riders after the tank they are on.
	ids = ids.filter(func(id: int) -> bool: return tank_of(side, id) < 0) + ids.filter(func(id: int) -> bool: return tank_of(side, id) >= 0)
	for id: int in ids:
		var s: Sighting = known[side][id]
		var u := Unit.new()
		u.id = id
		u.side = 1 - side
		u.kind = s.kind if s.kind >= 0 else (UnitType.RIFLES if s.told else UnitType.TANK)
		u.type = UnitType.all[u.kind]
		u.name = s.name if s.kind >= 0 else ("Unknown unit" if s.told else "Engine noise")
		u.hex = s.hex
		u.facing = s.facing
		u.strength = s.strength
		u.suppression = s.suppression
		u.broken = s.broken
		u.dug_in = s.dug_in
		u.skills = s.skills
		u.cut = s.cut
		u.fired = s.seen
		u.heading = s.heading
		b._stood[id] = _knew[side].get(id, s.hex)
		if not s.lane.is_empty():
			u.order = Order.lane(s.lane, s.facing)
		var tank := tank_of(side, id)
		if tank >= 0 and b.unit(tank) != null:
			u.on = tank
			b.units.append(u)
		elif b.unit_at(s.hex) == null:
			b.units.append(u)
	if stopped():
		b._find_unnoticed([b._contacts(0), b._contacts(1)])
	if charge != null:
		b.charge = _charge_for(side, b)
	if specialists[side] != null:
		b.specialists[side] = specialists[side].copy()
		b.fords[side] = fords[side]
		b.officers[side] = officers[side]
	if specialists[1 - side] != null:
		b.specialists[1 - side] = specialists[1 - side].from_outside()
	return b


## The tank that this side believes this enemy rides on, or -1.
func tank_of(side: int, id: int) -> int:
	var s: Sighting = known[side][id]
	return s.on if s.on >= 0 and known[side].has(s.on) and known[side][s.on].hex == s.hex else -1


## The enemy orders whose first step this side can read, because its scouts watch the unit: id to
## {type, direction}. The destination stays unknown, unless this side took men of that unit last turn. Then "order" is
## the whole order, but for the signal it may wait for, and "men" is true. Scouts that learned to read on give "order"
## of a unit that moves.
func read(side: int, enemy_orders: Dictionary) -> Dictionary:
	var found := {}
	for e in units:
		if e.side == side or not e.alive or e.broken:
			continue
		if talkers[side].get(e.id, -1) == turn - 1 and known[side].has(e.id):
			var o := _whole_order(e, enemy_orders)
			var goes := o.moves() and not o.path.is_empty()
			found[e.id] = {"type": o.type, "dir": map.toward(e.hex, o.path[mini(2, o.path.size() - 1)]) if goes else -1, "order": o, "men": true}
			continue
		for u in units:
			if u.side == side and u.alive and not u.broken and u.kind == UnitType.SCOUTS and can_see(u, e):
				var o: Order = enemy_orders.get(e.id, e.order)
				var way := e.rest_of_path() if o == e.order else o.path
				var dir := -1
				if o.moves() and not way.is_empty():
					dir = map.toward(e.hex, way[mini(2, way.size() - 1)])
				found[e.id] = {"type": o.type, "dir": dir}
				if dir < 0:
					break
				if u.can(Skill.READ_ON):
					found[e.id].order = _whole_order(e, enemy_orders)
					break
	return found


## What is left of its order, or its new one, without the signal that it may wait for.
func _whole_order(e: Unit, enemy_orders: Dictionary) -> Order:
	var o := Order.from_dict((enemy_orders.get(e.id, e.order) as Order).to_dict())
	if not enemy_orders.has(e.id):
		o.path = e.rest_of_path() if o.moves() else o.path
	return o.on_beat(1) if o.waits() else o
