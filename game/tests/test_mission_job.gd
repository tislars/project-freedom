extends TestSuite
## The jobs of a mission, leaving, and what becomes of everyone (design, section 8).


## A place in the middle, an edge in the west, and a wall in the east with an enemy behind it who sees nobody.
static func fresh(win: Dictionary, parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 14, "lines": [{"kind": "wall", "points": [[2920, 0], [2920, 1967]]}],
			"places": [{"id": "spot", "hexes": [[10, 5], [11, 5]]}], "edges": [{"id": "west", "hexes": [[0, 4], [0, 5], [0, 6]]}, {"id": "north", "hexes": [[8, 0]]}]}
	data.merge(parts, true)
	var m := Mission.on(Level.from_data(data), 1)
	m.win = win
	return m


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func theirs(m: Mission, c: int = 22, r: int = 12, facing: int = 0) -> Squad:
	return m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(c, r), facing)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


static func one(events: Array[Dictionary], kind: String) -> Dictionary:
	for e in events:
		if e.kind == kind:
			return e
	return {}


func through_json(m: Mission) -> void:
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same(JSON.stringify(back.to_dict().job), JSON.stringify(m.to_dict().job), "the job goes through JSON")
	same(str(back.objective()), str(m.objective()), "and what is asked of you")


func test_take_is_standing_there_until_your_next_turn() -> void:
	var m := fresh({"kind": "take", "place": "spot"})
	var s := ours(m, "rifleman", 6, 5)
	theirs(m)
	m.move(s.id, m.level.at(10, 5))
	same([m.over, m.objective().state], ["", ""], "getting there isn't enough")
	var events := m.end_turn()
	same([m.over, m.job.state, events[-1].kind, m.turn], ["won", "done", "end", 1], "after the enemy's turn it is")
	same(events[-1].soldiers, [{"id": s.id, "fate": "home"}] as Array[Dictionary], "home")


func test_take_fails_when_he_falls_there() -> void:
	var m := fresh({"kind": "take", "place": "spot"})
	var s := ours(m, "rifleman", 10, 5)
	ours(m, "rifleman", 0, 0)
	for i in 5:
		theirs(m, 14, 3 + i, 3)
	s.strength = 1
	m.look_round()
	Notice.sense(m, m.soldiers[2])
	for e in m._enemies():
		Notice.know(m, e.group, s.hex, s)
		e.group.found = 0
	m.end_turn()
	same([s.is_down(), m.over], [true, ""], "he is down")


func test_take_and_get_out() -> void:
	var m := fresh({"kind": "take", "place": "spot", "get_out": true})
	var s := ours(m, "rifleman", 10, 5)
	theirs(m)
	m.end_turn()
	same([m.over, m.objective().state, s.fate], ["", "done", ""], "done, but still there")
	through_json(m)
	var events := m.end_turn()
	same([one(events, "home").how, s.fate, m.over], ["slip", "home", "won"], "hidden, so he slips away")


func test_nobody_slips_away_while_a_friend_can_be_rescued() -> void:
	var m := fresh({"kind": "take", "place": "spot", "get_out": true})
	ours(m, "rifleman", 10, 5)
	var corin := ours(m, "scout", 3, 12)
	theirs(m)
	m.end_turn()
	m._hurt(corin, 20)
	yes("home" not in kinds(m.end_turn()), "not without him")
	same([m.over, m.down()[0].turns], ["", 2], "two turns to get to him")
	yes("home" not in kinds(m.end_turn()), "and the last of them")
	m.end_turn()
	same([corin.fate, m.over, m.soldiers[0].fate], ["lost", "won", "home"], "too late for him, so the other goes")


func test_who_is_down_is_carried_home_when_nobody_is_left_to_fear() -> void:
	for left in 2:
		var m := fresh({"kind": "take", "place": "spot", "get_out": true})
		var s := ours(m, "rifleman", 10, 5)
		var corin := ours(m, "scout", 3, 12)
		var enemy := theirs(m)
		m._hurt(corin, 20)
		if left == 0:
			enemy.strength = 0
		var events := m.end_turn()
		same([corin.fate, m.over], ["home" if left == 0 else "", ""], "%d enemies left" % left)
		if left == 0:
			same([one(events, "home").id, one(events, "home").how, m.down().size()], [corin.id, "carried", 0], "and it is told")
			m.end_turn()
			same([m.over, m.fates()], ["won", [{"id": s.id, "fate": "home"}, {"id": corin.id, "fate": "wounded"}] as Array[Dictionary]], "wounded, not lost")


