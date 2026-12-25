extends TestSuite


func _story(b: Battle, side: int, seed_value: int) -> String:
	var ai := AI.new()
	var orders := ai.plan(b.view(side), side, seed_value)
	var text := ai.name
	for id: int in orders:
		text += str([id, (orders[id] as Order).to_dict()])
	return text


func test_ai_knows_only_its_view() -> void:
	# Units the AI has not seen may stand anywhere: its plan stays the same.
	var stories: Array[String] = []
	for column in [0, 2]:
		var b := Battle.create(Battle.load_data("halden"), 0)
		b.units[6].hex = b.map.at(column, 9)
		b.look()
		yes(not b.known[1].has(6), "the unit is out of sight")
		stories.append(_story(b, 1, 5))
	same(stories[0], stories[1], "plans")


func test_ai_orders_are_allowed() -> void:
	for id: String in ["halden", "kestrel", "orrin", "veldon", "corvane"]:
		var b := Battle.create(Battle.load_data(id), 401 if id == "halden" else 1)
		for t in 3:
			var all := {}
			for side in 2:
				var orders := AI.new().plan(b.view(side), side, t, "", b.commander)
				for u: int in orders:
					if u == Battle.buyer(side):
						same(b.buy_problem(side, (orders[u] as Order).path), "", "it can pay")
						continue
					if u == Battle.helper(side):
						yes((orders[u] as Order).target < 0 or b._act_on(side, orders, b.specialists[side].act()) >= 0, "the act is possible")
						continue
					if u == Battle.flyer(side):
						same(b.grounded(side), "", "a plane can come")
						continue
					same(b.problem(b.unit(u), orders[u], orders), "", "%s, turn %d, %s" % [id, t + 1, b.unit(u).name])
					same(b.unit(u).side, side, "its own units")
				all.merge(orders)
			b.resolve(all)


func test_ai_keeps_a_garrison() -> void:
	var b := Battle.create(Battle.load_data("halden"), 0)
	for t in 3:
		b.resolve(AI.new().plan(b.view(1), 1, t))
		yes(b.units.any(func(u: Unit) -> bool: return u.side == 1 and u.alive and u.hex in b.zone), "turn %d" % t)


func test_forecast_comes_true() -> void:
	# If the enemy does what was assumed, the turn ends exactly as forecast.
	var b := field({Vector2i(8, 5): "v"})
	var foe := put(b, 1, "rifles", 8, 5, 3)
	put(b, 0, "mg", 5, 5)
	var r := put(b, 0, "rifles", 7, 7)
	b.look()
	yes(b.known[0].has(foe.id), "seen")
	var orders := {r.id: Order.along(way(b, [Vector2i(8, 7), Vector2i(9, 6)]))}
	var f := Forecast.make(b, 0, orders, {foe.id: Order.hold()}, {})
	b.resolve(orders)
	for u in b.units:
		var g := f.after.unit(u.id)
		same([g.hex, g.strength, g.suppression, g.facing, g.broken], [u.hex, u.strength, u.suppression, u.facing, u.broken], u.name)
	yes(not f.unsure, "sure")


func test_forecast_does_not_leak() -> void:
	var b := field({Vector2i(9, 5): "f"})
	put(b, 0, "rifles", 4, 5)
	put(b, 1, "tank", 9, 5)
	b.look()
	var f := Forecast.make(b, 0, {}, {}, {})
	same(f.after.units.size(), 1, "the hidden tank is not in it")
	same(f.after.known[0].size(), 0, "nor reported")


func test_attacker_does_not_wait_when_time_runs_out() -> void:
	var b := Battle.create(Battle.load_data("kestrel"), 2)
	b.turn = 6
	for s in 5:
		var ai := AI.new()
		ai.plan(b.view(1), 1, s, "Hold")
		yes(ai.name != "Hold", "plan: " + ai.name)


func test_attacker_goes_back_for_a_contested_place() -> void:
	var b := field({}, {"immediate": true, "places": [{"name": "Ostrel", "hexes": [[8, 5], [8, 6]]}]})
	for r in 4:
		put(b, 0, "rifles", 6, 3 + r)
	var foe := put(b, 1, "rifles", 8, 5)
	b.owners[0] = 0
	b.turn = 5
	b.look()
	var ai := AI.new()
	ai.plan(b.view(0), 0, 0, "Hold")
	yes(ai._must_attack(), "an enemy stands in it")
	foe.broken = true
	b.look()
	ai.plan(b.view(0), 0, 0, "Hold")
	yes(not ai._must_attack(), "a broken one can't keep it")


func test_attacking_scouts_keep_their_distance() -> void:
	for s in 3:
		var b := Battle.create(Battle.load_data("kestrel"), s)
		b.resolve(AI.new().plan(b.view(1), 1, s))
		for u in b.units:
			if u.side == 1 and u.kind == UnitType.SCOUTS:
				yes(b.zone.find(u.hex) < 0 and b.map.gap(u.hex, b.zone[1]) >= 3, "seed %d: %d hexes away" % [s, b.map.gap(u.hex, b.zone[1])])


