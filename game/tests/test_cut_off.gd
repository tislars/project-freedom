extends TestSuite
## Units without an open way home.


## Side 1 holds a village across a river with one bridge, at (10, 5). Its edge is on the right.
func _bridge(more: Dictionary = {}, weather: String = "summer") -> Battle:
	var river := {Vector2i(8, 5): "v"}
	for r in 12:
		river[Vector2i(10, r)] = "~"
	river[Vector2i(10, 5)] = "b"
	return field(river, more, weather)


func _quiet(b: Battle) -> void:
	for u in b.units:
		u.suppression = 0
		u.strength = 10


func test_a_unit_on_the_only_bridge_cuts_off() -> void:
	var b := _bridge()
	var foe := put(b, 1, "rifles", 8, 5)
	var back := put(b, 1, "mortar", 14, 10)
	b.resolve({})
	same(foe.cut, 0, "the bridge is open")
	put(b, 0, "scouts", 10, 5)
	b.resolve({})
	same([foe.cut, back.cut], [1, 0], "closed for one of them")
	_quiet(b)
	b.resolve({})
	same([foe.cut, b.map.gap(foe.shut, b.map.at(10, 5)) <= 1], [2, true], "twice, and about where")
	b.units[2].hex = b.map.at(3, 0)
	b.resolve({})
	same([foe.cut, foe.shut], [0, -1], "open again")


func test_who_watches() -> void:
	# The unit stands above or two above the bridge and looks at it, or the other way.
	for c: Array in [["tank", 3, 5, 1], ["rifles", 3, 5, 1], ["mg", 3, 5, 1], ["atgun", 3, 5, 1], ["engineers", 3, 5, 0], ["engineers", 4, 5, 1],
			["scouts", 4, 5, 0], ["mortar", 4, 5, 0], ["tank", 3, 1, 0], ["tank", 2, 5, 0]]:
		var b := _bridge()
		var foe := put(b, 1, "mortar", 5, 5)
		put(b, 0, c[0], 11, c[1], c[2])
		b.resolve({})
		same(foe.cut, c[3], "%s in row %d, facing %d" % c.slice(0, 3))


func test_who_does_not_watch() -> void:
	for state: String in ["pinned", "broken", "rushing", "cut off", "smoke"]:
		var b := _bridge()
		var foe := put(b, 1, "mortar", 5, 5)
		var tank := put(b, 0, "tank", 11, 3, 5)
		var orders := {}
		match state:
			"pinned":
				tank.suppression = 11
			"broken":
				tank.suppression = 16
				tank.broken = true
				tank.hex = b.map.at(10, 5)
			"rushing":
				tank.hex = b.map.at(13, 8)
				orders[tank.id] = Order.along(way(b, [Vector2i(13, 7), Vector2i(12, 6), Vector2i(11, 6), Vector2i(11, 5), Vector2i(12, 4), Vector2i(12, 3), Vector2i(12, 2), Vector2i(12, 1)]), Order.RUSH)
			"cut off":
				tank.cut = 1
			"smoke":
				b.smoke = {b.map.at(10, 5): 2}
		b.resolve(orders)
		same(foe.cut, 0, state)


func test_own_unit_keeps_its_hex_open() -> void:
	var b := _bridge()
	var foe := put(b, 1, "mortar", 5, 5)
	var guard := put(b, 1, "mortar", 10, 5, 1)
	var crew := put(b, 0, "engineers", 11, 4, 4)
	b.resolve({})
	same(foe.cut, 0, "a friend stands on the bridge")
	guard.broken = true
	crew.cut = 0
	same(WayHome.cut_off(b, 1, WayHome.closed(b, 1)).has(foe.id), true, "not when it is broken")


func test_the_way_around_a_watched_hex() -> void:
	var b := field()
	var foe := put(b, 1, "mortar", 5, 5)
	put(b, 0, "tank", 9, 5, 3)
	b.resolve({})
	same(foe.cut, 0, "on open ground there is a way around")


func test_soldiers_can_leave_over_the_ice() -> void:
	var b := _bridge({}, "winter")
	var foe := put(b, 1, "mortar", 5, 5)
	var tank := put(b, 1, "tank", 5, 9)
	put(b, 0, "scouts", 10, 5)
	b.resolve({})
	same([foe.cut, tank.cut], [0, 1], "soldiers, tanks")


