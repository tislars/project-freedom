extends TestSuite
## Weather, seasons, time of day and bridges: sections 4 and 5 of the design.


func _sees(weather: String, type: String, distance: int, fired: bool = false, turn: int = 1) -> bool:
	var b := field({}, {}, weather)
	b.turn = turn
	var foe := put(b, 1, "rifles", 1 + distance, 5)
	foe.fired = fired
	return b.can_see(put(b, 0, type, 1, 5), foe)


func test_sight_in_each_condition() -> void:
	same([_sees("summer", "rifles", 8), _sees("summer", "rifles", 9)], [true, false], "summer")
	same([_sees("rain", "rifles", 6), _sees("rain", "rifles", 7), _sees("rain", "scouts", 10)], [true, false, true], "rain")
	same([_sees("fog", "rifles", 4), _sees("fog", "rifles", 5), _sees("fog", "scouts", 6), _sees("fog", "scouts", 7)], [true, false, true, false], "fog")
	same([_sees("fog", "rifles", 8, false, 3), _sees("fog", "rifles", 8, false, 4)], [false, true], "fog lifts after turn 3")
	same([_sees("night", "rifles", 5), _sees("night", "rifles", 8, true), _sees("night", "rifles", 9, true)], [false, true, false], "night: who fires is seen")
	same([_sees("fog", "rifles", 5, true), _sees("winter", "rifles", 8)], [false, true], "no flash in fog, clear winter")


func test_the_ground_in_sight_matches_the_rules() -> void:
	var land := {Vector2i(5, 3): "f", Vector2i(6, 4): "f", Vector2i(9, 7): "v", Vector2i(4, 8): "h", Vector2i(12, 2): "h", Vector2i(7, 9): "f"}
	for c in Conditions.all:
		for turn: int in [1, 4]:
			var b := field(land, {}, c.id)
			b.turn = turn
			b.smoke = {b.map.at(7, 5): 9, b.map.at(8, 5): 9}
			var mine: Array[Unit] = [put(b, 0, "rifles", 1, 5), put(b, 0, "scouts", 3, 1), put(b, 0, "mg", 4, 8)]
			var before := b.in_sight(0)
			var foe := put(b, 1, "rifles", 15, 11)
			var wrong := 0
			for h in b.map.count:
				foe.hex = h
				if mine.any(func(u: Unit) -> bool: return b.can_see(u, foe)) != (before[h] == 1):
					wrong += 1
			same(wrong, 0, "%s, turn %d: hexes that differ from what a unit there shows" % [c.id, turn])
			yes(before.count(1) > 10 and before.count(0) > 10, "%s, turn %d: some ground is out of sight" % [c.id, turn])
			foe.fired = true
			same(b.in_sight(0), before, "an enemy changes nothing")


func test_rain_muffles_engines() -> void:
	for weather: String in ["summer", "rain"]:
		var wood := {}
		for r in 12:
			wood[Vector2i(6, r)] = "f"
		var b := field(wood, {}, weather)
		put(b, 0, "rifles", 1, 5)
		var tank := put(b, 1, "tank", 9, 5)
		b.resolve({tank.id: Order.along(way(b, [Vector2i(8, 5)]))})
		same(b.known[0].has(tank.id), weather == "summer", weather)


func test_rain_slows_vehicles_on_open_ground() -> void:
	var road := {}
	for c in 16:
		road[Vector2i(c, 7)] = "="
	var b := field(road, {}, "rain")
	var on_grass := put(b, 0, "tank", 1, 5)
	var on_road := put(b, 0, "tank", 1, 7)
	var rifles := put(b, 0, "rifles", 1, 9)
	put(b, 1, "rifles", 15, 11)
	var orders := {}
	for u: Unit in [on_grass, on_road, rifles]:
		orders[u.id] = Order.along(way(b, range(2, 13).map(func(c: int) -> Vector2i: return Vector2i(c, u.hex / 16))))
	b.resolve(orders)
	same([on_grass.hex % 16 - 1, on_road.hex % 16 - 1, rifles.hex % 16 - 1], [3, 10, 3], "hexes")


func test_winter_ice_carries_soldiers_only() -> void:
	var b := field({Vector2i(5, 5): "~"}, {}, "winter")
	var rifles := put(b, 0, "rifles", 4, 5)
	var tank := put(b, 0, "tank", 6, 5)
	same(b.problem(rifles, Order.along(way(b, [Vector2i(5, 5)]))), "", "soldiers")
	yes(b.problem(tank, Order.along(way(b, [Vector2i(5, 5)]))) != "", "tanks")
	b.resolve({})
	yes(not rifles.dug_in, "the ground is too hard to dig in")


