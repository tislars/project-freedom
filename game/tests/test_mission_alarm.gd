extends TestSuite
## Calls, reports, missing men, the reserve and the reinforcements (design, section 7), and Observe.


## A long open field. A wall in the middle hides west from east, except along the south.
static func fresh(alarm: Dictionary = {}, wall: bool = true) -> Mission:
	var data := {"name": "Test", "cols": 40, "rows": 14, "places": [{"id": "spot", "hexes": [[30, 5]]}]}
	if wall:
		data.lines = [{"kind": "wall", "points": [[3240, 0], [3240, 1540]]}]
	var m := Mission.on(Level.from_data(data), 1)
	m.alarm = Alarm.from_data(alarm, m.level)
	return m


static func ours(m: Mission, type: String, c: int, r: int) -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r))


static func theirs(m: Mission, c: int, r: int, facing: int = 3, role: String = "") -> Squad:
	var s := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(c, r), facing)
	s.group.role = role
	return s


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


## Out without anyone noticing.
static func gone(s: Squad) -> void:
	s.strength = 0


# A mission that starts suspicious


func test_one_sign_at_the_start() -> void:
	var m := fresh({"signs": 1, "early": 1, "wave": [{"type": "enemy_rifleman", "hex": [39, 13], "facing": 3, "goal": [30, 5]}]})
	ours(m, "rifleman", 2, 12)
	var gone_one := theirs(m, 10, 2)
	var reserve := theirs(m, 30, 5, 3, "reserve")
	same([m.alarm.state, m.alarm.signs, m.alarm.lamp(m).signs, m.alarm.lamp(m).flag], ["suspicious", 1, 1, -1], "on the lamp from turn 1")
	for t in 3:
		m.end_turn()
	same([m.alarm.state, reserve.hex, reserve.errand, reserve.group.mark], ["suspicious", reserve.post, "", ""], "nobody knows where to look, so the reserve waits")
	gone(gone_one)
	m.end_turn()
	same([m.alarm.state, m.alarm.due], ["alarm", 4 + int(Alarm.numbers.wave) - 1], "the first who is missing is the second sign, and the lorries were ready")
	m.alarm._calm_down(m)
	same([m.alarm.state, m.alarm.signs], ["suspicious", 0], "after that it is as always")


# Calls


func test_who_knows_calls_at_the_start_of_the_enemys_turn() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 5, 5)
	var guard := theirs(m, 9, 5)
	var far := theirs(m, 36, 2, 0)
	guard.pinned = Squad.PINNED
	m.look_round()
	Notice.sense(m, guard)
	same([guard.group.mark, far.group.mark, m.alarm.state], ["!", "", "quiet"], "one knows, and hasn't told")
	var events := m.end_turn()
	yes("call" in kinds(events) and "alarm" in kinds(events), "he calls")
	same([m.alarm.state, m.alarm.flag, far.group.mark, far.group.knows.has(s.id)], ["alarm", s.hex, "!", true], "now all know")
	yes(not kinds(events).slice(0, kinds(events).find("alarm")).has("shot"), "before anyone shoots")


func test_the_flag_is_where_you_were_seen_last() -> void:
	var m := fresh({}, false)
	var s := ours(m, "rifleman", 5, 5)
	s.strength = 1000
	var guard := theirs(m, 9, 5)
	theirs(m, 36, 2, 0)
	m.look_round()
	Notice.sense(m, guard)
	m.end_turn()
	guard.strength = 1000
	same(m.lamp().flag, m.level.at(5, 5), "the call")
	m.move(s.id, m.level.at(6, 8))
	var events := m.end_turn()
	same([m.lamp().flag, "flag" in kinds(events), "call" in kinds(events)], [m.level.at(6, 8), true, false], "it goes with you, without calling all over again")


func test_taken_out_in_time_he_doesnt_call() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 5, 5)
	var guard := theirs(m, 9, 5)
	theirs(m, 36, 2, 0)
	m.look_round()
	Notice.sense(m, guard)
	guard.strength = 0
	yes("call" not in kinds(m.end_turn()), "no call")
	same([m.alarm.state, s.exposed], ["quiet", false], "all is quiet")


