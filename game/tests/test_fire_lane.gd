extends TestSuite
## A machine gun that fires at three hexes instead of at an enemy.


const ROAD := [Vector2i(7, 4), Vector2i(7, 5), Vector2i(7, 6)]  ## Two hexes in front of a gun on (5, 5).


func _gun(b: Battle, side: int = 0, c: int = 5, lane: Array = ROAD) -> Unit:
	var gun := put(b, side, "mg", c, 5)
	gun.order = Order.lane(way(b, lane), gun.facing)
	return gun


func test_example_from_the_issue() -> void:
	# Rifles that nobody has seen walk along the lane in the fog, or across it.
	for along: bool in [true, false]:
		var b := field({}, {}, "fog")
		_gun(b, 0, 5, [Vector2i(8, 5), Vector2i(7, 5), Vector2i(6, 5)] if along else ROAD)
		var foe := put(b, 1, "rifles", 9 if along else 8, 5)
		var pressure := []
		b.after_beat = func() -> void: pressure.append(foe.suppression)
		b.resolve({foe.id: Order.along(way(b, [Vector2i(8, 5), Vector2i(7, 5), Vector2i(6, 5)] if along else [Vector2i(7, 5), Vector2i(6, 5), Vector2i(6, 4)]))})
		same([pressure[1], pressure[3]], [3, 6] if along else [3, 3], "along: %s" % along)
		same(foe.hex, b.map.at(7, 5) if along else b.map.at(6, 4), "pinned in it, or through")
		same(foe.strength, 10, "no damage")


func test_cover_and_digging_in_sit_it_out() -> void:
	var b := field({Vector2i(7, 4): "f"})
	_gun(b)
	var woods := put(b, 1, "mortar", 7, 4)
	var open := put(b, 1, "mortar", 7, 5)
	var dug := put(b, 1, "mortar", 7, 6)
	dug.dug_in = true
	b.resolve({})
	same([woods.suppression, dug.suppression], [0, 0], "in cover")
	same(open.suppression, 6 - Battle.RECOVERY, "three times 2 in the open")
	var walker := field({Vector2i(7, 4): "f"})
	_gun(walker)
	var foe := put(walker, 1, "rifles", 8, 4)
	walker.resolve({foe.id: Order.along(way(walker, [Vector2i(7, 4)]))})
	same(foe.suppression, 7 - Battle.RECOVERY, "whoever changed hex this turn gets no cover: 3, 2 and 2")


func test_friends_are_hit_and_tanks_are_not() -> void:
	var b := field()
	_gun(b)
	var friend := put(b, 0, "rifles", 7, 4)
	var scouts := put(b, 0, "scouts", 7, 5)
	var tank := put(b, 1, "tank", 7, 6, 5)
	b.resolve({})
	same([friend.suppression, scouts.suppression], [2, 2], "after recovery")
	yes(b.events.all(func(e: Dictionary) -> bool: return e.t != "lane" or not tank.id in e.hits), "armour")


func test_two_lanes_count_once() -> void:
	var b := field()
	_gun(b)
	put(b, 0, "mg", 5, 6).order = Order.lane(way(b, ROAD), 0)
	var foe := put(b, 1, "mortar", 7, 5)
	b.resolve({})
	same(foe.suppression, 6 - Battle.RECOVERY, "as one lane")


func test_a_lane_pins_but_never_breaks() -> void:
	var b := field()
	_gun(b)
	var foe := put(b, 1, "mortar", 7, 5, 0)
	foe.suppression = 10
	b.resolve({})
	yes(not foe.broken, "not broken")
	same(foe.suppression, 11 - Battle.RECOVERY, "capped, also with its back to the gun")
	foe.suppression = 10
	foe.dug_in = false
	foe.cut = 1
	b.resolve({})
	yes(foe.suppression > 11 - Battle.RECOVERY, "but a unit that is cut off can be broken, as by all fire from the front")


func test_the_gun_fires_at_nothing_else() -> void:
	var b := field()
	var gun := _gun(b)
	var foe := put(b, 1, "rifles", 8, 5)
	b.resolve({})
	same(foe.suppression, 0, "in range, but not in the lane")
	yes(gun.fired and not gun.dug_in, "seen as firing, and not dug in")
	b.resolve({})
	same([gun.order.type, b.events.filter(func(e: Dictionary) -> bool: return e.t == "lane").size()], [Order.LANE, 3], "it goes on")


