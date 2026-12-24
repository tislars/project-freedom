extends TestSuite
## Units that come in during the battle (design, section 4), and what each side knows of them.


## A field with units on their way to columns 0 (side 0) and 15 (side 1). groups: [side, turn, types].
func _field(groups: Array, area: int = 3) -> Battle:
	var list: Array = []
	for g: Array in groups:
		var column := 0 if g[0] == 0 else 15
		list.append({"side": g[0], "turn": g[1], "from": "the edge", "area": range(area).map(func(r: int) -> Array: return [column, 5 + r]), "units": [g[2]]})
	var rows: Array = range(12).map(func(_r: int) -> String: return "................")
	return Battle.create({"rows": rows, "attacker": 0, "turns": 9, "places": [{"name": "Halden", "hexes": [[8, 5]]}],
		"player": [[["rifles", 3, 2]]], "enemy": [[["rifles", 12, 10]]], "reinforcements": list}, 0)


func _of(b: Battle, side: int) -> Array:
	return b.units.filter(func(u: Unit) -> bool: return u.side == side and u.alive)


func test_they_come_on_their_turn_and_take_orders() -> void:
	var b := _field([[0, 3, ["rifles", "mg"]], [1, 3, ["tank"]]])
	b.resolve({})
	same(b.units.size(), 2, "not on turn 2")
	b.resolve({})
	same([b.turn, b.units.size()], [3, 5], "on turn 3")
	var u: Unit = _of(b, 0)[1]
	same([u.name, u.hex, u.facing, u.dug_in], ["2nd Rifles", b.map.at(0, 5), 0, false], "the first one, on the first hex, facing the place")
	same(_of(b, 1)[1].facing, 3, "the enemy faces it too")
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "arrive").size(), 3, "events")
	b.resolve({u.id: Order.along(way(b, [Vector2i(1, 5), Vector2i(2, 5)]))})
	same(u.hex, b.map.at(2, 5), "it moves in the same turn")
	same(b.units.size(), 5, "they come once")


func test_a_taken_hex_and_a_full_area() -> void:
	var b := _field([[0, 2, ["rifles", "mg", "tank"]]])
	b.units[0].hex = b.map.at(0, 5)
	b.units[1].hex = b.map.at(0, 6)
	b.resolve({})
	same(_of(b, 0).map(func(u: Unit) -> int: return u.hex), [b.map.at(0, 5), b.map.at(0, 7)], "past a friend and an enemy")
	same(b.expected(0)[0].units.size(), 2, "the others wait")
	same(b.expected(1).size(), 0, "the enemy isn't told that they wait")
	b.units[0].hex = b.map.at(4, 4)
	b.units[1].hex = b.map.at(5, 1)
	b.units[2].hex = b.map.at(4, 6)
	b.resolve({})
	same([_of(b, 0).size(), b.coming.size()], [4, 0], "and come when there is room")


func test_ten_units_at_most() -> void:
	var b := _field([[0, 2, ["rifles", "rifles", "rifles"]]])
	for i in 7:
		put(b, 0, "scouts", 2 + i, 0)
	b.resolve({})
	same(_of(b, 0).size(), 10, "the tenth comes")
	b.resolve({})
	same(_of(b, 0).size(), 10, "the eleventh waits")
	b.units[2].alive = false
	b.resolve({})
	same([_of(b, 0).size(), b.coming.size()], [10, 0], "until there is room")


func test_a_side_that_expects_units_has_not_lost() -> void:
	var b := _field([[0, 3, ["rifles"]]])
	b.units[0].alive = false
	b.resolve({})
	same(b.winner, -1, "still to come")
	same(AI.new().plan(b.view(0), 0, 0), {}, "nothing to plan for")
	b.resolve({})
	same([b.winner, _of(b, 0).size()], [-1, 1], "there")
	_of(b, 0)[0].alive = false
	b.resolve({})
	same(b.winner, 1, "nothing left")


func test_names_go_on() -> void:
	var b := _field([[0, 2, ["rifles", "rifles", "rifles", "rifles", "rifles", "rifles", "rifles", "rifles", "rifles", "rifles", "rifles", "rifles"]]])
	same((b.coming[0].units as Array).map(func(u: Unit) -> String: return u.name.get_slice(" ", 0)), ["2nd", "3rd", "4th", "5th", "6th", "7th", "8th", "9th", "10th", "11th", "12th", "13th"], "names")


func test_what_the_enemy_sends_stays_secret() -> void:
	# Whatever comes, and also when some of it can't come yet, the other side sees the same.
	var views: Array[String] = []
	for types: Array in [["tank"], ["rifles", "rifles", "mg", "mortar"]]:
		var b := _field([[1, 3, types], [0, 3, ["rifles"]]])
		b.units[1].hex = b.map.at(15, 11)
		for t in 4:
			var text := ""
			var v := b.view(0)
			for g in v.coming:
				text += str([g.side, g.turn, g.area, g.units.map(func(u: Unit) -> Array: return [u.id, u.name])])
			for u in v.units:
				text += str([u.id, u.name, u.hex]) if u.side == 0 else ""
			views.append(text)
			if t == 0:
				yes("1, 3" in text, "the turn and the place are known")
			b.resolve({})
	same(views.slice(0, 4), views.slice(4), "views")


func test_enemies_in_the_forecast_have_no_number() -> void:
	var b := field()
	for i in 4:
		put(b, 0, "mg", 5, 3 + i)
	var foe := put(b, 1, "rifles", 7, 4)
	foe.name = "4th Rifles"
	b.look()
	var lines := " ".join(Forecast.make(b, 0, {}, {foe.id: Order.hold()}, {}).lines)
	yes(lines.contains("Enemy rifles") and not lines.contains("4th"), lines)


func test_the_forecast_and_the_ai_know_their_own() -> void:
	var b := _field([[0, 2, ["rifles", "tank"]], [1, 2, ["tank"]]])
	var f := Forecast.make(b, 0, {}, {}, {})
	same(f.after.units.filter(func(u: Unit) -> bool: return u.side == 0).size(), 3, "its own arrive")
	same(f.after.units.filter(func(u: Unit) -> bool: return u.side == 1 and not b.known[0].has(u.id)).size(), 0, "the enemy's stay unknown")
	b.resolve({})
	same(_of(b, 0).map(func(u: Unit) -> int: return u.id), f.after.units.filter(func(u: Unit) -> bool: return u.side == 0).map(func(u: Unit) -> int: return u.id), "the same units as in the forecast")
	yes(AI.new().plan(b.view(0), 0, 0).has(_of(b, 0)[1].id), "the AI gives them orders at once")


func test_reinforcements_in_the_data() -> void:
	for id: String in Battle.all():
		var d := Battle.load_data(id)
		for s in 6:
			var b := Battle.create(d, s)
			for side in 2:
				yes(b.units.filter(func(u: Unit) -> bool: return u.side == side).size() + b.expected(side).reduce(func(n: int, g: Dictionary) -> int: return n + (g.units as Array).size(), 0) <= Battle.MOST_UNITS, id + ": at most ten")
			var used := b.units.map(func(u: Unit) -> int: return u.hex)
			for g in b.coming:
				yes(g.turn > 1 and g.turn < b.last_turn() and g.area.size() >= g.units.size(), id + ": in time and with room")
				for h: int in g.area:
					yes(not used.has(h), id + ": the areas are free and apart")
					used.append(h)
					for u: Unit in g.units:
						yes(b.map.step_cost(h, h, u.type.foot) > 0 and b.map.flood(h, u.type.foot)[0][b.zone[0]] < BattleMap.FAR, id + ": a way to the place")
