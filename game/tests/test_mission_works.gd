extends TestSuite
## Charges, and opening what is closed (design, section 6).


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 14}
	data.merge(parts)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func theirs(m: Mission, type: String, c: int, r: int, facing: int = 3) -> Squad:
	return m.add(Squad.THEIRS, type, m.level.at(c, r), facing)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


# The level after a change


func test_a_changed_level_is_as_if_it_was_worked_out_from_the_start() -> void:
	for id: String in ["test_yard", "village"]:
		var first := Level.named(id)
		var steps := first.next.duplicate()
		var level := first
		for i in 6:
			var hex := Odds.draw(i, 1) % first.count
			level = level.changed({"kind": "blast", "x": level.centre(hex).x, "y": level.centre(hex).y})
		for a in level.count:
			for d in 6:
				var to := level._neighbour(a, d)
				if to >= 0:
					same(level.next[a * 6 + d] == to, level._can_step(a, to), "%s: the step from %d to %d" % [id, a, to])
		for i in 3000:
			var a := Odds.draw(i, 2) % level.count
			var b := Odds.draw(i, 3) % level.count
			var walls := level._solid.any(func(wall: Barrier) -> bool: return Geometry.crosses(level.centres[a], level.centres[b], wall.a, wall.b))
			same(level.clear(a, b), not walls, "%s: sight from %d to %d" % [id, a, b])
			for it: Barrier in [level.barriers[i % level.barriers.size()]]:
				if not it.post and it.kind != "gap" and Geometry.near(level.centres[a], it.a, it.b, Level.LINE_COVER):
					yes(Array(level._near[a]).any(func(n: int) -> bool: return level.barriers[n] == it), "%s: what is near %d" % [id, a])
		same(first.next, steps, "the first level is as it was")


func test_changing_a_level_is_fast() -> void:
	var level := Level.named("village")
	var start := Time.get_ticks_usec()
	for i in 10:
		var hex := Odds.draw(i, 1) % level.count
		level.changed({"kind": "blast", "x": level.centre(hex).x, "y": level.centre(hex).y})
	var each := (Time.get_ticks_usec() - start) / 10000
	yes(each < 60, "%d ms for each" % each)


# Opening


func test_open_wire_a_hedge_and_a_locked_door() -> void:
	for kind: String in ["wire", "hedge", "door"]:
		var parts := {"lines": [{"kind": kind, "points": [[1000, 0], [1000, 1967]]}]}
		if kind == "door":
			parts = {"houses": [{"id": "h", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "w", "at": 208, "locked": true}, {"side": "e", "at": 208}]}]}
		var m := fresh(parts)
		var marek := ours(m, "engineer", 5, 5, "Marek")
		var there := m.level.at(6, 5)
		var guard := theirs(m, "enemy_rifleman", 14, 11, 0)
		m.look_round()
		var level := m.level
		same([m.preview(0, "open", there).problem, m.places(0, "open").has(there)], ["", true], kind + " can be opened")
		same(m.preview(0, "open", m.level.at(4, 5)).problem, "Nothing there", "nothing on the other side")
		var noise: Array = m.preview(0, "open", there).noise
		same(noise.size(), 1 if kind == "door" else 0, "only a door makes noise")
		same(kinds(m.act(0, "open", there)).slice(0, 2), ["open", "noise"] if kind == "door" else ["open"], "he starts")
		yes(not m.level.is_next(marek.hex, there), "not open yet")
		guard.strength = 0
		var events := m.end_turn()
		yes("opened" in kinds(events) and m.level.is_next(marek.hex, there), kind + " is open next turn")
		yes(m.level.clear(marek.hex, there), "and you see through")
		yes(m.reach(0).has(there), "and walk through")
		yes(m.level != level and not level.is_next(marek.hex, there), "but the shared level is as it was")


func test_a_wall_cant_be_opened() -> void:
	var m := fresh({"lines": [{"kind": "low_wall", "points": [[1000, 0], [1000, 1967]]}, {"kind": "hedge", "points": [[840, 0], [840, 1967]]}]})
	ours(m, "engineer", 5, 5)
	same(m.preview(0, "open", m.level.at(6, 5)).problem, "Nothing there", "a low wall")
	same(m.preview(0, "open", m.level.at(4, 5)).problem, "", "a hedge")
	ours(m, "rifleman", 2, 2)
	same(m.preview(1, "open", m.level.at(6, 5)).problem, "Can't do", "only an engineer")


# Charges