func test_smoke_and_targets_survive_the_view() -> void:
	var b := field()
	put(b, 0, "rifles", 4, 5)
	b.smoke = {b.map.at(6, 5): 3}
	same(b.view(0).smoke, b.smoke, "both sides see smoke")
	var o := Order.hold().aimed_at(7)
	same(Order.from_dict(JSON.parse_string(JSON.stringify(o.to_dict()))).aim, 7, "a saved order keeps its target")


func test_forecast_says_who_can_still_come() -> void:
	var b := field({}, {"hold_turns": 2, "places": [{"name": "Halden", "hexes": [[15, 0], [15, 1]]}]})
	var a := put(b, 0, "rifles", 14, 0)
	var foe := put(b, 1, "rifles", 15, 3)
	b.look()
	var orders := {a.id: Order.along(way(b, [Vector2i(15, 0)]))}
	same(Forecast.make(b, 0, orders, {}, {}).lines[0], "You take Halden if the enemy does nothing new. Their rifles can still get there", "near")
	foe.hex = b.map.at(15, 8)
	b.look()
	same(Forecast.make(b, 0, orders, {}, {}).lines[0], "You take Halden if the enemy does nothing new", "far away")


func test_watching_scouts_leave_the_road_free() -> void:
	for s in 6:
		var b := Battle.create(Battle.load_data("kestrel"), s)
		for t in 3:
			var orders := AI.new().plan(b.view(1), 1, s)
			var survivors := b.wounded.values().map(func(w: Dictionary) -> int: return w.hex)
			b.resolve(orders)
			for u in b.units:
				if u.side == 1 and u.kind == UnitType.SCOUTS and u.alive and not u.walking() and not u.broken and not u.hex in survivors:
					same(b.map.road[u.hex], 0, "seed %d, turn %d" % [s, t + 1])


func test_a_stuck_unit_goes_around_its_friend() -> void:
	var road := {}
	for c in 16:
		road[Vector2i(c, 5)] = "="
	var b := field(road, {"attacker": 1, "immediate": false, "places": [{"name": "Halden", "hexes": [[2, 5]]}]})
	put(b, 1, "scouts", 9, 5)
	var tank := put(b, 1, "tank", 10, 5)
	var to: Array = []
	for c in range(9, 3, -1):
		to.append(Vector2i(c, 5))
	b.resolve({tank.id: Order.along(way(b, to))})
	same(tank.hex, b.map.at(10, 5), "stuck")
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0, "Advance")
	var o: Order = ai._detours().get(tank.id)
	yes(o != null and not b.map.at(9, 5) in o.path and o.path[-1] == b.map.at(4, 5), "a way around to the same place")


func test_ai_drops_a_plan_whose_target_is_gone() -> void:
	var b := field({}, {"attacker": 1, "immediate": false})
	put(b, 1, "rifles", 9, 5)
	var foe := put(b, 0, "rifles", 6, 5)
	foe.name = "1st Rifles"
	b.look()
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0)
	yes(not ai._is_over("All out on 1st Rifles"), "still there")
	yes(ai._is_over("All out on 2nd Rifles"), "gone")
	foe.broken = true
	b.look()
	ai.plan(b.view(1), 1, 0)
	yes(ai._is_over("All out on 1st Rifles"), "broken")


func test_no_known_enemies_is_not_a_win() -> void:
	var b := Battle.create(Battle.load_data("halden"), 0)
	var f := Forecast.make(b, 0, {}, {}, {})
	same([f.after.winner, f.lines.size()], [-1, 0], "nothing to announce")


func test_forecast_says_when_it_is_too_late() -> void:
	var b := field({}, {"hold_turns": 2})
	put(b, 0, "rifles", 15, 0)
	put(b, 1, "rifles", 1, 11)
	b.look()
	b.turn = 7
	yes(b.in_time(), "turn 7 is in time")
	b.turn = 8
	same(Forecast.make(b, 0, {}, {}, {}).lines[0], "You take Halden, but too late to win", "turn 8")
	b.held = 1
	b.owners[0] = 0
	same(Forecast.make(b, 0, {}, {}, {}).lines[0], "You win if the enemy does nothing new", "held before")


func test_forecast_names_only_who_can_really_come() -> void:
	var b := field({}, {"hold_turns": 2, "places": [{"name": "Halden", "hexes": [[15, 0], [15, 1]]}]})
	var foe := put(b, 1, "rifles", 15, 5)
	put(b, 0, "rifles", 15, 0)
	b.look()
	yes(Forecast.make(b, 0, {}, {}, {}).lines[0].ends_with("Their rifles can still get there"), "by rushing")
	foe.strength = 1
	put(b, 0, "tank", 12, 5)
	b.look()
	yes(Forecast.make(b, 0, {}, {}, {}).lines.has("You take Halden if the enemy does nothing new"), "not when it is destroyed")