func test_who_finds_you_in_its_own_turn_calls_the_next() -> void:
	var m := fresh()
	ours(m, "rifleman", 5, 5)
	var guard := theirs(m, 9, 5, 0)
	guard.looks = PackedInt32Array([0, 3])
	m.end_turn()
	same([guard.group.mark, m.alarm.state], ["!", "quiet"], "you still have a turn to stop him")
	m.end_turn()
	same(m.alarm.state, "alarm", "then he calls")


# Reports and missing men


func test_the_example_of_the_design() -> void:
	var m := fresh({"wave": [{"type": "enemy_rifleman", "hex": [39, 13], "facing": 3, "goal": [30, 5, 3]}]})
	ours(m, "rifleman", 0, 0)
	var patrol := theirs(m, 12, 9, 0)
	var a := theirs(m, 30, 2, 0, "reserve")
	var b := theirs(m, 35, 2, 0, "reserve")
	m.end_turn()
	gone(patrol)  # On turn 2 you take a patrol.
	m.end_turn()
	m.end_turn()
	same(m.alarm.state, "quiet", "turn 3: nobody knows")
	var events := m.end_turn()
	same([m.alarm.state, m.alarm.signs, a.errand, b.errand], ["suspicious", 1, "go", "go"], "turn 4: it doesn't report, and two come looking")
	yes("sign" in kinds(events) and "alarm" in kinds(events), "and the lamp tells")
	yes(m.level.distance(a.group.place, patrol.group.reported) == 0 and m.level.distance(a.group.place, b.group.place) >= 4, "where it last reported, not on one spot")
	gone(a)
	gone(b)
	for t in 3:
		m.end_turn()
		same(m.alarm.state, "suspicious", "nothing until turn 8")
	m.end_turn()
	same([m.alarm.state, m.alarm.signs, m.alarm.due], ["alarm", 2, 13], "turn 8: two more are missing")
	same(m.lamp().wave, 4, "the lamp counts down")
	for t in 4:
		m.end_turn()
	same(m._enemies().size(), 0, "turn 13: not yet")
	m.end_turn()
	same(m._enemies().size(), 1, "and there they are")
	same([m.soldiers[-1].hex, m.lamp().wave], [m.level.at(39, 13), -1], "on the road")
	m.end_turn()
	yes(m.level.distance(m.soldiers[-1].hex, m.level.at(30, 5)) <= 4, "on their way to the objective")
	m.end_turn()
	same(m.soldiers[-1].hex, m.level.at(30, 5), "where they stay")
	for t in 6:
		m.end_turn()
	same(m._enemies().size(), 1, "one wave")


## One pair of the reinforcements goes to the objective, the other comes for you, and a mission can say when.
func test_reinforcements_with_a_role_come_looking() -> void:
	var m := fresh({"wave_in": 2, "wave": [{"type": "enemy_rifleman", "hex": [39, 13], "facing": 3, "goal": [30, 5, 3], "group": "post"},
			{"type": "enemy_rifleman", "hex": [39, 1], "facing": 3, "goal": [30, 5, 3], "group": "hunt", "role": "reserve"}]})
	ours(m, "rifleman", 3, 5).strength = 99
	theirs(m, 10, 5, 3)
	m.look_round()
	while not m.alarm.is_on():
		m.end_turn()
	same(m.alarm.due, m.turn - 1 + 2, "two turns after the call")
	m = Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	for t in 4:
		m.end_turn()
	var far := m._enemies().slice(1).map(func(s: Squad) -> int: return m.level.distance(s.hex, m.level.at(30, 5)))
	same([far[0] <= 1, far[1] > 5], [true, true], "one at the objective, one after you: %s" % [far])


