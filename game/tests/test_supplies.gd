extends TestSuite
## Supply battles (design, section 4): calling in units, caches, and what each side knows of them.

const RIFLES := UnitType.RIFLES
const TANK := UnitType.TANK


func _price(kinds: Array) -> int:
	return kinds.reduce(func(n: int, k: int) -> int: return n + UnitType.all[k].cost, 0)


## A field where side 0 calls units in at column 2 and side 1 at column 13, with a cache at (8, 9).
func _field(player: Array = [["rifles", 3, 2]], enemy: Array = [["rifles", 12, 2]], more: Dictionary = {}, seed_value: int = 0) -> Battle:
	var rows: Array = range(12).map(func(r: int) -> String: return "............f..." if r == 10 else "................")
	var entries: Array = [2, 13].map(func(c: int) -> Dictionary: return {"from": "the edge", "area": range(5).map(func(r: int) -> Array: return [c, 4 + r])})
	var d := {"rows": rows, "attacker": 0, "turns": 14, "places": [{"name": "Halden", "hexes": [[8, 5]]}], "player": [player], "enemy": [enemy],
		"supplies": {"start": 40, "cache": 12, "caches": [[8, 9]], "entries": entries}}
	d.merge(more, true)
	return Battle.create(d, seed_value)


func _of(b: Battle, side: int) -> Array:
	return b.units.filter(func(u: Unit) -> bool: return u.side == side and u.alive)


func _call(side: int, kinds: Array) -> Dictionary:
	return {Battle.buyer(side): Order.buy(PackedInt32Array(kinds))}


## Everything a side can find out from its view.
func _all(b: Battle, side: int) -> String:
	var v := b.view(side)
	var text := str([v.pool, v.caches, v.cache_seen, v._ids[1 - side], v.gone(1 - side)])
	for g in v.coming:
		text += str([g.side, g.turn, g.area, (g.units as Array).map(func(u: Unit) -> Array: return [u.id, u.name])])
	for u in v.units:
		text += str([u.id, u.name, u.kind, u.hex, u.strength])
	return text


func test_called_units_arrive_at_the_end_of_the_turn() -> void:
	var b := _field()
	same(Array(b.pool), [40, 40], "the same supplies")
	b.resolve(_call(0, [TANK, RIFLES]))
	var left := 40 - _price([TANK, RIFLES])
	same([Array(b.pool), _of(b, 0).size(), _of(b, 1).size()], [[left, 40], 3, 1], "paid and there")
	var u: Unit = _of(b, 0)[1]
	same([u.kind, u.hex, u.facing], [TANK, b.map.at(2, 4), 0], "in the area, facing the place")
	b.resolve({u.id: Order.along(way(b, [Vector2i(3, 4)]))})
	same(u.hex, b.map.at(3, 4), "it takes orders at once")
	same([b.pool[0], _of(b, 0).size()], [left, 3], "supplies don't grow, and units come once")


func test_what_you_cannot_call_in() -> void:
	var b := _field()
	same(b.buy_problem(0, PackedInt32Array([RIFLES, RIFLES, RIFLES, RIFLES])), "", "all of it")
	yes(b.buy_problem(0, PackedInt32Array([TANK, TANK, RIFLES])) != "", "too expensive")
	yes(b.buy_problem(0, PackedInt32Array([UnitType.ANTI_TANK])) != "", "not for sale")
	for kinds: Array in [[TANK, TANK, RIFLES], [UnitType.ANTI_TANK], [99], []]:
		b.resolve(_call(0, kinds))
	same([b.pool[0], _of(b, 0).size(), b.coming.size()], [40, 1, 0], "nothing happens")
	var plain := field()
	put(plain, 0, "rifles", 1, 1)
	put(plain, 1, "rifles", 14, 11)
	plain.resolve(_call(0, [RIFLES]))
	same(plain.units.size(), 2, "not in a battle without supplies")


func test_a_full_entry_area() -> void:
	var b := _field([["rifles", 3, 2], ["rifles", 2, 4], ["rifles", 2, 5], ["rifles", 2, 6], ["rifles", 2, 7]], [["rifles", 2, 8]])
	b.resolve(_call(0, [RIFLES]))
	same([_of(b, 0).size(), b.pool[0], b.expected(0).size(), b.expected(1).size()], [5, 30, 1, 0], "it waits, and only its own side knows")
	b.resolve({_of(b, 0)[1].id: Order.along(way(b, [Vector2i(3, 4)]))})
	same([_of(b, 0).size(), b.coming.size()], [6, 0], "until there is room")


