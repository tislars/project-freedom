extends TestSuite
## Guards and patrols, ? and !, and what a group does with it (design, section 7).


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 40, "rows": 14}
	data.merge(parts)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func theirs(m: Mission, type: String, c: int, r: int, facing: int = 3, group: String = "") -> Squad:
	return m.add(Squad.THEIRS, type, m.level.at(c, r), facing, "", group)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


static func shots(events: Array[Dictionary]) -> int:
	return kinds(events).count("shot")


# Undisturbed


func test_a_guard_and_a_patrol_are_where_their_data_says() -> void:
	var m := Mission.start("test_yard", 1)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/test_yard.json"))
	for s in m.soldiers:
		if s.side == Squad.OURS:
			s.strength = 0
	for t in range(1, 9):
		for i in 3:
			var s := m.soldiers[4 + i]
			var d: Dictionary = data.enemies[i]
			same(m.turn, t, "the turn")
			if d.has("route"):
				var stop: Array = d.route[(t - 1) % d.route.size()]
				same(s.hex, m.level.at(int(stop[0]), int(stop[1])), "turn %d: the patrol" % t)
				if stop.size() > 2:
					same(s.facing, int(stop[2]), "turn %d: where it looks" % t)
			else:
				same(s.hex, m.level.at(int(d.hex[0]), int(d.hex[1])), "turn %d: a guard stays" % t)
				same(s.facing, int(d.looks[(t - 1) % d.looks.size()]) if d.has("looks") else int(d.facing), "turn %d: and looks" % t)
		m.end_turn()


func test_the_ghost_is_right_when_nothing_disturbs() -> void:
	var checked := 0
	for i in 60:
		var m := Mission.start("test_yard", i)
		for s in m.soldiers:
			s.strength = 0 if s.side == Squad.OURS else s.strength
		if i % 4 > 0:  # One is on its way to something, and back.
			Notice.suspect(m, m.soldiers[3 + i % 4].group, m.level.at(9, 6 + Odds.draw(i, 9) % 3))
		Notice.settle(m)
		for t in 6:
			var ghosts := {}
			for s in m.soldiers:
				# Someone on one of its stops is a disturbance.
				var stands := func(stop: Vector2i) -> bool: return m.soldiers.any(func(o: Squad) -> bool: return o != s and o.side == s.side and o.hex == stop.x)
				if s.side == Squad.THEIRS and not s.route.any(stands):
					ghosts[s.id] = Guards.next_step(m, s)
			m.end_turn()
			for id: int in ghosts:
				same([m.soldiers[id].hex, m.soldiers[id].facing], [ghosts[id].path[-1], ghosts[id].facing], "%d, turn %d: soldier %d" % [i, t, id])
				checked += 1
	yes(checked > 900, "enough")


func test_ghosts_are_only_of_who_you_know() -> void:
	var m := Mission.start("test_yard", 1)
	for ghost in m.ghosts():
		yes(m.soldiers[ghost.id].spotted, "known")
	same(m.ghosts().size(), m.known(Squad.OURS).filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS).size(), "all of them")


func test_who_nobody_sees_or_hears_changes_nothing() -> void:
	for i in 40:
		var told: Array = []
		var states: Array = []
		for variant in 2:
			var m := Mission.start("test_yard", i)
			var level := m.level
			for s in m.soldiers.slice(1, 4):
				s.strength = 0
			var s := m.soldiers[0]
			s.hex = [level.at(2, 11), level.at(3, 9)][variant]  # Two corners of the shed.
			for t in 1 + i % 8:
				m.end_turn()
			same(m.soldiers.slice(4).map(func(e: Squad) -> String: return e.group.mark), ["", "", ""], "nobody notices")
			states.append(m.soldiers.slice(4).map(func(e: Squad) -> Array: return [e.hex, e.facing, e.strength, e.group.mark, e.errand]))
			told.append(m.drawn)
		same(states[0], states[1], "%d: the same enemy turn" % i)
		same(told[0], told[1], "%d: and the same luck" % i)


# ? and !


