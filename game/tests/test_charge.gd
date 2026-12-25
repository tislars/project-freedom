extends TestSuite
## The long fuse: one charge under a bridge, a clock that nobody can stop, and soldiers who look for it.

const EAST := Vector2i(7, 5)
const BRIDGE := Vector2i(6, 5)
const WEST := Vector2i(5, 5)


## A river from top to bottom with two bridges. The attacker is side 1 and comes from the east.
func _river(weather: String = "summer") -> Battle:
	var ground := {}
	for r in 12:
		ground[Vector2i(6, r)] = "~"
	ground[BRIDGE] = "b"
	ground[Vector2i(6, 9)] = "b"
	for c in 16:
		if c != 6:
			ground[Vector2i(c, 5)] = "="
	return field(ground, {"attacker": 1, "places": [], "need": 3, "exits": [[0, 5]], "charge": [["north bridge", 6, 5], ["south bridge", 6, 9]]}, weather)


func _clock(b: Battle, beat: int, at: Vector2i = BRIDGE) -> Dictionary:
	return {Battle.fuser(0): Order.fuse(b.map.at(at.x, at.y), beat)}


func _kinds(b: Battle, event: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.t == event)


func test_the_blast() -> void:
	var b := _river()
	var on := put(b, 1, "mortar", 6, 5)
	var friend := put(b, 0, "rifles", 5, 5)
	var behind := put(b, 1, "mortar", 7, 5)
	var far := put(b, 1, "mortar", 9, 5)
	friend.type = UnitType.all[UnitType.MORTAR]  # So nobody fires.
	on.suppression = 3
	b.after_beat = func() -> void:
		if b.beat == 1:
			same([on.strength, friend.suppression], [10, 0], "nothing before its beat")
		elif b.beat == 2:
			same([on.strength <= 4, on.broken], [true, true], "whoever is on the bridge loses 6 and breaks")
			same([friend.suppression, behind.suppression, far.suppression], [6, 6, 0], "the hexes around it, friends too")
	b.resolve(_clock(b, 2))
	same(_kinds(b, "blast").size(), 1, "one blast")
	same([b.charge.live, b.charge.wreck], [false, b.map.at(6, 5)], "the charge is used up")


func test_the_wreck() -> void:
	var b := _river()
	b.guns[b.map.at(6, 5)] = {"kind": UnitType.MG, "facing": 0, "side": 0, "until": 9}
	var tank := put(b, 1, "tank", 10, 5)
	var rifles := put(b, 1, "rifles", 7, 4)
	var before := b.copy()
	b.watching = true
	b.resolve(_clock(b, 1).merged({tank.id: Order.along(way(b, [Vector2i(9, 5), Vector2i(8, 5), EAST, BRIDGE, WEST]))}))
	var h := b.map.at(6, 5)
	yes(b.guns.is_empty(), "an empty gun on the bridge is lost")
	same([b.map.kinds[h], before.map.kinds[h]], ["w", "b"], "a wreck here, not in earlier copies")
	same([tank.hex, tank.walking()], [b.map.at(7, 5), false], "a vehicle on its way stops in front of it")
	yes(b.problem(tank, Order.along(way(b, [BRIDGE]))) != "", "and can't cross it")
	same([b.map.step_cost(b.map.at(7, 5), h, true), b.map.step_cost(h, b.map.at(5, 5), false)], [12, 6], "soldiers at half speed, and whoever is on it can get off")
	same(b.problem(rifles, Order.along(way(b, [BRIDGE]))), "", "soldiers may cross")
	yes(b.map.home[1 * 2 + 0][b.map.at(5, 5)] > before.map.home[1 * 2 + 0][b.map.at(5, 5)], "the way home for vehicles is longer")


func test_engineers_repair_it() -> void:
	var b := _river()
	b.resolve(_clock(b, 1))
	var crew := put(b, 0, "engineers", 5, 5)
	same(b.problem(crew, Order.bridge(b.map.at(6, 5))), "", "they may")
	b.resolve({crew.id: Order.bridge(b.map.at(6, 5))})
	same([b.map.kinds[b.map.at(6, 5)], b.map.wheel_cost[b.map.at(6, 5)]], ["b", 6], "in one turn")


func test_the_clock_is_final() -> void:
	var b := _river()
	b.resolve(_clock(b, 8))
	same([b.charge.clock, b.charge.live], [2, true], "beat 8 is beat 2 of the next turn")
	b.resolve(_clock(b, 5))
	same(_kinds(b, "blast").map(func(e: Dictionary) -> int: return e.beat), [2], "and another order changes nothing")