func test_the_last_man_down_still_wins_when_nobody_is_left() -> void:
	var m := fresh({"kind": "blow_up", "place": "spot"})
	var s := ours(m, "engineer", 9, 5)
	m.charges.append({"hex": m.level.at(10, 5), "turn": 0, "job": 1})
	s.strength = 1
	m.act(s.id, "set_off", m.level.at(10, 5))
	same([m.over, m.fates()[0].fate], ["won", "wounded"], "his own charge hurt him, but it is done")


func test_who_is_seen_doesnt_slip_away() -> void:
	var m := fresh({"kind": "take", "place": "spot", "get_out": true})
	var s := ours(m, "rifleman", 10, 5)
	var other := ours(m, "rifleman", 3, 12)
	var guard := theirs(m, 14, 5, 3)
	guard.pinned = Squad.PINNED
	m.end_turn()
	guard.pinned = Squad.PINNED
	m.end_turn()
	same([s.exposed, s.fate, other.fate, m.over], [true, "", "home", ""], "he is seen, the other isn't")
	s.hex = m.level.at(1, 5)
	m.move(s.id, m.level.at(0, 5))
	yes("leave" in m.actions(s.id).map(func(a: Dictionary) -> String: return a.action), "the bar offers it on the edge")
	same(kinds(m.act(s.id, "leave", s.hex)), ["home", "end"], "but he can walk off")
	same(m.over, "won", "and everyone is home")


## The job is done and it is an alarm. He is hidden in the west, the enemy stands `far` hexes east of him and looks away.
static func hunted(far: int, state: String = Alarm.ALARM) -> Mission:
	var m := fresh({"kind": "take", "place": "spot", "get_out": true})
	ours(m, "rifleman", 4, 12)
	theirs(m, 4 + far, 12)
	m.alarm = Alarm.from_data({}, m.level)
	m.alarm.state = state
	m.alarm.heard = m.turn
	m.job.state = "done"
	m.look_round()
	return m


func test_in_the_alarm_nobody_slips_away_near_an_enemy() -> void:
	var clear := SquadType.number("leave", "clear")
	for far: int in [clear, clear + 1]:
		var m := hunted(far)
		var s := m.soldiers[0]
		same([m.is_hidden(s.id), s.hex in m.too_near(), m.way_home(s.id)], [true, far == clear, "near" if far == clear else "slip"], "%d hexes away: what you can know before" % far)
		var events := m.end_turn()
		same([one(events, "home").get("how", ""), one(events, "too_near").get("id", -1)], ["", s.id] if far == clear else ["slip", -1], "and so it goes")


func test_without_an_alarm_who_is_hidden_slips_away_at_once() -> void:
	for state: String in [Alarm.QUIET, Alarm.SUSPICIOUS]:
		var m := hunted(2, state)
		same([m.way_home(0), m.too_near().size(), one(m.end_turn(), "home").get("how", "")], ["slip", 0, "slip"], state)


func test_who_is_out_cold_keeps_nobody_there() -> void:
	var m := hunted(3)
	m.soldiers[1].cold = m.turn + 3
	same([m.way_home(0), one(m.end_turn(), "home").get("how", "")], ["slip", "slip"], "he sees nobody go")


func test_who_wakes_in_their_turn_keeps_him_there() -> void:
	var m := hunted(3)
	m.soldiers[1].cold = m.turn
	same([m.way_home(0), m.soldiers[0].hex in m.too_near()], ["near", true], "he is out cold now, but not after their turn")
	same(one(m.end_turn(), "home"), {}, "and so it goes")


func test_who_knows_and_will_call_makes_it_an_alarm() -> void:
	for far: int in [5, 9]:
		var m := hunted(far, Alarm.QUIET)
		Notice.know(m, m.soldiers[1].group, m.level.at(23, 0))
		same([m.is_hidden(0), m.way_home(0)], [true, "near" if far == 5 else "slip"], "he calls before anyone slips away")
		same([one(m.end_turn(), "home").get("how", ""), m.alarm.state], ["" if far == 5 else "slip", Alarm.ALARM], "and so it goes")
	var unknown := hunted(5, Alarm.QUIET)
	Notice.know(unknown, unknown.soldiers[1].group, unknown.level.at(23, 0))
	unknown.soldiers[1].spotted = false
	same([unknown.way_home(0), unknown.too_near().size()], ["slip", 0], "but nothing is given away of who you don't know")