func test_a_stone_draws_a_guard_that_looks_and_goes_back() -> void:
	var m := fresh()
	var s := ours(m, "scout", 3, 1)
	var guard := theirs(m, "enemy_rifleman", 14, 7, 0)
	m.look_round()
	var stone := m.level.at(10, 4)
	m.act(s.id, "distract", stone)
	same([guard.group.mark, guard.facing], ["?", m.level.direction(guard.hex, stone)], "it turns at once")
	same(m.ghosts()[0].hex, stone, "the ghost goes there")
	s.hex = m.level.at(0, 13)
	m.end_turn()
	same([guard.hex, guard.group.mark], [stone, "?"], "it comes to look")
	m.end_turn()
	same([guard.hex, guard.facing, guard.group.mark], [m.level.at(14, 7), 0, ""], "and goes back to its post")


func test_the_second_time_in_a_later_round_it_knows() -> void:
	var m := fresh()
	var s := ours(m, "scout", 3, 1)
	var other := ours(m, "scout", 3, 2)
	var guard := theirs(m, "enemy_rifleman", 14, 7, 0)
	m.look_round()
	m.act(s.id, "distract", m.level.at(10, 4))
	m.act(other.id, "distract", m.level.at(10, 5))
	same(guard.group.mark, "?", "twice in one round is once")
	m.end_turn()
	s.hex = m.level.at(3, 13)
	other.hex = m.level.at(4, 13)
	m.act(s.id, "distract", m.level.at(8, 9))
	same(guard.group.mark, "!", "the next round")


func test_what_makes_it_know_at_once() -> void:
	# Seeing you.
	var m := fresh()
	var s := ours(m, "rifleman", 10, 1)
	var guard := theirs(m, "enemy_rifleman", 14, 7)
	m.look_round()
	m.move(s.id, m.level.at(11, 7))
	same([guard.group.mark, guard.group.knows.keys()], ["!", [s.id]], "it saw you")
	same(shots(m.end_turn()), 1, "and it shoots in its own turn")
	# A shot, over the whole level.
	m = fresh({"lines": [{"kind": "wall", "points": [[4200, 0], [4200, 2000]]}]})
	s = ours(m, "rifleman", 2, 7)
	guard = theirs(m, "enemy_rifleman", 12, 7)
	guard.strength = 40
	var far := theirs(m, "enemy_rifleman", 38, 3)
	m.look_round()
	m.act(s.id, "shoot", guard.id)
	same([guard.group.mark, guard.group.knows.keys()], ["!", [s.id]], "it is attacked")
	same([far.group.mark, far.group.knows.keys()], ["!", []], "it hears a shot, but doesn't know who")
	# A friend that falls.
	m = fresh()
	s = ours(m, "scout", 15, 7)
	guard = theirs(m, "enemy_rifleman", 14, 7)
	var witness := theirs(m, "enemy_rifleman", 9, 7, 0)
	var other := theirs(m, "enemy_rifleman", 9, 10, 3)
	m.look_round()
	guard.group.knows = {}
	s.exposed = false
	m.act(s.id, "takedown", guard.id)
	same(m.preview(s.id, "takedown", guard.id).problem, "Not hidden", "the witness sees that place")
	m._fall(guard)
	same([witness.group.mark, other.group.mark], ["!", ""], "who sees him fall knows")


func test_a_man_of_his_own_group_has_to_see_it_too() -> void:
	for facing: int in [3, 0]:  # He looks away, or at his friend.
		var m := fresh()
		var s := ours(m, "scout", 15, 7)
		var guard := theirs(m, "enemy_rifleman", 14, 7, 3, "pair")
		var friend := theirs(m, "enemy_rifleman", 9, 7, facing, "pair")
		m.look_round()
		var plan := m.preview(s.id, "takedown", guard.id)
		if facing == 0:
			m._fall(guard)
		else:
			same([plan.problem, Array(plan.seen_by)], ["", []], "nobody sees it")
			m.act(s.id, "takedown", guard.id)
		same([guard.is_out(), friend.group.mark], [true, "!" if facing == 0 else ""], "facing %d" % facing)


