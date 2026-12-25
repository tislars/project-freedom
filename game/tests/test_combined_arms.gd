extends TestSuite
## Section 4 of the design, "Combined arms": riding on a tank, shells that scouts guide, and an overrun (ADR-045).


## A row of hexes to the east.
static func _east(b: Battle, from: int, r: int, n: int) -> PackedInt32Array:
	return way(b, range(1, n + 1).map(func(i: int) -> Vector2i: return Vector2i(from + i, r)))


static func _road(r: int, but: Dictionary = {}) -> Dictionary:
	var all := {}
	for c in 16:
		all[Vector2i(c, r)] = "="
	return all.merged(but, true)


## Your tanks on a road with rifles behind them, and an enemy far away.
func _column(more: Dictionary = {}) -> Battle:
	var b := field(_road(5, more))
	put(b, 0, "tank", 2, 5)
	put(b, 0, "rifles", 1, 5)
	put(b, 1, "mortar", 15, 11)
	return b


## Walls the hexes beside this one with water, but not these.
static func _moat(c: int, r: int, open: Array = []) -> Dictionary:
	var m := BattleMap.new(range(12).map(func(_r: int) -> String: return ".".repeat(16)))
	var all := {}
	for h in m.near.slice(m.at(c, r) * 6, m.at(c, r) * 6 + 6):
		var v := Vector2i(h % 16, h / 16)
		if not v in open:
			all[v] = "~"
	return all


static func _said(b: Battle, what: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.t == what)


static func _beats(b: Battle, what: String) -> Array:
	return _said(b, what).map(func(e: Dictionary) -> int: return e.beat)


# --- Riding ---


func test_riders_go_as_far_as_the_tank() -> void:
	var b := _column()
	b.resolve({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0)})
	same(b.units[0].hex, b.map.at(10, 5), "eight hexes in five beats")
	same(b.units[1].hex, b.map.at(9, 5), "off behind the tank")
	same(b.units[1].on, -1, "off")
	same(_beats(b, "off"), [6], "on the last beat")
	yes(not _said(b, "move").any(func(e: Dictionary) -> bool: return e.unit == 0 and e.beat == 1), "the tank waits a beat for them")
	yes(not b.units[1].dug_in, "not dug in")


func test_riders_get_off_on_the_chosen_beat_near_the_chosen_hex() -> void:
	var b := _column()
	b.resolve({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0, 3, b.map.at(5, 3))})
	same(_beats(b, "off"), [3], "beat")
	same(b.map.gap(b.units[1].hex, b.map.at(5, 3)), 1, "as close as they can get: %d" % b.units[1].hex)
	same(b.units[0].hex, b.map.at(10, 5), "the tank goes on")


func test_riders_do_not_get_off_in_the_way_of_their_tank() -> void:
	var b := _column()
	b.resolve({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0, 3, b.map.at(12, 5))})
	yes(b.units[1].hex / 16 != 5, "beside the road")
	same(_said(b, "blocked"), [], "nobody waits")


func test_riders_do_nothing_else_that_turn() -> void:
	var b := _column()
	var foe := put(b, 1, "mortar", 2, 3)
	b.resolve({1: Order.ride(0, 2)})
	same(b.map.gap(b.units[1].hex, foe.hex), 2, "an enemy in range")
	yes(not _said(b, "fire").any(func(e: Dictionary) -> bool: return e.unit == 1), "they don't fire")
	b.units[1].facing = b.map.toward(b.units[1].hex, foe.hex)
	b.resolve({})
	yes(_said(b, "fire").any(func(e: Dictionary) -> bool: return e.unit == 1), "but they do the next turn")


