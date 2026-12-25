extends TestSuite
## Section 4 of the design, "The signal": an order that waits for something to happen (ADR-044).


## Your rifles next to a village, and a machine gun that pins its defenders on beat 4.
func _village() -> Battle:
	var b := field({Vector2i(8, 5): "v"})
	put(b, 0, "mg", 5, 5)
	put(b, 0, "rifles", 9, 6)
	var foe := put(b, 1, "rifles", 8, 5)
	foe.dug_in = true
	b.look()
	return b


func _storm(b: Battle) -> Order:
	return Order.along(way(b, [Vector2i(8, 5)]), Order.ASSAULT).on_signal(0, Order.PINNED, 2)


static func _said(b: Battle, what: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.t == what)


static func _beats(b: Battle, what: String) -> Array:
	return _said(b, what).map(func(e: Dictionary) -> int: return e.beat)


func test_the_storm_goes_when_the_enemy_is_pinned() -> void:
	var b := _village()
	b.resolve({1: _storm(b)})
	same(_beats(b, "signal"), [4], "the light goes up when the gun has pinned them")
	same(_said(b, "signal")[0].unit, 0, "by the machine gun")
	same(_beats(b, "stormed"), [6], "and the rifles go on beat 5")
	same(_said(b, "fire").filter(func(e: Dictionary) -> bool: return e.unit == 1), [], "they never fired")
	same(b.signals, PackedInt32Array([1, 2]), "one signal used")


## The example of issue 93: the gun is hit first, so the defenders are still steady.
func test_a_signal_saves_the_storm_that_would_fail() -> void:
	var lost := []
	for on_signal: bool in [false, true]:
		var b := _village()
		put(b, 1, "mg", 2, 5, 0)
		var o := _storm(b)
		b.resolve({1: o if on_signal else o.on_beat(5)})
		yes(b.units[2].suppression < Unit.PINNED or b.units[0].broken, "the gun didn't pin them")
		lost.append(Unit.MAX_STRENGTH - b.units[1].strength)
	same(lost, [4, 0], "strength lost without and with a signal")


func test_without_a_signal_they_stay_and_do_not_fire() -> void:
	var b := _village()
	b.units[0].broken = true
	b.units[0].suppression = 16
	same(b.problem(b.units[1], _storm(b)), "A broken unit gives no signal", "refused")
	b = _village()
	b.units[0].order = Order.hold()
	b.units[0].facing = 3  # It looks away, so nobody is pinned.
	b.resolve({1: _storm(b)})
	same(_beats(b, "signal"), [], "no light")
	same(_beats(b, "waited"), [6], "they waited in vain")
	same(b.units[1].hex, b.map.at(9, 6), "stay")
	same(_said(b, "fire").filter(func(e: Dictionary) -> bool: return e.unit == 1), [], "in silence")
	same(b.units[1].order.type, Order.HOLD, "and hold afterwards")
	yes(not b.units[1].dug_in, "ready to go is not dug in")
	same(b.signals, PackedInt32Array([2, 2]), "it costs nothing")


func test_a_signaller_that_breaks_gives_none() -> void:
	for breaks: bool in [false, true]:
		var b := field()
		var guide := put(b, 0, "scouts", 5, 5)
		put(b, 0, "rifles", 2, 2)
		guide.suppression = 11
		if breaks:
			put(b, 1, "mg", 3, 5, 0)  # From behind.
		b.resolve({1: Order.along(way(b, [Vector2i(3, 2)])).on_signal(0, Order.PINNED, 2)})
		same(guide.broken, breaks, "broken")
		same(_beats(b, "signal"), [], "no light")


func test_the_end_of_a_path() -> void:
	var b := field()
	put(b, 0, "scouts", 2, 5)
	put(b, 0, "rifles", 2, 8)
	b.resolve({0: Order.along(way(b, [Vector2i(3, 5), Vector2i(4, 5)])), 1: Order.along(way(b, [Vector2i(3, 8), Vector2i(4, 8)])).on_signal(0, Order.ARRIVED)})
	same(_beats(b, "signal"), [2], "there on beat 2")
	same(_said(b, "move").filter(func(e: Dictionary) -> bool: return e.unit == 1)[0].beat, 4, "a start on beat 3, and a hex takes two beats")