func test_smoke_does_not_stop_it() -> void:
	var b := field()
	_gun(b)
	var foe := put(b, 1, "mortar", 7, 5)
	b.smoke = {b.map.at(6, 5): 9, b.map.at(7, 5): 9}
	b.resolve({})
	same(foe.suppression, 2, "through the smoke")


func test_what_is_allowed() -> void:
	var b := field({Vector2i(6, 5): "f"})
	var gun := put(b, 0, "mg", 5, 5)
	same(b.problem(gun, Order.lane(way(b, [Vector2i(6, 4), Vector2i(6, 5), Vector2i(6, 6)]), 0)), "", "next to it, the forest itself too")
	yes(b.problem(gun, Order.lane(way(b, ROAD), 0)) != "", "behind the forest")
	b = field()
	gun = put(b, 0, "mg", 5, 5)
	same(b.problem(gun, Order.lane(way(b, ROAD), 0)), "", "in front")
	for wrong: Array in [ROAD.slice(0, 2), [ROAD[0], ROAD[1], ROAD[0]], [ROAD[0], ROAD[2], ROAD[1]], [Vector2i(7, 5), Vector2i(8, 5), Vector2i(9, 5)], [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)]]:
		yes(b.problem(gun, Order.lane(way(b, wrong), 0)) != "", str(wrong))
	yes(b.problem(gun, Order.lane(way(b, ROAD), 3)) != "", "behind its back")
	yes(b.problem(gun, Order.lane(way(b, ROAD), -1)) != "", "it needs a front")
	yes(b.problem(put(b, 0, "rifles", 5, 6), Order.lane(way(b, ROAD), 0)) != "", "only machine guns")
	same(FireLane.facing_for(b.map, gun.hex, 3, way(b, ROAD)), 0, "it turns to its lane")
	same(FireLane.facing_for(b.map, gun.hex, 1, way(b, [Vector2i(6, 4), Vector2i(7, 4), Vector2i(7, 3)])), 1, "but only when it must")


func test_a_saved_lane_is_the_same() -> void:
	var b := field()
	var o := Order.lane(way(b, ROAD), 0)
	same(Order.from_dict(JSON.parse_string(JSON.stringify(o.to_dict()))).to_dict(), o.to_dict(), "order")
	yes(not o.moves(), "a lane is no route")


func test_the_enemy_only_knows_a_lane_that_it_saw() -> void:
	for weather: String in ["summer", "fog"]:
		var b := field({}, {}, weather)
		var gun := _gun(b, 1, 9, [Vector2i(7, 4), Vector2i(7, 5), Vector2i(7, 6)])
		put(b, 0, "rifles", 3, 5)
		b.look()
		if weather == "summer":
			same(b.view(0).unit(gun.id).order.type, Order.HOLD, "not before it fires")
		b.resolve({})
		var seen := b.view(0).unit(gun.id)
		if weather == "fog":
			same(seen, null, "out of sight")
			continue
		same(Array(seen.order.path), Array(gun.order.path), "seen firing")
		same(Array(b.copy().view(0).unit(gun.id).order.path), Array(gun.order.path), "a copy knows it too")
		b.resolve({gun.id: Order.hold()})
		same(b.view(0).unit(gun.id).order.type, Order.HOLD, "seen to stop")


func test_the_forecast_reckons_with_a_known_lane() -> void:
	var b := field()
	var gun := _gun(b, 1, 9, [Vector2i(7, 5), Vector2i(6, 5), Vector2i(6, 4)])
	var mine := put(b, 0, "rifles", 4, 5)
	b.look()
	b.resolve({})
	var walk := {mine.id: Order.along(way(b, [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)]))}
	var f := Forecast.make(b, 0, walk, {}, {})
	yes((f.reasons.get(mine.id, "") as String).contains("by the enemy machine gun"), "reason: %s" % f.reasons)
	same(Forecast.make(b, 0, walk, {}, {gun.id: {"type": Order.LANE, "dir": -1}}).outcomes, f.outcomes, "scouts who read it agree")
	b.resolve(walk)
	same([mine.hex, mine.suppression], [f.after.unit(mine.id).hex, f.after.unit(mine.id).suppression], "comes true")


