extends TestSuite
## Units of the attacker that leave over an exit (design, section 6), and what each side learns of it.


## An open field with an exit on three hexes of the far edge of the attacker.
func _field(attacker: int = 0, more: Dictionary = {}, weather: String = "summer") -> Battle:
	var column := 15 if attacker == 0 else 0
	return field({}, {"attacker": attacker, "need": 2, "places": [], "exits": [[column, 4], [column, 5], [column, 6]]}.merged(more, true), weather)


func test_unbroken_units_leave_at_the_end_of_the_turn() -> void:
	var b := _field()
	var goes := put(b, 0, "rifles", 14, 5)
	var passes := put(b, 0, "mg", 15, 3)
	var scouts := put(b, 0, "scouts", 15, 4)
	var broken := put(b, 0, "rifles", 15, 6)
	broken.broken = true
	broken.suppression = 16
	var foe := put(b, 1, "rifles", 2, 11)
	b.resolve({goes.id: Order.along(way(b, [Vector2i(15, 5)]))})
	same([goes.alive, goes.out, goes.strength], [false, true, 10], "it left")
	same([passes.alive, scouts.alive, broken.alive, foe.alive], [true, true, true, true], "beside the exit, scouts, broken and an enemy")
	same([b.out, b.winner, b.copy().out, b.view(1).out], [1, -1, 1, 1], "one is not enough")
	same(b.events.filter(func(e: Dictionary) -> bool: return e.t == "out"), [{"t": "out", "beat": 6, "unit": goes.id, "hex": b.map.at(15, 5)}], "event")
	b.resolve({passes.id: Order.along(way(b, [Vector2i(15, 4)]))})
	same(b.out, 1, "scouts are in its way")


func test_the_defender_does_not_leave() -> void:
	var b := _field(1)
	var mine := put(b, 0, "rifles", 0, 5)
	put(b, 1, "rifles", 12, 5)
	b.resolve({})
	same([mine.alive, b.out], [true, 0], "it holds the exit")


func test_enough_units_out_wins() -> void:
	for attacker in 2:
		var b := _field(attacker)
		for r: int in [4, 5]:
			put(b, attacker, "rifles", 15 if attacker == 0 else 0, r)
		put(b, 1 - attacker, "rifles", 8, 11)
		b.resolve({})
		same([b.out, b.winner], [2, attacker], "also when nobody of the attacker is left on the map")


func test_too_few_units_out_loses() -> void:
	for attacker in 2:
		var b := _field(attacker, {"turns": 2})
		put(b, attacker, "rifles", 15 if attacker == 0 else 0, 4)
		put(b, attacker, "rifles", 8, 1)
		put(b, 1 - attacker, "rifles", 8, 11)
		b.resolve({})
		same(b.winner, -1, "still time")
		b.resolve({})
		same(b.winner, 1 - attacker, "time ran out")
		b = _field(attacker)
		put(b, attacker, "rifles", 15 if attacker == 0 else 0, 4)
		put(b, 1 - attacker, "rifles", 8, 11).strength = 0
		b.units[1].alive = false
		b.resolve({})
		same(b.winner, 1 - attacker, "nobody left to follow, even without a defender")


func test_units_still_to_come_can_follow() -> void:
	var b := _field()
	put(b, 0, "rifles", 15, 4)
	put(b, 1, "rifles", 2, 11)
	var next := Battle._make(100, 0, UnitType.index("rifles"))
	b.coming = [{"side": 0, "turn": 3, "from": "the edge", "area": PackedInt32Array([b.map.at(14, 5)]), "units": [next] as Array[Unit]}]
	b.resolve({})
	same([b.out, b.winner], [1, -1], "the map is empty, but more are coming")
	b.resolve({})
	b.resolve({100: Order.along(way(b, [Vector2i(15, 5)]))})
	same([b.out, b.winner], [2, 0], "the second wins it")


func test_who_sees_it_leave_knows_that_it_is_gone() -> void:
	# In fog. The first watcher is close, the second only saw the unit before.
	for close: bool in [true, false]:
		var b := _field(0, {}, "fog")
		var goes := put(b, 0, "rifles", 15, 5)
		put(b, 0, "rifles", 1, 1)
		put(b, 1, "mortar", 12 if close else 9, 5)
		b.look()
		if not close:
			var s := Sighting.new()
			s.id = goes.id
			s.hex = b.map.at(3, 11)
			s.kind = goes.kind
			s.turn = 1
			b.known[1][goes.id] = s
		b.resolve({})
		same([goes.out, b.view(1).out], [true, 1], "both know the number")
		same(b.known[1].has(goes.id), not close, "an old contact stays when nobody saw it go: %s" % (not close))