func test_a_body_is_a_sign_once() -> void:
	var m := fresh({}, false)
	ours(m, "rifleman", 0, 0)
	var body := theirs(m, 20, 5)
	var finder := theirs(m, 26, 5, 0)
	finder.looks = PackedInt32Array([0, 3])
	theirs(m, 26, 9, 0)
	gone(body)
	m.end_turn()
	same([finder.group.mark, m.alarm.state], ["?", "quiet"], "he finds it, and has told nobody")
	m.end_turn()
	same([m.alarm.state, m.alarm.signs, finder.group.mark], ["suspicious", 1, "?"], "now he has")
	for t in 5:
		m.end_turn()
	same([m.alarm.signs, m.alarm.state], [1, "suspicious"], "and its report isn't missed on top of that")


func test_a_finder_that_falls_tells_nothing() -> void:
	var m := fresh({}, false)
	ours(m, "rifleman", 0, 0)
	var body := theirs(m, 20, 5)
	var finder := theirs(m, 26, 5, 0)
	finder.looks = PackedInt32Array([0, 3])
	gone(body)
	m.end_turn()
	gone(finder)
	m.end_turn()
	same(m.alarm.signs, 0, "no sign")
	m.end_turn()
	m.end_turn()
	same([m.alarm.signs, m.alarm.state], [2, "alarm"], "but two reports are missing on turn 4")


func test_the_reserve_looks_and_goes_back() -> void:
	var m := fresh({}, false)
	ours(m, "rifleman", 0, 13)
	var body := theirs(m, 14, 3)
	var a := theirs(m, 30, 2, 0, "reserve")
	var b := theirs(m, 36, 2, 0, "reserve")
	gone(body)
	for t in 4:
		m.end_turn()
	var least := 99
	for t in 9:
		least = mini(least, m.level.distance(a.hex, body.hex))
		yes(m.level.distance(a.hex, b.hex) >= 4, "turn %d: apart" % t)
		m.end_turn()
	yes(least <= 1, "it was there, further than a guard goes")
	same([a.hex, b.hex, a.group.mark, m.alarm.state], [m.level.at(30, 2), m.level.at(36, 2), "", "suspicious"], "and they are back")


# The alarm


func test_in_the_alarm_patrols_go_to_their_post_and_guards_stay() -> void:
	var m := fresh()
	ours(m, "rifleman", 0, 0)
	var patrol := theirs(m, 24, 9, 0)
	patrol.route = [Vector2i(m.level.at(24, 9), -1), Vector2i(m.level.at(28, 9), -1)]
	patrol.alarm_post = Vector2i(m.level.at(34, 4), 2)
	var guard := theirs(m, 30, 5, 3)
	m.alarm.flag = m.level.at(0, 0)
	m.alarm.heard = 1
	m.alarm._raise(m)
	var ghost := Guards.next_step(m, patrol)
	m.end_turn()
	same(patrol.hex, ghost.path[-1], "the ghost knows where it goes")
	m.end_turn()
	same([patrol.hex, patrol.facing, patrol.watching], [m.level.at(34, 4), 2, true], "at its post")
	same([guard.hex, guard.facing, guard.watching], [m.level.at(30, 5), 3, true], "a guard stays")
	for t in 4:
		m.end_turn()
	same([m.alarm.state, patrol.hex, patrol.group.mark, m.alarm.signs], ["suspicious", m.level.at(34, 4), "", 0], "after three quiet turns it is suspicious, and he stays there")


func test_the_alarm_drops_after_three_turns_unseen() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 5, 5)
	var guard := theirs(m, 9, 5)
	theirs(m, 36, 2, 0)
	m.look_round()
	Notice.sense(m, guard)
	m.end_turn()
	same([m.alarm.state, m.lamp().unseen], ["alarm", 0], "turn 1: the alarm")
	gone(guard)
	s.strength = 10
	s.fallen = false
	s.down_till = 0
	s.hex = m.level.at(0, 0)
	m.end_turn()
	same([m.alarm.state, m.lamp().unseen], ["alarm", 1], "one turn unseen")
	m.end_turn()
	same([m.alarm.state, m.lamp().unseen], ["alarm", 2], "two")
	m.end_turn()
	same([m.alarm.state, m.lamp().unseen], ["suspicious", -1], "three")
	for t in 5:
		m.end_turn()
	same([m.alarm.state, m.alarm.signs], ["suspicious", 0], "the lost guard counts no more, and it never becomes quiet")


