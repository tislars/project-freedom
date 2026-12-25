extends TestSuite
## Section 4 of the design, "The stopwatch": stop a turn after beat 3, and give two units new orders (ADR-049).


## Your tanks drive east along the middle row, towards an anti-tank gun in a wood that only shows itself nearby.
func _road() -> Battle:
	var b := field({Vector2i(8, 5): "f"})
	put(b, 0, "tank", 3, 5)
	put(b, 0, "rifles", 1, 8)
	put(b, 0, "rifles", 1, 10)
	put(b, 1, "atgun", 8, 5)
	b.look()
	return b


func _drive(b: Battle) -> Dictionary:
	return {0: Order.along(way(b, range(4, 8).map(func(c: int) -> Vector2i: return Vector2i(c, 5))))}


func _halfway(b: Battle, orders: Dictionary) -> Array[Dictionary]:
	var foreseen := Stopwatch.foresee(b, 0, orders)
	b.begin(orders)
	b.play(Battle.STOP)
	return Stopwatch.surprises(b, 0, foreseen)


static func _state_of(b: Battle) -> Array:
	return b.units.map(func(u: Unit) -> Array: return [u.hex, u.facing, u.strength, u.suppression, u.alive, u.points, u.order.to_dict()]) + [b.turn, b.command, b.events]


func test_a_new_enemy_close_by_is_unexpected() -> void:
	var b := _road()
	yes(b.known[0].is_empty(), "nobody knows of the gun")
	var why := _halfway(b, _drive(b))
	yes(why.any(func(s: Dictionary) -> bool: return s.text == "New" and s.unit == 3), "the gun shows itself: %s" % [why])
	yes(b.stopped(), "the turn waits after beat 3")


func test_a_new_enemy_far_away_is_not() -> void:
	var b := field({Vector2i(5, 2): "f"})
	put(b, 0, "scouts", 1, 5)
	put(b, 1, "rifles", 14, 5)
	b.look()
	yes(b.known[0].is_empty(), "out of sight")
	var why := _halfway(b, {0: Order.along(way(b, [Vector2i(2, 5), Vector2i(3, 5)]))})
	yes(not b.known[0].is_empty(), "now in sight")
	same(why, [] as Array[Dictionary], "but too far to matter")


func test_what_the_forecast_said_is_not_unexpected() -> void:
	var b := field()
	put(b, 0, "rifles", 5, 5)
	put(b, 1, "mg", 7, 5)
	put(b, 1, "mg", 7, 6)
	b.units[0].suppression = 3
	b.look()
	same(_halfway(b, {}), [] as Array[Dictionary], "pinned as it was told")
	yes(b.units[0].pinned(), "it is pinned")
	same(Stopwatch.surprises(b, 0, {}), [{"unit": 0, "hex": b.units[0].hex, "text": "Pinned"}] as Array[Dictionary], "unless nobody had said so")
	same(Stopwatch.surprises(b, 0, {0: "Broken"}), [] as Array[Dictionary], "better than foreseen is no reason")


func test_a_unit_that_is_stopped_is_unexpected() -> void:
	var b := field()
	put(b, 0, "scouts", 3, 5)
	put(b, 1, "scouts", 8, 5)
	b.look()
	var why := _halfway(b, {0: Order.along(way(b, [Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5)])), 1: Order.along(way(b, [Vector2i(7, 5), Vector2i(6, 5), Vector2i(5, 5)]))})
	yes(b.units[0].stopped and why.any(func(s: Dictionary) -> bool: return s.text == "Stopped"), "both wanted the same hex: %s" % [why])


func test_going_on_is_the_same_turn_and_free() -> void:
	var whole := _road()
	whole.resolve(_drive(whole))
	var b := _road()
	_halfway(b, _drive(b))
	b.redirect({})
	b.play(Battle.BEATS)
	same(_state_of(b), _state_of(whole), "the same turn")
	same(b.command, PackedInt32Array([3, 3]), "nothing used")


