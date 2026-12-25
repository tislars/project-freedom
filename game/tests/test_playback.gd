extends TestSuite
## How a turn is shown: never a rule, and never a hint about what the player can't see.


func _board(b: Battle, orders: Dictionary) -> Board:
	var board := Board.new()
	board.map = b.map
	var frames: Array[Dictionary] = []
	var snap := func() -> void:
		var all := {}
		for u in b.units:
			if u.alive and (u.side == 0 or b.known[0].has(u.id)):
				var seen: bool = u.side == 0 or b.known[0][u.id].seen
				all[u.id] = {"side": u.side, "kind": u.kind, "hex": u.hex if seen else b.known[0][u.id].hex, "strength": u.strength, "suppression": u.suppression, "state": u.state_name(), "facing": u.facing, "seen": seen}
		frames.append(all)
	b.look()
	snap.call()
	b.after_beat = snap
	b.resolve(orders)
	board.play(frames, b.events.duplicate(true))
	return board


func test_hidden_enemies_do_not_change_the_pace() -> void:
	var lengths := []
	for moves: bool in [false, true]:
		var b := field({}, {}, "fog")
		put(b, 0, "rifles", 1, 5)
		var foe := put(b, 1, "rifles", 14, 5)
		var board := _board(b, {foe.id: Order.along(way(b, [Vector2i(14, 6), Vector2i(14, 7), Vector2i(14, 8)]))} if moves else {})
		lengths.append(board.length())
		board.free()
	same(lengths[1], lengths[0], "length of the turn")
	yes(lengths[0] < 3.0, "a quiet turn is short")


func test_volleys_follow_each_other_by_target() -> void:
	var b := field()
	for r in 5:
		put(b, 0, "mg", 5, 3 + r)
		put(b, 0, "tank", 4, 3 + r)
		put(b, 1, "rifles", 7, 3 + r)
	var board := _board(b, {})
	yes(board.length() <= Board.LONGEST + 0.01, "a busy turn takes %.1f seconds" % board.length())
	var shots := (board._beats[1].events as Array).filter(func(e: Dictionary) -> bool: return e.t == "fire")
	shots.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.start < y.start)
	yes(shots.size() > 10, "%d volleys" % shots.size())
	var order := []
	for i in shots.size():
		yes(i == 0 or shots[i].start > shots[i - 1].start, "one after the other")
		board.clock = Sound.when(board, shots[i])
		yes(board.beat() == 2 and absf(board.moment() - shots[i].start) < 0.001, "it sounds when it shows")
		if order.is_empty() or order.back() != shots[i].target:
			yes(not shots[i].target in order, "target by target")
			order.append(shots[i].target)
	for n in 6:
		board.clock = board._beats[n].from + 0.001
		same(board.beat(), n + 1, "beat")
		board.clock = board._beats[n].from + board._beats[n].length * board._beats[n].pace - 0.001
		same(board.beat(), n + 1, "still the same beat")
		yes(board.part() > 0.6, "traces show before the next beat")
	board.free()


func test_a_hit_counts_when_it_lands() -> void:
	var b := field()
	put(b, 0, "tank", 5, 5)
	var foe := put(b, 1, "rifles", 7, 5)
	var board := _board(b, {})
	var plays: Dictionary = board._beats[1]
	var was: Dictionary = board.frames[1][foe.id]
	var now: Dictionary = board.frames[2][foe.id]
	yes(now.strength < was.strength, "the tank hurts it")
	same(board._struck(foe.id, was, now, plays, plays.done[foe.id] - 0.01).strength, was.strength, "before")
	same(board._struck(foe.id, was, now, plays, plays.done[foe.id] + 0.01).strength, now.strength, "after")
	board.free()