func test_who_can_ride() -> void:
	var b := _column()
	var engineers := put(b, 0, "engineers", 2, 4)
	var gun := put(b, 0, "mg", 3, 5)
	var far := put(b, 0, "rifles", 6, 8)
	same(b.problem(engineers, Order.ride(0)), "", "engineers")
	yes(b.problem(gun, Order.ride(0)) != "", "not a machine gun")
	yes(b.problem(far, Order.ride(0)) != "", "not from a distance")
	yes(b.problem(b.units[1], Order.ride(gun.id)) != "", "only on tanks")
	yes(b.problem(b.units[1], Order.ride(0, 1)) != "", "beat 1 is for climbing on")
	yes(b.problem(engineers, Order.ride(0), {1: Order.ride(0)}) != "", "one unit per tank")
	b.units[1].suppression = Unit.PINNED
	yes(b.problem(b.units[1], Order.ride(0)) != "", "not when pinned")
	b.units[0].suppression = Unit.PINNED
	yes(b.problem(engineers, Order.ride(0)) != "", "not on pinned tanks")
	b = _column()
	engineers = put(b, 0, "engineers", 2, 4)
	b.resolve({1: Order.ride(0), engineers.id: Order.ride(0)})
	same(_said(b, "off").map(func(e: Dictionary) -> int: return e.unit), [1], "the second stays where it is")


func test_a_hit_on_the_tank_throws_them_off() -> void:
	var b := _column()
	put(b, 1, "atgun", 9, 5)
	b.resolve({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0)})
	same(_beats(b, "off"), _beats(b, "fire").slice(0, 1), "on the beat of the first hit")
	same(b.units[1].strength, 10, "they lose no strength")
	yes(_said(b, "state").any(func(e: Dictionary) -> bool: return e.unit == 1 and e.state == "Pinned"), "but they are pinned")
	yes(b.map.gap(b.units[1].hex, b.map.at(9, 5)) >= 3, "short of the gun")


func test_shells_hit_the_tank_and_not_its_riders() -> void:
	var b := _column()
	var mortar := put(b, 1, "mortar", 7, 5)
	b.resolve({mortar.id: Order.shell(b.units[0].hex, 1), 1: Order.ride(0)})
	same(b.units[1].strength, 10, "no strength")
	same(b.units[1].suppression, Battle.JOLT - Battle.RECOVERY, "only the jolt")
	same(_beats(b, "off"), [1], "off at once")


func test_fire_from_the_front_never_breaks_riders() -> void:
	for flank: bool in [false, true]:
		var b := _column()
		b.units[0].facing = 3 if flank else 0
		for r: int in [4, 6]:
			put(b, 1, "atgun", 5, r)
		b.resolve({1: Order.ride(0, 5)})
		same(_said(b, "state").any(func(e: Dictionary) -> bool: return e.unit == 1 and e.beat == 2 and e.state == "Broken"), flank, "two hits at once, from the side: %s" % flank)


func test_without_a_free_hex_they_stay_on() -> void:
	var b := field(_moat(5, 5, [Vector2i(4, 5)]))
	var tank := put(b, 0, "tank", 5, 5)
	var rifles := put(b, 0, "rifles", 4, 5)
	var guard := put(b, 0, "mg", 3, 5)
	put(b, 1, "mortar", 15, 11)
	b.resolve({rifles.id: Order.ride(tank.id, 6), guard.id: Order.along(way(b, [Vector2i(4, 5)]))})
	same([rifles.on, rifles.hex, rifles.dug_in], [tank.id, tank.hex, false], "still on it")
	same(b.unit_at(tank.hex), tank, "the hex counts as that of the tank")
	yes(b.problem(rifles, Order.hold()) != "", "they can only get off")
	same(b.problem(rifles, Order.ride(tank.id, 1)), "", "from beat 1")
	b.resolve({guard.id: Order.along(way(b, [Vector2i(3, 5)]))})
	same([rifles.on, rifles.hex], [-1, b.map.at(4, 5)], "off as soon as there is room")


func test_riders_of_a_lost_tank_are_left_on_its_hex() -> void:
	var b := _column()
	b.units[0].strength = 2
	put(b, 1, "atgun", 6, 5)
	b.resolve({1: Order.ride(0, 5)})
	yes(not b.units[0].alive, "the tank is lost")
	same([b.units[1].alive, b.units[1].on, b.units[1].hex], [true, -1, b.map.at(2, 5)], "the rifles are not")
	same(b.unit_at(b.map.at(2, 5)), b.units[1], "they stand there now")