func test_a_side_learns_only_the_number() -> void:
	# Another type leaves in the fog: the other side's view and forecast are the same.
	var views: Array[String] = []
	for type: String in ["rifles", "tank"]:
		var b := _field(1, {}, "fog")
		put(b, 0, "rifles", 14, 11)
		put(b, 1, type, 0, 5)
		put(b, 1, "rifles", 1, 0)
		b.look()
		b.resolve({})
		var v := b.view(0)
		views.append(str([v.out, v.units.map(func(u: Unit) -> Array: return [u.id, u.hex]), Array(Forecast.make(b, 0, {}, {}, {}).lines)]))
	same(views[0], views[1], "view")
	yes(views[0].begins_with("[1,"), "the number: " + views[0])


func test_the_forecast_says_who_gets_out() -> void:
	var b := _field()
	var goes := put(b, 0, "rifles", 14, 5)
	put(b, 1, "rifles", 1, 11)
	put(b, 0, "rifles", 8, 1)  # Without anyone left to follow, the battle would be over.
	b.look()
	var orders := {goes.id: Order.along(way(b, [Vector2i(15, 5)]))}
	var f := Forecast.make(b, 0, orders, {}, {})
	same([f.outcomes[goes.id], f.lines[0]], ["Gets out", "1 of your units gets out if the enemy does nothing new"], "one")
	yes((f.reasons[goes.id] as String).contains("leaves the map"), f.reasons[goes.id])
	b.out = 1
	same(Forecast.make(b, 0, orders, {}, {}).lines[0], "1 of your units gets out, and you win if the enemy does nothing new", "enough")
	b.out = 0
	b.turn = b.last_turn()
	same(Forecast.make(b, 0, orders, {}, {}).lines[0], "1 of your units gets out, and you lose if the enemy does nothing new", "too few on the last turn")
	b = _field(1)
	put(b, 0, "mortar", 4, 5)
	var foe := put(b, 1, "tank", 2, 5)
	foe.heading = 3
	b.look()
	f = Forecast.make(b, 0, {}, {}, {})
	same([f.outcomes[foe.id], f.lines[0]], ["Gets out", "1 enemy unit gets out if the enemy does nothing new"], "an enemy that carries on")


func test_the_ai_goes_out_and_is_glad_of_it() -> void:
	for attacker in 2:
		var b := _field(attacker)
		var near := 13 if attacker == 0 else 2
		for r: int in [4, 6]:
			put(b, attacker, "rifles", near, r)
		put(b, 1 - attacker, "mortar", 8, 11)
		b.look()
		b.resolve(AI.new().plan(b.view(attacker), attacker, 0))
		same([b.out, b.winner], [2, attacker], "side %d leaves in one turn" % attacker)


func test_the_ai_expects_the_enemy_at_the_nearest_exit() -> void:
	var b := _field(1)
	put(b, 0, "rifles", 6, 8, 3)
	var foe := put(b, 1, "rifles", 2, 11)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(0), 0, 0)
	same((ai._guesses()[2][foe.id] as Order).path[-1], b.map.at(0, 6), "where it goes")


func test_leaving_shows_only_when_seen() -> void:
	var lengths := []
	for c: int in [0, 5]:
		var b := _field(1, {}, "fog")
		put(b, 0, "rifles", 14, 11)
		put(b, 1, "rifles", c, 5)
		var board := _play(b)
		lengths.append(board.length())
		board.free()
	same(lengths[0], lengths[1], "an unseen unit that leaves doesn't make the turn longer")
	var b := _field()
	put(b, 0, "rifles", 15, 5)
	put(b, 1, "rifles", 1, 11)
	var board := _play(b)
	yes(board.length() > lengths[0] + 1.0, "your own gets time to go")
	board.free()


func _play(b: Battle) -> Board:
	var board := Board.new()
	board.map = b.map
	b.look()
	var frames: Array[Dictionary] = []
	var snap := func() -> void:
		var all := {}
		for u in b.units:
			if u.alive and (u.side == 0 or b.known[0].has(u.id)):
				all[u.id] = {"side": u.side, "hex": u.hex, "strength": u.strength, "suppression": u.suppression, "state": u.state_name(), "facing": u.facing, "seen": true}
		frames.append(all)
	snap.call()
	b.after_beat = snap
	b.resolve({})
	board.play(frames, b.events.duplicate(true))
	return board