func test_only_the_reserve_comes_for_you() -> void:
	var m := fresh({}, false)
	var s := ours(m, "rifleman", 4, 5)
	s.strength = 1000
	var guard := theirs(m, 12, 5)
	var far := theirs(m, 34, 5)
	var a := theirs(m, 30, 2, 3, "reserve")
	var b := theirs(m, 30, 8, 3, "reserve")
	m.look_round()
	m.act(s.id, "shoot", guard.id)
	guard.strength = 6
	for t in 3:
		m.end_turn()
		s.exposed = true
	same([guard.hex, far.hex], [m.level.at(12, 5), m.level.at(34, 5)], "guards stay")
	for one: Squad in [a, b]:
		yes(m.level.distance(one.hex, s.hex) <= 12, "the reserve has come near enough to shoot")
	yes(m.level.distance(a.hex, b.hex) >= 4, "and stays apart")
	yes(s.strength < 1000, "and did")


func test_the_reserve_goes_to_the_flag_when_nobody_is_there() -> void:
	var m := fresh({}, false)
	ours(m, "rifleman", 39, 13)
	var a := theirs(m, 20, 3, 3, "reserve")
	m.alarm.flag = m.level.at(4, 5)
	m.alarm.heard = 1
	m.alarm._raise(m)
	m.end_turn()
	m.end_turn()
	yes(m.level.distance(a.hex, m.level.at(4, 5)) <= 1, "it looks there")


func test_in_the_alarm_there_is_no_grace() -> void:
	for on in 2:
		var m := fresh()
		ours(m, "rifleman", 5, 5)
		var guard := theirs(m, 9, 5, 0)
		guard.looks = PackedInt32Array([0, 3])
		if on == 1:
			m.alarm.heard = 1
			m.alarm._raise(m)
			guard.facing = 3
		same("shot" in kinds(m.end_turn()), on == 1, "alarm %d" % on)


func test_a_blown_bridge_keeps_them_on_the_far_side() -> void:
	var data := {"name": "Test", "cols": 40, "rows": 14, "places": [{"id": "spot", "hexes": [[20, 5]]}],
			"ground": [{"kind": "water", "points": [[3140, 0], [3440, 0], [3440, 1967], [3140, 1967]]}, {"kind": "bridge", "points": [[3140, 700], [3440, 700], [3440, 850], [3140, 850]]}]}
	for blown in 2:
		var m := Mission.on(Level.from_data(data), 1)
		m.alarm = Alarm.from_data({"wave": [{"type": "enemy_rifleman", "hex": [39, 5], "facing": 3, "goal": [16, 5]}]}, m.level)
		ours(m, "rifleman", 0, 13)
		if blown == 1:
			m.change({"kind": "gone", "hexes": Array(m.level.places.spot)})
			yes(m.level.ground[m.level.at(20, 5)] == "water", "gone")
		m.alarm.due = 1
		for t in 5:
			m.end_turn()
		same(m.level.column(m.soldiers[-1].hex) < 20, blown == 0, "blown %d" % blown)


# What you know


func test_what_the_lamp_tells() -> void:
	var m := fresh()
	ours(m, "rifleman", 5, 5)
	theirs(m, 36, 2, 0)
	same(m.lamp(), {"state": "quiet", "signs": 0, "signs_most": 2, "report": -1, "wave": -1, "unseen": -1, "unseen_most": 3, "flag": -1, "searches": 0, "stands": 0, "cut": 0, "from": PackedStringArray()}, "at first nothing")
	for t in 4:
		m.end_turn()
	same(m.lamp().report, -1, "you didn't see them report")
	theirs(m, 9, 9, 0)
	for t in 4:
		same(m.lamp().report, -1, "nor now")
		m.end_turn()
	same([m.turn, m.lamp().report], [9, 3], "once you have, it counts")
	m.end_turn()
	m.end_turn()
	m.end_turn()
	same(m.lamp().report, 0, "at the end of this turn")
	same(Mission.start("village_fight", 1).lamp(), {}, "no lamp without an alarm")


