extends TestSuite
## Section 4 of the design, "Command points": one budget for everything special (ADR-052).

const PLACES := {"places": [{"name": "Halden", "hexes": [[12, 1]]}, {"name": "Harsk", "hexes": [[12, 10]]}]}


## Your scouts in the north, who reach the next hex on beat 1, and three units that can wait for them.
func _wait(more: Dictionary = {}) -> Battle:
	var b := field({}, more)
	put(b, 0, "scouts", 2, 1)
	for r: int in [4, 7, 10]:
		put(b, 0, "rifles", 2, r)
	put(b, 1, "rifles", 15, 11)
	b.look()
	return b


func _go(b: Battle, id: int) -> Order:
	return Order.along(PackedInt32Array([b.units[id].hex + 1]))


static func _beats(b: Battle, what: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.t == what).map(func(e: Dictionary) -> int: return e.beat)


func test_points_at_the_start() -> void:
	for id: String in ["halden", "sorrel", "ostrel", "brannock"]:
		var data := Battle.load_data(id)
		var points := 4 if id in ["ostrel", "brannock"] else 3
		same(Battle.create(data, 0).command, PackedInt32Array([points, points]), "%s, %d turns" % [id, int(data.get("turns", 8))])
	same(["signal", "stopwatch", "satchel", "flight"].map(Command.price), [1, 2, 1, 2], "prices")


## Three signals in a battle are fine now, and a fourth isn't.
func test_the_price_replaces_the_limit() -> void:
	var b := _wait()
	for i in 3:
		var orders := {0: _go(b, 0), 1: _go(b, 1).on_signal(0, Order.ARRIVED)}
		same(b.problem(b.units[1], orders[1], orders), "", "signal %d" % (i + 1))
		b.resolve(orders)
		same(b.command, PackedInt32Array([2 - i, 3]), "paid when the light goes up")
	yes(b.problem(b.units[1], _go(b, 1).on_signal(0, Order.ARRIVED)).contains("command points"), "none left")


## Two different signals with one point: both can be planned, and the first one that comes is paid.
func test_what_happens_first_is_paid_first() -> void:
	for early: int in [1, 2]:
		var b := _wait()
		b.command[0] = 1
		var late := 3 - early
		var orders := {
			0: Order.along(way(b, [Vector2i(3, 1)])),
			3: Order.along(way(b, [Vector2i(3, 10)]), Order.MOVE, 3),
			early: _go(b, early).on_signal(0, Order.ARRIVED),
			late: _go(b, late).on_signal(3, Order.ARRIVED)}
		same([b.problem(b.units[1], orders[1], orders), b.problem(b.units[2], orders[2], orders)], ["", ""], "both can be planned")
		same(Command.cost(b, 0, orders), 2, "the plan may cost more than there is")
		var f := Forecast.make(b, 0, orders, {}, {})
		yes("No command points left for a signal: 1 unit will wait" in f.lines, "the forecast says so: %s" % f.lines)
		yes((f.reasons[late] as String).contains("no command points"), "and at the unit: %s" % f.reasons[late])
		b.resolve(orders)
		same(_beats(b, "signal"), [1], "one light")
		same([b.units[early].hex % 16, b.units[late].hex % 16, b.command[0]], [3, 2, 0], "the other stays")
		same(b.units[late].order.type, Order.HOLD, "and holds")


## On the same beat the order of the units decides, for both sides.
func test_two_signals_on_the_same_beat() -> void:
	for side in 2:
		var b := field()
		for r: int in [1, 4, 7, 10]:
			put(b, side, "scouts" if r in [1, 4] else "rifles", 5, r)
		b.command[side] = 1
		b.resolve({0: _go(b, 0), 1: _go(b, 1), 3: _go(b, 3).on_signal(0, Order.ARRIVED), 2: _go(b, 2).on_signal(1, Order.ARRIVED)})
		same([b.units[2].hex % 16, b.units[3].hex % 16, b.command[side]], [6, 5, 0], "side %d" % side)


