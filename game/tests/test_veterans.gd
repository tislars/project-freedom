extends TestSuite
## What units learn in the campaign (issue 110, ADR-056): per skill the rule, and a situation in which it decides.


static func _teach(u: Unit, skills: Array) -> Unit:
	u.skills = PackedStringArray(skills)
	return u


static func _said(b: Battle, what: String, id: int) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.t == what and e.get("unit", -1) == id)


## Plays the same turn with and without the skills, and gives both ends.
static func _both(make: Callable) -> Array:
	return [true, false].map(make)


func test_every_skill_is_complete() -> void:
	var known := {}
	for p: Dictionary in Skill.rules.paths:
		same((p.skills as Array).size(), 2, p.name + " has two skills")
		yes(UnitType.index(p.type) >= 0, p.name + " is for a type of unit")
		for s: Dictionary in p.skills:
			yes(not known.has(s.id) and s.text != "", s.name)
			known[s.id] = true
	for type: String in ["rifles", "mg", "scouts", "tank"]:
		same(Skill.paths(type).size(), 2, "two paths for " + type)
	same([1, 2, 3, 4, 5].map(func(n: int) -> int: return Skill.learned(n, "raiders").size()), [0, 1, 1, 2, 2], "after two battles, and after four")
	same(Array(Skill.learned(9, "")), [], "nothing without a path")
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json")):
		for type: String in ["rifles", "mg", "scouts", "tank"]:
			yes(Skill.paths(type).any(func(p: Dictionary) -> bool: return p.id == d.paths[type]), "%s has a taste for %s" % [d.name, type])


func test_a_crew_without_its_gun_has_no_use_for_what_it_learned() -> void:
	var b := field()
	var gun := _teach(put(b, 0, "mg", 5, 5), ["swing", "long_lane"])
	yes(gun.can("swing"), "with the gun")
	b._leave_gun(gun)
	same([gun.can("swing"), Array(gun.able())], [false, []], "without it")
	b._become(gun, UnitType.MG)
	yes(gun.can("swing"), "and with another one")


# --- Raiders ---


func _village(skilled: bool) -> Battle:
	var b := field({Vector2i(8, 5): "v"}, {"places": [{"name": "Halden", "hexes": [[8, 5]]}]})
	_teach(put(b, 0, "rifles", 6, 5), ["follow"] if skilled else [])
	put(b, 1, "rifles", 7, 5).suppression = 8
	b.resolve({0: Order.along(way(b, [Vector2i(7, 5), Vector2i(8, 5)]), Order.ASSAULT)})
	return b


func test_follow_through_takes_the_village_behind_the_trench() -> void:
	var ends := _both(_village)
	same(ends.map(func(b: Battle) -> int: return b.units[0].hex), [ends[0].map.at(8, 5), ends[0].map.at(7, 5)], "one hex further")
	same(ends.map(func(b: Battle) -> int: return b.owners[0]), [0, 1], "and that hex is the village")


func test_follow_through_is_one_hex_and_no_second_storm() -> void:
	var b := field()
	_teach(put(b, 0, "rifles", 2, 5), ["follow"])
	put(b, 1, "rifles", 3, 5).suppression = 8
	b.resolve({0: Order.along(way(b, [Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5)]), Order.ASSAULT)})
	same(b.units[0].hex, b.map.at(4, 5), "no more than one")
	b = field()
	_teach(put(b, 0, "rifles", 2, 5), ["follow"])
	put(b, 1, "rifles", 3, 5).suppression = 8
	put(b, 1, "rifles", 4, 5).suppression = 11
	b.resolve({0: Order.along(way(b, [Vector2i(3, 5), Vector2i(4, 5)]), Order.ASSAULT)})
	same(b.units[0].hex, b.map.at(3, 5), "whoever stands there stops them")
	same(_said(b, "stormed", 0).size(), 1, "one storm")


func _counterattack(skilled: bool) -> Dictionary:
	var b := field()
	_teach(put(b, 0, "rifles", 6, 5), ["follow", "prisoners"] if skilled else ["follow"])
	put(b, 0, "mortar", 3, 8)
	var foe := put(b, 1, "rifles", 7, 5)
	foe.suppression = 8
	b.look()
	b.resolve({0: Order.along(way(b, [Vector2i(7, 5)]), Order.ASSAULT)})
	var flees := Order.along(way(b, [Vector2i(8, 4), Vector2i(9, 4)]))
	foe.hex = b.map.at(8, 5)
	foe.suppression = 0
	return {"b": b, "foe": foe, "order": flees, "read": b.read(0, {foe.id: flees})}


func test_prisoners_tell_the_next_order_of_their_unit() -> void:
	var with := _counterattack(true)
	var foe: Unit = with.foe
	same(Array(with.read[foe.id].order.path), Array(with.order.path), "where it goes")
	same(with.read[foe.id].type, Order.MOVE, "and how")
	same(_counterattack(false).read, {}, "nothing without the skill")
	var goal: int = (with.read[foe.id].order as Order).path[-1]
	var forecast := Forecast.make(with.b, 0, {1: Order.shell(goal, 5)}, {}, with.read)
	yes(forecast.after.unit(foe.id).suppression > 0, "so the shells land where it will be")
	var blind := Forecast.make(with.b, 0, {1: Order.shell(goal, 5)}, {}, {})
	same(blind.after.unit(foe.id).hex == goal, false, "which nobody could foresee without them")
	with.b.resolve({foe.id: with.order, 1: Order.shell(goal, 5)})
	yes(foe.suppression > 0, "and they do")
	same(with.b.read(0, {foe.id: Order.hold()}), {}, "for one turn")