func test_forecast_names_the_place() -> void:
	var more := {"hold_turns": 2, "places": [{"name": "Ostrel", "hexes": [[15, 0]]}, {"name": "Wickmoor", "hexes": [[15, 8]]}]}
	var b := field({}, more)
	put(b, 0, "rifles", 15, 8)
	var foe := put(b, 1, "rifles", 15, 2)
	b.look()
	same(Forecast.make(b, 0, {}, {}, {}).lines[0], "You take Wickmoor if the enemy does nothing new", "the enemy is close to the other place")
	var other := put(b, 0, "rifles", 15, 0)
	foe.hex = b.map.at(1, 11)
	b.look()
	same(Forecast.make(b, 0, {}, {}, {}).lines[0], "You take Ostrel and Wickmoor if the enemy does nothing new", "both")
	b.turn = 8
	same(Forecast.make(b, 0, {}, {}, {}).lines[0], "You take Ostrel and Wickmoor, but too late to win", "too late")
	b.turn = 2
	b.owners = PackedInt32Array([0, 0])
	other.hex = b.map.at(12, 11)
	foe.hex = b.map.at(15, 0)
	b.look()
	same(Array(Forecast.make(b, 0, {}, {}, {}).lines), ["You lose Ostrel"], "lost")


func test_ai_expects_the_enemy_at_the_nearest_place() -> void:
	var b := field({}, {"places": [{"name": "Ostrel", "hexes": [[8, 0]]}, {"name": "Wickmoor", "hexes": [[8, 11]]}]})
	put(b, 1, "rifles", 10, 5)
	var foe := put(b, 0, "rifles", 4, 9)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0)
	same((ai._guesses()[2][foe.id] as Order).path[-1], b.map.at(8, 11), "where it goes")


## An open field with supplies: side 1 plans, and a cache lies at (8, 9).
func _supplies(player: Array, enemy: Array) -> Battle:
	var entries: Array = [2, 13].map(func(c: int) -> Dictionary: return {"from": "the edge", "area": range(5).map(func(r: int) -> Array: return [c, 4 + r])})
	return Battle.create({"rows": range(12).map(func(_r: int) -> String: return "................"), "attacker": 0, "turns": 14, "places": [{"name": "Halden", "hexes": [[10, 3]]}],
		"player": [player], "enemy": [enemy], "supplies": {"start": 40, "cache": 12, "caches": [[8, 9]], "entries": entries}}, 0)


func _called(b: Battle, side: int) -> Array:
	var o: Order = AI.new().plan(b.view(side), side, 0).get(Battle.buyer(side))
	return Array(o.path) if o != null else []


func test_ai_fetches_a_cache() -> void:
	var b := _supplies([["rifles", 0, 0]], [["rifles", 10, 3], ["scouts", 12, 5]])
	for t in 2:
		b.resolve(AI.new().plan(b.view(1), 1, t))
	same(b.caches.size(), 0, "taken in two turns")
	b = _supplies([["rifles", 7, 9]], [["rifles", 10, 3], ["scouts", 13, 9]])
	yes(AI.new().plan(b.view(1), 1, 0)[b.units[1].id].path.find(b.map.at(8, 9)) < 0, "not when an enemy it sees is closer")


func test_ai_calls_in_an_answer_to_tanks() -> void:
	var tanks := [["tank", 5, 3], ["tank", 5, 5], ["tank", 5, 7]]
	var b := _supplies(tanks, [["rifles", 10, 3], ["rifles", 10, 5]])
	same(b.known[1].size(), 3, "in sight")
	var kinds := _called(b, 1)
	yes(kinds.any(func(k: int) -> bool: return k in [UnitType.TANK, UnitType.ENGINEERS]), "against tanks: %s" % [kinds])
	yes(b.buy_problem(1, PackedInt32Array(kinds)) == "", "it can pay for them")
	b.turn = 13
	same(_called(b, 1), [], "too late to be of use")
	b = _supplies([["rifles", 0, 0]], range(9).map(func(c: int) -> Array: return ["rifles", 6 + c, 0]))
	same(_called(b, 1).size(), 1, "ten at most")


func test_ai_does_not_know_what_the_enemy_calls_in() -> void:
	var stories: Array[String] = []
	for kinds: Array in [[], [UnitType.TANK, UnitType.TANK], [UnitType.SCOUTS]]:
		var b := _supplies([["rifles", 0, 0]], [["rifles", 15, 3], ["scouts", 15, 5]])
		b.resolve({Battle.buyer(0): Order.buy(PackedInt32Array(kinds))})
		b.known[1].clear()
		stories.append(_story(b, 1, 0))
	same(stories[1], stories[0], "two tanks")
	same(stories[2], stories[0], "scouts")


func test_ai_expects_that_the_enemy_may_call_something_in() -> void:
	var b := _supplies([["rifles", 0, 0]], [["rifles", 15, 3]])
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0)
	var guess: Dictionary = ai._guesses().back()
	var after := ai._v.copy()
	after.resolve(guess)
	same(after.units.filter(func(u: Unit) -> bool: return u.side == 0).map(func(u: Unit) -> Array: return [u.id, u.kind, u.hex]), [[Battle.GUESSED, UnitType.TANK, b.map.at(2, 4)]], "tanks in its entry area")
