extends TestSuite


func test_maps_are_sound() -> void:
	for id: String in ["halden", "kestrel"]:
		var d := Battle.load_data(id)
		for row: String in d.rows:
			same(row.length(), 24, id + " row length")
		for seed_value in (d.enemy as Array).size():
			var b := Battle.create(d, seed_value)
			var used := {}
			for u in b.units:
				yes(not used.has(u.hex), "%s: two units on %d" % [id, u.hex])
				used[u.hex] = true
				yes(b.map.step_cost(u.hex, u.hex, u.type.foot) > 0, "%s: %s stands in the river" % [id, u.name])
				var cost: PackedInt32Array = b.map.flood(u.hex, u.type.foot)[0]
				yes(cost[b.zone[0]] < BattleMap.FAR, "%s: %s can reach the objective" % [id, u.name])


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
