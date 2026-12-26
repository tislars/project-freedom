extends TestSuite
## Close combat for everyone but the scout: knock him out in silence, and finish it before he wakes (design, section 6).


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 30, "rows": 14}
	data.merge(parts)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, type: String, c: int, r: int, called: String) -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


## A guard at (12,5) who looks east, so (11,5) is behind his back.
static func guard(m: Mission) -> Squad:
	var s := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 5), 0)
	m.look_round()
	return s


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


func test_everyone_can_but_the_scout_has_better() -> void:
	for type: String in ["rifleman", "gunner", "engineer"]:
		var m := fresh()
		var s := ours(m, type, 11, 5, "Vale")
		var him := guard(m)
		var plan := m.preview(s.id, "knock_out", him.id)
		same([plan.problem, plan.chance, plan.max, plan.noise], ["", 100, 0, []], type + " can, for sure and in silence")
		var events := m.act(s.id, "knock_out", him.id)
		same([him.strength, him.is_cold(), him.is_out()], [6, true, false], "out cold, and alive")
		yes("noise" not in kinds(events) and m.is_hidden(s.id), "nobody heard it")
	yes("knock_out" not in SquadType.all.scout.actions, "a scout takes him down at once")


func test_only_from_hiding_and_next_to_him() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 13, 5, "Vale")
	var him := guard(m)
	Notice.sense(m, him)
	same(m.preview(s.id, "knock_out", him.id).problem, "Not hidden", "he sees Vale coming")
	m = fresh()
	s = ours(m, "rifleman", 9, 5, "Vale")
	him = guard(m)
	same(m.preview(s.id, "knock_out", him.id).problem, "Not near", "two hexes between them")
	same(m.preview(s.id, "knock_out", him.id, m.level.at(11, 5)).problem, "", "but he can go there and do it")
	same(m.within_reach(s.id, "knock_out"), {him.id: m.level.at(11, 5)}, "and the rules say from where")
	yes(m.within_reach(s.id, "storm").has(him.id), "the same for a storm")


func test_two_finish_it_in_one_turn() -> void:
	var m := fresh()
	var a := ours(m, "gunner", 11, 5, "Brandt")
	var b := ours(m, "engineer", 12, 6, "Marek")
	var him := guard(m)
	m.act(a.id, "knock_out", him.id)
	same(m.preview(b.id, "knock_out", him.id).max, 6, "the second one finishes it")
	var events := m.act(b.id, "knock_out", him.id)
	yes(him.is_out() and "noise" not in kinds(events), "in silence")


func test_one_alone_needs_his_next_turn() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 11, 5, "Vale")
	var him := guard(m)
	m.act(s.id, "knock_out", him.id)
	m.end_turn()
	yes(him.is_cold() and him.group.mark == "" and m.is_hidden(s.id), "he slept through his own turn")
	m.act(s.id, "knock_out", him.id)
	yes(him.is_out(), "and never woke up")


func test_he_sees_and_hears_nothing() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 11, 5, "Vale")
	var corin := ours(m, "scout", 2, 5, "Corin")
	var him := guard(m)
	m.act(s.id, "knock_out", him.id)
	same(m.red(him.id), {"dark": PackedInt32Array(), "light": PackedInt32Array()}, "no red")
	m.move(corin.id, m.level.at(13, 5))
	m.end_turn()
	same(him.group.mark, "", "someone walks past his nose")


func test_he_wakes_and_knows() -> void:
	var m := fresh()
	m.alarm = Alarm.from_data({}, m.level)
	var s := ours(m, "rifleman", 11, 5, "Vale")
	var him := guard(m)
	m.act(s.id, "knock_out", him.id)
	m.end_turn()
	m.move(s.id, m.level.at(2, 5))
	var events := m.end_turn()
	yes("woke" in kinds(events) or not him.spotted, "it is told")
	same([him.is_cold(), him.pinned, him.group.mark], [false, Squad.FREE, "!"], "he is up, and knows")
	same(m.alarm.state, Alarm.QUIET, "but hasn't called yet")
	m.end_turn()
	same(m.alarm.state, Alarm.ALARM, "now he has")


func test_he_misses_his_report() -> void:
	var m := fresh()
	m.alarm = Alarm.from_data({}, m.level)
	var s := ours(m, "rifleman", 11, 5, "Vale")
	var him := guard(m)
	m.turn = 4
	m.act(s.id, "knock_out", him.id)
	m.end_turn()
	same(m.alarm.signs, 1, "a sign")
	m.act(s.id, "knock_out", him.id)
	for i in 4:
		m.end_turn()
	same(m.alarm.signs, 1, "and only one, also when he is gone")


func test_a_friend_who_sees_it_knows() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 11, 5, "Vale")
	var him := guard(m)
	var other := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(20, 5), 3)
	m.look_round()
	yes(m.preview(s.id, "knock_out", him.id).problem == "", "Vale is hidden behind him")
	m.act(s.id, "knock_out", him.id)
	same([other.group.mark, him.group.mark], ["!", ""], "who saw him fall knows, he himself doesn't")


func test_who_finds_him_goes_to_look() -> void:
	var m := fresh()
	m.alarm = Alarm.from_data({}, m.level)
	var s := ours(m, "rifleman", 11, 5, "Vale")
	var him := guard(m)
	m.act(s.id, "knock_out", him.id)
	m.move(s.id, m.level.at(8, 5))
	var other := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(18, 5), 3)
	Notice.sense(m, other)
	same([other.group.mark, other.group.place], ["?", him.hex], "something is wrong there")
	same(m.alarm.signs, 0, "but it isn't a sign yet")


func test_a_shot_wakes_him() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 11, 5, "Vale")
	var b := ours(m, "scout", 10, 6, "Corin")
	var him := guard(m)
	m.act(s.id, "knock_out", him.id)
	m.act(b.id, "shoot", him.id)
	yes(him.is_out() or (not him.is_cold() and him.group.mark == "!"), "if he lives, he is awake")


func test_it_is_saved() -> void:
	var m := Mission.start("bridge_guard", 1)
	var him: Squad = m.soldiers.filter(func(x: Squad) -> bool: return x.side == Squad.THEIRS)[0]
	him.cold = 3
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict()))).soldiers[him.id].cold, 3, "still out cold")
	var old := m.to_dict()
	for one: Dictionary in old.soldiers:
		one.erase("cold")
	same(Mission.from_dict(old).soldiers[him.id].cold, 0, "a save from before 0.9.1 opens")
