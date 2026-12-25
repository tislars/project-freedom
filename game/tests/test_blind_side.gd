extends TestSuite
## Units look where they face, and can be stormed from behind by whoever they haven't noticed.


func _sees(type: String, facing: int, foe_at: Vector2i, land: Dictionary = {}, fired: bool = false) -> bool:
	var b := field(land)
	var foe := put(b, 1, "rifles", foe_at.x, foe_at.y)
	foe.fired = fired
	return b.can_see(put(b, 0, type, 8, 5, facing), foe)


func test_sight_outside_the_front() -> void:
	same([_sees("rifles", 0, Vector2i(15, 5)), _sees("rifles", 0, Vector2i(6, 5)), _sees("rifles", 0, Vector2i(5, 5))], [true, true, false], "in the open: 2 hexes")
	same([_sees("scouts", 0, Vector2i(4, 5)), _sees("scouts", 0, Vector2i(3, 5))], [true, false], "scouts: 4")
	var woods := {}
	for c in range(3, 8):
		woods[Vector2i(c, 5)] = "f"
	same([_sees("rifles", 0, Vector2i(7, 5), woods), _sees("rifles", 0, Vector2i(6, 5), {Vector2i(6, 5): "f"})], [true, false], "in cover: 1 hex")
	same([_sees("scouts", 0, Vector2i(6, 5), {Vector2i(6, 5): "f"}), _sees("scouts", 0, Vector2i(5, 5), {Vector2i(5, 5): "f"})], [true, false], "scouts in cover: 2")
	yes(_sees("rifles", 0, Vector2i(1, 5), {}, true), "whoever fires is seen from every side")
	yes(_sees("rifles", 0, Vector2i(1, 5), {Vector2i(8, 5): "h"}), "a unit on a hill sees all round")


func test_mortars_turn_to_what_they_shell() -> void:
	var b := field()
	var m := put(b, 0, "mortar", 8, 5, 0)
	b.resolve({m.id: Order.shell(b.map.at(3, 5), 2)})
	same(m.facing, 3, "west")


func test_a_unit_that_arrives_turns_to_what_its_side_sees() -> void:
	for friend in [false, true]:
		var b := field()
		var u := put(b, 0, "rifles", 6, 5)
		put(b, 1, "mortar", 1, 5, 3)
		if friend:
			put(b, 0, "scouts", 0, 9, 1)
		b.look()
		b.resolve({u.id: Order.along(way(b, [Vector2i(7, 5)]))})
		same(u.facing, 3 if friend else 0, "a friend sees it: %s" % friend)


## Rifles storm a machine gun that faces west, from behind after some steps.
func _creep(type: String = "rifles", more: Callable = Callable(), from: int = 11, front: int = 3) -> Array:
	var b := field({Vector2i(8, 5): "v"})
	var gun := put(b, 1, "mg", 8, 5, front)
	gun.dug_in = true
	var u := put(b, 0, type, from, 5, 3)
	if more.is_valid():
		more.call(b, u, gun)
	b.look()
	var steps := range(from - 1, 7, -1).map(func(c: int) -> Vector2i: return Vector2i(c, 5))
	b.resolve({u.id: Order.along(way(b, steps), Order.ASSAULT)})
	return [u.strength, gun.strength, u.hex == b.map.at(8, 5), b]


func test_surprise_from_behind() -> void:
	var r := _creep()
	same(r.slice(0, 3), [10, 6, true], "the example in the design")
	same(r[3].units[0].hex, r[3].map.at(7, 5), "pushed towards the attacker's own line")
	yes(_surprised(r), "it is told")


func _surprised(r: Array) -> bool:
	return (r[3] as Battle).events.any(func(e: Dictionary) -> bool: return e.t == "stormed" and e.surprise)