func test_new_orders_start_on_beat_4_and_cost_the_stopwatch() -> void:
	var b := _road()
	_halfway(b, _drive(b))
	b.units[0].suppression = 0  # Or the gun pins them first.
	var at := b.units[0].hex
	b.redirect({0: Order.along(way(b, [Vector2i(at % 16 - 1, 5)]), Order.FALL_BACK), 1: Order.along(way(b, [Vector2i(2, 8)]))})
	same(b.command, PackedInt32Array([2, 3]), "paid, and the enemy pays nothing")
	same(b.units[0].order.start, 4, "from beat 4")
	b.play(Battle.BEATS)
	same(b.units[0].hex, at - 1, "the tanks fell back")
	same(b.units[0].facing, 0, "with their front to the gun")
	same(b.units[1].hex, b.map.at(2, 8), "and the rifles moved")
	b.command[0] = 0
	_halfway(b, {})
	b.redirect({1: Order.along(way(b, [Vector2i(3, 8)]))})
	b.play(Battle.BEATS)
	same(b.units[1].hex, b.map.at(2, 8), "not without a point")


func test_two_units_at_most_and_none_that_is_broken() -> void:
	var b := _road()
	b.units[1].broken = true
	b.units[1].suppression = 16
	_halfway(b, {})
	var go := func(id: int) -> Order: return Order.along(PackedInt32Array([b.units[id].hex + 1]))
	yes(b.problem(b.units[1], go.call(1)) != "", "a broken unit doesn't listen")
	put(b, 0, "rifles", 4, 10)
	var three := {0: go.call(0), 2: go.call(2), 4: go.call(4)}
	same(b.problem(b.units[4], three[4], {0: three[0], 2: three[2]}), "Only two units can get new orders now", "refused")
	same(b.problem(b.units[2], three[2], {0: three[0], 2: three[2]}), "", "but one of the two can change")
	b.redirect(three)
	yes(b.units[0].walking() and b.units[2].walking() and not b.units[4].walking(), "only the first two")


func test_the_first_becomes_a_contact() -> void:
	var b := field()
	put(b, 0, "rifles", 1, 1)
	put(b, 0, "rifles", 1, 9)
	put(b, 1, "rifles", 14, 5)
	b.look()
	b.begin({})
	b.play(Battle.STOP)
	yes(b.known[1].is_empty(), "the enemy sees nobody")
	b.redirect({1: Order.hold(1), 0: Order.hold(1)})
	same(b.known[1].keys(), [1], "it hears the first one")
	yes(b.known[1][1].seen and b.events.any(func(e: Dictionary) -> bool: return e.t == "radio" and e.unit == 1), "and knows who it is")
	b.play(Battle.BEATS)
	yes(b.known[1].has(1) and not b.known[1][1].seen, "it stays a contact")


func test_shells_only_once_a_turn_and_no_bridge() -> void:
	var b := field({Vector2i(5, 5): "~"})
	put(b, 0, "mortar", 4, 8)
	put(b, 0, "engineers", 4, 5)
	put(b, 0, "mortar", 4, 10)
	put(b, 1, "rifles", 8, 8)
	b.look()
	b.begin({0: Order.shell(b.map.at(8, 8), 2), 2: Order.shell(b.map.at(8, 8), 5)})
	b.play(Battle.STOP)
	yes(b.problem(b.units[0], Order.shell(b.map.at(9, 8), 5)).contains("fired"), "these have fired")
	yes(b.problem(b.units[1], Order.bridge(b.map.at(5, 5))) != "", "a bridge takes a turn")
	b.redirect({2: Order.shell(b.map.at(9, 8), 2)})
	b.play(Battle.BEATS)
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "barrage" and e.unit == 2).map(func(e: Dictionary) -> Array: return [e.beat, e.to]), [[4, b.map.at(9, 8)]], "on the other place, on the next beat")