func test_the_bridge_is_chosen_before_turn_1() -> void:
	var b := _river()
	var south := b.map.at(6, 9)
	b.resolve(_clock(b, 0, Vector2i(6, 9)))
	same([b.charge.hex, b.charge.clock], [south, 0], "chosen, without a clock")
	b.resolve(_clock(b, 1))
	same([b.charge.hex, b.charge.live], [south, true], "too late to choose another")
	b.resolve({Battle.fuser(1): Order.fuse(south, 1)})
	yes(b.charge.live, "the attacker can't set it")
	for beat: int in [-1, 13]:
		b.resolve(_clock(b, beat, Vector2i(6, 9)))
		yes(b.charge.live and b.charge.clock == 0, "no beat %d" % beat)


func test_soldiers_find_it_and_pull_it_out() -> void:
	var b := _river()
	var rifles := put(b, 1, "rifles", 8, 5)
	b.resolve({rifles.id: Order.along(way(b, [EAST]))})
	same(_kinds(b, "found").map(func(e: Dictionary) -> int: return e.beat), [2], "found next to the bridge")
	yes(b.charge.live, "but still there")
	b.resolve({rifles.id: Order.along(way(b, [BRIDGE]))})
	same(_kinds(b, "pulled").map(func(e: Dictionary) -> int: return e.beat), [3], "on the bridge on beats 2 and 3")
	b.resolve(_clock(b, 1))
	same([b.charge.live, b.map.kinds[b.map.at(6, 5)]], [false, "b"], "and the bridge stays")


func test_it_goes_off_before_they_have_it() -> void:
	var b := _river()
	var rifles := put(b, 1, "rifles", 7, 5)
	b.resolve(_clock(b, 3).merged({rifles.id: Order.along(way(b, [BRIDGE]))}))
	same([_kinds(b, "pulled").size(), _kinds(b, "blast").size(), rifles.broken], [0, 1, true], "the same beat is too late")


func test_who_can_not_pull_it_out() -> void:
	for who: String in ["pinned", "scouts", "defender"]:
		var b := _river()
		var u := put(b, 0 if who == "defender" else 1, "scouts" if who == "scouts" else "rifles", 6, 5)
		u.suppression = Unit.MOST_SUPPRESSION if who == "pinned" else 0
		u.dug_in = true
		b.resolve({})
		yes(b.charge.live, who)
	var b := _river()
	put(b, 1, "tank", 7, 5)
	b.resolve({})
	same(_kinds(b, "found").size(), 0, "a crew in its tank finds nothing")


func test_what_each_side_knows() -> void:
	var b := _river()
	var rifles := put(b, 1, "rifles", 9, 9)
	b.resolve(_clock(b, 12))
	var theirs := b.view(1).charge
	same([theirs.live, theirs.hex, theirs.clock], [true, -1, 0], "the attacker knows that there is one, not where or when")
	same(theirs.suspects().size(), 2, "it can be under both")
	same([b.view(0).charge.hex, b.view(0).charge.clock], [b.map.at(6, 5), 6], "the defender knows")
	b = _river()
	rifles = put(b, 1, "rifles", 7, 9)
	b.resolve({})
	same([b.view(1).charge.hex, b.view(1).charge.suspects()], [-1, PackedInt32Array([b.map.at(6, 5)])], "nothing here, so it is the other one")
	same(b.view(0).charge.searched.size(), 0, "the defender doesn't know who looked where")
	b = _river()
	put(b, 1, "rifles", 7, 5)
	b.resolve(_clock(b, 12))
	same([b.view(1).charge.hex, b.view(1).charge.clock], [b.map.at(6, 5), 0], "found: where, but never when")


func test_a_view_is_the_same_whatever_the_defender_did() -> void:
	var seen := []
	for order: Array in [[0, BRIDGE], [12, BRIDGE], [7, Vector2i(6, 9)]]:
		var b := _river()
		put(b, 0, "rifles", 2, 5)
		put(b, 1, "tank", 12, 5)
		b.resolve(_clock(b, order[0], order[1]))
		var c := b.view(1).charge
		seen.append([c.hex, c.live, c.clock, Array(c.searched), c.pulling, c.wreck])
	same([seen[1], seen[2]], [seen[0], seen[0]], "views")