func test_no_surprise() -> void:
	yes(not _surprised(_creep("rifles", Callable(), 11, 0)), "through the front")
	yes(not _surprised(_creep("tank")), "tanks")
	yes(not _surprised(_creep("scouts")), "scouts have engines")
	yes(not _surprised(_creep("rifles", Callable(), 10)), "seen at the start of the turn")
	var watched := func(b: Battle, _u: Unit, _gun: Unit) -> void: put(b, 1, "rifles", 14, 5, 3)
	yes(not _surprised(_creep("rifles", watched)), "seen by someone else")
	var old := func(b: Battle, _u: Unit, _gun: Unit) -> void:
		var s := Sighting.new()
		s.id = 77
		s.hex = b.map.at(13, 7)
		s.turn = b.turn - 2
		b.units.append(Battle._make(77, 0, UnitType.RIFLES))
		b.units[-1].hex = b.map.at(0, 0)
		b.known[1][77] = s
	yes(not _surprised(_creep("rifles", old)), "an old contact within 3 hexes")


func test_no_surprise_after_firing() -> void:
	var b := field()
	var gun := put(b, 1, "mortar", 8, 5, 3)
	var u := put(b, 0, "rifles", 10, 5, 3)
	b.known[1].clear()
	b.resolve({u.id: Order.along(way(b, [Vector2i(9, 5), Vector2i(8, 5)]), Order.ASSAULT, 3)})
	yes(not b.events.any(func(e: Dictionary) -> bool: return e.t == "stormed" and e.surprise), "it fired on beat 2")
	same(gun.hex == b.map.at(8, 5), true, "still there")


func test_a_storm_over_two_turns() -> void:
	var b := field({Vector2i(8, 5): "v"})
	var gun := put(b, 1, "mg", 8, 5, 3)
	var u := put(b, 0, "rifles", 13, 5, 3)
	b.look()
	b.resolve({u.id: Order.along(way(b, [Vector2i(12, 5), Vector2i(11, 5), Vector2i(10, 5), Vector2i(9, 5), Vector2i(8, 5)]), Order.ASSAULT, 3)})
	same(u.hex, b.map.at(11, 5), "out of its sight after turn 1")
	b.resolve({})
	same([gun.strength, u.strength], [6, 10], "surprised on turn 2")


func test_the_forecast_warns_that_surprise_can_fail() -> void:
	var b := field({Vector2i(8, 5): "v"})
	var gun := put(b, 1, "mg", 8, 5, 3)
	var u := put(b, 0, "rifles", 11, 5, 3)
	var hidden := put(b, 1, "rifles", 14, 0, 4)
	b.look()
	yes(b.known[1].has(u.id) and not b.known[0].has(hidden.id), "an enemy that you don't see has noticed you")
	var f := Forecast.make(b, 0, {u.id: Order.along(way(b, [Vector2i(10, 5), Vector2i(9, 5), Vector2i(8, 5)]), Order.ASSAULT)}, {gun.id: Order.hold()}, {})
	var says: String = f.reasons.get(gun.id, "")
	yes(says.begins_with("Forecast: stormed from behind on beat 6. That fails if the enemy has noticed your unit in the last turns."), "only what you know: " + says)


# --- What the enemy fears ---


func test_a_lost_contact_stays_as_a_suspicion() -> void:
	var b := field({Vector2i(5, 5): "f", Vector2i(5, 6): "f", Vector2i(5, 4): "f"})
	put(b, 1, "rifles", 12, 5, 3)
	var tank := put(b, 0, "tank", 6, 5)
	b.look()
	tank.hex = b.map.at(4, 5)
	b.look()
	yes(not b.known[1].has(tank.id) and b.lost[1].has(tank.id), "its hex is seen to be empty")
	same([b.view(1).lost[1].size(), b.view(0).lost[1].size()], [1, 0], "only its own side knows that")
	same(b.copy().lost[1].size(), 1, "a copy has it")
	b.turn = 2
	var can := b.whereabouts(1, b.lost[1][tank.id])
	yes(b.map.at(4, 5) in can and not b.map.at(8, 5) in can and not b.map.at(0, 11) in can, "behind the wood, not in sight or too far")
	var before := can.size()
	b.turn = 3
	yes(b.whereabouts(1, b.lost[1][tank.id]).size() > before, "it grows each turn")
	tank.hex = b.map.at(8, 5)
	b.look()
	same(b.lost[1].size(), 0, "found again")