## The signal of ADR-044 and the stopwatch meet on one order: the last order given counts.
func test_new_orders_and_a_signal() -> void:
	for stays: bool in [true, false]:
		var b := field()
		put(b, 0, "rifles", 1, 5)
		put(b, 0, "rifles", 1, 9)
		b.look()
		var orders := {0: Order.along(way(b, [Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5)])), 1: Order.along(way(b, [Vector2i(2, 9)])).on_signal(0, Order.ARRIVED)}
		b.begin(orders)
		b.play(Battle.STOP)
		yes(b.units[1].order.waits(), "still waiting")
		b.redirect({0: Order.hold()} if stays else {1: Order.along(way(b, [Vector2i(1, 10)]))})
		same(b.units[1].order.waits(), stays, "new orders replace the waiting")
		b.play(Battle.BEATS)
		same(b.units[1].hex, b.map.at(1, 9) if stays else b.map.at(1, 10), "without the end of the path no signal comes" if stays else "it doesn't wait any more")
		same(b.command[0], 2, "no light went up, so only the stopwatch is paid")


func test_new_orders_can_wait_for_a_signal() -> void:
	var b := field()
	put(b, 0, "rifles", 1, 5)
	put(b, 0, "rifles", 1, 9)
	b.look()
	b.begin({0: Order.along(way(b, [Vector2i(2, 5)]))})
	b.play(Battle.STOP)
	yes(b.units[0].arrived, "it has arrived already")
	b.redirect({0: Order.along(way(b, [Vector2i(3, 5)])), 1: Order.along(way(b, [Vector2i(2, 9)])).on_signal(0, Order.ARRIVED)})
	b.play(4)
	same(b.command[0], 2, "the old arrival doesn't count for the new path")
	b.play(Battle.BEATS)
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "signal").map(func(e: Dictionary) -> int: return e.beat), [5], "the new one does")


func test_a_view_halfway_keeps_its_secrets() -> void:
	var b := field({}, {}, "fog")
	put(b, 0, "rifles", 9, 5)
	put(b, 1, "rifles", 14, 5)
	b.look()
	b.begin({1: Order.along(way(b, [Vector2i(13, 5), Vector2i(12, 5)]))})
	b.play(Battle.STOP)
	var v := b.view(0)
	yes(v.stopped() and v.unit(1) != null, "half a turn, with an enemy that showed itself")
	same(v._stood[1], v.unit(1).hex, "it isn't told where that enemy started")
	same(v._knew[1], {}, "nor what the enemy knew")
	yes(not v.unit(1).walking(), "nor its orders")


func test_the_forecast_goes_on_from_halfway() -> void:
	var b := _road()
	_halfway(b, _drive(b))
	var again := {0: Order.along(way(b, [Vector2i(b.units[0].hex % 16 - 1, 5)]), Order.FALL_BACK)}
	var f := Forecast.make(b, 0, again, {}, {})
	b.redirect(again)
	b.play(Battle.BEATS)
	same(f.after.unit(0).hex, b.units[0].hex, "the same place")
	same(f.after.unit(0).strength, b.units[0].strength, "the same strength")
	same(f.after.turn, b.turn, "at the end of the turn")


## A battle must replay exactly, from the orders as the save has them.
func test_a_stopped_turn_replays() -> void:
	var b := Battle.create(Battle.load_data("halden"), 0)
	var other := Battle.create(Battle.load_data("halden"), 0)
	var stopped := 0
	for i in 8:
		if b.winner >= 0:
			break
		var orders := {}
		for side in 2:
			orders.merge(AI.new().plan(b.view(side), side, 3))
		var foreseen := range(2).map(func(side: int) -> Dictionary: return Stopwatch.foresee(b, side, orders))
		b.begin(orders)
		b.play(Battle.STOP)
		var again := Stopwatch.answer(b, 0, foreseen[0])
		again.merge(Stopwatch.answer(b, 1, foreseen[1], b.commander))
		stopped += int(not again.is_empty())
		for id: int in again:
			yes(b.problem(b.unit(id), again[id]) == "", "the computer gives orders that work")
		var saved := BattleScreen.pairs(again)
		b.redirect(again)
		b.play(Battle.BEATS)
		other.resolve(orders, BattleScreen.from_pairs(JSON.parse_string(JSON.stringify(saved))))
		same(_state_of(other), _state_of(b), "turn %d" % (i + 1))
	yes(stopped > 0, "a side stopped a turn")


