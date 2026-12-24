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
	same(fire.map(func(e: Dictionary) -> Array: return [e.beat, e.damage]), [[4, 4], [6, 2]], "waits, then hits harder once")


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
	put(h, 0, "rifles", 1, 1)
	put(h, 1, "rifles", 1, 11)
	h.resolve({})
	same(h.winner, 0, "held to the last turn")


func test_the_objective_must_be_held_two_turns() -> void:
	var b := field({}, {"hold_turns": 2})
	var a := put(b, 0, "rifles", 14, 0)
	put(b, 1, "rifles", 1, 11)
	b.resolve({a.id: Order.along(way(b, [Vector2i(15, 0)]))})
	same([b.owner, b.held, b.winner], [0, 1, -1], "taken, not won")
	same(b.copy().held, 1, "a copy knows")
	same(b.view(0).held, 1, "a view knows")
	b.resolve({})
	same(b.winner, 0, "won")


func test_leaving_the_objective_starts_the_count_again() -> void:
	var b := field({}, {"hold_turns": 2})
	var a := put(b, 0, "rifles", 15, 0)
	put(b, 1, "rifles", 1, 11)
	b.resolve({})
	b.resolve({a.id: Order.along(way(b, [Vector2i(14, 0)]))})
	same([b.held, b.winner], [0, -1], "count")


func test_taking_it_on_the_last_turn_is_too_late() -> void:
	var b := field({}, {"hold_turns": 2, "turns": 1})
	put(b, 0, "rifles", 15, 0)
	put(b, 1, "rifles", 1, 11)
	b.resolve({})
	same(b.winner, 1, "winner")


const PLACES := {"hold_turns": 2, "places": [{"name": "Ostrel", "hexes": [[15, 0]]}, {"name": "Wickmoor", "hexes": [[15, 8]]}]}


func test_one_of_two_places_is_not_enough() -> void:
	var b := field({}, PLACES)
	put(b, 0, "rifles", 15, 0)
	put(b, 1, "rifles", 1, 11)
	b.resolve({})
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "objective").map(func(e: Dictionary) -> Array: return [e.place, e.side]), [[0, 0]], "the event names the place")
	same([Array(b.owners), b.owner, b.held], [[0, 1], 1, 0], "one each: the defender still has it")
	same([Array(b.copy().owners), Array(b.view(0).owners)], [[0, 1], [0, 1]], "a copy and a view know")
	for t in 7:
		b.resolve({})
	same(b.winner, 1, "the defender wins when time runs out")


func test_both_places_must_be_held_in_the_same_turns() -> void:
	var b := field({}, PLACES)
	put(b, 0, "rifles", 15, 0)
	var second := put(b, 0, "rifles", 14, 8)
	put(b, 1, "rifles", 1, 11)
	b.resolve({})
	b.resolve({second.id: Order.along(way(b, [Vector2i(15, 8)]))})
	same([Array(b.owners), b.owner, b.held, b.winner], [[0, 0], 0, 1, -1], "both for one turn")
	b.resolve({})
	same(b.winner, 0, "both for two turns")


func test_a_place_everyone_left_keeps_its_owner() -> void:
	var b := field({}, PLACES)
	var first := put(b, 0, "rifles", 15, 0)
	put(b, 0, "rifles", 15, 8)
	put(b, 1, "rifles", 1, 11)
	b.resolve({})
	b.resolve({first.id: Order.along(way(b, [Vector2i(14, 0)]))})
	same([Array(b.owners), b.owner, b.alone_in(0)], [[0, 0], 0, -1], "still theirs")
	same([b.held, b.winner], [0, -1], "but nobody stands there, so the count starts again")


func test_one_of_two_places_can_be_enough() -> void:
	var b := field({}, PLACES.merged({"need": 1}))
	put(b, 0, "rifles", 15, 8)
	put(b, 1, "rifles", 1, 11)
	b.resolve({})
	same([Array(b.owners), b.owner, b.held], [[1, 0], 0, 1], "one is what it needs")
	b.resolve({})
	same(b.winner, 0, "won")


func test_the_defender_of_two_places_loses_only_when_both_fall() -> void:
	for taken: int in [1, 2]:
		var b := field({}, PLACES.merged({"attacker": 1, "turns": 1, "immediate": false}, true))
		put(b, 0, "rifles", 1, 11)
		for i in taken:
			put(b, 1, "rifles", 15, i * 8)
		b.resolve({})
		same(b.winner, taken - 1, "%d taken" % taken)


func test_a_follower_does_not_stop_an_assault() -> void:
	# Whichever side comes first in the list of units.
	for side in 2:
		var b := field()
		var foe := put(b, 1 - side, "rifles", 6, 5)
		var first := put(b, side if side == 0 else 0, "rifles", 5 if side == 0 else 7, 5)
		var second := put(b, 1, "rifles", 7 if side == 0 else 5, 5)
		var a := first if side == 0 else second
		foe.suppression = 11
		b.resolve({first.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT if a == first else Order.MOVE),
			second.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT if a == second else Order.MOVE)})
		yes(b.events.any(func(e: Dictionary) -> bool: return e.t == "stormed" and e.target == foe.id), "side %d storms" % side)
		same(a.hex, b.map.at(6, 5), "side %d takes the hex" % side)


func test_machine_guns_pin_more_than_they_kill() -> void:
	var b := field()
	var foe := put(b, 1, "mortar", 8, 5)
	put(b, 0, "mg", 5, 5)
	b.resolve({})
	same([foe.strength, foe.suppression], [4, 9 - 4], "three volleys: 2 damage, 3 suppression")
	b = field()
	foe = put(b, 1, "tank", 8, 5, 0)
	put(b, 0, "mg", 5, 5)
	b.resolve({})
	same(foe.suppression, 6 - 4, "no extra suppression on armour")