func test_someone_unknown_who_is_too_near_isnt_given_away() -> void:
	var m := hunted(5)
	m.soldiers[1].spotted = false
	m.soldiers[1].last_hex = -1
	same([m.known(Squad.OURS).size(), m.way_home(0), m.too_near().size()], [1, "slip", 0], "as far as you can know he slips away")
	var told := one(m.end_turn(), "too_near")
	same(told.keys(), ["kind", "id", "at"], "nothing about who or where")
	same([told.id, told.at], [0, m.soldiers[0].hex], "only that he couldn't")


func test_the_preview_says_whether_he_slips_away_from_there() -> void:
	var m := hunted(6)
	var s := m.soldiers[0]
	var there := m.level.at(1, 12)
	same([m.way_home(s.id), m.way_home(s.id, m.preview(s.id, "move", there))], ["near", "slip"], "three back is enough")
	m.job.state = ""
	same([m.way_home(s.id), m.too_near().size()], ["", 0], "not before the job is done")


func test_too_near_on_the_same_hex_is_remembered() -> void:
	var m := hunted(5)
	m.end_turn()
	same(m.job.too_near, {0: m.soldiers[0].hex}, "where it was")
	through_json(m)
	m.soldiers[1].spotted = false
	same([m.way_home(0), m.way_home(0, {"path": PackedInt32Array([m.level.at(3, 12)]), "hidden": 1})], ["again", "slip"], "someone was too near here, elsewhere you don't know")


func test_leaving_without_the_job_is_failing() -> void:
	var m := fresh({"kind": "take", "place": "spot"})
	var a := ours(m, "rifleman", 0, 5)
	var b := ours(m, "rifleman", 2, 5)
	theirs(m)
	same(m.preview(b.id, "leave", b.hex).problem, "Not here", "only over the edge")
	same(m.preview(b.id, "leave", b.hex, m.level.at(0, 4)).problem, "", "he could go there and leave")
	m.act(a.id, "leave", a.hex)
	same([m.over, a.is_out(), a.fate, a in m.known(Squad.OURS)], ["", true, "home", false], "one is gone")
	m._hurt(b, 20)
	m._check_end()
	same([m.over, b.fate], ["lost", "lost"], "who is down when it ends stays behind")


func test_an_engineer_places_it_in_one_turn_and_others_in_two() -> void:
	for type: String in ["engineer", "rifleman"]:
		var m := fresh({"kind": "blow_up", "place": "spot"})
		var s := ours(m, type, 9, 5)
		var other := ours(m, "scout", 1, 1)
		theirs(m)
		var turns := 1 if type == "engineer" else 2
		same(m.preview(other.id, "work", 0).problem, "Not near", "only next to it")
		for t in turns:
			same(m.preview(s.id, "work", s.hex).turns, turns - t, "%s: turns of work" % type)
			same(kinds(m.act(s.id, "work", s.hex)), ["work"], "silent")
			same(m.objective().ready, 0, "not ready yet")
			through_json(m)
			m.end_turn()
		same([m.objective().ready, m.objective().state], [1, ""], "%s: it lies there" % type)
		same([s.uses.get("charge", 2), m.charges.size()], [2, 1], "none of his own")
		yes("work" not in m.actions(s.id).map(func(a: Dictionary) -> String: return a.action), "nothing left to work on")
		s.hex = m.level.at(9, 9)
		same(m.preview(other.id, "set_off", m.charges[0].hex).problem, "", "anyone can set it off, from anywhere")
		var events := m.act(other.id, "set_off", m.charges[0].hex)
		same([one(events, "blast").job, one(events, "job").state, m.over], [1, "done", ""], "done, now get out")
		events = m.end_turn()
		same([m.over, kinds(events).count("home")], ["won", 2], "home")


func test_who_walks_away_starts_again() -> void:
	var m := fresh({"kind": "blow_up", "place": "spot"})
	var s := ours(m, "engineer", 9, 5)
	theirs(m)
	m.act(s.id, "work", s.hex)
	s.hex = m.level.at(8, 5)
	m.end_turn()
	same([m.objective().ready, m.job.work.size()], [0, 0], "he didn't hold there")