func test_a_unit_that_was_seen_to_fall_is_no_suspicion() -> void:
	var b := field({Vector2i(8, 5): "f"})
	for r in [4, 5, 6]:
		put(b, 0, "tank", 6, r)
	var foe := put(b, 1, "mortar", 8, 5, 3)
	foe.strength = 1
	b.look()
	b.resolve({})
	same([foe.alive, b.known[0].size(), b.lost[0].size(), b.fallen[0]], [false, 0, 0, 1], "it is gone")


## What side 0 knows of the other side: contacts, suspicions, how many it saw fall, and the most there can be.
func _books(b: Battle) -> Array:
	return [b.known[0].keys(), b.lost[0].keys(), b.fallen[0], b.most_enemies(0)]


## Weak rifles walk out of sight into a wood, while their own mortar shells that wood or another place on this beat.
## Plays it on a screen that isn't shown.
func _into_the_wood(falls: bool, shells: int) -> BattleScreen:
	var b := field({Vector2i(9, 5): "f"}, {"enemy": [["rifles", "mortar"]]})
	put(b, 0, "rifles", 5, 5)
	var foe := put(b, 1, "rifles", 8, 5, 3)
	put(b, 1, "mortar", 15, 5, 3)
	foe.strength = 1
	b.look()
	yes(b.known[0].has(foe.id) and b.known[0][foe.id].seen, "in sight at first")
	var screen := BattleScreen.new()
	screen.battle = b
	screen.board = Board.new()
	screen.board.map = b.map
	screen._traces = Traces.new()
	screen._traces.ground = Ground.new()
	screen._traces.ground.map = b.map
	screen._run({foe.id: Order.along(way(b, [Vector2i(9, 5)])), 2: Order.shell(b.map.at(9, 5) if falls else b.map.at(9, 9), shells)})
	screen.board.play(screen._frames, screen._story)
	return screen


## Everything the player gets to see of it, but for where the shells land.
func _told(screen: BattleScreen) -> String:
	var story := screen._story.filter(func(e: Dictionary) -> bool: return e.t != "barrage")
	return str([screen._frames, story.map(func(e: Dictionary) -> Array: return [e.t, e.beat]), screen._tell([])])


func test_a_fall_out_of_sight_stays_unknown() -> void:
	var beats: Array = []
	for falls in [false, true]:
		var screen := _into_the_wood(falls, 1 if beats.is_empty() else beats[0])
		beats = screen.battle.events.filter(func(e: Dictionary) -> bool: return e.t == "move").map(func(e: Dictionary) -> int: return e.beat)
		same(beats.size(), 1, "it walks into the wood")
		_drop(screen)
	var screens := [false, true].map(func(falls: bool) -> BattleScreen: return _into_the_wood(falls, beats[0]))
	var fell: Array = screens[1].battle.events.filter(func(e: Dictionary) -> bool: return e.t == "destroyed")
	same(fell.map(func(e: Dictionary) -> int: return e.beat), beats, "it falls on that beat")
	same(_books(screens[1].battle), _books(screens[0].battle), "as if it still lived")
	same(_told(screens[1]), _told(screens[0]), "and so on the screen")
	screens.map(_drop)


func _drop(screen: BattleScreen) -> void:
	screen.board.free()
	screen._traces.ground.free()
	screen._traces.free()
	screen.free()


## Broken and cut off for the second time, behind a wall of trees, with an old contact of it.
func test_a_surrender_out_of_sight_stays_unknown() -> void:
	for seen in [false, true]:
		var b := field({}, {"enemy": [["rifles"]]})
		put(b, 0, "rifles", 1, 5)
		var foe := put(b, 1, "rifles", 5, 5, 3)
		if not seen:
			for r in 12:
				b.map.blocks[b.map.at(3, r)] = 1
		b.known[0].clear()
		var s := Sighting.new()
		s.id = foe.id
		s.hex = foe.hex
		s.turn = b.turn
		b.known[0][foe.id] = s
		foe.cut = 1
		foe.broken = true
		var shut := PackedByteArray()
		shut.resize(b.map.count)
		shut.fill(1)
		b._check_ways_home([shut, shut] as Array[PackedByteArray])
		b.look()
		same([foe.alive] + _books(b), [false, [], [], 1, 0] if seen else [false, [foe.id], [], 0, 1], "seen: %s" % seen)