func test_prisoners_do_not_tell_who_gives_the_signal() -> void:
	var with := _counterattack(true)
	var foe: Unit = with.foe
	var o: Order = with.b.read(0, {foe.id: with.order.on_signal(77, Order.ARRIVED)})[foe.id].order
	same([o.waits(), Array(o.path)], [false, Array(with.order.path)], "only where to")
	same(with.b.read(1, {}), {}, "and the enemy learns nothing from them")


# --- Diggers ---


## The example of the issue: rifles leave a wood, and a machine gun walks in under fire.
func _wood(skilled: bool) -> Battle:
	var b := field({Vector2i(6, 5): "f"})
	_teach(put(b, 0, "rifles", 6, 5), ["trench"] if skilled else []).dug_in = true
	put(b, 0, "mg", 5, 5)
	put(b, 1, "rifles", 8, 5)
	b.resolve({0: Order.along(way(b, [Vector2i(6, 6), Vector2i(6, 7)])), 1: Order.along(way(b, [Vector2i(6, 5)]))})
	return b


func test_a_trench_that_is_left_covers_the_next_friend_at_once() -> void:
	var ends := _both(_wood)
	same(ends.map(func(b: Battle) -> int: return b.units[1].hex), [ends[0].map.at(6, 5), ends[0].map.at(6, 5)], "the gun is in the wood")
	same(ends.map(func(b: Battle) -> bool: return b.units[1].dug_in), [true, false], "dug in on arrival")
	same(ends[0].units[1].strength, 10, "so rifles can't hurt it")
	yes(ends[1].units[1].strength < 10, "and otherwise they do")


func test_what_makes_a_trench() -> void:
	var b := field()
	var digger := _teach(put(b, 0, "rifles", 6, 5), ["trench"])
	b.resolve({0: Order.along(way(b, [Vector2i(5, 5)]))})
	same(b.trenches, {}, "not dug in, no trench")
	digger.dug_in = true
	b.resolve({0: Order.along(way(b, [Vector2i(4, 5)]))})
	var h := b.map.at(5, 5)
	yes(b.trenches.has(h), "left behind")
	same([b.view(0).trenches.has(h), b.view(1).trenches.has(h)], [true, false], "the enemy doesn't know")
	yes(b.copy().trenches.has(h), "a copy keeps it")
	b.resolve({})
	same(b.trenches, {}, "gone after the next turn")
	digger.dug_in = true
	var foe := put(b, 1, "rifles", 6, 5)
	b._enter(0, b.map.at(3, 5))
	b._enter(1, b.map.at(5, 5))
	b._enter(1, b.map.at(4, 5))
	same([foe.dug_in, b.trenches], [false, {}], "no use to the enemy, who spoils it")


func _retreat(skilled: bool) -> Battle:
	var b := field()
	_teach(put(b, 0, "rifles", 7, 5), ["trench", "last_out"] if skilled else [])
	var foe := put(b, 1, "rifles", 9, 5)
	b.resolve({0: Order.along(way(b, [Vector2i(6, 5), Vector2i(5, 5), Vector2i(4, 5)]), Order.FALL_BACK), foe.id: Order.along(way(b, [Vector2i(8, 5), Vector2i(7, 5), Vector2i(6, 5)]))})
	return b


func test_last_out_fires_while_it_falls_back() -> void:
	var ends := _both(_retreat)
	same(ends[0].units[0].hex, ends[1].units[0].hex, "as far as the others")
	same(_said(ends[0], "fire", 0).map(func(e: Dictionary) -> int: return e.beat), [6], "on beat 6 only")
	same(_said(ends[1], "fire", 0), [], "others don't")
	yes(ends[0].units[1].strength < ends[1].units[1].strength, "who comes after them pays for it")


func test_last_out_fires_too_when_it_arrives_on_beat_6() -> void:
	var b := field()
	_teach(put(b, 0, "rifles", 7, 5), ["trench", "last_out"])
	put(b, 1, "mortar", 7, 4, 3)
	b.units[0].facing = 1
	b.resolve({0: Order.along(way(b, [Vector2i(6, 5)]), Order.FALL_BACK, 4)})
	same(_said(b, "move", 0).map(func(e: Dictionary) -> int: return e.beat), [6], "it arrives then")
	same(_said(b, "fire", 0).map(func(e: Dictionary) -> int: return e.beat), [2, 6], "and fires")


# --- Watchmen ---


## Two enemies one after the other: from the east, and later from the north-west.
func _crossfire(o: Callable) -> Battle:
	var b := field()
	var gun := _teach(put(b, 0, "mg", 6, 5), ["swing"])
	var first := put(b, 1, "rifles", 9, 5)
	var second := put(b, 1, "rifles", 4, 2)
	b.resolve({gun.id: o.call(b), first.id: Order.along(way(b, [Vector2i(10, 5), Vector2i(11, 5)]), Order.MOVE, 3), second.id: Order.along(way(b, [Vector2i(4, 3), Vector2i(5, 4)]))})
	return b


func test_swing_round_meets_two_enemies_in_one_turn() -> void:
	var east := _crossfire(func(_b: Battle) -> Order: return Order.hold(0))
	var west := _crossfire(func(_b: Battle) -> Order: return Order.hold(2))
	var swung := _crossfire(func(_b: Battle) -> Order: return Order.swing(2, 3))
	var hit := func(b: Battle) -> Array: return range(1, 3).map(func(id: int) -> bool: return _said(b, "fire", 0).any(func(e: Dictionary) -> bool: return e.target == id))
	same([hit.call(east), hit.call(west), hit.call(swung)], [[true, false], [false, true], [true, true]], "both only with the skill")
	same([swung.units[0].facing, swung.units[0].order.type], [2, Order.HOLD], "it holds there")
	yes(swung.units[0].dug_in, "and digs in, because it never moved")