func test_a_bridge_that_goes_takes_who_is_on_it() -> void:
	var m := fresh({"kind": "blow_up", "place": "spot"}, {"cols": 24, "ground": [{"kind": "water", "points": [[1500, 0], [2000, 0], [2000, 1967], [1500, 1967]]}, {"kind": "bridge", "points": [[1500, 700], [2000, 700], [2000, 850], [1500, 850]]}]})
	var s := ours(m, "engineer", 9, 5)
	var on_it := ours(m, "rifleman", 10, 5)
	var guard := theirs(m, 11, 5, 0)
	var near := theirs(m, 13, 5, 0)
	guard.strength = 50
	near.strength = 50
	m.charges.append({"hex": m.level.at(10, 5), "turn": 0, "job": 1})
	yes(m.level.is_next(s.hex, on_it.hex), "a bridge")
	m.look_round()
	same(m.preview(s.id, "set_off", m.level.at(10, 5)).hits.map(func(h: Dictionary) -> Array: return [h.id, h.max]), [[0, 8], [1, 10], [2, 50], [3, 4]], "the preview tells")
	m.act(s.id, "set_off", m.level.at(10, 5))
	same([on_it.fate, on_it.is_down(), guard.is_out(), near.strength], ["lost", false, true, 46], "in the river")
	same([m.level.can_stand(m.level.at(10, 5)), m.level.ground[m.level.at(11, 5)], m.reach(s.id).hexes.size()], [false, "water", 0], "and the bridge is gone")
	var level := m.level
	yes(not Reach.find(level, s.hex, 99, 0, PackedByteArray(range(level.count).map(func(_h: int) -> int: return 0))).has(near.hex), "nobody comes over")


func test_who_is_down_on_the_bridge_is_lost_with_it() -> void:
	var m := fresh({"kind": "blow_up", "place": "spot"}, {"ground": [{"kind": "bridge", "points": [[1500, 700], [2000, 700], [2000, 850], [1500, 850]]}]})
	ours(m, "engineer", 1, 5)
	var corin := ours(m, "scout", 10, 5)
	theirs(m)
	m._hurt(corin, 20)
	m.charges.append({"hex": m.level.at(10, 5), "turn": 0, "job": 1})
	same(m.preview(0, "set_off", m.level.at(10, 5)).hits.map(func(h: Dictionary) -> int: return h.id), [corin.id], "the preview names him")
	m.act(0, "set_off", m.level.at(10, 5))
	same([corin.fate, m.down().size()], ["lost", 0], "gone")


func test_free() -> void:
	var m := fresh({"kind": "free", "place": "spot", "soldiers": [{"name": "Lena", "type": "rifleman", "hex": [10, 5], "facing": 3}]})
	var s := ours(m, "rifleman", 10, 5)
	theirs(m)
	same(m.objective().held.map(func(h: Dictionary) -> String: return h.name), ["Lena"], "she sits there")
	var events := m.end_turn()
	var lena := m.soldiers[-1]
	same([one(events, "freed").name, lena.side, m.level.distance(lena.hex, s.hex), m.over], ["Lena", Squad.OURS, 1, ""], "she is yours, and has to get out")
	yes(m.reach(lena.id).hexes.size() > 0 and m.objective().held.is_empty(), "she can go at once")
	through_json(m)
	m._hurt(lena, 20)
	m._hurt(s, 1)
	lena.fallen = true
	m._lose(lena)
	m._check_end()
	same([m.objective().state, m.over], ["failed", ""], "lost, so the job has failed")
	s.hex = m.level.at(0, 5)
	m.act(s.id, "leave", s.hex)
	same(m.over, "lost", "whoever else gets home")


func test_break_out() -> void:
	var m := fresh({"kind": "break_out", "edge": "west", "count": 2})
	for i in 4:
		ours(m, "rifleman", 0 if i < 3 else 8, [4, 5, 6, 0][i])
	theirs(m, 12, 0, 3)
	same([m.objective().count, m.objective().over], [2, 0], "two of four")
	m.act(3, "leave", m.soldiers[3].hex)
	same([m.objective().over, m.objective().state], [0, ""], "another edge doesn't count")
	m.act(0, "leave", m.soldiers[0].hex)
	m.act(1, "leave", m.soldiers[1].hex)
	same([m.objective().over, m.objective().state, m.over], [2, "done", ""], "enough, but one is still there")
	m.act(2, "leave", m.soldiers[2].hex)
	same(m.over, "won", "all out")