func test_a_charge_goes_off_later_and_from_anywhere() -> void:
	var m := fresh()
	var marek := ours(m, "engineer", 5, 5, "Marek")
	var friend := ours(m, "rifleman", 6, 7, "Harker")
	var a := theirs(m, "enemy_rifleman", 7, 5, 0)
	var b := theirs(m, "enemy_rifleman", 8, 5, 0)
	var c := theirs(m, "enemy_rifleman", 9, 5, 0)
	b.strength = 9
	m.look_round()
	var hex := m.level.at(6, 5)
	yes("set_off" not in m.actions(0).map(func(x: Dictionary) -> String: return x.action), "nothing to set off")
	same(kinds(m.act(0, "charge", hex)), ["charge"], "silent")
	same([marek.uses.charge, marek.exposed, m.charges.size()], [1, false, 1], "one left")
	marek.acted = false
	same(m.preview(0, "set_off", hex).problem, "Next turn", "not in the same turn")
	marek.acted = true
	a.pinned = Squad.PINNED
	b.pinned = Squad.PINNED
	c.pinned = Squad.PINNED
	m.end_turn()
	m.move(0, m.level.at(1, 5))
	var shown := m.preview(0, "set_off", hex)
	same(shown.hits.map(func(h: Dictionary) -> Array: return [h.id, h.max]), [[1, 4], [2, 6], [3, 4]], "what it does, friends too")
	same(m.preview(1, "set_off", hex).problem, "No charge", "only the engineer sets off his own")
	var events := m.act(0, "set_off", hex)
	same([friend.strength, a.is_out(), b.strength, c.strength], [6, true, 5, 6], "8 next to it, 4 one further")
	same([marek.exposed, m.charges.size()], [false, 0], "nobody knows who did it")
	var noise: Dictionary = events.filter(func(e: Dictionary) -> bool: return e.kind == "noise")[0]
	same([noise.at, noise.level], [hex, 3], "it is heard where it lay")


func test_a_charge_breaks_walls() -> void:
	var m := fresh({"houses": [{"id": "h", "x": 1160, "y": 567, "w": 960, "d": 695, "doors": [{"side": "e", "at": 208}]}],
			"lines": [{"kind": "wall", "points": [[2440, 0], [2440, 1967]]}]})
	var marek := ours(m, "engineer", 5, 5, "Marek")
	var guard := theirs(m, "enemy_rifleman", 8, 5, 0)
	var far := theirs(m, "enemy_rifleman", 11, 8, 0)
	var hex := m.level.at(6, 5)
	m.look_round()
	yes(not m.level.clear(hex, guard.hex) and not guard.spotted, "he is inside")
	m.act(0, "charge", hex)
	guard.post = guard.hex
	m.end_turn()
	same(m.preview(0, "set_off", hex).hits.map(func(h: Dictionary) -> int: return h.id), [0], "it doesn't tell who is in there")
	marek.hex = m.level.at(3, 5)
	var events := m.act(0, "set_off", hex)
	same([guard.strength, far.strength], [2, 6], "through the wall that breaks")
	yes(m.level.is_next(hex, m.level.at(7, 5)), "there is a way in")
	yes("opened" in kinds(events) and guard.spotted, "and you see him")
	yes(not m.level.clear(m.level.at(7, 9), m.level.at(9, 7)) and not m.level.clear(m.level.at(14, 5), m.level.at(16, 5)), "the other walls stand")


func test_what_a_blast_reaches_is_what_is_clear_after_it() -> void:
	var level := Level.named("village")
	var checked := 0
	for i in 40:
		var hex := Odds.draw(i, 1) % level.count
		var after := level.changed({"kind": "blast", "x": level.centre(hex).x, "y": level.centre(hex).y})
		for other in level.count:
			if level.distance(hex, other) <= 2 and level.can_stand(hex) and level.can_stand(other):
				same(level.blast_reaches(hex, other), after.clear(hex, other), "from %d to %d" % [hex, other])
				checked += 0 if level.clear(hex, other) else 1
	yes(checked > 10, "walls in between: %d" % checked)


func test_works_go_through_json() -> void:
	var m := Mission.start("test_yard", 3)
	var marek := m.soldiers[3]
	marek.hex = m.level.at(8, 8)
	marek.uses.charge = 3
	for s in m.soldiers.slice(4):
		s.strength = 0
	m.act(3, "charge", m.places(3, "charge")[0])
	marek.acted = false
	m.act(3, "open", m.level.at(8, 9)) if m.preview(3, "open", m.level.at(8, 9)).problem == "" else m.act(3, "open", m.level.at(7, 9))
	same([m.charges.size(), m.opening.size()], [1, 1], "a charge, and a hedge being cut")
	for t in 3:
		var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "%d: the same state" % t)
		same(back.level.next, m.level.next, "%d: and the same ways" % t)
		if t == 1:
			m.act(3, "set_off", m.charges[0].hex)
			back.act(3, "set_off", back.charges[0].hex)
			yes(m.changes.size() == 2, "both changed the level")
		same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "%d: and the same turn" % t)
