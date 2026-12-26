extends TestSuite
## In the alarm they search the houses near the place where you were last seen or heard (design, section 7).

const NEAR := {"id": "near", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}], "windows": [{"side": "w", "at": 208}]}
const NEXT := {"id": "next", "x": 1640, "y": 1262, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}
const FAR := {"id": "far", "x": 4840, "y": 567, "w": 640, "d": 417, "doors": [{"side": "w", "at": 208}]}


## Two houses side by side and one far away. They think you are just east of the first.
static func fresh() -> Mission:
	var m := Mission.on(Level.from_data({"name": "Test", "cols": 44, "rows": 18, "houses": [NEAR, NEXT, FAR]}), 1)
	m.alarm = Alarm.from_data({}, m.level)
	return m


static func ours(m: Mission, c: int, r: int, type: String = "rifleman") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r))


static func reserve(m: Mission, c: int, r: int) -> Squad:
	var s := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(c, r), 3)
	s.group.role = "reserve"
	return s


static func gone_all(m: Mission) -> void:
	for s in m._enemies():
		s.strength = 0


static func call_from(m: Mission, hex: int) -> void:
	var g: Group = m.groups.values()[0]
	g.place = hex
	g.mark = "!"
	m.alarm._take_calls(m, [g])


static func inside(m: Mission, house: int) -> Array:
	return Array(m.alarm.unsearched).filter(func(hex: int) -> bool: return m.level.house[hex] == house)


func test_what_they_search() -> void:
	var m := fresh()
	reserve(m, 30, 6)
	call_from(m, m.level.at(18, 6))
	var rooms := range(m.level.count).filter(func(hex: int) -> bool: return m.level.house[hex] in [0, 1] and m.level.can_stand(hex))
	same(m.alarm.unsearched.size(), rooms.size(), "every hex of both houses near it")
	yes(rooms.all(func(hex: int) -> bool: return hex in m.alarm.unsearched), "all of them")
	same(inside(m, 2), [], "not the one far away")


func test_first_the_place_then_house_by_house() -> void:
	var m := fresh()
	ours(m, 43, 17)
	var a := reserve(m, 26, 6)
	call_from(m, m.level.at(18, 6))
	var done := []
	var turns := 0
	while not m.alarm.unsearched.is_empty() and turns < 10:
		var ghost := Guards.next_step(m, a)
		var searches := m.alarm.is_searching
		m.alarm.heard = m.turn  # So that the alarm goes on.
		m.end_turn()
		turns += 1
		if searches:
			same([a.hex, a.facing], [ghost.path[-1], ghost.facing], "turn %d: the ghost knew where he goes and looks" % turns)
		for house in 2:
			if house not in done and inside(m, house).is_empty():
				done.append(house)
		yes(done.is_empty() or m.alarm.is_searching, "the place first")
	same([done, m.alarm.unsearched.is_empty()], [[0, 1], true], "both houses, the nearest first")
	yes(turns <= 5, "in %d turns" % turns)
	var stood := a.hex
	for t in 3:
		m.alarm.heard = m.turn
		m.end_turn()
	yes(m.alarm.unsearched.is_empty() and m.level.distance(a.hex, m.alarm.flag) <= 1, "each once, then he is at the place again and not at %d" % stood)


func test_no_corner_is_safe() -> void:
	var m := fresh()
	for hex in m.level.count:
		if m.level.house[hex] != 0 or not m.level.can_stand(hex):
			continue
		m = fresh()
		var s := m.add(Squad.OURS, "rifleman", hex)
		s.strength = 1000
		reserve(m, 26, 6)
		call_from(m, m.level.at(18, 6))
		for t in 6:
			m.alarm.heard = m.turn
			if not s.exposed:
				m.end_turn()
		yes(s.exposed, "someone who lies still at %d,%d is found" % [m.level.column(hex), m.level.row(hex)])


func test_who_finds_you_in_a_house_shoots_a_turn_later() -> void:
	var m := fresh()
	var s := ours(m, 11, 5)
	reserve(m, 22, 6)
	call_from(m, m.level.at(18, 6))
	m.alarm.is_searching = true
	while not s.exposed and m.turn < 6:
		m.alarm.heard = m.turn
		m.end_turn()
	same([s.exposed, s.strength, m.alarm.state], [true, 10, "alarm"], "you see him in the door first")
	m.end_turn()
	yes(m.drawn > 0, "then he shoots")


func test_they_dont_know_where_you_are() -> void:
	var paths := []
	for at: Array in [[43, 17], [12, 11]]:
		var m := fresh()
		ours(m, at[0], at[1])
		var a := reserve(m, 30, 6)
		call_from(m, m.level.at(18, 6))
		m.alarm.is_searching = true
		paths.append(Guards.next_step(m, a).path)
	same(paths[0], paths[1], "the same way, whoever hides where")


func test_two_keep_apart_and_a_new_place_starts_again() -> void:
	var m := fresh()
	ours(m, 43, 17)
	var a := reserve(m, 26, 6)
	var b := reserve(m, 32, 6)
	call_from(m, m.level.at(18, 6))
	for t in 6:
		m.alarm.heard = m.turn
		m.end_turn()
		yes(m.level.distance(a.hex, b.hex) >= 4, "turn %d: apart" % t)
	same(m.alarm.unsearched.size(), 0, "all of it")
	call_from(m, m.level.at(33, 6))
	yes(not inside(m, 2).is_empty() and inside(m, 0).is_empty(), "now the houses near the new place")