func test_who_can_swing_round_and_when() -> void:
	var b := field()
	var gun := put(b, 0, "mg", 6, 5)
	yes(b.problem(gun, Order.swing(2, 3)) != "", "not without the skill")
	_teach(gun, ["swing"])
	same(b.problem(gun, Order.swing(2, 3)), "", "with it")
	yes(b.problem(gun, Order.swing(-1, 3)) != "", "to a side")
	b.give(gun, Order.swing(2, 3))
	same(gun.facing, 0, "not before its beat")
	b.begin({0: Order.hold()})
	b.play(Battle.STOP)
	same(b.problem(gun, Order.swing(2, 5)), "", "also in a stopped turn")
	b.redirect({0: Order.swing(2, 2)})
	b.play(Battle.BEATS)
	same(gun.facing, 2, "from beat 4 then")
	gun.suppression = 8
	b.resolve({0: Order.swing(4, 2)})
	same(gun.facing, 4, "pinned men can turn a gun")


func test_a_long_lane_shuts_a_gap_of_four() -> void:
	var gap := [Vector2i(8, 4), Vector2i(8, 5), Vector2i(8, 6), Vector2i(7, 7)]
	var b := field()
	var gun := put(b, 0, "mg", 6, 5)
	var o := Order.lane(way(b, gap), 0)
	yes(b.problem(gun, o) != "", "three hexes for others")
	_teach(gun, ["swing", "long_lane"])
	same(b.problem(gun, o), "", "four for them")
	same(b.problem(gun, Order.lane(way(b, gap.slice(0, 3)), 0)), "", "or three")
	yes(b.problem(gun, Order.lane(way(b, gap + [Vector2i(6, 7)]), 0)) != "", "not five")
	var north := put(b, 1, "rifles", 9, 4)
	var south := put(b, 1, "rifles", 8, 7)
	b.resolve({gun.id: o, north.id: Order.along(way(b, [gap[0]])), south.id: Order.along(way(b, [gap[3]]))})
	var hits := {}
	for e in b.events:
		if e.t == "lane":
			for id: int in e.hits:
				hits[id] = true
	same(hits.size(), 2, "nobody gets through on either side")


func test_the_computer_lays_a_long_lane_where_most_pass() -> void:
	var b := field()
	var gun := _teach(put(b, 0, "mg", 6, 5), ["swing", "long_lane"])
	var traffic := PackedInt32Array()
	traffic.resize(b.map.count)
	for v: Vector2i in [Vector2i(9, 5), Vector2i(8, 5), Vector2i(7, 5), Vector2i(8, 6)]:
		traffic[b.map.at(v.x, v.y)] = 2
	var lane := FireLane.best(b, gun, traffic, {})
	same(lane.path.size(), 4, "four hexes")
	same(b.problem(gun, lane), "", "that it can lay")
	gun.skills = PackedStringArray()
	same(FireLane.best(b, gun, traffic, {}).path.size(), 3, "three without the skill")


# --- Carriers ---


## Rifles in a wood, pinned, with two enemies in front of them, and a machine gun behind.
func _line(skilled: bool) -> Battle:
	var b := field({Vector2i(6, 5): "f"})
	var tired := put(b, 0, "rifles", 6, 5)
	tired.dug_in = true
	tired.suppression = 9
	tired.strength = 3
	_teach(put(b, 0, "mg", 5, 5), ["relieve"] if skilled else [])
	put(b, 1, "rifles", 7, 5)
	put(b, 1, "tank", 8, 5)
	var storm := {2: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT, 4)}
	b.resolve(storm.merged({1: Order.relieve(b.map.at(6, 5))} if skilled else {}))
	return b


func test_relieving_saves_the_line_and_the_men() -> void:
	var ends := _both(_line)
	var wood: int = ends[0].map.at(6, 5)
	same(ends.map(func(b: Battle) -> int: return b.unit_at(wood).side), [0, 1], "who has the wood")
	same(ends[0].units[0].hex, ends[0].map.at(5, 5), "the tired men are behind it")
	yes(ends[0].units[0].alive and not ends[1].units[0].alive, "and live")


func test_relieving_swaps_trenches_and_takes_over_the_front() -> void:
	var b := field({Vector2i(6, 5): "f"})
	var tired := put(b, 0, "rifles", 6, 5, 1)
	tired.dug_in = true
	tired.suppression = 8
	tired.order = Order.ambush(1)
	var gun := _teach(put(b, 0, "mg", 5, 5, 0), ["relieve"])
	b.resolve({1: Order.relieve(tired.hex)})
	same([gun.hex, tired.hex], [b.map.at(6, 5), b.map.at(5, 5)], "swapped")
	same(_said(b, "move", 0)[0].beat, _said(b, "move", 1)[0].beat, "at the same moment")
	same([gun.dug_in, gun.facing, tired.dug_in], [true, 1, false], "the place as it was")
	same(tired.order.type, Order.HOLD, "the other holds")


func test_who_can_be_relieved() -> void:
	var b := field()
	var gun := put(b, 0, "mg", 5, 5)
	var friend := put(b, 0, "rifles", 6, 5)
	yes(b.problem(gun, Order.relieve(friend.hex)) != "", "not without the skill")
	_teach(gun, ["relieve"])
	same(b.problem(gun, Order.relieve(friend.hex)), "", "with it")
	yes(b.problem(gun, Order.relieve(b.map.at(4, 5))) != "", "nobody there")
	var tank := put(b, 0, "tank", 4, 5)
	yes(b.problem(gun, Order.relieve(tank.hex)) != "", "not a tank")
	friend.broken = true
	yes(b.problem(gun, Order.relieve(friend.hex)) != "", "not broken men")
	friend.broken = false
	b.begin({})
	b.play(Battle.STOP)
	same(b.problem(gun, Order.relieve(friend.hex)), "", "also in a stopped turn")
	b.redirect({gun.id: Order.relieve(friend.hex)})
	b.play(Battle.BEATS)
	same(gun.hex, b.map.at(6, 5), "and in time")