func test_ten_units_at_most() -> void:
	var many: Array = range(9).map(func(c: int) -> Array: return ["rifles", c, 0])
	var b := _field(many)
	b.resolve(_call(0, [RIFLES, RIFLES]))
	same([_of(b, 0).size(), (b.expected(0)[0].units as Array).size()], [10, 1], "the eleventh waits")
	b.units[0].alive = false
	b.resolve({})
	same([_of(b, 0).size(), b.coming.size()], [10, 0], "until there is room")


func test_a_cache_goes_to_the_first_unit_that_can_fight() -> void:
	var b := _field([["scouts", 4, 9]], [["rifles", 12, 2]])
	var u := b.units[0]
	b.resolve({u.id: Order.along(way(b, [Vector2i(5, 9), Vector2i(6, 9), Vector2i(7, 9), Vector2i(8, 9), Vector2i(9, 9)]))})
	same([Array(b.pool), b.caches.size(), u.hex], [[52, 40], 0, b.map.at(9, 9)], "taken on the way through")
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "cache").map(func(e: Dictionary) -> int: return e.beat), [4], "on that beat")
	b = _field([["rifles", 8, 9]], [["rifles", 12, 2]])
	b.units[0].broken = true
	b.units[0].suppression = 16
	b.resolve({})
	same([Array(b.pool), b.caches.size()], [[40, 40], 1], "not to broken units")


func test_both_sides_at_a_cache_on_the_same_beat() -> void:
	var b := _field([["rifles", 7, 9]], [["rifles", 9, 9]])
	var there := way(b, [Vector2i(8, 9)])
	b.resolve({b.units[0].id: Order.along(there), b.units[1].id: Order.along(there)})
	same([Array(b.pool), b.caches.size(), b.units[0].hex, b.units[1].hex], [[40, 40], 1, b.map.at(7, 9), b.map.at(9, 9)], "both stop, and nobody gets it")


func test_a_cache_taken_out_of_sight_stays_on_the_map() -> void:
	var b := _field([["rifles", 0, 0]], [["rifles", 9, 9]])
	var foe := b.units[1]
	var at := b.map.at(8, 9)
	b.resolve({foe.id: Order.along(way(b, [Vector2i(8, 9), Vector2i(9, 9), Vector2i(10, 9)]))})
	same([Array(b.pool), b.caches.size()], [[40, 52], 0], "the enemy has it")
	same([Array(b.view(0).caches), b.cache_seen[0], Array(b.view(1).caches)], [[at], {at: 1}, []], "last seen on turn 1")
	b.units[0].hex = b.map.at(1, 9)
	b.resolve({})
	same([Array(b.view(0).caches), b.cache_seen[0]], [[], {}], "gone once its hex is in sight")


func test_a_side_without_units_has_lost() -> void:
	var b := _field()
	b.units[0].alive = false
	b.resolve({})
	same([b.winner, b.pool[0]], [1, 40], "even with supplies left")
	b = _field()
	b.units[0].alive = false
	b.resolve(_call(0, [RIFLES]))
	same([b.winner, _of(b, 0).size()], [-1, 1], "but not with a unit on its way")


func test_what_the_enemy_calls_in_stays_secret() -> void:
	# Whatever the enemy buys, and also when some of it waits for room, the other side sees the same.
	var views: Array[String] = []
	for kinds: Array in [[], [TANK], [RIFLES, RIFLES, RIFLES, RIFLES]]:
		var b := _field([["rifles", 0, 0]], [["rifles", 13, 4], ["rifles", 13, 5], ["rifles", 13, 6]])
		var seen := ""
		for t in 3:
			seen += _all(b, 0) + "\n".join(Forecast.make(b, 0, {}, {}, {}).lines)
			b.resolve(_call(1, kinds) if t == 0 else {})
		seen += _all(b, 0)
		views.append(seen)
	same(views[1], views[0], "one tank")
	same(views[2], views[0], "four, of which two wait")
	yes("Enemy reinforcements are possible" in views[0], "the forecast always warns")