func test_observe() -> void:
	var m := fresh()
	var corin := ours(m, "scout", 5, 5)
	var patrol := theirs(m, 14, 5, 0)
	var stops: Array[Vector2i] = [Vector2i(patrol.hex, 0), Vector2i(m.level.at(14, 9), -1)]
	patrol.route = stops
	patrol.alarm_post = Vector2i(m.level.at(30, 5), 3)
	var other := theirs(m, 36, 2, 0)
	m.look_round()
	same([m.orders(patrol.id), m.lamp().report], [{}, -1], "nothing yet")
	same(m.preview(corin.id, "observe", other.id).problem, "No target", "you don't know the other")
	same(kinds(m.act(corin.id, "observe", patrol.id)), ["observe"], "silent")
	var told := m.orders(patrol.id)
	same([told.route, told.alarm_post, m.lamp().report], [[{"hex": patrol.hex, "facing": 0}, {"hex": m.level.at(14, 9), "facing": -1}] as Array[Dictionary], m.level.at(30, 5), 3], "its route, its post and when they report")
	corin.acted = false
	same([m.preview(corin.id, "observe", patrol.id).problem, corin.exposed], ["Known already", false], "once is enough")
	corin.hex = m.level.at(0, 13)
	m.end_turn()
	yes(not m.orders(patrol.id).is_empty(), "for the rest of the mission")


func test_the_alarm_goes_through_json() -> void:
	var m := fresh({"wave": [{"type": "enemy_rifleman", "hex": [39, 13], "facing": 3, "goal": [30, 5, 3]}]})
	ours(m, "rifleman", 5, 5)
	ours(m, "scout", 5, 9)
	var guard := theirs(m, 11, 5, 0)
	guard.looks = PackedInt32Array([0, 3])
	theirs(m, 30, 2, 0, "reserve")
	var patrol := theirs(m, 24, 9, 0)
	patrol.route = [Vector2i(m.level.at(24, 9), -1), Vector2i(m.level.at(28, 9), -1)]
	patrol.alarm_post = Vector2i(m.level.at(34, 4), 2)
	gone(theirs(m, 14, 9))
	var states := {}
	for t in 12:
		var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
		same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "turn %d: the same state" % t)
		same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "turn %d: and the same turn" % t)
		states[m.alarm.state] = true
	yes(states.has("alarm"), "with an alarm: %s" % [states.keys()])


# The telephone


## A wave to call, a guard far in the west, and a telephone in the middle of the field.
static func wired(reserve: bool = false) -> Mission:
	var level := Level.from_data({"name": "Test", "cols": 40, "rows": 14, "things": [{"kind": "telephone", "x": 2560, "y": 775}],
			"lines": [{"kind": "wall", "points": [[3240, 0], [3240, 1540]]}]})
	var m := Mission.on(level, 1)
	m.alarm = Alarm.from_data({"wave": [{"type": "enemy_rifleman", "hex": [39, 5], "facing": 3, "goal": [30, 5, 3]}]}, level)
	theirs(m, 36, 2, 0)
	if reserve:
		theirs(m, 36, 12, 0, "reserve")
	m.look_round()
	return m


func test_an_engineer_cuts_the_telephone_and_nobody_can_call_the_lorries() -> void:
	for cut: bool in [true, false]:
		var m := wired()
		var marek := ours(m, "engineer", 14, 5)
		var at := m.level.telephone
		same([at, m.level.can_stand(at)], [m.level.at(15, 5), false], "there it stands")
		same([Array(m.places(marek.id, "open")), m.preview(marek.id, "open", at).telephone], [[at], 1], "he can cut it, and the preview says so")
		if cut:
			var events := m.act(marek.id, "open", at)
			same([events[0].what, m.level.is_cut_off, m.lamp().cut], ["telephone", false, 0], "not yet")
			yes("opened" in kinds(m.end_turn()), "it is done")
			same([m.level.is_cut_off, m.lamp().cut, m.places(marek.id, "open").size()], [true, 1, 0], "and only once")
			var after := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), wired().level)
			yes(after.level.is_cut_off, "also after loading")
		m.alarm._raise(m)
		same([m.alarm.due > 0, m.lamp().wave >= 0], [not cut, not cut], "who comes in the alarm")