func test_ai_lays_lanes_on_routes_but_not_on_friends() -> void:
	var road := {}
	for c in 16:
		road[Vector2i(c, 5)] = "="
	var b := field(road, {"attacker": 1, "immediate": false, "places": [{"name": "Halden", "hexes": [[4, 5]]}]})
	var gun := put(b, 0, "mg", 5, 6)
	put(b, 0, "rifles", 4, 5)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(0), 0, 0)
	same(FireLane.best(ai._v, ai._v.unit(gun.id), ai._traffic(), {}), null, "not where it knows of nobody who may come")
	var foe := put(b, 1, "rifles", 12, 5)
	b.look()
	ai = AI.new()
	ai.plan(b.view(0), 0, 0)
	yes(not ai._foes.is_empty(), "they are known")
	var found := FireLane.best(ai._v, ai._v.unit(gun.id), ai._traffic(), {})
	yes(found != null, "a lane")
	same(b.problem(gun, found), "", "allowed")
	b.units[0].hex = _post(ai, gun)
	ai = AI.new()
	ai.plan(b.view(0), 0, 0)
	same((ai._drafts()[0][1][gun.id] as Order).type, Order.LANE, "on its post")
	foe.hex = b.map.at(b.units[0].hex % 16 + 2, b.units[0].hex / 16)
	b.look()
	ai = AI.new()
	ai.plan(b.view(0), 0, 0)
	yes((ai._drafts()[0][1][gun.id] as Order).type != Order.LANE, "with an enemy in range it aims")
	yes(Array(found.path).any(func(h: int) -> bool: return b.map.road[h] == 1), "on the way to Halden")
	var shut := {}
	for h in b.map.count:
		shut[h] = true
	same(FireLane.best(ai._v, ai._v.unit(gun.id), ai._traffic(), shut), null, "never over friends")


func test_ai_walks_around_a_lane_that_it_sees() -> void:
	var b := field({}, {"attacker": 0, "places": [{"name": "Halden", "hexes": [[13, 5]]}]})
	_gun(b, 1, 9, [Vector2i(7, 4), Vector2i(7, 5), Vector2i(7, 6)])
	put(b, 0, "rifles", 4, 5)
	put(b, 0, "tank", 4, 7)
	b.look()
	b.resolve({})
	var ai := AI.new()
	ai.plan(b.view(0), 0, 0)
	var lane := way(b, ROAD)
	for h in lane:
		yes(ai._risk(b.units[1])[h] > ai._risk(b.units[2])[h], "more dangerous on foot than for tanks")


func test_the_player_sees_no_more_than_was_noticed() -> void:
	var b := field()
	var gun := _gun(b, 1, 9)
	var mine := put(b, 0, "rifles", 7, 5)
	var other := put(b, 1, "rifles", 7, 4)
	var screen := BattleScreen.new()
	for seen: bool in [true, false]:
		var frame := {mine.id: {"side": 0, "seen": true, "hex": mine.hex}, gun.id: {"side": 1, "seen": seen, "hex": gun.hex}}
		screen._frames = [{}, {}, frame] as Array[Dictionary]
		var e := {"t": "lane", "beat": 2, "unit": gun.id, "from": gun.hex, "path": gun.order.path, "hits": PackedInt32Array([mine.id, other.id])}
		screen._blur_lane(e)
		same(Array(e.hits), [mine.id], "not that an unseen enemy was hit")
		same(Array(e.path), Array(gun.order.path) if seen else [mine.hex], "gun seen: %s" % seen)
		frame.erase(mine.id)
		screen._blur_lane(e)
		same(screen._witnessed(e), seen, "a lane that hits nobody shows only with its gun")
	screen.free()


func test_hits_out_of_sight_do_not_change_the_pace() -> void:
	var lengths := []
	for there: bool in [true, false]:
		var board := Board.new()
		var b := field()
		board.map = b.map
		var gun := _gun(b)
		var frame := {gun.id: {"side": 0, "seen": true, "hex": gun.hex, "strength": 10, "suppression": 0, "state": "Steady"}}
		if there:
			frame[9] = {"side": 1, "seen": false, "hex": b.map.at(7, 5), "strength": 10, "suppression": 0, "state": "Steady"}
		board.play([frame, frame, frame] as Array[Dictionary], [{"t": "lane", "beat": 2, "unit": gun.id, "from": gun.hex, "path": gun.order.path, "hits": PackedInt32Array([9])}] as Array[Dictionary])
		lengths.append(board.length())
		board.free()
	same(lengths[0], lengths[1], "length of the turn")


## Where the AI wants this gun when it holds.
func _post(ai: AI, gun: Unit) -> int:
	var o: Order = ai._drafts()[0][1][gun.id]
	return o.path[-1] if o.moves() else gun.hex
