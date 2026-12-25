extends TestSuite
## Section 5 of the design: papers that the other side may find, and that can be lies (ADR-053).

const PLACES := {"places": [{"name": "Halden", "hexes": [[12, 1]]}, {"name": "Harsk", "hexes": [[12, 10]]}]}


func _field(trust: int = 3) -> Battle:
	var b := field({}, PLACES)
	b.trust[1] = trust
	return b


## Your scouts carry papers about Harsk, with an enemy next to them.
func _found(trust: int = 3) -> Battle:
	var b := _field(trust)
	var scouts := put(b, 0, "scouts", 5, 1)
	put(b, 1, "rifles", 6, 1)
	b.look()
	b.resolve({Battle.satcheler(0): Order.satchel(scouts.id, 1)})
	return b


func test_one_satchel_per_battle() -> void:
	var b := _field()
	var scouts := put(b, 0, "scouts", 2, 5)
	var enemy := put(b, 1, "rifles", 14, 5)
	yes(Satchel.problem(b, 0, Order.satchel(scouts.id, 2)) != "", "no such place")
	yes(Satchel.problem(b, 0, Order.satchel(enemy.id, 1)) != "", "not your unit")
	scouts.broken = true
	yes(Satchel.problem(b, 0, Order.satchel(scouts.id, 1)) != "", "broken")
	scouts.broken = false
	same(Satchel.problem(b, 0, Order.satchel(scouts.id, 1)), "", "fine")
	b.resolve({Battle.satcheler(0): Order.satchel(scouts.id, 1)})
	same(b.satchels[0].place, 1, "written")
	b.resolve({Battle.satcheler(0): Order.satchel(scouts.id, 0)})
	same(b.satchels[0].place, 1, "only once")
	yes(Satchel.problem(field(), 0, Order.satchel(0, 0)) != "", "not on a map with one place")


func test_an_enemy_next_to_the_carrier_finds_it() -> void:
	var b := _field()
	var scouts := put(b, 0, "scouts", 2, 5)
	var rifles := put(b, 1, "rifles", 5, 5)
	b.look()
	b.resolve({Battle.satcheler(0): Order.satchel(scouts.id, 1)})
	same(b.satchels[0].found, 0, "three hexes away")
	b.resolve({rifles.id: Order.along(way(b, [Vector2i(4, 5), Vector2i(3, 5)]))})
	same(b.satchels[0].found, 2, "found on turn 2")
	var events := b.events.filter(func(e: Dictionary) -> bool: return e.t == "papers")
	same([events.size(), events[0].side], [1, 1], "said once, about the finder")


func test_it_is_found_when_the_carrier_breaks_or_is_lost() -> void:
	for how: String in ["broken", "destroyed", "out"]:
		var b := _field()
		var scouts := put(b, 0, "scouts", 2, 5)
		put(b, 1, "rifles", 14, 5)
		b.resolve({Battle.satcheler(0): Order.satchel(scouts.id, 1)})
		if how == "broken":
			scouts.suppression = Unit.MOST_SUPPRESSION
			scouts.broken = true
		else:
			scouts.alive = false
			scouts.out = how == "out"
		b.resolve({})
		same(b.satchels[0].found > 0, how != "out", how)


func test_it_counts_for_three_turns() -> void:
	var b := _found()
	var turns := []
	for t in 5:
		turns.append(Satchel.believed(b, 1))
		b.resolve({})
	same(turns, [true, true, true, false, false], "turns 2 to 4")


func test_only_with_enough_trust() -> void:
	yes(Satchel.believed(_found(2), 1), "2")
	yes(not Satchel.believed(_found(1), 1), "1")
	var trusts := []
	for g in [0, 3, 6]:
		trusts.append(Battle.create(Battle.load_data("veldon"), g).trust[1])
	same(trusts, [3, 2, 1], "Varrick, Oslin and Threll")


func test_the_main_force_elsewhere_gives_the_lie_away() -> void:
	for place in 2:
		for many: int in [3, 4]:
			var b := _found()
			b.satchels[0].place = place
			for i in many:
				put(b, 0, "rifles", 9 + i, 3)
			put(b, 1, "rifles", 10, 1)
			b.resolve({})
			var caught := place == 1 and many == 4
			same([b.satchels[0].caught, b.trust[1]], [caught, 1 if caught else 3], "%d units, place %d" % [many, place])
			same(Satchel.believed(b, 1), not caught, "drops the story")


func test_a_reserve_goes_there_and_stays() -> void:
	var b := _found()
	var tank := put(b, 1, "tank", 13, 2)
	for t in 3:
		var ai := AI.new()
		b.resolve(ai.plan(b.view(1), 1, 5))
		if t > 0:
			yes(b.map.gap(tank.hex, b.map.at(12, 10)) <= Satchel.CLOSE, "turn %d" % t)


func test_no_reserve_leaves_a_place_empty_or_an_enemy_alone() -> void:
	var b := _field()
	var ai := AI.new()
	var rifles := put(b, 1, "rifles", 12, 1)
	var s := Satchel.new()
	s.place = 1
	s.found = 1
	b.satchels[0] = s
	b.turn = 2
	var orders := ai.plan(b.view(1), 1, 5)
	same(orders.get(rifles.id, Order.hold()).moves(), false, "the only guard")
	put(b, 1, "mg", 12, 2)
	b.units[-1].hex = rifles.hex + 1
	put(b, 0, "tank", 9, 1)
	b.look()
	ai.plan(b.view(1), 1, 5)
	same(ai._sent, {}, "an enemy is close")