func test_entry_areas_and_exits_are_a_way_home() -> void:
	for more: Dictionary in [{}, {"reinforcements": [{"side": 1, "turn": 9, "from": "the south", "area": [[3, 11]], "units": [["rifles"]]}]}, {"attacker": 1, "exits": [[0, 5]], "places": [], "need": 2}]:
		var b := _bridge(more)
		var foe := put(b, 1, "mortar", 5, 5)
		put(b, 0, "scouts", 10, 5)
		b.resolve({})
		same(foe.cut, 1 if more.is_empty() else 0, str(more.keys()))


func test_front_fire_breaks_a_unit_that_is_cut_off() -> void:
	for cut in 2:
		var b := _bridge()
		var foe := put(b, 1, "rifles", 8, 5)
		foe.dug_in = true
		foe.suppression = 5
		foe.cut = cut
		put(b, 0, "mg", 5, 5)
		same(b.match_up(b.units[1], foe), "Breaks" if cut else "Pins", "the word for it")
		b.resolve({})
		same(foe.broken, cut == 1, "cut off: %d" % cut)


## Rifles in the village, a machine gun in front of them and scouts on the bridge behind them.
func _bag(turn: int = 1) -> Battle:
	var b := _bridge()
	b.turn = turn
	put(b, 1, "rifles", 8, 5).dug_in = true
	put(b, 0, "mg", 5, 5)
	put(b, 0, "scouts", 10, 5, 0)
	put(b, 1, "mortar", 15, 11)
	return b


func test_a_broken_unit_surrenders_at_the_second_check() -> void:
	var b := _bag()
	var foe := b.units[0]
	b.resolve({})
	same([foe.cut, foe.broken, foe.alive], [1, false, true], "pinned from the front, and cut off")
	b.resolve({})
	same([foe.cut, foe.broken, foe.alive, foe.strength], [2, true, false, 0], "broken from the front, and given up")
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "surrender").map(func(e: Dictionary) -> int: return e.unit), [foe.id], "said")


func test_no_surrender_on_the_last_turn() -> void:
	var b := _bag(7)
	b.resolve({})
	b.resolve({})
	same([b.turn, b.units[0].cut, b.units[0].broken, b.units[0].alive], [9, 2, true, true], "still there")


func test_a_steady_unit_holds_out() -> void:
	var b := _bridge()
	var foe := put(b, 1, "mortar", 5, 5)
	put(b, 0, "scouts", 10, 5)
	for t in 4:
		b.resolve({})
	same([foe.cut, foe.alive], [4, true], "cut off, but not broken")


func test_a_side_knows_only_what_follows_from_its_view() -> void:
	# A friend on the bridge that side 0 can't see keeps it open.
	var b := _bridge()
	var foe := put(b, 1, "rifles", 5, 5)
	put(b, 0, "engineers", 11, 4, 4)
	b.resolve({})
	same([foe.cut, b.known[0][foe.id].cut, b.view(0).unit(foe.id).cut], [1, 1, 1], "nothing is hidden")
	var hidden := put(b, 1, "mortar", 10, 5)
	b.known[0].erase(hidden.id)
	var shut := WayHome.closed(b, 1)
	b._judge_ways_home(0, shut)
	same([WayHome.cut_off(b, 1, shut).has(foe.id), b.known[0][foe.id].cut], [false, 2], "open in truth, closed as far as it can tell")


func test_the_own_side_knows_that_it_is_cut_off_but_not_by_whom() -> void:
	var b := _bridge({}, "fog")
	var mine := put(b, 1, "mortar", 3, 5)
	put(b, 0, "tank", 10, 5, 3)
	b.resolve({})
	yes(b.known[1].is_empty(), "nobody seen")
	var u := b.view(1).unit(mine.id)
	same([u.cut, u.shut >= 0, b.view(1).units.size()], [1, true, 1], "it knows")