func test_a_path_that_is_cut_short_gives_no_signal() -> void:
	var b := field()
	put(b, 0, "scouts", 2, 5)
	put(b, 0, "rifles", 2, 8)
	put(b, 1, "rifles", 4, 5)
	b.resolve({0: Order.along(way(b, [Vector2i(3, 5), Vector2i(4, 5)])), 1: Order.along(way(b, [Vector2i(3, 8)])).on_signal(0, Order.ARRIVED)})
	same(b.units[0].hex, b.map.at(3, 5), "stopped by the enemy")
	same(_beats(b, "signal"), [], "no light")
	b = field()
	put(b, 0, "scouts", 2, 5)
	put(b, 0, "rifles", 2, 8)
	b.resolve({1: Order.along(way(b, [Vector2i(3, 8)])).on_signal(0, Order.ARRIVED)})
	same(_beats(b, "signal"), [], "without a path it has no end")


func test_an_enemy_enters_an_area() -> void:
	var b := field()
	put(b, 0, "scouts", 2, 5)
	put(b, 0, "mortar", 3, 6)
	put(b, 1, "rifles", 10, 5)
	var there := b.map.at(8, 5)
	var shells := Order.shell(b.map.at(8, 5), 1).on_signal(0, Order.ENTERED, there)
	b.resolve({1: shells, 2: Order.along(way(b, [Vector2i(9, 5), Vector2i(8, 5)]))})
	same(_beats(b, "signal"), [2], "next to the middle is in the area")
	same(_beats(b, "barrage"), [3], "the shells land a beat later")
	b.resolve({1: shells})
	same(_beats(b, "signal"), [], "whoever stood there already doesn't enter")


func test_an_area_out_of_sight_gives_no_signal() -> void:
	var b := field({Vector2i(8, 5): "f", Vector2i(9, 5): "f", Vector2i(10, 5): "f"})
	put(b, 0, "rifles", 2, 5)
	put(b, 0, "mortar", 3, 6)
	put(b, 1, "rifles", 10, 5)
	put(b, 0, "rifles", 10, 8, 2)  # Sees it, but it isn't the one who gives the signal.
	b.resolve({1: Order.shell(b.map.at(8, 5), 1).on_signal(0, Order.ENTERED, b.map.at(8, 5)), 2: Order.along(way(b, [Vector2i(9, 5)]))})
	same(b.units[2].hex, b.map.at(9, 5), "it is in the area")
	yes(b.can_see(b.units[3], b.units[2]), "and seen by a friend")
	same(_beats(b, "signal"), [], "not by the signaller")


func test_no_signal_after_the_last_beat() -> void:
	var b := field()
	put(b, 0, "rifles", 2, 5)
	put(b, 0, "rifles", 2, 8)
	b.resolve({0: Order.along(way(b, [Vector2i(3, 5)]), Order.MOVE, 5), 1: Order.along(way(b, [Vector2i(3, 8)])).on_signal(0, Order.ARRIVED)})
	same(b.units[0].hex, b.map.at(3, 5), "there on beat 6")
	same(_beats(b, "signal"), [], "too late")


func test_two_units_wait_at_most() -> void:
	var b := field()
	for r in 4:
		put(b, 0, "scouts" if r == 0 else "rifles", 2, 2 * r + 1)
	var wait := func(r: int) -> Order: return Order.along(way(b, [Vector2i(3, 2 * r + 1)])).on_signal(0, Order.ARRIVED)
	var orders := {0: Order.along(way(b, [Vector2i(3, 1)])), 1: wait.call(1), 2: wait.call(2)}
	yes(b.problem(b.units[3], wait.call(3), orders) != "", "not a third")
	same(b.problem(b.units[2], wait.call(2), orders), "", "but the second can choose again")
	orders[3] = wait.call(3)
	b.resolve(orders)
	same(_beats(b, "signal"), [1], "one light for both")
	same(b.signals[0], 1, "paid once")
	same(b.units.map(func(u: Unit) -> int: return u.hex % 16), [3, 3, 3, 2], "the third stays")


func test_two_signals_per_battle() -> void:
	var b := field()
	put(b, 0, "scouts", 2, 1)
	put(b, 0, "rifles", 2, 5)
	put(b, 0, "rifles", 2, 8)
	b.signals[0] = 1
	var orders := {1: Order.along(way(b, [Vector2i(3, 5)])).on_signal(0, Order.ARRIVED)}
	yes(b.problem(b.units[2], Order.along(way(b, [Vector2i(3, 8)])).on_signal(0, Order.PINNED, 9), orders) != "", "two different signals with one left")
	same(b.problem(b.units[2], Order.along(way(b, [Vector2i(3, 8)])).on_signal(0, Order.ARRIVED), orders), "", "the same one is fine")
	b.signals[0] = 0
	same(b.problem(b.units[1], orders[1]), "You have no signals left in this battle", "none left")
	b.resolve(orders)
	same(b.units[1].hex, b.map.at(2, 5), "refused in the battle too")