func test_papers_are_paid_before_the_first_signal() -> void:
	var b := _wait(PLACES)
	b.command[0] = 1
	var orders := {Battle.satcheler(0): Order.satchel(0, 1), 0: _go(b, 0), 1: _go(b, 1).on_signal(0, Order.ARRIVED)}
	same(Command.cost(b, 0, orders), 2, "papers and a signal")
	b.resolve(orders)
	yes(b.satchels[0] != null and b.command[0] == 0, "the papers are written")
	same([_beats(b, "signal"), _beats(b, "waited"), b.units[1].hex % 16], [[], [6], 2], "and the unit waits in vain")
	yes(Satchel.problem(b, 0, Order.satchel(0, 0)).contains("command points"), "no more papers")


func test_new_orders_halfway_are_paid_before_later_signals() -> void:
	var b := _wait()
	b.command[0] = 2
	b.begin({0: Order.along(way(b, [Vector2i(3, 1)]), Order.MOVE, 4), 1: _go(b, 1).on_signal(0, Order.ARRIVED)})
	b.play(Battle.STOP)
	same(Command.cost(b, 0, {}), 1, "the signal can still come")
	same(Command.cost(b, 0, {3: _go(b, 3)}), 3, "with new orders it may cost three")
	yes(b.problem(b.units[2], _go(b, 2).on_signal(0, Order.ARRIVED)) != "", "new orders that wait need three points")
	b.command[0] = 3
	same(b.problem(b.units[2], _go(b, 2).on_signal(0, Order.ARRIVED)), "", "and three are enough")
	b.command[0] = 2
	b.redirect({3: _go(b, 3)})
	b.play(Battle.BEATS)
	same([b.units[3].hex % 16, _beats(b, "signal"), b.command[0]], [3, [], 0], "the new orders are paid, the signal isn't")


## A plane is asked for before everything else, but paid last, when it comes.
func test_a_plane_is_paid_last() -> void:
	for signals: bool in [false, true]:
		var b := _wait()
		b.command[0] = 2
		var orders := {Battle.flyer(0): Order.flight(b.map.at(8, 5), 0), 0: _go(b, 0)}
		if signals:
			orders[1] = _go(b, 1).on_signal(0, Order.ARRIVED)
		same(Command.cost(b, 0, orders), 3 if signals else 2, "what it can cost")
		var f := Forecast.make(b, 0, orders, {}, {})
		same("No command points left for your plane: it won't come" in f.lines, signals, "the forecast says so: %s" % f.lines)
		b.begin(orders)
		b.play(Battle.STOP)
		same([b.command[0], Command.cost(b, 0, {})], [1 if signals else 2, 2], "not paid yet, but still to come")
		b.play(Battle.BEATS)
		same([b.command[0], b.flights[0].is_empty(), b.view(1).engines(1) == ""], [1 if signals else 0, signals, signals], "the signal came first" if signals else "it comes")


## Three points don't pay for new orders and a plane in the same turn.
func test_new_orders_can_cost_you_the_plane() -> void:
	var b := _wait()
	b.begin({Battle.flyer(0): Order.flight(b.map.at(8, 5), 0)})
	b.play(Battle.STOP)
	same(Command.cost(b, 0, {3: _go(b, 3)}), 4, "both together")
	var f := Forecast.make(b, 0, {3: _go(b, 3)}, {}, {})
	yes("No command points left for your plane: it won't come" in f.lines, "the forecast says so: %s" % f.lines)
	b.redirect({3: _go(b, 3)})
	b.play(Battle.BEATS)
	same([b.command[0], b.flights[0]], [1, {}], "the new orders came first")