func test_riders_get_off_tanks_that_break() -> void:
	var b := _column()
	b.units[0].suppression = 5
	var shells := Order.shell(b.units[0].hex, 1)
	b.resolve({put(b, 1, "mortar", 7, 5).id: shells, put(b, 1, "mortar", 7, 6).id: shells, 1: Order.ride(0, 5)})
	yes(_said(b, "state").any(func(e: Dictionary) -> bool: return e.unit == 0 and e.state == "Broken"), "the tank breaks")
	same(_beats(b, "off"), [1], "they are off before it flees")
	yes(_said(b, "off")[0].hex != b.map.at(2, 5), "on a hex of their own")


## Riders with nowhere to go, on a tank that is stormed: they go where it goes.
func test_riders_of_a_stormed_tank() -> void:
	for way_back: bool in [true, false]:
		for weak: bool in [false, true]:
			var open := [Vector2i(6, 5)] + ([Vector2i(4, 5)] if way_back else [])
			var b := field(_moat(5, 5, open))
			var tank := put(b, 0, "tank", 5, 5)
			var rifles := put(b, 0, "rifles", 5, 5)
			rifles.on = tank.id
			rifles.order = Order.ride(tank.id, 6)
			tank.suppression = 11
			tank.strength = 3 if weak else 10
			var foe := put(b, 1, "engineers", 6, 5)
			put(b, 1, "mortar", 15, 11)
			b.resolve({foe.id: Order.along(way(b, [Vector2i(5, 5)]), Order.ASSAULT), rifles.id: Order.ride(tank.id, 6)})
			same(foe.hex, b.map.at(5, 5), "stormed")
			same(tank.alive, way_back and not weak, "the tank")
			same(rifles.alive, way_back, "the rifles are lost only without a way back")
			if way_back:
				same(rifles.on, -1, "and get off")
				yes(rifles.pinned() or rifles.suppression == Battle.JOLT - Battle.RECOVERY, "shaken")
				yes(rifles.hex != foe.hex and (weak or rifles.hex != tank.hex), "nobody shares a hex")


func test_a_failed_storm_throws_them_off() -> void:
	var b := _column()
	var foe := put(b, 1, "mortar", 4, 5)
	b.resolve({0: Order.along(_east(b, 2, 5, 2), Order.ASSAULT), 1: Order.ride(0)})
	same(_beats(b, "repelled"), _beats(b, "off").slice(0, 1), "at once")
	yes(foe.hex == b.map.at(4, 5) and b.units[0].strength <= 6, "the storm failed")


func test_tank_and_riders_can_leave_over_an_exit() -> void:
	for broken: bool in [false, true]:
		var b := field(_moat(14, 5), {"places": [], "exits": [[14, 5]], "need": 3})
		var tank := put(b, 0, "tank", 14, 5)
		var rifles := put(b, 0, "rifles", 14, 5)
		rifles.on = tank.id
		put(b, 0, "mg", 1, 1)
		put(b, 1, "mortar", 1, 11)
		if broken:
			rifles.broken = true
			rifles.suppression = 16
		b.resolve({})
		same(b.out, 1 if broken else 2, "out")
		same([rifles.alive, rifles.on >= 0], [broken, not broken], "broken riders stay behind, on the ground")


func test_riders_of_a_tank_that_surrenders_stay_behind() -> void:
	var b := field()
	var tank := put(b, 0, "tank", 5, 5)
	var rifles := put(b, 0, "rifles", 5, 5)
	rifles.on = tank.id
	put(b, 1, "mortar", 15, 11)
	put(b, 1, "mg", 1, 5, 0)
	tank.broken = true
	tank.suppression = 16
	tank.cut = 1
	b._check_ways_home([PackedByteArray(range(192).map(func(h: int) -> int: return int(h % 16 == 2))), PackedByteArray()] as Array[PackedByteArray])
	yes(not tank.alive and rifles.alive, "only the tank surrenders")


func test_riders_do_not_close_a_way_home() -> void:
	var b := _column()
	b.resolve({1: Order.ride(0, 2)})
	var shut := WayHome.closed(b, 1, {1: true})
	same(shut[b.units[1].hex], 1, "only the hex they stand on")
	yes(shut.count(1) < WayHome.closed(b, 1).count(1), "they watch nothing in the turn that they ride")