func test_what_can_wait() -> void:
	var b := field()
	put(b, 0, "scouts", 2, 1)
	put(b, 0, "rifles", 2, 5)
	var far := Order.along(way(b, [Vector2i(3, 5)]))
	yes(b.problem(b.units[1], Order.hold().on_signal(0, Order.ARRIVED)) != "", "standing still has no start")
	yes(b.problem(b.units[1], far.on_signal(1, Order.ARRIVED)) != "", "not on its own signal")
	yes(b.problem(b.units[1], far.on_signal(7, Order.ARRIVED)) != "", "not from nobody")
	var late := far.on_signal(0, Order.ARRIVED)
	late.signaller = -1
	yes(b.problem(b.units[1], late) != "", "beat 7 is only for a signal")


func test_both_sides_see_who_fired_it() -> void:
	var b := field({Vector2i(3, 5): "f"}, {}, "fog")
	put(b, 0, "rifles", 2, 5)
	put(b, 0, "rifles", 1, 8)
	put(b, 1, "rifles", 14, 5)
	b.look()
	b.resolve({0: Order.along(way(b, [Vector2i(3, 5)])), 1: Order.along(way(b, [Vector2i(2, 8)])).on_signal(0, Order.ARRIVED)})
	same(_beats(b, "signal"), [2], "a light")
	yes(b.known[1].has(0) and not b.known[1].has(1), "the enemy knows the signaller, and not who waited")
	same(b.known[1][0].hex, b.map.at(3, 5), "and where it stood")
	yes(not b.known[1][0].seen, "but doesn't see it any longer")


func test_the_enemy_learns_nothing_of_a_wait() -> void:
	var b := _village()
	b.units[1].order = _storm(b)
	yes(not b.view(1).units.any(func(u: Unit) -> bool: return u.order.waits()), "not in its view")


func test_an_order_keeps_its_signal_in_a_save() -> void:
	var b := _village()
	var o := Order.from_dict(JSON.parse_string(JSON.stringify(_storm(b).to_dict())))
	same([o.signaller, o.signal_for, o.signal_at, o.start, o.waits()], [0, Order.PINNED, 2, 7, true], "the same order")
	same(o.aimed_at(2).signaller, 0, "also with a target")
	yes(not Order.from_dict(Order.hold().to_dict()).waits(), "others don't wait")


func test_a_copy_and_a_view_play_the_same() -> void:
	var b := _village()
	b.signals[0] = 1
	for other: Battle in [b.copy(), b.view(0)]:
		same(other.signals, b.signals, "signals left")
		other.resolve({1: _storm(b)})
		same(other.units[1].hex, b.map.at(8, 5), "stormed")
		same(other.signals[0], 0, "and paid")
	same(b.signals[0], 1, "the battle itself is untouched")


func test_the_forecast_tells() -> void:
	var b := _village()
	var f := Forecast.make(b, 0, {1: _storm(b)}, {}, {})
	yes("Signal on beat 4" in f.lines, "it comes: %s" % f.lines)
	yes((f.reasons[1] as String).contains("ignal on beat 4"), "at the unit: %s" % f.reasons[1])
	b.units[0].facing = 3
	f = Forecast.make(b, 0, {1: _storm(b)}, {}, {})
	yes("No signal: 1 unit will wait" in f.lines, "it doesn't: %s" % f.lines)
	same(f.outcomes.get(1), "No signal", "at the unit")


func test_the_enemy_tries_its_storm_both_ways() -> void:
	var b := field({Vector2i(8, 5): "v"})
	put(b, 1, "mg", 11, 5)
	put(b, 1, "rifles", 9, 5)
	put(b, 0, "rifles", 8, 5, 0)
	b.look()
	var names := func() -> Array:
		var ai := AI.new()
		ai.plan(b.view(1), 1, 1)
		return ai._drafts()
	var on_signal: Array = names.call().filter(func(d: Array) -> bool: return d[0].ends_with("on a signal"))
	same(on_signal.size(), 1, "one more plan")
	var waiting: Array = on_signal[0][1].values().filter(func(o: Order) -> bool: return o.waits())
	same(waiting.map(func(o: Order) -> Array: return [o.type, o.signaller, o.signal_for, o.signal_at]), [[Order.ASSAULT, 0, Order.PINNED, 2]], "the storm waits for the gun")
	b.signals[1] = 0
	yes(not names.call().any(func(d: Array) -> bool: return d[0].ends_with("on a signal")), "not without signals")