## Whatever plan it chooses, in real battles too.
func test_the_reserve_goes_in_every_plan() -> void:
	var went := 0
	for g in 4:
		var b := Battle.create(Battle.load_data("veldon"), g)
		var last := ["", ""]
		for t in 3:
			for side in 2:
				var s := Satchel.new()
				s.place = g % 3
				s.found = b.turn - 1 if b.turn > 1 else 0
				b.satchels[1 - side] = s
				b.trust[side] = 3
			var orders := {}
			for side in 2:
				var ai := AI.new()
				orders.merge(ai.plan(b.view(side), side, g, last[side]))
				last[side] = ai.name
				for id: int in ai._sent:
					went += 1
					same(orders[id].to_dict(), ai._sent[id].to_dict(), "%s, turn %d" % [ai.name, b.turn])
			b.resolve(orders)
	yes(went > 5, "it happens: %d" % went)


func test_nobody_learns_too_much() -> void:
	var b := _found()
	var mine: Satchel = b.view(0).satchels[0]
	same([mine.place, mine.carrier, mine.found, mine.there.size()], [1, 0, 0, 0], "yours, but not that they have it")
	same(b.view(0).trust[1], 0, "nor what he thinks of it")
	var theirs: Satchel = b.view(1).satchels[0]
	same([theirs.place, theirs.carrier, theirs.found], [1, -1, 1], "they know what it says")
	var c := _field()
	var scouts := put(c, 0, "scouts", 2, 5)
	put(c, 1, "rifles", 14, 5)
	c.resolve({Battle.satcheler(0): Order.satchel(scouts.id, 1)})
	same(c.view(1).satchels[0], null, "not found, so unknown")


## The same battle, found and not found: the view of the player and the forecast are the same.
func test_the_player_sees_no_difference() -> void:
	var b := _found()
	var c := b.copy()
	c.satchels[0].found = 0
	var texts := []
	for x: Battle in [b, c]:
		var f := Forecast.make(x, 0, {}, {}, {})
		texts.append([f.lines, f.outcomes, f.reasons, x.view(0).trust, Codewords.listens(x, 0)])
	same(texts[0], texts[1], "the forecast")


func test_the_forecast_warns_that_they_find_it() -> void:
	var b := _field()
	var scouts := put(b, 0, "scouts", 2, 5)
	put(b, 1, "rifles", 5, 5)
	b.look()
	var orders := {Battle.satcheler(0): Order.satchel(scouts.id, 1)}
	yes(not "papers" in " ".join(Forecast.make(b, 0, orders, {}, {}).lines), "stays away")
	orders[scouts.id] = Order.along(way(b, [Vector2i(3, 5), Vector2i(4, 5)]))
	yes("find your papers" in " ".join(Forecast.make(b, 0, orders, {}, {}).lines), "drives too close")


func test_a_copy_and_a_save_keep_it() -> void:
	var b := _found()
	var c := b.copy()
	c.satchels[0].caught = true
	c.trust[1] = 0
	same([b.satchels[0].caught, b.trust[1]], [false, 3], "apart")
	var o := Order.from_dict(JSON.parse_string(JSON.stringify(Order.satchel(7, 1).to_dict())))
	same([o.type, o.aim, o.target], [Order.SATCHEL, 7, 1], "the order")


func test_threll_writes_and_the_others_do_not() -> void:
	var wrote := []
	for leader: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json")):
		var b := _field()
		put(b, 0, "rifles", 8, 1)
		put(b, 1, "rifles", 12, 1)
		put(b, 1, "rifles", 13, 1)
		b.look()
		var ai := AI.new()
		var orders := ai.plan(b.view(1), 1, 5, "", leader)
		wrote.append(orders.has(Battle.satcheler(1)))
		if wrote[-1]:
			same(Satchel.problem(b, 1, orders[Battle.satcheler(1)]), "", "allowed")
	same(wrote, [false, false, true], "Varrick, Oslin, Threll")


func test_threll_lies_and_tells_the_truth() -> void:
	var b := _field()
	put(b, 0, "rifles", 8, 1)
	put(b, 1, "rifles", 12, 1)
	put(b, 1, "rifles", 13, 1)
	b.look()
	var said := {}
	for g in 12:
		said[Satchel.draft(b.view(1), 1, g).target] = true
	same(said.size(), 2, "both places")
	yes(Satchel.draft(b.view(1), 1, 3).target == Satchel.draft(b.view(1), 1, 3).target, "the seed decides")
	b.units[0].hex = 0
	b.known[1].clear()
	b.look()
	same(Satchel.draft(b.view(1), 1, 3), null, "nobody close enough to find it")


func test_the_sentence_fits_the_writer() -> void:
	var b := _field()
	same(Satchel.text(b, 0, 1), "The attack comes at Harsk.", "attacker")
	same(Satchel.text(b, 1, 1), "We hold Harsk with everything we have.", "defender")
