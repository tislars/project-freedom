extends TestSuite
## The rules of section 4 of the design.


func test_village_example() -> void:
	# Section 4, "taking a village". The rifles walk on beats 2 and 4 and fire on beat 6.
	var b := field({Vector2i(8, 5): "v"})
	var foe := put(b, 1, "rifles", 8, 5, 3)
	foe.dug_in = true
	var gun := put(b, 0, "mg", 5, 5, 0)
	var rifles := put(b, 0, "rifles", 7, 7, 0)
	var spare := put(b, 1, "rifles", 15, 11)
	b.resolve({rifles.id: Order.along(way(b, [Vector2i(8, 7), Vector2i(9, 6)]))})
	var fire := b.events.filter(func(e: Dictionary) -> bool: return e.t == "fire" and e.target == foe.id)
	same(fire.map(func(e: Dictionary) -> Array: return [e.beat, e.unit, e.damage, e.flank]),
		[[2, gun.id, 0, false], [4, gun.id, 0, false], [6, gun.id, 0, false], [6, rifles.id, 2, true]], "volleys")
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "state").map(func(e: Dictionary) -> Array: return [e.beat, e.state]),
		[[4, "Pinned"], [6, "Broken"]], "states")
	same(foe.strength, 8, "strength")
	same(foe.suppression, 13 - 4, "suppression after recovery")
	yes(foe.broken, "still broken")
	yes(spare.alive, "bystander")
	b.resolve({})
	yes(foe.hex != b.map.at(8, 5), "gives up the village")


func test_front_fire_never_breaks() -> void:
	var b := field({Vector2i(8, 5): "v"})
	var foe := put(b, 1, "rifles", 8, 5, 3)
	put(b, 0, "mg", 5, 5)
	put(b, 0, "mg", 6, 4)
	for i in 3:
		b.resolve({})
	yes(not foe.broken, "not broken by the front")
	same(foe.suppression, 11 - 4, "capped at 11")


func test_open_ground_is_deadly() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 5, 5)
	var c := put(b, 1, "rifles", 7, 5)
	b.resolve({})
	same(a.strength, c.strength, "both the same")
	same(a.strength, 4, "three volleys of 2")


func test_order_of_units_gives_no_edge() -> void:
	var first := field()
	put(first, 0, "tank", 5, 5)
	put(first, 1, "tank", 8, 5)
	var second := field()
	put(second, 1, "tank", 8, 5)
	put(second, 0, "tank", 5, 5)
	first.resolve({})
	second.resolve({})
	same([first.units[0].strength, first.units[1].strength], [second.units[1].strength, second.units[0].strength], "strengths")
	same(first.units[0].strength, first.units[1].strength, "equal")


func test_flank_ignores_armour() -> void:
	var b := field()
	var foe := put(b, 1, "tank", 8, 5, 0)
	put(b, 0, "tank", 6, 5, 0)
	b.resolve({})
	same(foe.strength, 1, "3 volleys of 3 in the rear")


func test_speeds() -> void:
	var b := field()
	var r := put(b, 0, "rifles", 1, 1)
	var t := put(b, 0, "tank", 1, 3)
	var s := put(b, 0, "scouts", 1, 5)
	var rush := put(b, 0, "rifles", 1, 7)
	put(b, 1, "rifles", 15, 11)
	var o := {}
	for u: Unit in [r, t, s, rush]:
		var list := []
		for c in range(2, 12):
			list.append(Vector2i(c, u.hex / 16))
		o[u.id] = Order.along(way(b, list), Order.RUSH if u == rush else Order.MOVE)
	b.resolve(o)
	same([r.hex % 16 - 1, t.hex % 16 - 1, s.hex % 16 - 1, rush.hex % 16 - 1], [3, 5, 6, 4], "hexes per turn")
	b.resolve({})
	same(r.hex % 16 - 1, 6, "the order carries on")


func test_road_and_forest_for_vehicles() -> void:
	var changes := {}
	for c in 16:
		changes[Vector2i(c, 1)] = "="
		changes[Vector2i(c, 3)] = "f"
	var b := field(changes)
	var road := put(b, 0, "tank", 1, 1)
	var wood := put(b, 0, "tank", 1, 3)
	put(b, 1, "rifles", 15, 11)
	var a := []
	var c := []
	for x in range(2, 14):
		a.append(Vector2i(x, 1))
		c.append(Vector2i(x, 3))
	b.resolve({road.id: Order.along(way(b, a)), wood.id: Order.along(way(b, c))})
	same([road.hex % 16 - 1, wood.hex % 16 - 1], [10, 2], "double and half")


func test_river_blocks() -> void:
	var b := field({Vector2i(5, 5): "~", Vector2i(5, 7): "b"})
	var u := put(b, 0, "rifles", 4, 5)
	yes(b.problem(u, Order.along(way(b, [Vector2i(5, 5)]))) != "", "no swimming")
	var v := put(b, 0, "rifles", 4, 7)
	same(b.problem(v, Order.along(way(b, [Vector2i(5, 7)]))), "", "bridge")


func test_enemies_who_meet_both_stop() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 5, 5)
	var c := put(b, 1, "rifles", 7, 5)
	b.resolve({a.id: Order.along(way(b, [Vector2i(6, 5)])), c.id: Order.along(way(b, [Vector2i(6, 5)]))})
	same([a.hex, c.hex], [b.map.at(5, 5), b.map.at(7, 5)], "same hex")
	var d := field()
	a = put(d, 0, "rifles", 5, 5)
	c = put(d, 1, "rifles", 6, 5)
	d.resolve({a.id: Order.along(way(d, [Vector2i(6, 5)])), c.id: Order.along(way(d, [Vector2i(5, 5)]))})
	same([a.hex, c.hex], [d.map.at(5, 5), d.map.at(6, 5)], "swap")