func test_a_grenade_or_a_charge_beside_it_breaks_the_telephone() -> void:
	for far in 3:
		var m := wired()
		var harker := ours(m, "rifleman", 9, 5)
		var hex := m.level.at(15 - far, 5)
		same([m.preview(harker.id, "grenades", hex).has("telephone"), hex in m.touching(harker.id, "grenades")], [far < 2, far < 2], "the preview, %d away" % far)
		m.act(harker.id, "grenades", hex)
		same(m.level.is_cut_off, far < 2, "a grenade %d away" % far)
		m = wired()
		var marek := ours(m, "engineer", 13 - far, 5)
		m.act(marek.id, "charge", m.level.at(14 - far, 5))
		marek.hex = m.level.at(2, 5)
		m.turn += 1
		marek.acted = false
		m.act(marek.id, "set_off", m.level.at(14 - far, 5))
		same(m.level.is_cut_off, far < 1, "a charge %d away" % (far + 1))


func test_the_preview_of_the_big_charge_knows_all_its_hexes() -> void:
	var m := wired()
	m.level.places = {"big": PackedInt32Array([m.level.at(10, 5), m.level.at(14, 5)])}
	m.win = {"kind": "blow_up", "place": "big"}
	var harker := ours(m, "rifleman", 2, 5)
	m.charges.append({"hex": m.level.at(10, 5), "turn": 0, "job": 1})
	yes(m.preview(harker.id, "set_off", m.level.at(10, 5)).has("telephone"), "it breaks the telephone, and the preview says so")
	m.act(harker.id, "set_off", m.level.at(10, 5))
	yes(m.level.is_cut_off, "so it does")


## The words on the tag and the line must say what will really come of it.
func test_the_words_for_a_cut_telephone_depend_on_the_alarm() -> void:
	var m := wired()
	yes("no reinforcements" in MissionWords.cut_brings(m, "open").to_lower(), "nobody has called: " + MissionWords.cut_brings(m, "open"))
	yes("come to look" in MissionWords.cut_line(m, "open"), "the first sign: " + MissionWords.cut_line(m, "open"))
	m.alarm.signs = 1
	yes("the alarm" in MissionWords.cut_line(m, "open"), "the second sign: " + MissionWords.cut_line(m, "open"))
	m.alarm._raise(m)
	for action: String in ["open", "grenades"]:
		yes("too late" in MissionWords.cut_brings(m, action).to_lower(), "they were called: " + MissionWords.cut_brings(m, action))
	yes("miss" not in MissionWords.cut_line(m, "open"), "in the alarm it is no sign: " + MissionWords.cut_line(m, "open"))


func test_lorries_that_were_called_still_come() -> void:
	var m := wired()
	var harker := ours(m, "rifleman", 9, 5)
	m.alarm._raise(m)
	m.act(harker.id, "grenades", m.level.at(15, 5))
	same([m.level.is_cut_off, m.lamp().wave, m.lamp().cut], [true, m.alarm.wave_in, 0], "they are on their way")