func test_relieving_someone_who_leaves_is_just_a_move() -> void:
	var b := field()
	var gun := _teach(put(b, 0, "mg", 5, 5), ["relieve"])
	put(b, 0, "rifles", 6, 5)
	b.resolve({gun.id: Order.relieve(b.map.at(6, 5)), 1: Order.along(way(b, [Vector2i(7, 5), Vector2i(8, 5)]))})
	same([gun.hex, b.units[1].hex], [b.map.at(6, 5), b.map.at(8, 5)], "both went their way")


func _lift(skilled: bool) -> Battle:
	var b := field()
	put(b, 0, "tank", 2, 5)
	_teach(put(b, 0, "mg", 1, 5), ["relieve", "ride_along"] if skilled else [])
	put(b, 1, "mortar", 15, 11)
	var path := way(b, range(3, 10).map(func(c: int) -> Vector2i: return Vector2i(c, 5)))
	b.resolve({0: Order.along(path), 1: Order.ride(0) if skilled else Order.along(way(b, [Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]))})
	return b


func test_a_gun_that_rides_along_is_there_with_the_tanks() -> void:
	var ends := _both(_lift)
	var far := ends.map(func(b: Battle) -> int: return b.map.gap(b.units[0].hex, b.units[1].hex))
	same(far[0], 1, "right behind them")
	yes(far[1] >= 4, "and otherwise %d hexes back" % far[1])
	same(ends[0].units[1].on, -1, "off again")


# --- Shadows ---


## Scouts in a wood, 3 hexes from an enemy machine gun, guide shells on beat 5.
func _hideout(skilled: bool) -> Battle:
	var b := field({Vector2i(6, 5): "f"})
	_teach(put(b, 0, "scouts", 6, 5), ["lie_low"] if skilled else [])
	put(b, 0, "mortar", 3, 5)
	var gun := put(b, 1, "mg", 9, 5)
	b.look()
	b.resolve({1: Order.guided(gun.id, gun.hex, 5)})
	return b


func test_lying_low_saves_scouts_in_front_of_a_gun() -> void:
	var ends := _both(_hideout)
	same(ends[0].units[0].strength, 10, "nobody fires at them")
	yes(ends[1].units[0].strength < 10 or ends[1].units[0].suppression > 0, "otherwise the gun does")
	same([ends[0].known[1].has(0), ends[1].known[1].has(0)], [false, true], "because it doesn't know of them")
	yes(ends[0].units[2].strength < 10, "and their shells land")


func test_when_scouts_lie_low() -> void:
	var b := field({Vector2i(6, 5): "f"})
	var scouts := _teach(put(b, 0, "scouts", 6, 5), ["lie_low"])
	var foe := put(b, 1, "rifles", 9, 5)
	same(b.can_see(foe, scouts), false, "in cover")
	foe.hex = b.map.at(7, 5)
	yes(b.can_see(foe, scouts), "from the next hex")
	foe.hex = b.map.at(9, 5)
	scouts.fired = true
	yes(b.can_see(foe, scouts), "not when they fire")
	scouts.fired = false
	scouts.heading = 0
	yes(b.can_see(foe, scouts), "not when they have just come")
	scouts.heading = -1
	scouts.hex = b.map.at(6, 6)
	yes(b.can_see(foe, scouts), "not in the open")


func test_a_contact_that_can_lie_low_tells_nothing_by_staying_or_going() -> void:
	for side in 2:
		var views := [true, false].map(func(there: bool) -> Array:
			var b := field({Vector2i(6, 5): "f", Vector2i(6, 8): "f"})
			var scouts := _teach(put(b, side, "scouts", 6, 5), ["lie_low", "read_on"])
			scouts.heading = 0
			put(b, 1 - side, "rifles", 9, 5, 3)
			b.look()
			yes(b.known[1 - side][0].seen, "seen when they came")
			scouts.heading = -1
			if not there:
				scouts.hex = b.map.at(0, 11)
			b.turn += 1
			b.look()
			var s: Sighting = b.known[1 - side].get(0)
			var v := b.view(1 - side)
			return [s != null, s != null and s.seen, s.hex if s != null else -1, v.units.map(func(u: Unit) -> Array: return [u.id, u.hex, u.fired])])
		same(views[0], views[1], "whether they are there or not")
		same(views[0].slice(0, 2), [true, false], "it stays an old contact")


func _watched(skilled: bool) -> Dictionary:
	var b := field()
	_teach(put(b, 0, "scouts", 4, 5), ["lie_low", "read_on"] if skilled else [])
	put(b, 0, "mortar", 5, 8)
	var foe := put(b, 1, "rifles", 10, 5)
	b.look()
	var goes := Order.along(way(b, [Vector2i(9, 5), Vector2i(9, 6), Vector2i(10, 6)]))
	return {"b": b, "foe": foe, "order": goes, "read": b.read(0, {foe.id: goes})}


func test_reading_on_shows_where_the_shells_should_land() -> void:
	var with := _watched(true)
	var foe: Unit = with.foe
	same(Array(with.read[foe.id].order.path), Array(with.order.path), "the whole way")
	same(with.read[foe.id].has("men"), false, "not from prisoners")
	var plain := _watched(false)
	same(plain.read[foe.id].has("order"), false, "others see only the direction")
	var goal: int = with.b.map.at(8, 6)
	var forecast := func(from: Dictionary) -> Unit: return Forecast.make(from.b, 0, {1: Order.shell(goal, 5)}, {}, from.read).after.unit(foe.id)
	same([forecast.call(with).strength < 10, forecast.call(plain).strength < 10], [true, false], "so only they know that shells there hit")
	same(with.b.read(0, {foe.id: Order.hold()})[foe.id].has("order"), false, "nothing more of who stays")