func test_the_preview_says_who_would_see_him_fall() -> void:
	var m := fresh()
	var s := ours(m, "scout", 15, 7)
	var guard := theirs(m, "enemy_rifleman", 13, 7)
	var witness := theirs(m, "enemy_rifleman", 5, 7, 0)
	theirs(m, "enemy_rifleman", 5, 10, 3)
	m.look_round()
	var plan := m.preview(s.id, "takedown", guard.id, m.level.at(14, 8))
	same([plan.problem, Array(plan.seen_by)], ["", [witness.id]], "who looks that way, and not who looks elsewhere")
	same(Array(m.preview(s.id, "move", m.level.at(14, 8)).seen_by), [], "going there is no fall")
	witness.spotted = false
	same(Array(m.preview(s.id, "takedown", guard.id, m.level.at(14, 8)).seen_by), [], "nor does it tell of one you don't know")
	m.look_round()
	m.move(s.id, m.level.at(14, 8))
	m.act(s.id, "takedown", guard.id)
	same([guard.is_out(), witness.group.mark], [true, "!"], "and so it goes")


func test_who_finds_you_in_its_own_turn_waits_with_shooting() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 5, 7)
	var guard := theirs(m, "enemy_rifleman", 12, 7, 0)
	guard.looks = PackedInt32Array([0, 3])
	m.look_round()
	guard.hex = m.level.at(9, 7)
	guard.post = guard.hex
	var events := m.end_turn()
	same([guard.group.mark, shots(events), guard.watching], ["!", 0, false], "it finds you, and doesn't shoot yet")
	same(shots(m.end_turn()), 1, "the next turn it does")


func test_an_old_hand_turns_but_never_leaves_his_post() -> void:
	var m := fresh()
	var s := ours(m, "scout", 3, 1)
	var hand := theirs(m, "enemy_rifleman", 14, 7, 0)
	hand.stays = true
	m.look_round()
	var stone := m.level.at(10, 4)
	m.act(s.id, "distract", stone)
	same([hand.group.mark, hand.facing], ["?", m.level.direction(hand.hex, stone)], "he turns to a stone, as anyone")
	same([m.ghosts()[0].hex, m.ghosts()[0].facing], [hand.hex, 0], "but his ghost stays, and looks back")
	s.hex = m.level.at(0, 13)
	same(kinds(m.end_turn()).count("move"), 0, "he doesn't walk")
	same([hand.hex, hand.facing, hand.group.mark], [m.level.at(14, 7), 0, ""], "in his own turn he looks back")
	m.act(s.id, "distract", m.level.at(5, 13))
	same(hand.group.mark, "", "too far away to hear")
	m.end_turn()
	s.hex = m.level.at(3, 1)
	m.act(s.id, "distract", stone)
	same(hand.group.mark, "!", "the second time he knows, as anyone")
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level).soldiers[1].stays, true, "and it is saved")


func test_an_old_hand_stays_in_the_alarm_and_under_fire() -> void:
	var m := fresh({"lines": [{"kind": "low_wall", "points": [[2360, 800], [2360, 1000]]}]})
	m.alarm = Alarm.new()
	var gun := ours(m, "gunner", 1, 7)
	var hand := theirs(m, "enemy_rifleman", 15, 7, 3)
	hand.stays = true
	hand.strength = 50
	m.look_round()
	for t in 6:
		m.act(gun.id, ["shoot", "suppress"][t % 2], hand.id)
		m.end_turn()
		same(hand.hex, m.level.at(15, 7), "turn %d: he is where he was" % t)
	same(m.alarm.state, "alarm", "he does call")


func test_a_guard_stays_within_15_hexes_of_its_post() -> void:
	var m := fresh()
	var guard := theirs(m, "enemy_rifleman", 2, 7, 0)
	Notice.suspect(m, guard.group, m.level.at(30, 7))
	for t in 3:
		m.end_turn()
		yes(m.level.distance(guard.hex, guard.post) <= 15, "turn %d" % t)
		if t == 1:
			same(guard.hex, m.level.at(17, 7), "it goes as far as it may")
	var patrol := theirs(m, "enemy_rifleman", 2, 9, 0)
	patrol.route = [Vector2i(patrol.hex, -1)]
	Notice.suspect(m, patrol.group, m.level.at(22, 9))
	m.end_turn()
	m.end_turn()
	same(patrol.hex, m.level.at(22, 9), "a patrol goes all the way")


