extends TestSuite
## The officer (design, section 7): while he stands he sends the reserve. Without him nobody does.


## A long open field with a wall that hides west from east. Yours are far away in the west, the officer stands in the east.
static func fresh(alarm: Dictionary = {}) -> Mission:
	var m := Mission.on(Level.from_data({"name": "Test", "cols": 44, "rows": 18, "houses": [{"id": "near", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}],
			"lines": [{"kind": "wall", "points": [[1000, 0], [1000, 2600]]}]}), 1)
	m.alarm = Alarm.from_data(alarm, m.level)
	m.add(Squad.OURS, "rifleman", m.level.at(1, 16))
	return m


static func theirs(m: Mission, type: String, c: int, r: int, role: String = "", facing: int = 0) -> Squad:
	var s := m.add(Squad.THEIRS, type, m.level.at(c, r), facing)
	s.group.role = role
	return s


static func fall(m: Mission, s: Squad) -> void:
	m._hurt(s, 99)


## They all think you are at a hex.
static func call_to(m: Mission, by: Squad, hex: int) -> void:
	by.group.place = hex
	by.group.mark = "!"
	m.alarm._take_calls(m, [by.group])


func test_what_he_is() -> void:
	var officer: SquadType = SquadType.all.enemy_officer
	var rifleman: SquadType = SquadType.all.enemy_rifleman
	same([officer.strength, Array(officer.actions), officer.reach < rifleman.reach], [rifleman.strength, ["shoot"], true], "as strong as a rifleman, with a pistol")


func test_who_sends_the_reserve() -> void:
	var m := fresh()
	var a := theirs(m, "enemy_rifleman", 30, 5, "reserve")
	var guard := theirs(m, "enemy_rifleman", 34, 12)
	same([Alarm.is_led(m), Alarm.sends(m, a), Alarm.sends(m, guard)], [true, true, false], "a mission without an officer is as always")
	var officer := theirs(m, "enemy_officer", 40, 5)
	yes(Alarm.sends(m, a), "he stands")
	officer.cold = 2
	yes(not Alarm.sends(m, a), "out cold")
	officer.cold = 0
	yes(Alarm.sends(m, a), "awake again")
	fall(m, officer)
	yes(not Alarm.sends(m, a), "out")


func test_after_a_sign_nobody_goes_to_look() -> void:
	for is_led: bool in [true, false]:
		var m := fresh()
		var patrol := theirs(m, "enemy_rifleman", 20, 12)
		var a := theirs(m, "enemy_rifleman", 30, 2, "reserve")
		var officer := theirs(m, "enemy_officer", 40, 16)
		if not is_led:
			fall(m, officer)
			officer.group.counted = true  # So that he is no sign himself.
		patrol.strength = 0
		m.alarm._take_reports(m)
		same([m.alarm.state, m.alarm.signs], ["suspicious", 1], "they miss the patrol")
		same([a.errand, a.group.mark], ["go", "?"] if is_led else ["", ""], "with him: %s" % is_led)


func test_who_is_on_his_way_turns_back() -> void:
	var m := fresh()
	var a := theirs(m, "enemy_rifleman", 40, 2, "reserve")
	var officer := theirs(m, "enemy_officer", 42, 16)
	m.alarm._count(m, m.level.at(13, 12))
	m.end_turn()
	yes(a.hex != a.post and a.errand == "go", "he goes to look")
	fall(m, officer)
	same([a.errand, a.group.mark], ["back", ""], "nobody wants to know any more")
	same(Guards.next_step(m, a).path[-1], a.post, "his ghost goes back")
	m.end_turn()
	same([a.hex, a.errand], [a.post, ""], "and so does he")


func test_what_he_heard_himself_he_still_looks_at() -> void:
	var m := fresh()
	var a := theirs(m, "enemy_rifleman", 30, 2, "reserve")
	var officer := theirs(m, "enemy_officer", 42, 16)
	Notice.suspect(m, a.group, m.level.at(20, 2))
	fall(m, officer)
	same([a.errand, a.group.mark], ["go", "?"], "a stone still lures him")


func test_in_the_alarm_he_holds_his_post() -> void:
	for is_led: bool in [true, false]:
		var m := fresh()
		var guard := theirs(m, "enemy_rifleman", 34, 14)
		var a := theirs(m, "enemy_rifleman", 30, 5, "reserve")
		var officer := theirs(m, "enemy_officer", 42, 16)
		if not is_led:
			fall(m, officer)
		call_to(m, guard, m.level.at(20, 6))
		same([m.alarm.state, a.group.mark], ["alarm", "!"], "the alarm still sounds")
		m.alarm.heard = m.turn
		m.end_turn()
		same(a.hex == a.post, not is_led, "with him: %s" % is_led)


func test_halfway_an_attack_he_goes_back() -> void:
	var m := fresh()
	var guard := theirs(m, "enemy_rifleman", 34, 14)
	var a := theirs(m, "enemy_rifleman", 38, 5, "reserve")
	var officer := theirs(m, "enemy_officer", 42, 16)
	call_to(m, guard, m.level.at(16, 6))
	m.end_turn()
	yes(a.hex != a.post, "he attacks")
	fall(m, officer)
	same(Guards.next_step(m, a).path[-1], a.post, "his ghost")
	m.alarm.heard = m.turn
	m.end_turn()
	same([m.alarm.is_on(), a.hex, a.facing], [true, a.post, a.post_facing], "back at his post, in the alarm")


func test_he_still_fights_what_he_sees() -> void:
	var m := fresh()
	var s := m.add(Squad.OURS, "rifleman", m.level.at(24, 5))
	s.strength = 1000
	var a := theirs(m, "enemy_rifleman", 30, 5, "reserve", 3)
	fall(m, theirs(m, "enemy_officer", 42, 16))
	Notice.sense(m, a)
	m.end_turn()
	m.end_turn()
	same([m.drawn > 0, m.alarm.state], [true, "alarm"], "he calls and shoots")
	yes(m.level.distance(a.hex, a.post) <= a.type.sneak(), "from near his post: he only looks for cover")