func test_two_enemies_never_get_off_on_the_same_hex() -> void:
	var b := field()
	for side in 2:
		put(b, side, "tank", 4 + side * 2, 5)
		put(b, side, "rifles", 3 + side * 4, 5)
	var orders := {}
	for side in 2:
		orders[side * 2 + 1] = Order.ride(side * 2, 2, b.map.at(5, 5))
	b.resolve(orders)
	yes(b.units[1].hex != b.units[3].hex, "apart")
	yes(not _said(b, "off").any(func(e: Dictionary) -> bool: return e.hex == b.map.at(5, 5) and e.beat == 2), "nobody gets the hex they both want")


func test_riders_and_a_blast() -> void:
	for on_it: bool in [true, false]:
		var b := field(_road(5, {Vector2i(6, 4): "~", Vector2i(6, 5): "b", Vector2i(6, 6): "~"}), {"attacker": 1, "places": [], "need": 3, "exits": [[0, 5]], "charge": [["bridge", 6, 5]]})
		var tank := put(b, 1, "tank", 6 if on_it else 7, 5)
		var riders := put(b, 1, "rifles", 7 if on_it else 8, 5)
		b.after_beat = func() -> void:
			if b.beat == 2 and on_it:
				same([riders.strength <= 4, riders.broken, riders.on], [true, true, -1], "on the bridge it hits them like their tank")
			elif b.beat == 2:
				same([riders.strength, riders.suppression, tank.suppression], [10, 6, 6], "next to it it shakes them once")
		b.resolve({tank.id: Order.hold(), riders.id: Order.ride(tank.id), Battle.fuser(0): Order.fuse(b.map.at(6, 5), 2)})
		same(_said(b, "blast").size(), 1, "one blast")


func test_riders_do_not_look_for_a_charge() -> void:
	var b := field(_road(5, {Vector2i(6, 5): "b"}), {"attacker": 1, "places": [], "need": 3, "exits": [[0, 5]], "charge": [["bridge", 6, 5]]})
	var tank := put(b, 1, "tank", 6, 5)
	var riders := put(b, 1, "rifles", 8, 5)
	riders.hex = b.map.at(7, 5)
	b.resolve({tank.id: Order.hold(), riders.id: Order.ride(tank.id), Battle.fuser(0): Order.fuse(b.map.at(6, 5), 0)})
	same(_said(b, "pulled"), [], "they sit on the tank")
	same(b.charge.live, true, "still there")


func test_riders_can_get_off_on_an_empty_gun() -> void:
	var b := _column()
	b.guns[b.map.at(9, 5)] = {"kind": UnitType.MG, "facing": 0, "side": 1, "until": 9}
	b.resolve({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0, 6, b.map.at(9, 5))})
	same([b.units[1].hex, b.units[1].kind, b.guns.size()], [b.map.at(9, 5), UnitType.RIFLES, 1], "riders can get off on an empty gun, and man it next turn")
	same(b.problem(b.units[1], Order.man()), "", "they may")


func test_a_fire_lane_does_not_hit_riders() -> void:
	var b := _column()
	var gun := put(b, 1, "mg", 7, 3)
	b.units[0].hex = b.map.at(5, 5)
	b.units[1].hex = b.map.at(4, 5)
	var lane := way(b, [Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5)])
	b.resolve({0: Order.along(_east(b, 5, 5, 9)), 1: Order.ride(0), gun.id: Order.lane(lane, FireLane.facing_for(b.map, gun.hex, 0, lane))})
	yes(not _said(b, "lane").is_empty(), "the gun fires")
	yes(not _said(b, "lane").any(func(e: Dictionary) -> bool: return 1 in e.hits), "but not at them")