func test_two_who_walk_together_share_what_they_know() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 10, 1)
	var a := theirs(m, "enemy_rifleman", 14, 7, 3, "pair")
	var b := theirs(m, "enemy_rifleman", 14, 9, 0, "pair")
	var lone := theirs(m, "enemy_rifleman", 30, 9, 0)
	m.look_round()
	m.move(s.id, m.level.at(11, 7))
	same([a.group == b.group, b.group.mark, lone.group.mark], [true, "!", ""], "the pair, and nobody else until somebody calls")


func test_it_only_knows_where_it_saw_you_last() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1240, 0], [1240, 900]]}]})
	var s := ours(m, "rifleman", 8, 7)
	var guard := theirs(m, "enemy_rifleman", 13, 3)
	m.look_round()
	m.act(s.id, "shoot", guard.id)
	if guard.is_out():
		guard.strength = 5
	same(guard.group.knows, {s.id: s.hex}, "where you shot from")
	s.hex = m.level.at(3, 2)
	same(m.foes(guard).size(), 0, "behind the wall it can do nothing to you")
	same(guard.group.knows[s.id], m.level.at(8, 7), "and thinks you are still there")


func test_previews_with_guards_are_what_happens() -> void:
	var level := Level.named("test_yard")
	var free: Array = range(level.count).filter(level.can_stand)
	var sure := 0
	var other_chance := 0
	for i in 500:
		var m := Mission.on(level, i)
		for n in 5:
			var hex: int = free[Odds.draw(i, n) % free.size()]
			if m.soldiers.all(func(s: Squad) -> bool: return s.hex != hex):
				m.add(0 if n == 0 else 1, "rifleman" if n == 0 else "enemy_rifleman", hex, Odds.draw(i, n + 10) % 6)
		m.look_round()
		for s in m.soldiers:
			s.last_hex = s.hex
			s.spotted = true
			if s.group and Odds.draw(i, s.id + 40) % 4 == 0:
				s.group.mark = "!"
				s.watching = true
		var hexes := m.reach(0).hexes
		if hexes.is_empty() or m.soldiers.size() < 2:
			continue
		var to := hexes[Odds.draw(i, 20) % hexes.size()]
		var tags := m.targets(0, to)
		tags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chance > b.chance)
		var shown := m.preview(0, "shoot", tags[0].id, to)
		var walked := m.move(0, to)
		same(walked.filter(func(e: Dictionary) -> bool: return e.kind == "shot").map(func(e: Dictionary) -> Array: return [e.id, e.chance]).slice(0, 1),
				shown.watchers.map(func(w: Dictionary) -> Array: return [w.id, w.chance]).slice(0, 1), "%d: who shoots on the way" % i)
		if m.soldiers[0].is_out() or shown.problem != "":
			continue
		var shot := m.act(0, "shoot", tags[0].id).filter(func(e: Dictionary) -> bool: return e.kind == "shot")
		same([shot[0].chance, shot[0].why], [shown.chance, shown.why], "%d: the shot after it" % i)
		for id: int in shown.hears:
			yes(m.soldiers[id].is_out() or m.soldiers[id].group.mark != "", "%d: who hears it reacts" % i)
		if shot[0].chance == 100:
			sure += 1
		else:
			other_chance += 1
	yes(sure > 30 and other_chance > 30, "both happen: %d and %d" % [sure, other_chance])


func test_groups_go_through_json() -> void:
	for i in 10:
		var m := Mission.start("test_yard", i)
		for t in 4:
			for s in m.soldiers:
				if s.side == Squad.OURS and not s.is_out() and not m.reach(s.id).hexes.is_empty():
					m.move(s.id, m.reach(s.id).hexes[-1 - t])
			var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
			same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "%d, turn %d: the same turn" % [i, t])
			same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "and the same state")