# --- Decoys ---


## Everything this side knows, sees and is told of.
static func _knowledge(b: Battle, side: int) -> Array:
	var all := []
	for id: int in b.known[side]:
		var s: Sighting = b.known[side][id]
		all.append([s.hex, s.kind, s.name, s.strength, s.suppression, s.broken, s.dug_in, s.facing, s.heading, s.on, Array(s.lane), s.cut, Array(s.skills), s.turn, s.seen, s.told, s.prisoners])
	return all + b.view(side).units.filter(func(u: Unit) -> bool: return u.side != side).map(func(u: Unit) -> Array: return [u.kind, u.name, u.hex, u.facing, u.fired, u.heading, u.order.type])


func test_noise_sounds_like_an_engine_that_comes_there() -> void:
	for side in 2:
		var knows := ["tank", "scouts", "noise"].map(func(what: String) -> Array:
			var b := field()
			var there := what == "noise"
			var u := put(b, side, "tank" if what == "tank" else "scouts", 4 if there else 3, 5)
			_teach(u, ["noise"] if there else [])
			put(b, 1 - side, "rifles", 11, 5)
			b.map = BattleMap.new(range(12).map(func(r: int) -> String: return "................" if r != 5 else "......ffff......"), b.conditions)
			b.reports[1 - side] = 9 if side == 1 else 0
			b.look()
			var beats := []
			b.after_beat = func() -> void: beats.append(_knowledge(b, 1 - side))
			b.resolve({0: Order.noise(2) if there else Order.along(way(b, [Vector2i(4, 5)]), Order.MOVE, 1 if what == "tank" else 2)})
			return [beats, _knowledge(b, 1 - side), Forecast.make(b, 1 - side, {}, {}, {}).lines])
		same(knows[2], knows[0], "like tanks, on every beat, in the view and in the forecast")
		same(knows[2], knows[1], "and like scouts")
		same((knows[2][1] as Array).size(), 2, "one contact")
		same(knows[2][1][0][1], -1, "of nobody knows what")


## The enemy commander has one gun in the village. Rifles come from the south, and scouts wait in the north.
func _feint(skilled: bool) -> Battle:
	var b := field({}, {"places": [{"name": "Halden", "hexes": [[9, 5]]}]})
	var scouts := _teach(put(b, 0, "scouts", 9, 0, 5), ["noise"] if skilled else [])
	var rows := range(12).map(func(r: int) -> String: return "......fffffff..." if r in [1, 2] else (".........v......" if r == 5 else "................"))
	b.map = BattleMap.new(rows, b.conditions)
	put(b, 0, "rifles", 9, 11, 1)
	put(b, 1, "mg", 9, 5, 4)
	b.look()
	b.resolve({scouts.id: Order.noise(2)} if skilled else {})
	var ai := AI.new()
	var theirs := ai.plan(b.view(1), 1, 1)
	b.resolve(theirs)
	return b


func test_noise_turns_a_gun_away() -> void:
	var ends := _both(_feint)
	var north := func(b: Battle) -> bool: return b.map.in_front(b.units[2].hex, b.units[2].facing, b.map.at(9, 0))
	same(ends.map(north), [true, false], "to where nobody comes from")


func test_who_can_make_noise_and_when() -> void:
	var b := field()
	var scouts := put(b, 0, "scouts", 4, 5)
	yes(b.problem(scouts, Order.noise(2)) != "", "not without the skill")
	_teach(scouts, ["noise"])
	same(b.problem(scouts, Order.noise(2)), "", "with it")
	put(b, 1, "mortar", 15, 11)
	b.begin({0: Order.hold()})
	b.play(Battle.STOP)
	b.redirect({0: Order.noise(1)})
	b.play(Battle.BEATS)
	same(_said(b, "move", 0).map(func(e: Dictionary) -> int: return e.beat), [4], "also in a stopped turn, once")
	same([scouts.order.type, scouts.hex, scouts.heading], [Order.HOLD, b.map.at(4, 5), -1], "and they never moved")


func _surprised(skilled: bool) -> Battle:
	var b := field()
	_teach(put(b, 0, "scouts", 6, 5), ["noise", "slip_away"] if skilled else [])
	var foe := put(b, 1, "rifles", 9, 5)
	put(b, 1, "tank", 9, 6)
	b.look()
	b.resolve({foe.id: Order.along(way(b, [Vector2i(8, 5)])), 2: Order.along(way(b, [Vector2i(8, 6)]))})
	return b


func test_slipping_away_saves_scouts() -> void:
	var ends := _both(_surprised)
	yes(ends[0].units[0].alive and ends[0].units[0].strength > ends[1].units[0].strength, "they lose less")
	same(ends[0].map.gap(ends[0].units[0].hex, ends[0].map.at(6, 5)), 2, "two hexes back")
	same(ends[1].units[0].hex, ends[1].map.at(6, 5), "others stay")


func test_slipping_away_is_once_a_turn_and_not_from_a_move() -> void:
	var b := field()
	var scouts := _teach(put(b, 0, "scouts", 8, 5), ["noise", "slip_away"])
	put(b, 1, "tank", 12, 5)
	b.look()
	b.resolve({1: Order.along(way(b, range(11, 4, -1).map(func(c: int) -> Vector2i: return Vector2i(c, 5))))})
	yes(_said(b, "move", 0).size() <= 2, "once")
	b = field()
	scouts = _teach(put(b, 0, "scouts", 8, 5), ["noise", "slip_away"])
	put(b, 1, "rifles", 11, 5)
	b.look()
	b.resolve({0: Order.along(way(b, [Vector2i(9, 5)]))})
	same(scouts.hex, b.map.at(9, 5), "not when they go somewhere")