func test_the_radio_post_does_not_tell_of_riders() -> void:
	var b := field(_road(5), {}, "night")
	var tank := put(b, 1, "tank", 14, 5)
	var riders := put(b, 1, "rifles", 15, 5)
	put(b, 0, "mortar", 0, 0)
	riders.hex = tank.hex
	riders.on = tank.id
	riders.moved = true
	tank.moved = true
	b.reports[0] = b.turn
	b.look()
	same([b.known[0].has(tank.id), b.known[0].has(riders.id)], [true, false], "one unit on the move")
	riders.on = -1
	b.look()
	yes(b.known[0].has(riders.id), "on foot it hears them too")


func test_riders_withdraw_with_their_tank() -> void:
	var b := field(_road(5))
	var tank := put(b, 0, "tank", 0, 5)
	var riders := put(b, 0, "rifles", 1, 5)
	put(b, 0, "mortar", 8, 11)
	put(b, 1, "mortar", 15, 0)
	riders.hex = tank.hex
	riders.on = tank.id
	b.leaver = 0
	b.to_save = 3
	b._leave()
	same([tank.out, riders.out, b.to_save], [true, true, 1], "both count")


func test_riders_when_the_turn_is_stopped() -> void:
	var b := _column()
	var late := put(b, 0, "rifles", 6, 8)
	b.begin({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0)})
	b.play(Battle.STOP)
	late.hex = b.map.near[b.units[0].hex * 6 + 1]
	yes(b.problem(late, Order.ride(0)) != "", "nobody climbs on halfway")
	var places := b.ahead(b.units[0], b.units[0].order, true)
	var sooner := Order.ride(0, 4, b.map.at(5, 8))
	same(b.problem(b.units[1], sooner), "", "riders can get off sooner")
	b.redirect({1: sooner})
	b.play(4)
	same([b.units[1].on, b.units[0].hex], [-1, places[3]], "off on beat 4, where the tank was to be")
	yes(not b.units[1].stopped, "nothing went wrong")
	b.play(Battle.BEATS)
	same(b.units[0].hex, places[5], "and the tank goes on as foretold")


func test_riders_who_got_off_get_no_new_orders() -> void:
	var b := _column()
	b.begin({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0, 2)})
	b.play(Battle.STOP)
	same(b.units[1].on, -1, "off")
	yes(b.problem(b.units[1], Order.along(_east(b, 5, 6, 1))) != "", "they do nothing else this turn")


## Your tanks with riders on them already, in the middle of an empty field.
func _aboard(more: Dictionary = {}) -> Battle:
	var b := field(_road(5), more)
	put(b, 0, "tank", 5, 5)
	put(b, 0, "rifles", 4, 5)
	put(b, 1, "mortar", 15, 11)
	b.units[1].hex = b.units[0].hex
	b.units[1].on = 0
	return b


func test_a_lost_tank_and_lost_riders_leave_survivors() -> void:
	var b := _aboard()
	b._on.resize(b.map.count)
	b._hurt(b.units[0], Unit.MAX_STRENGTH, 0, true)
	b._hurt(b.units[1], Unit.MAX_STRENGTH, -1, true)
	var h := b.map.at(5, 5)
	same([b.wounded[0].hex, b.wounded[1].hex], [h, h], "both on the hex of the tank")


func test_only_the_tank_picks_up_survivors() -> void:
	for alone: bool in [false, true]:
		var b := _aboard()
		var tank := b.units[0]
		var riders := b.units[1]
		b.wounded[50] = {"hex": tank.hex, "side": 0, "kind": UnitType.RIFLES, "name": "3rd Rifles", "until": 9}
		tank.strength = 5
		riders.strength = 5
		if alone:
			tank.suppression = Unit.PINNED
		b._pick_up(riders)
		same(riders.strength, 5, "riders pick up nobody")
		b._pick_up(tank)
		same([tank.strength, b.wounded.is_empty()], [5, false] if alone else [7, true], "the tank does, unless it is pinned")


func test_riders_on_the_hex_of_their_lost_tank_can_pick_up_its_men() -> void:
	var b := _aboard()
	b.units[1].on = -1
	b.units[1].strength = 5
	b.units[0].alive = false
	b._leave_survivors(b.units[0], true)
	b._pick_up(b.units[1])
	same([b.units[1].strength, b.units[0].saved], [7, true], "they stand on the ground")