func test_conditions_follow_from_the_seed() -> void:
	var seen := {}
	for i in Conditions.all.size():
		seen[Battle.create(Battle.load_data("halden"), i * 100 + 7).conditions.id] = true
	same(seen.size(), Conditions.all.size(), "all of them")
	same(Battle.create(Battle.load_data("millbrook"), 307).conditions.id, "summer", "practice is always in summer")


func test_engineers_bridge_the_river() -> void:
	var river := {}
	for r in 12:
		river[Vector2i(5, r)] = "~"
	var b := field(river)
	var before := b.copy()
	var crew := put(b, 0, "engineers", 4, 5)
	var tank := put(b, 0, "tank", 3, 5)
	put(b, 1, "rifles", 15, 11)
	yes(b.problem(tank, Order.bridge(b.map.at(5, 5))) != "", "only engineers")
	yes(b.problem(crew, Order.bridge(b.map.at(5, 8))) != "", "only next to it")
	b.resolve({crew.id: Order.bridge(b.map.at(5, 5))})
	same([b.map.kinds[b.map.at(5, 5)], before.map.kinds[b.map.at(5, 5)]], ["b", "~"], "a bridge here, not in earlier copies")
	yes(not crew.dug_in, "no time to dig in")
	b.resolve({crew.id: Order.along(way(b, [Vector2i(4, 6)])), tank.id: Order.along(way(b, [Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5)]), Order.MOVE, 2)})
	same(tank.hex, b.map.at(6, 5), "tanks cross the next turn")


func test_pinned_engineers_do_not_finish() -> void:
	var b := field({Vector2i(5, 5): "~"})
	var crew := put(b, 0, "engineers", 4, 5)
	var gun := put(b, 1, "mg", 7, 5)
	b.resolve({crew.id: Order.bridge(b.map.at(5, 5))})
	same([b.map.kinds[b.map.at(5, 5)], crew.order.type], ["~", Order.BRIDGE], "pinned: they go on next turn")
	gun.alive = false
	put(b, 1, "rifles", 15, 11)
	b.resolve({})
	same(b.map.kinds[b.map.at(5, 5)], "b", "then it is done")


func test_forecast_promises_the_bridge() -> void:
	var b := field({Vector2i(5, 5): "~"})
	var crew := put(b, 0, "engineers", 4, 5)
	b.look()
	var f := Forecast.make(b, 0, {crew.id: Order.bridge(b.map.at(5, 5))}, {}, {})
	same(f.outcomes.get(crew.id), "Bridge ready", "outcome")
	same(b.map.kinds[b.map.at(5, 5)], "~", "but only in the forecast")
	put(b, 1, "rifles", 6, 5).facing = 3
	b.look()
	f = Forecast.make(b, 0, {crew.id: Order.bridge(b.map.at(5, 5))}, {1: Order.hold()}, {})
	yes(not (f.outcomes.get(crew.id, "") as String).begins_with("Bridge ready") or (f.outcomes[crew.id] as String).contains("-"), "never good news alone under fire: %s" % f.outcomes)


func test_ai_engineers_build_where_it_helps() -> void:
	var river := {}
	for r in 11:
		river[Vector2i(8, r)] = "~"
	river[Vector2i(8, 11)] = "b"
	var b := field(river, {"places": [{"name": "Halden", "hexes": [[12, 2]]}]})
	put(b, 0, "engineers", 6, 2)
	put(b, 0, "rifles", 4, 2)
	put(b, 1, "rifles", 12, 2)
	b.look()
	for t in 2:
		b.resolve(AI.new().plan(b.view(0), 0, t))
	same(b.bridges.size(), 1, "bridges")


func test_ai_storms_in_the_turn_it_pins() -> void:
	var b := field({}, {"places": [{"name": "Halden", "hexes": [[8, 5]]}]})
	put(b, 0, "mg", 5, 5)
	put(b, 0, "mg", 6, 4)
	put(b, 0, "rifles", 6, 6)
	var foe := put(b, 1, "rifles", 8, 5)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(0), 0, 0)
	b.resolve(ai._storm_plan(ai._foes[0]))
	yes(b.events.any(func(e: Dictionary) -> bool: return e.t == "stormed" and e.target == foe.id), "stormed")


func test_commanders_weigh_plans_differently() -> void:
	var names := {}
	for i in 3:
		var b := Battle.create(Battle.load_data("kestrel"), i * 3)
		names[b.commander.name] = true
		var ai := AI.new()
		ai.plan(b.view(1), 1, 0, "", b.commander)
		yes(ai.name != "", "a plan")
	same(names.size(), 3, "three commanders")