func test_looking_later_at_where_it_fell_tells_nothing() -> void:
	for falls in [false, true]:
		var b := field({Vector2i(9, 5): "f", Vector2i(9, 4): "f", Vector2i(9, 6): "f", Vector2i(10, 5): "f"}, {"enemy": [["rifles", "mortar"]]})
		var scout := put(b, 0, "scouts", 0, 0)
		var foe := put(b, 1, "rifles", 12, 8, 3)
		put(b, 1, "mortar", 15, 5, 3)
		foe.strength = 1
		var s := Sighting.new()
		s.id = foe.id
		s.kind = foe.kind
		s.hex = b.map.at(10, 5)
		s.turn = b.turn
		b.known[0][foe.id] = s
		b.resolve({2: Order.shell(foe.hex if falls else b.map.at(1, 11), 1)})
		same(foe.alive, not falls, "shells")
		same([b.known[0].has(foe.id), b.fallen[0]], [true, 0], "an old contact, falls: %s" % falls)
		foe.hex = b.map.at(12, 8) if falls else b.map.at(9, 5)
		scout.hex = b.map.at(12, 11)
		scout.facing = 1
		b.look()
		same([b._looks_at(0, b.map.at(12, 8)), b._looks_at(0, s.hex)], [true, false], "now it looks at where it fell, falls: %s" % falls)
		same([b.known[0].has(foe.id), b.fallen[0]], [true, 0], "still an old contact, falls: %s" % falls)


## Both fall in the same volley, and the one that saw it is first or last in line.
func test_a_fall_in_sight_counts() -> void:
	for first in 2:
		var b := field({}, {"enemy": [["rifles"]], "player": [["rifles"]]})
		var pair := [put(b, first, "rifles", 6 if first == 0 else 8, 5, 0 if first == 0 else 3), put(b, 1 - first, "rifles", 8 if first == 0 else 6, 5, 3 if first == 0 else 0)]
		for u: Unit in pair:
			u.strength = 1
		b.look()
		b.resolve({})
		same(pair.map(func(u: Unit) -> bool: return u.alive), [false, false], "both fall")
		for side in 2:
			same([b.known[side].size(), b.lost[side].size(), b.fallen[side]], [0, 0, 1], "side %d saw it" % side)


func test_a_fall_counts_when_nobody_looks_there_any_more() -> void:
	var b := field({}, {"enemy": [["rifles", "mortar"]]})
	var u := put(b, 0, "rifles", 2, 5)
	var foe := put(b, 1, "rifles", 9, 5, 3)
	put(b, 1, "mortar", 15, 5, 3)
	foe.strength = 1
	b.look()
	yes(b.known[0].has(foe.id), "in sight")
	b.resolve({2: Order.shell(foe.hex, 1), u.id: Order.along(way(b, [Vector2i(1, 5), Vector2i(0, 5)]), Order.MOVE, 2)})
	yes(not b._looks_at(0, foe.hex), "nobody looks there now")
	same([foe.alive] + _books(b), [false, [], [], 1, 1], "it counts")


func test_the_most_enemies() -> void:
	for id: String in Battle.all():
		var data := Battle.load_data(id)
		var numbers := {}
		for s in 6:
			var b := Battle.create(data, s)
			for side in 2:
				yes(b.most_enemies(side) >= b.units.filter(func(u: Unit) -> bool: return u.side != side).size(), "%s: never too low" % id)
				same(b.view(side).most_enemies(side), b.most_enemies(side), "the view says the same")
			numbers[b.most_enemies(0)] = true
		same(numbers.size(), 1, id + ": it doesn't depend on the start")