func test_a_plane_hits_the_tank_and_shakes_its_riders_once() -> void:
	var b := _aboard()
	b.beat = Flight.beat(b.map, b.map.at(5, 5), 0)
	b._on.resize(b.map.count)
	b.flights[1] = {"edge": "west", "mark": b.map.at(5, 5), "dir": 0}
	b._land_shells([])
	same([b.units[0].strength < 10, b.units[1].strength, b.units[1].suppression], [true, 10, Battle.JOLT], "like any other hit")


func test_prisoners_do_not_tell_of_riders() -> void:
	var b := _aboard()
	b._talk(1, b.map.at(8, 5))
	same([b.known[1].has(0), b.known[1].has(1)], [true, false], "one unit there")


func test_papers_of_a_rider() -> void:
	for far: int in [2, 1]:
		var b := _aboard({"places": [{"name": "Halden", "hexes": [[12, 1]]}, {"name": "Harsk", "hexes": [[12, 10]]}]})
		put(b, 1, "mortar", 5 + far, 5)
		Satchel.write(b, 0, Order.satchel(1, 1))
		Satchel.search(b)
		same(b.satchels[0].found > 0, far == 1, "an enemy at %d from the tank" % far)


func test_a_tank_with_new_orders_keeps_its_riders() -> void:
	var b := _column()
	b.begin({0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0)})
	b.play(Battle.STOP)
	var at := b.units[0].hex % 16
	b.redirect({0: Order.along(_east(b, at, 5, 1), Order.MOVE, 4)})
	same(b.units[1].on, 0, "still on")
	b.play(Battle.BEATS)
	same([b.units[0].hex, b.units[1].hex, b.units[1].on], [b.map.at(at + 1, 5), b.map.at(at, 5), -1], "and off on beat 6, behind it")


func test_everyone_fires_at_a_loaded_tank_first() -> void:
	var b := field()
	var tank := put(b, 0, "tank", 5, 5)
	var rifles := put(b, 0, "rifles", 4, 5)
	var near := put(b, 0, "mg", 7, 5)
	var foe := put(b, 1, "mg", 8, 5)
	b.resolve({rifles.id: Order.ride(tank.id, 6)})
	var shots := _said(b, "fire").filter(func(e: Dictionary) -> bool: return e.unit == foe.id).map(func(e: Dictionary) -> int: return e.target)
	same(shots[0], tank.id, "the tank with riders")
	same(shots[1], near.id, "then the nearest again")


func test_riders_are_seen_with_their_tank() -> void:
	for near: bool in [true, false]:
		var b := field(_moat(5, 5).merged({Vector2i(5, 5): "f"}))
		var tank := put(b, 0, "tank", 5, 5)
		var rifles := put(b, 0, "rifles", 5, 5)
		rifles.on = tank.id
		put(b, 1, "scouts", 9 if near else 12, 5)
		b.look()
		same(b.known[1].has(rifles.id), b.known[1].has(tank.id), "both or neither")
		same(b.known[1].has(rifles.id), near, "in a forest only from nearby")
		var v := b.view(1)
		if near:
			same([v.unit(tank.id).hex, v.unit(rifles.id).on, v.unit(rifles.id).hex], [tank.hex, tank.id, tank.hex], "the view has them on the tank")
			tank.fired = true
			b.units[2].hex = b.map.at(12, 5)
			b.look()
			same(b.known[1][rifles.id].seen, true, "a tank that fires shows its riders")


func test_riders_of_a_heard_tank_stay_where_they_were_seen() -> void:
	var b := _column()
	b.resolve({1: Order.ride(0)})
	b.known[1] = {}
	for u: Unit in [b.units[0], b.units[1]]:
		var s := Sighting.new()
		s.id = u.id
		s.kind = u.kind
		s.turn = b.turn
		s.hex = b.map.at(3, 3) if u.id == 1 else b.map.at(4, 4)
		s.on = 0 if u.id == 1 else -1
		b.known[1][u.id] = s
	same(b.view(1).unit(1).on, -1, "a contact of its own, not on a tank elsewhere")