func test_no_house_is_searched() -> void:
	for is_led: bool in [true, false]:
		var m := fresh()
		var a := theirs(m, "enemy_rifleman", 26, 6, "reserve")
		var officer := theirs(m, "enemy_officer", 42, 16)
		officer.spotted = true
		if not is_led:
			fall(m, officer)
		call_to(m, a, m.level.at(18, 6))
		m.alarm.is_searching = true
		same([Sweep.is_on(m, a), m.is_searched(m.level.at(12, 5))], [is_led, is_led], "in the alarm, with him: %s" % is_led)
		m.alarm._calm_down(m)
		same([Sweep.is_on(m, a), a.group.mark, m.lamp().searches], [true, "?", 1] if is_led else [false, "", 0], "nor after it")


func test_out_cold_only_for_as_long_as_it_lasts() -> void:
	var m := fresh()
	var officer := theirs(m, "enemy_officer", 30, 14)
	var a := theirs(m, "enemy_rifleman", 38, 2, "reserve")
	var harker := m.add(Squad.OURS, "rifleman", m.level.at(29, 14))
	m.look_round()
	same(m.act(harker.id, "knock_out", officer.id).is_empty(), false, "out cold")
	same([Alarm.is_led(m), m.lamp().stands], [false, 1], "and the lamp says so")
	m.alarm._raise(m)
	m.alarm.flag = m.level.at(20, 14)
	m.alarm.heard = m.turn + 5
	harker.hex = m.level.at(1, 14)
	m.end_turn()
	same(a.hex, a.post, "he waits for a word")
	m.end_turn()
	same([officer.is_cold(), m.lamp().stands], [false, 0], "he is awake")
	yes(a.hex != a.post, "and sends him at once")


func test_reinforcements_come_and_hold_their_goal() -> void:
	var wave := {"wave_in": 2, "wave": [{"type": "enemy_rifleman", "hex": [43, 1], "facing": 3, "goal": [36, 3, 3], "role": "reserve"}]}
	for is_led: bool in [true, false]:
		var m := fresh(wave)
		var guard := theirs(m, "enemy_rifleman", 34, 14)
		if not is_led:
			fall(m, theirs(m, "enemy_officer", 42, 16))
		call_to(m, guard, m.level.at(16, 6))
		for t in 5:
			m.alarm.heard = m.turn
			m.end_turn()
		same(m.alarm.due, 3, "they still come")
		same(m.soldiers[-1].hex == m.level.at(36, 3), not is_led, "with him: %s" % is_led)


func test_he_is_missed_like_anyone() -> void:
	var m := fresh()
	var officer := theirs(m, "enemy_officer", 30, 14)
	theirs(m, "enemy_rifleman", 38, 2)
	fall(m, officer)
	for t in 4:
		m.end_turn()
	same([m.alarm.signs, m.alarm.state], [1, "suspicious"], "one sign")


## The screen says it only when you saw him fall.
func test_you_only_know_what_you_saw() -> void:
	for is_seen: bool in [true, false]:
		var m := fresh()
		var officer := theirs(m, "enemy_officer", 30, 14)
		same(m.lamp().stands, 0, "he stands")
		officer.spotted = is_seen
		fall(m, officer)
		same(m.lamp().stands, 1 if is_seen else 0, "seen: %s" % is_seen)


func test_it_goes_through_json() -> void:
	var m := fresh()
	var a := theirs(m, "enemy_rifleman", 40, 2, "reserve")
	var officer := theirs(m, "enemy_officer", 42, 16)
	m.alarm._count(m, m.level.at(13, 12))
	m = Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	yes(m.soldiers[a.id].group.sent, "who was sent")
	fall(m, m.soldiers[officer.id])
	same(m.soldiers[a.id].errand, "", "and still turns back")
	var old := m.to_dict()
	for g: Dictionary in old.groups:
		g.erase("sent")
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(old)), m.level).soldiers[a.id].group.sent, false, "an older save has none")


## In the missions: one at most, with a reserve to send, and seen by a friend for most of his round.
func test_where_he_stands() -> void:
	var found := []
	for file in DirAccess.get_files_at("res://data/missions"):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/" + file))
		for i in data.get("sets", []).size():
			var all: Array = data.sets[i].enemies
			var officers := all.filter(func(d: Dictionary) -> bool: return d.type == "enemy_officer")
			if officers.is_empty():
				continue
			var what := "%s %d" % [file.get_basename(), i]
			found.append(what)
			same(officers.size(), 1, what + ": one officer")
			yes(not officers[0].has("role") and not officers[0].has("stays"), what + ": he is no reserve, and he walks")
			yes(all.any(func(d: Dictionary) -> bool: return d.get("role", "") == "reserve"), what + ": he has someone to send")
			var m := Mission.from_data(Setup.fill(data, 1, {"set": i}), 1)
			var him := m.soldiers.filter(func(s: Squad) -> bool: return s.type.is_officer)[0] as Squad
			m.soldiers = m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS)  # Nobody disturbs them.
			var seen := 0
			for t in 24:
				seen += 1 if m._enemies().any(func(s: Squad) -> bool: return s != him and Notice.sees_fall(m, s, him)) else 0
				for s in m._enemies():
					Guards.act(m, s)
				m.turn += 1
			yes(seen >= 16 and seen < 24, "%s: a friend sees him in %d of 24 turns" % [what, seen])
	same(found, ["brannock 0", "orrin 0", "wendrel 0"], "in three missions, in the first set")