func test_ids_and_names_do_not_count() -> void:
	# The number of a new unit follows from the seed, not from how many came before it.
	var rising := 0
	for s in 40:
		var b := _field([["rifles", 3, 2]], [["rifles", 12, 2]], {}, s)
		b.resolve(_call(1, [RIFLES, RIFLES]))
		var foes := _of(b, 1)
		rising += int(foes[2].id > foes[1].id)
		same(foes.map(func(u: Unit) -> int: return u.id).filter(func(id: int) -> bool: return b.unit(id).side == 1 and b.units.filter(func(u: Unit) -> bool: return u.id == id).size() == 1).size(), 3, "every id once")
	yes(rising > 8 and rising < 32, "%d of 40 are higher than the one before" % rising)


func test_the_forecast_knows_your_own() -> void:
	var b := _field()
	var orders := _call(0, [TANK, RIFLES])
	var f := Forecast.make(b, 0, orders, {}, {})
	same([f.before.pool[0], f.after.pool[0]], [40, 40 - _price([TANK, RIFLES])], "what is left")
	b.resolve(orders)
	same(_of(b, 0).map(func(u: Unit) -> Array: return [u.id, u.name, u.hex]), f.after.units.filter(func(u: Unit) -> bool: return u.side == 0).map(func(u: Unit) -> Array: return [u.id, u.name, u.hex]), "the same units arrive")


func test_a_saved_battle_goes_the_same_way() -> void:
	var ends: Array[String] = []
	for saved: bool in [false, true]:
		var b := _field()
		for side in 2:
			var orders := _call(side, [RIFLES, TANK])
			if saved:
				var text := JSON.stringify({str(Battle.buyer(side)): (orders[Battle.buyer(side)] as Order).to_dict()})
				orders = BattleScreen._orders_from(JSON.parse_string(text))
			b.resolve(orders)
		ends.append(_all(b, 0) + _all(b, 1))
	same(ends[1], ends[0], "from a save")
	yes("Tanks" in ends[0], "with what was called in")


## Plays a turn on a screen that isn't shown, and returns what it keeps of it.
func _watched(b: Battle, orders: Dictionary) -> BattleScreen:
	var screen := BattleScreen.new()
	screen.battle = b
	screen.board = Board.new()
	screen.board.map = b.map
	screen._traces = Traces.new()
	screen._run(orders)
	screen.board.play(screen._frames, screen._story)
	return screen


func _drop(screen: BattleScreen) -> void:
	screen.board.free()
	screen._traces.free()
	screen.free()


func test_the_screen_tells_only_what_the_player_saw() -> void:
	var stories: Array[String] = []
	for watched: bool in [false, true]:
		for busy: bool in [false, true]:
			# From the corner the player sees neither the cache nor the enemy's entry area, from the middle both.
			var b := _field([["scouts", 7, 7] if watched else ["rifles", 0, 0]], [["rifles", 9, 9]])
			var orders := {b.units[1].id: Order.along(way(b, [Vector2i(8, 9)]))} if busy else {}
			if busy:
				orders.merge(_call(1, [RIFLES]))
			var screen := _watched(b, orders)
			var told := screen._story.filter(func(e: Dictionary) -> bool: return e.t in ["cache", "arrive"]).map(func(e: Dictionary) -> String: return e.t)
			same(told, ["cache", "arrive"] if watched and busy else [], "watched: %s, busy: %s" % [watched, busy])
			if not watched:
				stories.append(str([screen._tell([]), screen.board.depots, screen.board.length()]))
			elif busy:
				same(screen._tell([]), "Last turn: enemy rifles came in, the enemy took a supply cache", "the report")
			_drop(screen)
	same(stories[1], stories[0], "out of sight nothing changes: report, caches and length")


func test_the_screen_tells_your_own() -> void:
	var b := _field([["rifles", 7, 9]], [["rifles", 12, 2]])
	var orders := _call(0, [RIFLES, RIFLES])
	orders[b.units[0].id] = Order.along(way(b, [Vector2i(8, 9)]))
	same(Forecast.make(b, 0, orders, {}, {}).lines[0], "2 new units arrive", "the forecast")
	var screen := _watched(b, orders)
	same(screen._tell([]), "Last turn: 2 of your units came in from the edge, you took 12 supplies", "the report")
	_drop(screen)


func test_the_forecast_says_who_waits() -> void:
	var many: Array = range(9).map(func(c: int) -> Array: return ["rifles", c, 0])
	same(Forecast.make(_field(many), 0, _call(0, [RIFLES, RIFLES]), {}, {}).lines[0], "1 new unit arrives, 1 waits for room", "the eleventh")
