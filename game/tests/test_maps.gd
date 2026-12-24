extends TestSuite

const SUPPLY := ["corvane"]  ## Supply battles, which are not in the menu.


func test_maps_are_sound() -> void:
	for id: String in Battle.all() + SUPPLY:
		var d := Battle.load_data(id)
		for row: String in d.rows:
			same(row.length(), (d.rows[0] as String).length(), id + " row length")
		for seed_value in (d.enemy as Array).size():
			same(Battle.create(d, seed_value).conditions.id, "summer", id + " starts in summer")
			var b := Battle.create(d, seed_value)
			var used := {}
			for u in b.units:
				yes(not used.has(u.hex), "%s: two units on %d" % [id, u.hex])
				used[u.hex] = true
				yes(b.map.step_cost(u.hex, u.hex, u.type.foot) > 0, "%s: %s stands in the river" % [id, u.name])
				var cost: PackedInt32Array = b.map.flood(u.hex, u.type.foot)[0]
				for p in b.places.size():
					yes(Array(b.places[p]).all(func(z: int) -> bool: return cost[z] < BattleMap.FAR), "%s: %s can reach %s" % [id, u.name, b.place_name(p)])
				yes(Array(b.exits).all(func(h: int) -> bool: return cost[h] < BattleMap.FAR), "%s: %s can reach the exit" % [id, u.name])
			yes(Array(b.exits).all(func(h: int) -> bool: return b.map.edge(1 - b.attacker(), h)), id + ": the exit is at the far edge")
			yes(b.exits.is_empty() or b.need() < b.units.filter(func(u: Unit) -> bool: return u.side == b.attacker() and u.kind != UnitType.SCOUTS).size(), id + ": more units than have to get out")
		if (d.places as Array).size() > 1:
			for p: Dictionary in d.places:
				yes(p.name in d.brief, "%s: the brief names %s" % [id, p.name])


func test_roads_only_end_at_an_edge_village_or_bridge() -> void:
	for id: String in Battle.all() + SUPPLY:
		var m := BattleMap.new(Battle.load_data(id).rows)
		for h in m.count:
			if m.kinds[h] != "=" or h % m.width in [0, m.width - 1] or h / m.width in [0, m.height - 1]:
				continue
			var next := Array(m.near.slice(h * 6, h * 6 + 6)).filter(func(n: int) -> bool: return m.road[n] == 1 or m.kinds[n] == "v")
			# Two ways on that touch each other are one way on.
			var goes_on := next.any(func(a: int) -> bool: return m.kinds[a] != "=" or next.any(func(b: int) -> bool: return m.gap(a, b) > 1))
			yes(goes_on, "%s: the road stops at column %d, row %d" % [id, h % m.width, h / m.width])


func test_same_orders_same_battle() -> void:
	var ends: Array[String] = []
	for i in 2:
		var b := Battle.create(Battle.load_data("halden"), 1)
		for t in 3:
			b.resolve({0: Order.along(BattleMap.route(b.map.flood(b.units[0].hex, true)[1], b.zone[0]))} if t == 0 else {})
		var text := ""
		for u in b.units:
			text += str([u.hex, u.strength, u.suppression, u.facing])
		ends.append(text)
	same(ends[0], ends[1], "ends")


func test_the_practice_hints_win() -> void:
	var b := Battle.create(Battle.load_data("millbrook"), 0)
	var foe := b.units[3]
	same(b.match_up(b.units[0], foe), "Pins", "the first hint")
	yes(b.known[0].has(foe.id) and b.known[0][foe.id].seen, "the enemy is in sight")
	b.resolve({1: _to(b, 1, b.map.at(12, 9)), 2: _to(b, 2, b.map.at(12, 5))})
	for turn in 4:
		if b.winner >= 0:
			break
		var o := _to(b, 1, foe.hex)
		o.type = Order.ASSAULT
		o.start = 3
		b.resolve({1: o})
		for z in b.zone:
			if foe.hex != z and b.winner < 0:
				b.resolve({1: _to(b, 1, z)})
	same(b.winner, 0, "winner")
	yes(b.turn <= 6, "in time: turn %d" % b.turn)


func _to(b: Battle, id: int, hex: int) -> Order:
	return Order.along(BattleMap.route(b.map.flood(b.units[id].hex, true)[1], hex))


func test_supply_battles_are_fair_and_have_room() -> void:
	for id: String in SUPPLY:
		var d := Battle.load_data(id)
		for s in (d.enemy as Array).size():
			var b := Battle.create(d, s)
			var used := b.units.map(func(u: Unit) -> int: return u.hex)
			yes(b.caches.size() in [2, 3], id + ": two or three caches")
			for side in 2:
				yes(b.units.filter(func(u: Unit) -> bool: return u.side == side).size() < Battle.MOST_UNITS, id + ": room to call something in")
				var area: PackedInt32Array = b.entry(side).area
				yes(area.size() >= 5, id + ": the size of the entry area")
				for h in area:
					yes(not used.has(h) and not b.map.edge(side, h) and not h in b.caches, "%s: column %d, row %d is free and not at the edge" % [id, h % b.map.width, h / b.map.width])
					used.append(h)
					var cost: PackedInt32Array = b.map.flood(h, true)[0]
					yes(Array(b.zone).any(func(z: int) -> bool: return cost[z] <= 3 * Battle.BEATS * UnitType.all[UnitType.RIFLES].speed), id + ": three turns to the place at most")
					yes(Array(b.caches).all(func(c: int) -> bool: return b.map.flood(h, false)[0][c] < BattleMap.FAR), id + ": a way to the caches")