## At Halden both pairs hang on the telephone, also the one that comes looking for you, and in the turn that the mission says.
func test_the_telephone_at_halden_calls_both_pairs() -> void:
	for when: String in ["never", "before", "after"]:
		var m := Mission.start("halden", 3)
		for s in m.soldiers:
			if s.side == Squad.OURS:
				s.strength = 1000
		if when == "before":
			Works.break_telephone(m)
		m.alarm._raise(m)
		if when == "after":
			Works.break_telephone(m)
		var due := m.turn + m.alarm.wave_in
		same([m.alarm.wave_in, m.alarm.due], [6, 0 if when == "before" else due], "called, cut %s" % when)
		m.alarm.flag = m.level.at(12, 28)
		while m.turn < due - 1:
			m.end_turn()
		var there := m.soldiers.filter(func(s: Squad) -> bool: return s.name == "Lorry").size()
		same(there, 0, "not yet, cut %s" % when)
		m.end_turn()
		m.end_turn()
		var came := m.soldiers.filter(func(s: Squad) -> bool: return s.name == "Lorry")
		same(came.size(), 0 if when == "before" else 4, "who comes, cut %s" % when)
		same(came.filter(func(s: Squad) -> bool: return s.group.role == "reserve").size(), 0 if when == "before" else 2, "who looks for you, cut %s" % when)
		if when != "before":
			m.alarm.flag = m.level.at(12, 28)
			var pair := came.filter(func(s: Squad) -> bool: return s.group.role == "reserve")
			var far := func() -> int: return pair.reduce(func(sum: int, s: Squad) -> int: return sum + m.level.distance(s.hex, m.alarm.flag), 0)
			var was: int = far.call()
			m.end_turn()
			yes(far.call() < was, "they come nearer to where they think you are: %d, was %d" % [far.call(), was])


func test_the_cut_telephone_is_one_sign_at_the_next_report() -> void:
	var m := wired(true)
	Works.break_telephone(m)
	for i in 3:
		m.end_turn()
	same([m.alarm.state, m.alarm.signs], ["quiet", 0], "nobody has used it yet")
	m.end_turn()
	same([m.alarm.state, m.alarm.signs, m.soldiers[1].group.place], ["suspicious", 1, m.level.telephone], "the reserve goes to look there")
	for i in 4:
		m.end_turn()
	same(m.alarm.signs, 1, "only once")
	gone(m.soldiers[0])
	for i in 4:
		m.end_turn()
	same([m.alarm.state, m.alarm.due], ["alarm", 0], "with a missing man it is the alarm, but no lorries")


func test_a_telephone_that_broke_in_the_alarm_is_no_sign_later() -> void:
	var m := wired()
	m.alarm._raise(m)
	Works.break_telephone(m)
	m.alarm._calm_down(m)
	m.turn = 4
	m.alarm._take_reports(m)
	same(m.alarm.signs, 0, "they knew")


## The lamp names the sides once they are called, not before.
func test_the_lamp_tells_from_where_they_come() -> void:
	var wave := [{"type": "enemy_gunner", "hex": [18, 12], "facing": 5, "goal": [20, 5, 3], "group": "track"}, {"type": "enemy_rifleman", "hex": [19, 13], "facing": 5, "goal": [21, 5, 3], "group": "track"},
			{"type": "enemy_rifleman", "hex": [39, 1], "facing": 3, "goal": [30, 5, 3], "group": "lorry"}, {"type": "enemy_rifleman", "hex": [36, 2], "facing": 3, "goal": [30, 6, 3], "group": "lorry"}]
	var m := fresh({"wave": wave})
	ours(m, "rifleman", 5, 5)
	same(Array(m.lamp().from), [], "nobody has called them")
	theirs(m, 9, 5).group.mark = "!"
	m.alarm.due = m.turn + 5
	m.alarm.state = Alarm.ALARM
	same(Array(m.lamp().from), ["east", "south"], "a pair counts as one, by the edge it is nearest to")
	yes("Reinforcements in 5 turns, east and south" in MissionWords.lamp(m.lamp())[1], "and the words: " + MissionWords.lamp(m.lamp())[1])
	m.alarm.due = m.turn
	yes("Reinforcements come now, east and south" in MissionWords.lamp(m.lamp())[1], "in the last turn too: " + MissionWords.lamp(m.lamp())[1])
	m.alarm.wave = m.alarm.wave.slice(2)
	yes(MissionWords.lamp(m.lamp())[1].ends_with("come now, east"), "one side")