func test_it_replays_from_the_save() -> void:
	var o := Order.fuse(77, 9)
	var back := Order.from_dict(JSON.parse_string(JSON.stringify(o.to_dict())))
	same([back.type, back.target, back.start], [Order.FUSE, 77, 9], "the order")
	var b := Battle.create(Battle.load_data("tessel"), 0)
	var c := b.copy()
	for t in 2:
		var orders := {Battle.fuser(0): Order.fuse(b.charge.bridges[1], 9)} if t == 0 else {}
		b.resolve(orders)
		c.resolve(orders)
	same([c.charge.wreck, c.charge.live], [b.charge.bridges[1], false], "a copy goes the same way")
	same(b.charge.wreck, c.charge.wreck, "both")


func test_the_forecast_tells_it() -> void:
	var b := _river()
	var tank := put(b, 1, "tank", 9, 5)
	var mine := put(b, 0, "rifles", 5, 5)
	b.look()
	var path := {tank.id: Order.along(way(b, [Vector2i(8, 5), EAST, BRIDGE]))}
	var f := Forecast.make(b, 0, _clock(b, 3), path, {})
	yes("The bridge goes up on beat 3" in f.lines, "the line: %s" % f.lines)
	yes((f.reasons.get(tank.id, "") as String).contains("charge"), "who did it: %s" % f.reasons)
	yes(f.reasons.has(mine.id), "and what it does to a friend")
	same([b.charge.live, b.charge.clock], [true, 0], "only in the forecast")


func test_the_forecast_shows_a_later_beat() -> void:
	var b := _river()
	var tank := put(b, 1, "tank", 14, 5)
	put(b, 0, "scouts", 4, 7)
	b.look()
	var path := {tank.id: Order.along(way(b, [Vector2i(13, 5), Vector2i(12, 5), Vector2i(11, 5), Vector2i(10, 5), Vector2i(9, 5), Vector2i(8, 5), EAST, BRIDGE, WEST, Vector2i(4, 5), Vector2i(3, 5)]))}
	var there := []
	for beat: int in [1, 5, 11]:
		there.append(Forecast.at_beat(b, 0, _clock(b, beat), path, {}, beat).unit(tank.id).hex)
	same(there[1], b.map.at(6, 5), "on the bridge on beat 5: %s" % [there])
	yes(there[0] != there[1] and there[2] != there[1], "it moves on with the beat")


func test_a_blast_closes_the_way_home_of_vehicles() -> void:
	var b := _river()
	var tank := put(b, 1, "tank", 3, 5)
	var rifles := put(b, 1, "rifles", 3, 6)
	put(b, 0, "atgun", 5, 9, 0)  # Closes the south bridge.
	b.doors[1] = PackedInt32Array()  # Without an exit on this side.
	b.resolve(_clock(b, 1))
	same([rifles.cut > 0, tank.cut > 0], [false, true], "soldiers can go back over the wreck, tanks can't")


func test_the_defending_ai_waits_for_someone_on_the_bridge() -> void:
	var b := _river()
	put(b, 0, "mortar", 2, 5)
	put(b, 0, "scouts", 4, 7)
	var tank := put(b, 1, "tank", 15, 5)
	b.look()
	var o: Order = AI.new().plan(b.view(0), 0, 1)[Battle.fuser(0)]
	same(o.start, 0, "nobody near: not yet")
	tank.hex = b.map.at(9, 5)
	tank.heading = 3
	b.look()
	o = AI.new().plan(b.view(0), 0, 1)[Battle.fuser(0)]
	same([o.target, o.start > 0 and o.start <= Battle.BEATS], [b.map.at(6, 5), true], "a tank about to cross: beat %d" % o.start)


func test_a_careful_attacker_sends_soldiers_first() -> void:
	for careful: bool in [true, false]:
		var b := _river()
		var tank := put(b, 1, "tank", 10, 5)
		var rifles := put(b, 1, "rifles", 9, 5)
		put(b, 0, "mortar", 1, 5)
		b.look()
		var ai := AI.new()
		ai.plan(b.view(1), 1, 1, "", {"careful": careful})
		var bridge := b.map.at(6, 5)
		var orders := {tank.id: Order.along(way(b, [Vector2i(9, 5), Vector2i(8, 5), EAST, BRIDGE, WEST])), rifles.id: Order.along(way(b, [Vector2i(8, 5), EAST, BRIDGE, WEST]))}
		ai._soldiers_first(orders)
		same([bridge in orders[tank.id].path, bridge in orders[rifles.id].path], [not careful, true], "tanks and soldiers over the bridge, careful: %s" % careful)
		if careful:
			same(orders[tank.id].path[-1], b.map.at(8, 5), "it stops at a distance")