func test_the_computer_answers_a_surprise() -> void:
	var b := field({Vector2i(8, 5): "f", Vector2i(4, 4): "f"})
	put(b, 0, "tank", 4, 5)
	put(b, 1, "atgun", 8, 5)
	b.look()
	yes(b.known[0].is_empty(), "nobody knows of the gun")
	var orders := {0: Order.along(way(b, range(5, 8).map(func(c: int) -> Vector2i: return Vector2i(c, 5))))}
	var foreseen := Stopwatch.foresee(b, 0, orders)
	b.begin(orders)
	b.play(Battle.STOP)
	b.units[0].suppression = 0
	var on := b.copy()
	on.play(Battle.BEATS)
	var again := Stopwatch.answer(b, 0, foreseen)
	yes(again.has(0), "new orders for the tanks: %s" % [again.keys()])
	b.redirect(again)
	b.play(Battle.BEATS)
	yes(b.units[0].strength > on.units[0].strength, "they lose less: %d instead of %d left" % [b.units[0].strength, on.units[0].strength])


func test_the_screen_knows_what_is_left_of_an_order() -> void:
	var b := field()
	put(b, 0, "mg", 5, 5)
	put(b, 0, "rifles", 1, 9)
	put(b, 0, "mortar", 1, 11)
	put(b, 0, "rifles", 1, 1)
	b.look()
	var lane := way(b, [Vector2i(7, 5), Vector2i(7, 4), Vector2i(7, 3)])
	b.begin({0: Order.lane(lane, 0), 1: Order.along(way(b, [Vector2i(2, 9), Vector2i(3, 9)])), 2: Order.shell(b.map.at(6, 11), 2), 3: Order.along(way(b, [Vector2i(2, 1)]), Order.MOVE, 5)})
	b.play(Battle.STOP)
	var screen := BattleScreen.new()
	screen.battle = b
	same(screen.order_of(b.units[0]).path, b.units[0].order.path, "a fire lane stays")
	same(screen.order_of(b.units[1]).path, way(b, [Vector2i(3, 9)]), "the rest of a path")
	same(screen.order_of(b.units[2]).type, Order.HOLD, "shells that landed are over")
	same(screen.order_of(b.units[3]).start, 5, "a later start stays")
	screen.free()


func test_a_surprise_goes_on_after_a_stop_but_not_with_new_orders() -> void:
	var b := field({Vector2i(8, 5): "v"})
	var gun := put(b, 1, "mg", 8, 5, 3)
	gun.dug_in = true
	put(b, 0, "rifles", 11, 5, 3)
	b.look()
	var storm := Order.along(way(b, [Vector2i(10, 5), Vector2i(9, 5), Vector2i(8, 5)]), Order.ASSAULT)
	b.begin({1: storm})
	b.play(Battle.STOP)
	var again := b.copy()
	var left := b.units[1].hex
	yes(left != b.map.at(8, 5), "still on its way")
	b.play(Battle.BEATS)
	var surprised := func(x: Battle) -> bool: return x.events.any(func(e: Dictionary) -> bool: return e.t == "stormed" and e.surprise)
	yes(surprised.call(b), "it goes on as it would have")
	var rest := Order.along(again.units[1].rest_of_path(), Order.ASSAULT)
	again.redirect({1: rest})
	again.play(Battle.BEATS)
	yes(not surprised.call(again), "the radio gave it away")