# --- Breakers ---


func _road(skilled: bool) -> Battle:
	var b := field({}, {"places": [{"name": "Halden", "hexes": [[8, 5]]}]})
	_teach(put(b, 0, "tank", 6, 5), ["roll_on"] if skilled else [])
	put(b, 1, "rifles", 7, 5).suppression = 8
	b.resolve({0: Order.along(way(b, [Vector2i(7, 5), Vector2i(8, 5)]), Order.ASSAULT)})
	return b


func test_rolling_on_over_pinned_men_takes_the_place_behind_them() -> void:
	var ends := _both(_road)
	same(ends.map(func(b: Battle) -> int: return b.owners[0]), [0, 1], "only with the skill")
	var b := field({Vector2i(7, 5): "f"})
	_teach(put(b, 0, "tank", 6, 5), ["roll_on"])
	put(b, 1, "rifles", 7, 5).suppression = 8
	b.resolve({0: Order.along(way(b, [Vector2i(7, 5), Vector2i(8, 5)]), Order.ASSAULT)})
	same(b.units[0].hex, b.map.at(7, 5), "not in a wood")


func _shot_at(skilled: bool) -> Battle:
	var b := field()
	var tank := _teach(put(b, 0, "tank", 6, 5), ["roll_on", "smoke_pots"] if skilled else [])
	tank.suppression = 8
	put(b, 1, "atgun", 10, 5)
	b.look()
	b.resolve({0: Order.pots()} if skilled else {0: Order.hold()})
	return b


func test_smoke_pots_save_a_pinned_tank() -> void:
	var ends := _both(_shot_at)
	same(ends[0].units[0].strength, 10, "in its smoke")
	yes(ends[1].units[0].strength <= 4, "and otherwise it is as good as lost")
	var b: Battle = ends[0]
	yes(b.smoke.has(b.units[0].hex) and b.smoke.size() == 1, "one hex, also next turn")
	yes(b.problem(b.units[0], Order.pots()) != "", "once per battle")
	yes(b.copy().units[0].smoked and b.view(0).unit(0).smoked, "its own side knows")
	same(b.view(1).units.filter(func(u: Unit) -> bool: return u.smoked).size(), 0, "the other isn't told")
	yes(b.problem(ends[1].units[0], Order.pots()) != "", "not without the skill")


# --- Hunters ---


## Tanks drive to a gun and storm it on beat 6.
func _drive(skilled: bool) -> Battle:
	var b := field()
	_teach(put(b, 0, "tank", 6, 5), ["on_the_move"] if skilled else [])
	var foe := put(b, 1, "rifles", 11, 5)
	foe.suppression = 4
	b.look()
	b.resolve({0: Order.along(way(b, range(7, 12).map(func(c: int) -> Vector2i: return Vector2i(c, 5))), Order.ASSAULT)})
	return b


func test_firing_on_the_move_opens_the_way() -> void:
	var ends := _both(_drive)
	same(_said(ends[0], "fire", 0).size(), 1, "once")
	same([_said(ends[0], "stormed", 0).size(), _said(ends[1], "stormed", 0).size()], [1, 0], "so that its storm works")
	yes(_said(ends[1], "repelled", 0).size() == 1, "which fails otherwise")


func test_who_rushes_never_fires_on_the_way() -> void:
	var b := field()
	_teach(put(b, 0, "tank", 3, 5), ["on_the_move"])
	put(b, 1, "rifles", 12, 5)
	b.resolve({0: Order.along(way(b, range(4, 10).map(func(c: int) -> Vector2i: return Vector2i(c, 5))), Order.RUSH)})
	same(_said(b, "fire", 0), [], "not even with the skill")


## Rifles walk past a wood, and tanks come after them.
func _bait(skilled: bool) -> Battle:
	var b := field({Vector2i(5, 5): "f"})
	var tank := _teach(put(b, 0, "tank", 5, 5), ["on_the_move", "wait_for_steel"] if skilled else [])
	put(b, 1, "rifles", 8, 4)
	put(b, 1, "tank", 10, 5)
	b.look()
	b.resolve({tank.id: Order.wait_for_steel(3) if skilled else Order.ambush(3), 2: Order.along(way(b, [Vector2i(9, 5), Vector2i(8, 5)]))})
	return b


func test_waiting_for_steel_keeps_the_ambush_for_the_tanks() -> void:
	var ends := _both(_bait)
	same(_said(ends[0], "fire", 0).map(func(e: Dictionary) -> int: return e.target)[0], 2, "first at the tanks")
	same(_said(ends[1], "fire", 0).map(func(e: Dictionary) -> int: return e.target)[0], 1, "others give themselves away")
	yes(ends[0].units[2].strength < ends[1].units[2].strength, "so the tanks lose more")
	yes(ends[1].problem(ends[1].units[0], Order.wait_for_steel(3)) != "", "only with the skill")


# --- The computer ---


func test_the_computer_relieves_a_pinned_friend() -> void:
	var b := field({Vector2i(6, 5): "f"}, {"places": [{"name": "Halden", "hexes": [[6, 5]]}]})
	b.owners[0] = 0
	var tired := put(b, 0, "rifles", 6, 5)
	tired.suppression = 10
	var gun := _teach(put(b, 0, "mg", 5, 5), ["relieve"])
	put(b, 1, "rifles", 8, 5)
	b.look()
	var ai := AI.new()
	ai._take_in(b.view(0), 0, {})
	same((ai._errands({}).get(gun.id, Order.hold()) as Order).type, Order.RELIEVE, "in every plan")
	gun.skills = PackedStringArray()
	ai._take_in(b.view(0), 0, {})
	same(ai._errands({}).has(gun.id), false, "not without the skill")