func test_the_forecast_tells() -> void:
	var b := _bridge()
	var foe := put(b, 1, "rifles", 8, 5)
	put(b, 1, "mortar", 15, 11)
	var scouts := put(b, 0, "scouts", 11, 5)
	put(b, 0, "mg", 5, 5)
	b.look()
	var orders := {scouts.id: Order.along(way(b, [Vector2i(10, 5)]))}
	var f := Forecast.make(b, 0, orders, {foe.id: Order.hold()}, {})
	yes((f.outcomes.get(foe.id, "") as String).ends_with("ut off"), "on the unit: %s" % f.outcomes)
	yes("You cut off 1 enemy unit" in f.lines, "in the lines: %s" % f.lines)
	b.resolve(orders)
	same([f.after.unit(foe.id).cut, foe.cut], [1, 1], "it comes true")
	f = Forecast.make(b, 0, {}, {foe.id: Order.hold()}, {})
	yes((f.outcomes.get(foe.id, "") as String).begins_with("Surrenders"), "the next turn: %s" % f.outcomes)
	b.resolve({})
	yes(not foe.alive, "and so it goes")


func test_the_way_home_avoids_known_enemies() -> void:
	var b := field()
	var mine := put(b, 0, "rifles", 8, 5)
	put(b, 1, "tank", 4, 5, 0)
	b.look()
	var v := b.view(0)
	var shut := WayHome.closed(v, 0)
	var home := WayHome.route(v, v.unit(mine.id))
	yes(home[0] == mine.hex and b.map.edge(0, home[-1]) and Array(home.slice(1)).all(func(h: int) -> bool: return shut[h] == 0), "around the tank")


func test_ai_closes_the_bag() -> void:
	var b := _bridge()
	for r in 3:
		put(b, 1, "rifles", 7, 4 + r)
	put(b, 0, "mg", 4, 5)
	var tank := put(b, 0, "tank", 12, 9)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(0), 0, 0)
	var bag := ai._bag_plan()
	yes(bag.has(tank.id) and (bag[tank.id] as Order).moves(), "the tank goes")
	for t in 2:
		b.resolve(bag if t == 0 else {})
	yes(b.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.cut > 0).size() >= 2, "and closes it")


func test_ai_reopens_the_way() -> void:
	var b := _bridge()
	put(b, 1, "rifles", 7, 5)
	var tank := put(b, 1, "tank", 6, 5)
	put(b, 0, "rifles", 10, 5, 3)
	b.resolve({})
	yes(tank.cut > 0, "cut off")
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0)
	var orders := ai._reopen_plan()
	yes(orders.values().any(func(o: Order) -> bool: return o.moves() or o.type == Order.HOLD) and not orders.is_empty(), "it does something about it")
	yes(ai._drafts().any(func(d: Array) -> bool: return d[0] == AI.REOPEN), "one of its plans")


## The quick search must give the same answer as looking at every way home.
func test_the_quick_search_is_right() -> void:
	var cut := 0
	for id: String in ["halden", "ostrel", "brannock", "sorrel", "corvane"]:
		for weather in 2:
			var b := Battle.create(Battle.load_data(id), weather * 400 + 3)
			for t in 5:
				var orders := {}
				for side in 2:
					orders.merge(_scatter(b, side, t))
				b.resolve(orders)
				for side in 2:
					var shut := WayHome.closed(b, side)
					var found := WayHome.cut_off(b, side, shut)
					cut += found.size()
					same(found.keys(), _slowly(b, side, shut), "%s, turn %d, side %d" % [id, t, side])
	yes(cut > 10, "some are cut off: %d" % cut)


## Sends every unit somewhere across the map, so that the two sides mix.
func _scatter(b: Battle, side: int, t: int) -> Dictionary:
	var orders := {}
	for u in b.units:
		if u.side == side and u.alive:
			var flood := b.map.flood(u.hex, u.type.foot)
			var to := (u.id * 97 + t / 3 * 31 + side * 11) % b.map.count
			if flood[0][to] < BattleMap.FAR:
				orders[u.id] = Order.along(BattleMap.route(flood[1], to), Order.RUSH)
	return orders


func _slowly(b: Battle, side: int, shut: PackedByteArray) -> Array:
	var found: Array = []
	for u in b.units:
		if u.side != side or not u.alive:
			continue
		var extra := PackedInt32Array()
		extra.resize(b.map.count)
		for h in b.map.count:
			var friend := b.unit_at(h, side)
			extra[h] = 100000 if shut[h] == 1 and (friend == null or friend.broken) else 0
		var cost: PackedInt32Array = b.map.flood(u.hex, u.type.foot, extra)[0]
		if not range(b.map.count).any(func(h: int) -> bool: return cost[h] < 100000 and (b.map.edge(side, h) or h in b.doors[side])):
			found.append(u.id)
	return found