func test_only_the_reserve_and_only_who_knows_of_nobody() -> void:
	var m := fresh()
	var s := ours(m, 20, 8)
	var a := reserve(m, 30, 6)
	var guard := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(33, 12), 3)
	call_from(m, m.level.at(18, 6))
	same(Sweep.is_on(m, a), false, "not before one of them has been at the place")
	m.alarm.is_searching = true
	same([Sweep.is_on(m, a), Sweep.is_on(m, guard)], [true, false], "the reserve, not a guard")
	a.group.knows[s.id] = s.hex
	same(Sweep.is_on(m, a), false, "he goes for who he knows of")
	a.group.knows.clear()
	m.alarm._search(m, m.level.at(33, 6))
	same(Sweep.is_on(m, a), false, "a missing man comes first")


func test_after_the_alarm_they_finish_it_and_go_back() -> void:
	var m := fresh()
	ours(m, 43, 17)
	var a := reserve(m, 30, 6)
	call_from(m, m.level.at(18, 6))
	m.alarm._calm_down(m)
	same([m.alarm.state, a.group.mark, Sweep.is_on(m, a)], ["suspicious", "?", true], "he still looks")
	same([m.lamp().searches, "They search houses" in MissionWords.lamp(m.lamp())[1]], [1, true], "and the lamp says so")
	var turns := 0
	while not m.alarm.unsearched.is_empty() and turns < 10:
		var ghost := m.ghosts()
		m.end_turn()
		yes(ghost.is_empty() or ghost[0].hex == a.hex, "turn %d: his ghost knew it" % turns)
		turns += 1
	yes(turns >= 2 and turns <= 5, "both houses, in %d turns" % turns)
	same(m.lamp().searches, 0, "done")
	for t in 4:
		m.end_turn()
	same([a.hex, a.group.mark, m.alarm.state], [m.level.at(30, 6), "", "suspicious"], "then he goes back")


func test_after_a_while_they_give_up() -> void:
	var m := fresh()
	ours(m, 43, 17)
	reserve(m, 30, 6)
	call_from(m, m.level.at(18, 6))
	m.alarm._calm_down(m)
	gone_all(m)
	for t in 9:
		m.end_turn()
	same([m.lamp().searches, m.alarm.sought], [0, -1], "nobody is left to search")


func test_which_houses_a_player_is_warned_of() -> void:
	var m := fresh()
	ours(m, 43, 17)
	reserve(m, 26, 6)
	same(m.is_searched(m.level.at(12, 5)), false, "nobody looks for you")
	call_from(m, m.level.at(18, 6))
	same([[12, 5], [12, 10], [31, 5], [18, 6]].map(func(at: Array) -> bool: return m.is_searched(m.level.at(at[0], at[1]))), [true, true, false, false], "both houses near the flag")
	m.alarm.unsearched = PackedInt32Array([m.level.at(12, 10)])
	same(m.is_searched(m.level.at(12, 5)), true, "it doesn't tell that they have been in one")


func test_who_finds_you_after_the_alarm_does_not_shoot_at_once() -> void:
	var m := fresh()
	var s := ours(m, 11, 5)
	var a := reserve(m, 22, 6)
	call_from(m, m.level.at(18, 6))
	m.alarm._calm_down(m)
	var events: Array[Dictionary] = []
	while not s.exposed and m.turn < 6:
		events = m.end_turn()
	same([s.exposed, a.group.mark, s.strength, m.alarm.state], [true, "!", 10, "suspicious"], "you still have a turn to stop him: %s" % [events])


func test_what_nobody_can_get_to_is_left() -> void:
	var m := Mission.on(Level.from_data({"name": "Test", "cols": 44, "rows": 18, "houses": [{"id": "shut", "x": 1640, "y": 567, "w": 640, "d": 417}]}), 1)
	m.alarm = Alarm.from_data({}, m.level)
	ours(m, 43, 17)
	var a := reserve(m, 30, 6)
	call_from(m, m.level.at(18, 6))
	m.alarm.unsearched = PackedInt32Array([m.level.at(12, 5)])
	m.alarm._calm_down(m)
	for t in 3:
		m.end_turn()
	same([a.hex, a.group.mark], [m.level.at(30, 6), ""], "he stays where he belongs")


func test_a_place_nobody_can_reach() -> void:
	var m := Mission.on(Level.from_data({"name": "Test", "cols": 44, "rows": 18, "houses": [NEAR], "things": [{"kind": "telephone", "x": 3040, "y": 844}],
			"ground": [{"kind": "water", "points": [[0, 0], [800, 0], [800, 2600], [0, 2600]]}]}), 1)
	m.alarm = Alarm.from_data({}, m.level)
	var a := reserve(m, 26, 6)
	for hex: int in [m.level.telephone, m.level.at(2, 6), m.level.at(1, 1)]:
		call_from(m, hex)
		Guards._attack(m, a)
	yes(a.hex >= 0, "he does what he can")


func test_it_goes_through_json() -> void:
	var m := fresh()
	ours(m, 12, 11)
	reserve(m, 26, 6)
	call_from(m, m.level.at(18, 6))
	for t in 4:
		var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
		same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "turn %d: the same state" % t)
		same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "turn %d: and the same turn" % t)
	var old := m.to_dict()
	old.alarm.erase("unsearched")
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(old)), m.level).alarm.unsearched.size(), 0, "an older save has none")