func test_the_computer_swings_a_gun_round_to_who_comes_from_the_side() -> void:
	var b := field()
	var gun := _teach(put(b, 0, "mg", 6, 5), ["swing"])
	put(b, 0, "scouts", 1, 5)
	var foe := put(b, 1, "rifles", 4, 1, 4)
	b.look()
	var ai := AI.new()
	ai._take_in(b.view(0), 0, {})
	var comes := {foe.id: Order.along(way(b, [Vector2i(4, 2), Vector2i(4, 3), Vector2i(5, 4)]))}
	var found := ai._swing({gun.id: Order.hold(0)}, comes)
	yes(found.has(gun.id), "a new order")
	var o: Order = found[gun.id]
	yes(o.start > 1 and b.map.in_front(gun.hex, o.facing, b.map.at(4, 3)), "to that side, in time")
	same(b.problem(gun, o), "", "that it can carry out")


func test_the_computer_goes_on_after_a_storm() -> void:
	var b := field({}, {"places": [{"name": "Halden", "hexes": [[8, 5]]}]})
	var raiders := _teach(put(b, 0, "rifles", 6, 5), ["follow"])
	var foe := put(b, 1, "rifles", 7, 5)
	foe.suppression = 11
	b.look()
	var ai := AI.new()
	ai._take_in(b.view(0), 0, {})
	var storm := {raiders.id: Order.along(way(b, [Vector2i(7, 5)]), Order.ASSAULT, 5)}
	var o: Order = ai._storm_onward(foe, storm)[raiders.id]
	same([Array(o.path), o.start], [Array(way(b, [Vector2i(7, 5), Vector2i(8, 5)])), 3], "into the village, and early enough")
	raiders.skills = PackedStringArray()
	same(ai._storm_onward(ai._v.unit(foe.id), storm).is_empty(), false, "from its own view")
	ai._take_in(b.view(0), 0, {})
	same(ai._storm_onward(foe, storm), {}, "others don't")


# --- What each side knows ---


func test_skills_are_known_once_a_unit_is_identified() -> void:
	for side in 2:
		var b := field()
		var veteran := _teach(put(b, side, "rifles", 12 if side == 1 else 3, 5), ["trench", "last_out"])
		var other := put(b, 1 - side, "rifles", 1 if side == 1 else 14, 5)
		b.look()
		yes(not b.known[1 - side].has(veteran.id), "out of sight")
		same(b.view(1 - side).unit(veteran.id), null, "nothing in the view")
		var told := Sighting.new()
		told.id = veteran.id
		told.hex = veteran.hex
		told.turn = 1
		told.told = true
		b.known[1 - side][veteran.id] = told
		same(Array(b.view(1 - side).unit(veteran.id).skills), [], "a contact doesn't tell")
		other.hex = b.map.at(7 if side == 1 else 8, 5)
		b.look()
		same(Array(b.view(1 - side).unit(veteran.id).skills), ["trench", "last_out"], "once it is seen")
		same(Array(b.copy().known[1 - side][veteran.id].skills), ["trench", "last_out"], "and in a copy")
		same(Array(b.view(side).unit(veteran.id).skills), ["trench", "last_out"], "its own side always knows")


func test_the_forecast_counts_on_skills_only_when_they_are_known() -> void:
	var b := field({Vector2i(12, 5): "f"})
	put(b, 0, "rifles", 7, 5)
	var hidden := _teach(put(b, 1, "mg", 12, 5), ["swing", "long_lane"])
	b.look()
	yes(not b.known[0].has(hidden.id), "hidden")
	var plain := Forecast.make(b, 0, {}, {}, {})
	hidden.skills = PackedStringArray()
	same(Forecast.make(b, 0, {}, {}, {}).lines, plain.lines, "the same forecast")


func test_the_new_orders_survive_a_save() -> void:
	for o: Order in [Order.swing(4, 5), Order.relieve(37, 2), Order.noise(3, 1), Order.pots(2), Order.wait_for_steel(3, 2)]:
		same(Order.from_dict(JSON.parse_string(JSON.stringify(o.to_dict()))).to_dict(), o.to_dict(), Order.NAMES[o.type])


func test_a_battle_with_veterans_replays_exactly() -> void:
	var data := Battle.load_data("halden").duplicate(true)
	for side: String in ["player", "enemy"]:
		for setup: Array in data[side]:
			for e: Array in setup:
				e.append_array(["Veteran " + e[0], 10, 4, {"rifles": "raiders", "mg": "watchmen"}.get(e[0], "")])
	var ends := range(2).map(func(_i: int) -> Array:
		var b := Battle.create(data, 3)
		for t in 3:
			var orders := {}
			for side in 2:
				orders.merge(AI.new().plan(b.view(side), side, 5))
			b.resolve(orders)
		return b.units.map(func(u: Unit) -> Array: return [u.id, u.hex, u.facing, u.strength, u.suppression, u.skills]))
	same(ends[0], ends[1], "twice the same")
	yes((ends[0] as Array).any(func(u: Array) -> bool: return u[5].size() == 2), "with skills")


# --- In the campaign ---


const OSTREL := 4


## The first week of a campaign in which the columns of 1st Rifles meet on Ostrel. The enemy commander is one of three.
func _campaign(leader: int = 0) -> Front:
	var f := Front.create(Front.load_data(), leader * 3)
	f.march({0: PackedInt32Array([OSTREL]), 100: PackedInt32Array([OSTREL])})
	return f


static func _unit(f: Front, side: int, unit_name: String) -> Array:
	for c in f.columns + f.away:
		for u: Array in c.units:
			if c.side == side and u[1] == unit_name:
				return u
	return []