func test_break_out_that_cant_succeed() -> void:
	var m := fresh({"kind": "break_out", "edge": "west", "count": 2})
	ours(m, "rifleman", 0, 4)
	ours(m, "rifleman", 9, 9)
	theirs(m)
	m.soldiers[1].fallen = true
	m._hurt(m.soldiers[1], 20)
	m._check_end()
	same([m.objective().state, m.over], ["failed", ""], "one is not enough")
	m.act(0, "leave", m.soldiers[0].hex)
	same(m.over, "lost", "so it is lost, but he is home")
	same(m.soldiers[0].fate, "home", "he is")


func test_a_wounded_soldier_can_start_at_half_strength() -> void:
	var m := Mission.from_data({"name": "Test", "soldiers": [{"name": "Corin", "type": "scout", "hex": [1, 1], "facing": 0, "strength": 4}, {"name": "Vale", "type": "rifleman", "hex": [1, 2], "facing": 0}], "enemies": []}, 1, fresh({}).level)
	same(m.soldiers.map(func(s: Squad) -> int: return s.strength), [4, 10], "as its data says, otherwise full")


## The orders are in one of two places. Observing who knows tells which, and so does going there.
func test_finding_out_where_it_is() -> void:
	var win := {"kind": "take", "place": "spot", "among": ["other", "spot"]}
	var parts := {"places": [{"id": "spot", "hexes": [[10, 5], [11, 5]]}, {"id": "other", "hexes": [[10, 9]]}]}
	for way: String in ["observe", "look", "there"]:
		var m := fresh(win, parts)
		var s := ours(m, "scout", 6, 6)
		var runner := theirs(m, 14, 6)
		var friend := theirs(m, 14, 9)
		runner.group.tells = true
		m.look_round()
		same([m.objective().unsure, Array(m.objective().hexes)], [1, [m.level.at(10, 9), m.level.at(10, 5), m.level.at(11, 5)]], "it can be in two places")
		same(kinds(m.act(s.id, "observe", friend.id)).has("learned"), false, "not everyone knows")
		m.end_turn()
		var events := m.act(s.id, "observe", runner.id) if way == "observe" else m.move(s.id, m.level.at(10, 9) if way == "look" else m.level.at(10, 5))
		same(Array(one(events, "learned").get("hexes", [])), Array(Job.hexes(m)), way)
		same([m.objective().unsure, Array(m.objective().hexes)], [0, Array(Job.hexes(m))], "now you know")
		through_json(m)
		m.end_turn()
		same(m.over, "won" if way == "there" else "", "only the right place counts")


## Someone who was lost joins who comes next to him, but not through a wall.
func test_a_lost_soldier_joins() -> void:
	var m := fresh({"kind": "break_out", "edge": "west", "count": 2}, {"lines": [{"kind": "wall", "points": [[2920, 0], [2920, 1967]]}, {"kind": "hedge", "points": [[1400, 600], [1400, 900]]}]})
	m.stray = [{"name": "Lena", "type": "rifleman", "hex": [7, 5], "facing": 3}]
	var s := ours(m, "rifleman", 12, 5)
	theirs(m)
	same(m.objective().stray, [{"name": "Lena", "type": "rifleman", "hex": m.level.at(7, 5), "facing": 3}], "she waits there")
	through_json(m)
	same(one(m.move(s.id, m.level.at(8, 5)), "freed"), {}, "not through a hedge")
	m.end_turn()
	var event := one(m.move(s.id, m.level.at(7, 4)), "freed")
	same(event.name, "Lena", "she joins")
	yes(not m.objective().has("stray") and m.reach(event.id).hexes.size() > 0, "and can go at once")
	through_json(m)


## Where they are held would give away which place it is.
func test_who_is_held_shows_only_once_you_know_where() -> void:
	var m := fresh({"kind": "free", "place": "spot", "among": ["other", "spot"], "soldiers": [{"name": "Lena", "type": "rifleman", "hex": [10, 5]}]},
			{"places": [{"id": "spot", "hexes": [[10, 5]]}, {"id": "other", "hexes": [[4, 10]]}]})
	same([m.objective().unsure, m.objective().held], [1, []], "it isn't told")
	yes("Lena" in MissionWords.job(m, {}), "but her name is")
	m.job.learned = true
	same(m.objective().held.map(func(h: Dictionary) -> String: return h.name), ["Lena"], "now you see her")