func test_what_a_plan_may_cost() -> void:
	var b := _wait(PLACES)
	var orders := {1: _go(b, 1)}
	same(Command.cost(b, 0, orders), 0, "ordinary orders are free")
	orders[1] = orders[1].on_signal(0, Order.ARRIVED)
	orders[2] = _go(b, 2).on_signal(0, Order.ARRIVED)
	same(Command.cost(b, 0, orders), 1, "one light for two units")
	same(Command.cost(b, 0, orders, true), 3, "and the stopwatch")
	same(Command.cost(b, 1, orders), 0, "the other side pays nothing")


## A new satchel takes the place of one that nobody found. What the enemy did find still counts for him.
func test_a_second_satchel() -> void:
	for is_found: bool in [true, false]:
		var b := field({}, PLACES)
		b.trust[1] = 3
		put(b, 0, "scouts", 5, 1)
		put(b, 0, "rifles", 1, 10)
		put(b, 1, "rifles", 6 if is_found else 14, 1)
		b.look()
		b.resolve({Battle.satcheler(0): Order.satchel(0, 1)})
		var view := b.view(0)
		b.resolve({Battle.satcheler(0): Order.satchel(1, 0)})
		same(b.command[0], 1, "two paid")
		same([b.satchels[0].place, b.satchels[0].carrier], [0, 1], "the new one")
		same(Satchel.believed(b, 1), is_found, "he goes by what he has")
		if is_found:
			same(b.finds[1].place, 1, "the old one")
		same([view.satchels[0].found, view.finds[1]], [0, null], "and the writer isn't told")


## Battles that differ only in what the enemy has left look the same to the other side.
func test_nobody_sees_what_the_other_has_left() -> void:
	for side in 2:
		var told := []
		for left in 4:
			var b := _wait(PLACES)
			b.command[1 - side] = left
			var v := b.view(side)
			var f := Forecast.make(b, side, {}, {}, {})
			var ai := AI.new()
			var orders := ai.plan(v, side, 5)
			told.append([v.command, v.copy().command, f.after.command, f.lines, ai.name, orders.keys().map(func(id: int) -> Dictionary: return orders[id].to_dict())])
		for left in 3:
			same(told[left + 1], told[0], "side %d" % side)
		same(told[0][0][1 - side], -1, "unknown")


## Papers that nobody found: the other side can't tell that they were paid for.
func test_papers_out_of_sight_leave_no_trace() -> void:
	var views := []
	for writes: bool in [false, true]:
		var b := _wait(PLACES)
		b.resolve({Battle.satcheler(0): Order.satchel(0, 1)} if writes else {})
		var v := b.view(1)
		views.append([v.command, v.satchels, v.finds, v.trust, b.events])
	same(views[0], views[1], "the same")


## A battle must replay exactly, with the same points.
func test_a_replay_has_the_same_points() -> void:
	var data := Battle.load_data("ostrel")
	var b := Battle.create(data, 6)
	var again := Battle.create(data, 6)
	for t in 5:
		if b.winner >= 0:
			break
		var orders := {}
		for side in 2:
			orders.merge(AI.new().plan(b.view(side), side, t, "", b.commander if side == 1 else {}))
		var saved := {}
		for id: int in orders:
			saved[id] = Order.from_dict(JSON.parse_string(JSON.stringify((orders[id] as Order).to_dict())))
		b.resolve(orders)
		again.resolve(saved)
		same(again.command, b.command, "turn %d" % (t + 1))
	yes(b.command[1] < 4, "Capt. Threll paid for something")


## Whoever saves his points wants more for them. At the end of a battle they are worth nothing.
func test_commanders_differ_in_what_a_point_is_worth() -> void:
	var worth := {}
	for leader: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json")):
		var ai := AI.new()
		var b := _wait()
		ai.plan(b.view(1), 1, 1, "", leader)
		worth[(leader.name as String).split(" ")[1]] = ai._point
		b.turn = b.last_turn()
		ai.plan(b.view(1), 1, 1, "", leader)
		same(ai._point, 0, "nothing on the last turn")
	yes(worth.Varrick < worth.Threll and worth.Threll < worth.Oslin, "%s" % worth)