## Ends the battle on Ostrel. strengths: what is left of some units, the others keep all of it.
static func _settle(f: Front, strengths: Dictionary = {}) -> void:
	var left: Array[Dictionary] = [{}, {}]
	for c in f.columns:
		for u: Array in c.units:
			left[c.side][u[1]] = strengths.get(u[1], 10)
	f.settle(OSTREL, 0, left)


func test_a_battle_counts_for_everyone_who_was_there() -> void:
	var f := _campaign()
	same(_unit(f, 0, "1st Mortars")[3], 0, "none yet")
	same(_unit(f, 0, "1st Rifles")[3], 3, "some have a past")
	_settle(f)
	same([_unit(f, 0, "1st Mortars")[3], _unit(f, 1, "1st Mortars")[3], _unit(f, 0, "2nd Rifles")[3]], [1, 1, 0], "for both sides, and nobody else")


func test_who_is_ready_chooses_a_path_and_learns_from_it() -> void:
	var f := _campaign()
	same(f.ready_to_learn(0).map(func(u: Array) -> String: return u[1]), ["1st Rifles", "1st Machine gun"], "after two battles")
	_unit(f, 0, "1st Rifles")[4] = "diggers"
	var there: Array = f.scenario(OSTREL).player[0].filter(func(e: Array) -> bool: return e[3] == "1st Rifles")[0]
	same(there.slice(3), ["1st Rifles", 10, 3, "diggers"], "it goes along to the battle")
	var b := Battle.create(f.scenario(OSTREL), 1)
	var skills := func(b: Battle) -> Array: return b.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.name == "1st Rifles").map(func(u: Unit) -> Array: return Array(u.skills))
	same(skills.call(b), [["trench"]], "the first skill")
	_settle(f)
	_unit(f, 0, "1st Rifles")
	same(Array(Skill.learned(_unit(f, 0, "1st Rifles")[3], "diggers")), ["trench", "last_out"], "and the second after the fourth")


func test_veterans_who_come_later_bring_their_skills() -> void:
	var data := {"rows": ["................"], "player": [[["rifles", 0, 0]]], "enemy": [[["rifles", 15, 0]]], "places": [{"name": "Halden", "hexes": [[8, 0]]}],
		"reinforcements": [{"side": 0, "turn": 2, "from": "Kestrel", "area": [[1, 0]], "units": [[["mg", "1st Machine gun", 7, 4, "carriers"]]]}]}
	var b := Battle.create(data, 0)
	b.resolve({})
	var gun := b.units[2]
	same([gun.name, gun.strength, gun.can("relieve"), gun.can("ride_along")], ["1st Machine gun", 7, true, true], "on arrival")


func test_the_enemy_commander_chooses_by_his_character() -> void:
	for i in 3:
		var f := _campaign(i)
		same(_unit(f, 1, "1st Rifles")[4], f.leader().paths.rifles, f.leader().name)
		same(_unit(f, 1, "1st Machine gun")[4], f.leader().paths.mg, "and his guns")
		same(_unit(f, 1, "2nd Rifles")[4], "", "not before they are ready")
	same(range(3).map(func(i: int) -> String: return _campaign(i).leader().paths.rifles + _campaign(i).leader().paths.mg).reduce(func(all: Dictionary, p: String) -> Dictionary: return all.merged({p: true}), {}).size(), 3, "all three differ")


func test_on_the_map_nobody_sees_the_veterans_of_the_other_side() -> void:
	var f := _campaign()
	for side in 2:
		var view := f.view(side)
		for c in view.columns:
			for u: Array in c.units:
				same(u.size(), 5 if c.side == side else 3, "%s for %d" % [u[1], side])


func test_a_unit_that_was_lost_and_picked_up_keeps_its_skills() -> void:
	var f := _campaign()
	_unit(f, 0, "1st Rifles")[4] = "raiders"
	_settle(f, {"1st Rifles": 0})
	same(_unit(f, 0, "1st Rifles"), ["rifles", "1st Rifles", 3, 4, "raiders"], "with the survivors")
	same(Front.from_dict(f.data, JSON.parse_string(JSON.stringify(f.to_dict()))).to_dict(), f.to_dict(), "and in the save")


func test_a_campaign_from_before_goes_on() -> void:
	var f := _campaign()
	var d := f.to_dict()
	for c: Dictionary in d.columns + d.away:
		c.units = c.units.map(func(u: Array) -> Array: return u.slice(0, 3))
	var old := Front.from_dict(f.data, d)
	same(_unit(old, 0, "1st Rifles"), ["rifles", "1st Rifles", 10, 0, ""], "without a past")
	_settle(old)
	same(_unit(old, 0, "1st Rifles")[3], 1, "from now on it counts")


func test_you_choose_until_the_march() -> void:
	var c := Campaign.begin(0)
	yes(c.can_choose("1st Rifles"), "ready")
	c.choose("1st Rifles", "watchmen")
	same(c.veteran("1st Rifles")[4], "", "a path for others")
	c.choose("2nd Rifles", "raiders")
	same(c.veteran("2nd Rifles")[4], "", "not ready")
	c.choose("1st Rifles", "raiders")
	c.regroup(0, ["1st Rifles", "1st Machine gun"], -1)
	c = Campaign.resume()
	same(c.veteran("1st Rifles")[4], "raiders", "saved, also when it changes columns")
	c.choose("1st Rifles", "diggers")
	same(c.veteran("1st Rifles")[4], "diggers", "you can still change your mind")
	c.march({})
	same([c.can_choose("1st Rifles"), c.veteran("1st Rifles")[4]], [false, "diggers"], "not after the march")
	Campaign.forget()