func test_broken_units_lose_their_cover() -> void:
	var b := field({Vector2i(8, 5): "v"})
	var foe := put(b, 1, "rifles", 8, 5)
	foe.dug_in = true
	same(b.protection(foe, b.map.at(5, 5)), 3, "steady")
	foe.broken = true
	same(b.protection(foe, b.map.at(5, 5)), 0, "broken")


func test_suppression_has_a_limit() -> void:
	var b := field({Vector2i(9, 5): "~"})
	var foe := put(b, 1, "tank", 8, 5, 0)
	put(b, 0, "tank", 5, 5)
	put(b, 0, "tank", 5, 6)
	b.after_beat = func() -> void: yes(foe.suppression <= Unit.MOST_SUPPRESSION, "beat %d" % b.beat)
	b.resolve({})


func test_broken_units_step_aside_when_the_way_back_is_taken() -> void:
	# Both hexes closer to the edge are taken, but one next to it is just as close.
	var b := field()
	var foe := put(b, 1, "rifles", 8, 5)
	var home := b.map.home[1 * 2 + 1]
	var start := foe.hex
	for d in 6:
		var h := b.map.near[start * 6 + d]
		if home[h] < home[start]:
			b.add(1, UnitType.RIFLES, h, 3)
	foe.suppression = 16
	foe.broken = true
	b.resolve({})
	yes(foe.hex != start, "gives up the hex")


func test_steady_enemies_are_shot_first() -> void:
	var b := field()
	var a := put(b, 0, "mg", 5, 5)
	var near := put(b, 1, "rifles", 6, 5)
	var far := put(b, 1, "rifles", 8, 5)
	near.broken = true
	near.suppression = 16
	same(b._target(a), far, "the broken one is left alone")
	far.alive = false
	same(b._target(a), near, "unless it is the only one")


func test_a_chosen_target_comes_first() -> void:
	var b := field()
	var a := put(b, 0, "mg", 5, 5)
	var near := put(b, 1, "rifles", 7, 4)
	var far := put(b, 1, "rifles", 8, 5)
	b.resolve({a.id: Order.hold().aimed_at(far.id)})
	var shot := b.events.filter(func(e: Dictionary) -> bool: return e.t == "fire" and e.unit == a.id)
	yes(shot.size() == 3 and shot.all(func(e: Dictionary) -> bool: return e.target == far.id), "every volley")
	b.resolve({})
	same(a.aim, far.id, "it remembers")
	far.hex = b.map.at(15, 11)
	same(b._target(a), near, "out of reach: the usual choice")


func test_smoke() -> void:
	var b := field()
	var gun := put(b, 1, "mg", 8, 5)
	var a := put(b, 0, "rifles", 5, 5)
	var m := put(b, 0, "mortar", 1, 8)
	b.resolve({m.id: Order.shell(b.map.at(6, 5), 1, Order.SMOKE)})
	same(a.strength, 10, "hidden behind the smoke")
	same([a.suppression, gun.suppression], [0, 0], "and smoke does no harm")
	b.resolve({})
	same(a.strength, 10, "it lasts through the next turn")
	yes(b.smoke.is_empty(), "then it is gone")
	b.resolve({})
	yes(a.strength < 10, "in sight again")
	b.smoke = {gun.hex: 99}
	yes(not b.can_see_hex(put(b, 0, "rifles", 4, 5), gun.hex, b._hides(gun.hex)), "in smoke a unit is hidden, like in a forest")


func test_fall_back() -> void:
	var b := field()
	var a := put(b, 0, "rifles", 6, 5)
	var r := put(b, 0, "rifles", 6, 8)
	put(b, 1, "rifles", 15, 11)
	var path := [Vector2i(5, 5), Vector2i(4, 5), Vector2i(3, 5), Vector2i(2, 5)]
	b.resolve({a.id: Order.along(way(b, path), Order.FALL_BACK), r.id: Order.along(way(b, [Vector2i(5, 8), Vector2i(4, 8), Vector2i(3, 8), Vector2i(2, 8)]))})
	same([a.hex, a.facing], [b.map.at(4, 5), 0], "one slower, still facing east")
	same([r.hex, r.facing], [b.map.at(3, 8), 3], "a normal move turns its back")


func test_anti_tank_gun() -> void:
	var b := field()
	var gun := put(b, 0, "atgun", 5, 5)
	var foe := put(b, 1, "tank", 9, 5)
	b.resolve({})
	same(foe.strength, 1, "three volleys of 5 against armour 2")
	same(gun.strength, 10, "out of the tanks' range")


func test_a_moving_unit_turns_to_its_target() -> void:
	var b := field()
	var a := put(b, 0, "mg", 4, 5)
	var far := put(b, 1, "rifles", 8, 4)
	put(b, 1, "rifles", 4, 7)
	b.resolve({a.id: Order.along(way(b, [Vector2i(5, 5)])).aimed_at(far.id)})
	var shot := b.events.filter(func(e: Dictionary) -> bool: return e.t == "fire" and e.unit == a.id)
	yes(not shot.is_empty() and shot.all(func(e: Dictionary) -> bool: return e.target == far.id), "fires at the target: %s" % str(shot))


func test_choosing_a_target_does_not_reset_an_ambush() -> void:
	var b := field()
	var gun := put(b, 0, "mg", 5, 5)
	var foe := put(b, 1, "rifles", 7, 5)
	var o := Order.ambush(2, 0)
	b.give(gun, o)
	gun.sprung = true
	b.give(gun, o.aimed_at(foe.id))
	yes(gun.sprung, "still sprung")
	b.give(gun, Order.ambush(3, 0))
	yes(not gun.sprung, "another ambush starts fresh")