func test_friends_follow_and_wait() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 5, 5)
	var c := put(b, 0, "rifles", 6, 5)
	put(b, 1, "rifles", 15, 11)
	b.resolve({a.id: Order.along(way(b, [Vector2i(6, 5), Vector2i(7, 5)])), c.id: Order.along(way(b, [Vector2i(7, 5), Vector2i(8, 5)]))})
	same([a.hex, c.hex], [b.map.at(7, 5), b.map.at(8, 5)], "in a column")


func test_assault() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 5, 5)
	var foe := put(b, 1, "rifles", 6, 5, 0)
	foe.suppression = 6
	b.resolve({a.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT)})
	same(a.hex, b.map.at(6, 5), "takes the hex")
	yes(b.events.any(func(e: Dictionary) -> bool: return e.t == "stormed" and e.back == b.map.at(7, 5)), "pushed straight back")


func test_assault_on_steady_fails() -> void:
	var b := field()
	var a := put(b, 0, "tank", 5, 5)
	var foe := put(b, 1, "mortar", 6, 5)
	b.resolve({a.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT)})
	yes(b.events.any(func(e: Dictionary) -> bool: return e.t == "repelled"), "repelled")
	same(a.hex, b.map.at(5, 5), "stays")
	same(a.strength, 6, "loses 4")
	yes(foe.alive, "defender lives")


func test_surrounded_is_destroyed() -> void:
	var b := field({Vector2i(7, 5): "~"})
	var a := put(b, 0, "rifles", 5, 5)
	var foe := put(b, 1, "rifles", 6, 5, 0)
	put(b, 1, "rifles", 15, 11)
	foe.suppression = 6
	put(b, 0, "scouts", 7, 4, 2)
	put(b, 0, "scouts", 7, 6, 4)
	b.resolve({a.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT)})
	yes(not foe.alive, "checkmate")


func test_barrage() -> void:
	var b := field({Vector2i(8, 5): "v"})
	var foe := put(b, 1, "rifles", 8, 5)
	var next := put(b, 1, "rifles", 9, 5)
	var m := put(b, 0, "mortar", 3, 5)
	b.resolve({m.id: Order.shell(b.map.at(8, 5), 3)})
	same([foe.strength, next.strength], [10, 8], "cover counts")
	same([foe.suppression, next.suppression], [0, 0], "4, recovered")
	yes(b.events.any(func(e: Dictionary) -> bool: return e.t == "barrage" and e.beat == 3), "on beat 3")
	foe.suppression = 11
	b.resolve({m.id: Order.shell(b.map.at(8, 5), 1)})
	yes(foe.broken, "can break")
	yes(b.problem(m, Order.shell(b.map.at(4, 5), 1)) != "", "too close")


func test_pinned_units_stay() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 5, 5)
	put(b, 1, "rifles", 15, 11)
	a.suppression = 6
	b.resolve({a.id: Order.along(way(b, [Vector2i(6, 5)]))})
	same(a.hex, b.map.at(5, 5), "does not move")
	b.resolve({})
	same(a.hex, b.map.at(6, 5), "goes on when steady")


func test_ambush() -> void:
	var b := field({Vector2i(8, 5): "f"})
	var gun := put(b, 1, "mg", 8, 5)
	var a := put(b, 0, "rifles", 4, 5)
	b.resolve({gun.id: Order.ambush(2), a.id: Order.along(way(b, [Vector2i(5, 5), Vector2i(6, 5)]))})
	var fire := b.events.filter(func(e: Dictionary) -> bool: return e.t == "fire" and e.unit == gun.id)
	same(fire.map(func(e: Dictionary) -> Array: return [e.beat, e.damage]), [[4, 5], [6, 3]], "waits, then hits harder once")


func test_dig_in() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 2, 2)
	var t := put(b, 0, "tank", 2, 4)
	put(b, 1, "rifles", 15, 11)
	b.resolve({})
	same([a.dug_in, t.dug_in], [true, false], "after a full turn")
	b.resolve({a.id: Order.along(way(b, [Vector2i(3, 2)]))})
	yes(not a.dug_in, "until it moves")


func test_broken_leave_over_own_edge() -> void:
	var b := field()
	var a := put(b, 0, "scouts", 1, 5)
	put(b, 1, "rifles", 15, 11)
	a.suppression = 20
	a.broken = true
	b.resolve({a.id: Order.along(way(b, [Vector2i(2, 5)]))})
	yes(not a.alive, "gone")
	yes(b.events.any(func(e: Dictionary) -> bool: return e.t == "left"), "left, not destroyed")


func test_take_and_hold() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 14, 0)
	put(b, 1, "rifles", 1, 11)
	b.resolve({a.id: Order.along(way(b, [Vector2i(15, 0)]))})
	same(b.winner, 0, "taken")
	var h := field({}, {"attacker": 1, "turns": 1, "immediate": false})
	h.owner = 0
	put(h, 0, "rifles", 1, 1)
	put(h, 1, "rifles", 1, 11)
	h.resolve({})
	same(h.winner, 0, "held to the last turn")