func test_the_forecast_tells_when_they_get_off() -> void:
	var b := _column()
	b.look()
	var f := Forecast.make(b, 0, {0: Order.along(_east(b, 2, 5, 12)), 1: Order.ride(0, 4)}, {}, {})
	same(f.outcomes.get(1), "Gets off, beat 4", "outcome")
	yes((f.reasons.get(1, "") as String).contains("gets off the tank on beat 4"), "reason: %s" % f.reasons)
	put(b, 1, "atgun", 6, 5)
	b.look()
	f = Forecast.make(b, 0, {1: Order.ride(0, 6)}, {}, {})
	yes((f.reasons.get(1, "") as String).contains("pinned on beat 2 by the enemy anti-tank gun"), "who did it: %s" % f.reasons)


func test_ahead_is_where_the_tank_comes() -> void:
	for start: int in [1, 3]:
		for kind: int in [Order.MOVE, Order.RUSH]:
			var b := _column({Vector2i(8, 5): "."})
			var o := Order.along(_east(b, 2, 5, 12), kind, start)
			var want := b.ahead(b.units[0], o, true)
			var got := PackedInt32Array()
			b.after_beat = func() -> void: got.append(b.units[0].hex)
			b.resolve({0: o, 1: Order.ride(0)})
			same(got, want, "start %d, kind %d" % [start, kind])


func test_a_ride_replays_from_the_save() -> void:
	var o := Order.from_dict(JSON.parse_string(JSON.stringify(Order.ride(7, 4, 33).to_dict())))
	same([o.type, o.who, o.start, o.target], [12, 7, 4, 33], "ride")
	same(Order.from_dict(JSON.parse_string(JSON.stringify(Order.guided(7, 33, 2).to_dict()))).who, 7, "guided shells")
	same(Order.NAMES[Order.RIDE], "Ride", "name")


# --- The enemy ---


func test_the_enemy_rides_in_an_attack() -> void:
	var b := field(_road(5), {"attacker": 1, "places": [{"name": "Halden", "hexes": [[0, 5]]}]})
	put(b, 1, "tank", 14, 5)
	var rifles := put(b, 1, "rifles", 15, 5)
	put(b, 0, "mortar", 1, 11)
	b.look()
	var ai := AI.new()
	b.turn = 5
	var orders := ai.plan(b.view(1), 1, 0)
	same((orders[rifles.id] as Order).type, Order.RIDE, "with the plan " + ai.name)


func test_the_enemy_gets_off_before_a_known_gun() -> void:
	var b := field(_road(5), {"attacker": 1, "places": [{"name": "Halden", "hexes": [[2, 5]]}]})
	var tank := put(b, 1, "tank", 14, 5)
	var rifles := put(b, 1, "rifles", 15, 5)
	var gun := put(b, 0, "atgun", 6, 5)
	b.look()
	var known := b.view(1)
	known.units.append(gun.copy())
	var ai := AI.new()
	ai.plan(known, 1, 0)
	var orders := {tank.id: Order.along(way(b, range(13, 3, -1).map(func(c: int) -> Vector2i: return Vector2i(c, 5)))), rifles.id: Order.along(way(b, [Vector2i(14, 5), Vector2i(13, 5), Vector2i(12, 5), Vector2i(11, 5), Vector2i(10, 5), Vector2i(9, 5), Vector2i(8, 5), Vector2i(7, 5)]))}
	var ride: Order = ai._ride(orders)[rifles.id]
	same(ride.type, Order.RIDE, "it still rides")
	var there := b.ahead(tank, orders[tank.id], true)[ride.start - 1]
	yes(b.map.gap(there, gun.hex) > gun.type.range_max, "out of range: beat %d" % ride.start)


# --- Called fire ---


## Your mortar and scouts, and enemy rifles that take a step to the north-west on beat 2.
func _hunt() -> Battle:
	var b := field()
	put(b, 0, "mortar", 2, 5)
	put(b, 0, "scouts", 4, 8)
	put(b, 1, "rifles", 8, 5)
	b.look()
	return b


func _guided(b: Battle) -> Order:
	return Order.guided(2, b.units[2].hex, 3)