func test_the_most_enemies_counts_a_prize_of_the_telegram() -> void:
	for i in 3:
		var b := Battle.create(Battle.load_data("halden"), 0)
		var most := b.most_enemies(0)
		b.prize = i
		b.prize_side = 1
		b.fallen[0] = 2
		var brings: bool = b.data.telegram.prizes[i].has("unit")
		same([b.most_enemies(0), b.view(0).most_enemies(0)], [most - 2 + int(brings), most - 2 + int(brings)], b.data.telegram.prizes[i].name)
		b.prize_side = 0
		same(b.most_enemies(0), most - 2, "ours")


## In the campaign both sides know what stands in the region they fight for.
func test_the_most_enemies_in_the_campaign() -> void:
	var f := Front.create(Front.load_data(), 3)
	for r in f.holders.size():
		for c in f.columns:
			c.at = r
		f.fights = PackedInt32Array([r])
		var b := Battle.create(f.scenario(r), 0)
		b.turn = b.last_turn()
		same(b.most_enemies(0), mini(f.view(0).units_in(r, 1), Battle.MOST_UNITS), f.region_name(r))


func test_the_most_enemies_never_tells_what_was_bought() -> void:
	var b := Battle.create(Battle.load_data("corvane"), 0)
	var most := b.most_enemies(0)
	b.resolve({Battle.buyer(1): Order.buy(PackedInt32Array([UnitType.RIFLES, UnitType.RIFLES]))})
	same(b.most_enemies(0), most, "the same")


## A side whose machine gun faces west, with a hidden enemy that it saw before somewhere behind it.
func _haunted(kind: String) -> Battle:
	var wood := {}
	for r in 12:
		wood[Vector2i(12, r)] = "f"
	var b := field(wood, {"attacker": 0, "immediate": false, "places": [{"name": "Halden", "hexes": [[8, 5]]}], "player": [[["rifles", 0, 0], ["rifles", 0, 0]]]})
	put(b, 1, "atgun", 8, 5, 3)
	put(b, 1, "mg", 8, 7, 3)
	put(b, 0, "rifles", 2, 5)
	var s := Sighting.new()
	s.id = 50
	s.kind = UnitType.index(kind)
	s.name = "1st"
	s.hex = b.map.at(13, 5)
	s.turn = b.turn - 1
	b.lost[1][50] = s
	b.look()
	return b


func test_the_ai_fears_a_lost_tank_where_it_would_hurt() -> void:
	var b := _haunted("tank")
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0)
	yes(ai._ghost != null and ai._ghost.kind == UnitType.TANK, "a guess about it")
	yes(b.in_sight(1)[ai._ghost.hex] == 0, "out of its sight")
	yes(not b.map.in_front(b.map.at(8, 5), 3, ai._ghost.hex) or not b.map.in_front(b.map.at(8, 7), 3, ai._ghost.hex), "at someone's back")
	b.lost[1].clear()
	ai = AI.new()
	ai.plan(b.view(1), 1, 0)
	yes(ai._ghost == null, "without a suspicion there is none")


func test_the_ai_sets_a_rear_guard() -> void:
	var b := _haunted("tank")
	var guards := 0
	for s in 10:
		var ai := AI.new()
		var orders := ai.plan(b.view(1), 1, s)
		if ai.name.contains(AI.GUARD):
			guards += 1
			yes(orders.values().any(func(o: Order) -> bool: return o.type == Order.HOLD and o.facing in [0, 1, 5]), "someone looks east")
	yes(guards > 0, "%d of 10 plans" % guards)


func test_the_ai_creeps() -> void:
	var b := field({Vector2i(8, 5): "v"}, {"attacker": 0, "places": [{"name": "Halden", "hexes": [[8, 5]]}]})
	var gun := put(b, 1, "mg", 8, 5, 3)
	gun.name = "1st Machine gun"
	gun.dug_in = true
	put(b, 0, "scouts", 1, 5)
	var u := put(b, 0, "rifles", 11, 6, 3)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(0), 0, 0)
	var creep := ai._creep()
	yes(creep.has(u.id) and creep[u.id].type == Order.ASSAULT, "from behind")
	b.resolve(creep)
	if gun.strength == 10:
		b.resolve({})
	same([gun.strength, u.strength], [6, 10], "it works")