func _landed(b: Battle, more: Dictionary, path: Array = [Vector2i(9, 5)]) -> int:
	b.resolve({0: _guided(b), 2: Order.along(way(b, path), Order.MOVE)}.merged(more, true))
	return _said(b, "barrage")[0].to


func test_guided_shells_follow_the_enemy() -> void:
	var b := _hunt()
	same(_landed(b, {}), b.map.at(9, 5), "one hex on")
	b = _hunt()
	b.units[2].type = UnitType.all[UnitType.SCOUTS]
	same(_landed(b, {}, [Vector2i(9, 5), Vector2i(10, 5), Vector2i(11, 5)]), b.map.at(8, 5), "too far: where it was")
	b = _hunt()
	b.units[0].hex = b.map.at(1, 5)
	same(_landed(b, {}), b.map.at(8, 5), "out of range: where it was")


func test_only_scouts_that_hold_still_guide() -> void:
	var b := _hunt()
	same(b.guide(0, b.units[2]), b.units[1], "scouts")
	same(b.guide(0, b.units[2], {1: Order.along(way(b, [Vector2i(5, 8)]))}), null, "not with an order to move")
	same(_landed(b, {1: Order.along(way(b, [Vector2i(5, 8)]))}), b.map.at(8, 5), "they moved")
	b = _hunt()
	b.units[1].broken = true
	same(_landed(b, {}), b.map.at(8, 5), "broken")
	b = _hunt()
	b.units[1].kind = UnitType.RIFLES
	b.units[1].type = UnitType.all[UnitType.RIFLES]
	same(_landed(b, {}), b.map.at(8, 5), "rifles can't")
	b = _hunt()
	b.map = field({Vector2i(9, 5): "f"}).map
	same(_landed(b, {}), b.map.at(8, 5), "out of their sight")


func test_shells_only_follow_an_enemy() -> void:
	var b := _hunt()
	yes(b.problem(b.units[0], Order.guided(1, b.map.at(8, 5), 2)) != "", "not a friend")
	yes(b.problem(b.units[0], Order.guided(99, b.map.at(8, 5), 2)) != "", "not nobody")
	same(b.problem(b.units[0], _guided(b)), "", "an enemy")


# --- Overrun ---


## A tank next to an enemy in this state, with more path behind it.
func _overrun(kind: String, suppression: int, ground: String = ".", type: String = "tank") -> Battle:
	var b := field({Vector2i(6, 5): ground})
	put(b, 0, type, 5, 5)
	var foe := put(b, 1, kind, 6, 5)
	foe.suppression = suppression
	foe.broken = suppression >= Unit.BROKEN
	b._on.resize(b.map.count)
	b._on.fill(-1)
	b._on[b.units[0].hex] = 0
	b._on[foe.hex] = 1
	b.units[0].order = Order.along(_east(b, 5, 5, 4), Order.ASSAULT)
	b.beat = 1
	b._assault(0)
	return b


func test_tanks_roll_on_over_a_broken_unit() -> void:
	var b := _overrun("rifles", 12)
	same(b.units[0].hex, b.map.at(6, 5), "takes the hex")
	yes(b.units[0].walking(), "and goes on")
	yes(b.units[1].hex != b.map.at(7, 5) and b.units[1].hex != b.map.at(6, 5), "the broken unit makes way")
	same(b.units[1].strength, 6, "for the usual loss")
	b.resolve({})
	same(b.units[0].hex, b.map.at(9, 5), "to the end of its path")


func test_everyone_else_stops_after_a_storm() -> void:
	yes(not _overrun("rifles", 6).units[0].walking(), "a pinned unit")
	yes(not _overrun("rifles", 12, "f").units[0].walking(), "in a forest")
	yes(not _overrun("rifles", 12, "v").units[0].walking(), "in a village")
	yes(not _overrun("tank", 12).units[0].walking(), "a tank")
	yes(not _overrun("rifles", 12, ".", "rifles").units[0].walking(), "rifles that storm")
	same(_overrun("rifles", 6).units[1].hex, 5 * 16 + 7, "pushed straight back")
