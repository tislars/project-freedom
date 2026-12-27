extends TestSuite
## Who saw something and finds nobody looks two turns longer where someone could hide (design, section 7).

const CROPS := {"kind": "crops", "points": [[1600, 1300], [3200, 1300], [3200, 2300], [1600, 2300]]}
const HOUSE := {"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}


## A field of corn in the south, columns 10 to 19 and rows 9 to 16.
static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 44, "rows": 24, "ground": [CROPS]}
	data.merge(parts, true)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, c: int, r: int, type: String = "scout") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r))


## He stands east of the corn, and saw something at its northern edge just now.
static func guard(m: Mission, saw: bool = true, c: int = 24, r: int = 7) -> Squad:
	var s := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(c, r), 0)
	m.look_round()
	Notice.suspect(m, s.group, m.level.at(16, 7), saw)
	Notice.settle(m)
	return s


static func again(m: Mission) -> Mission:
	return Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)


func test_he_saw_something_and_looks_two_turns_longer() -> void:
	var m := fresh()
	ours(m, 43, 23)
	var s := guard(m)
	var was := [s.post, s.post_facing]
	m.end_turn()
	same([s.hex, s.group.mark], [m.level.at(16, 7), "?"], "first to the place")
	var been := []
	for t in int(Senses.numbers.search.turns):
		m.end_turn()
		same([s.group.mark, m.level.hides(s.hex), s.hex in been], ["?", true, false], "turn %d: another place in the corn" % t)
		yes(m.level.distance(s.hex, m.level.at(16, 7)) <= int(Senses.numbers.search.near), "near where he saw it")
		been.append(s.hex)
	same(been.size(), 2, "two turns")
	m.end_turn()
	same([s.group.mark, s.hex, s.facing], ["", was[0], was[1]], "then back to his post, as always")


func test_you_really_have_to_be_seen_for_it() -> void:
	# In light red, in the open.
	var m := fresh()
	var s := ours(m, 30, 7)
	var him := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(24, 7), 0)
	m.look_round()
	m.move(s.id, m.level.at(31, 7))
	same([him.group.mark, him.group.saw], ["?", true], "he saw something")
	# Walking behind him.
	m = fresh()
	s = ours(m, 18, 7)
	him = m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(24, 7), 0)
	m.look_round()
	m.move(s.id, m.level.at(21, 1))
	m.move(s.id, m.level.at(21, 7))
	Notice.noise(m, 1, m.level.at(21, 7), s)
	Notice.settle(m)
	same([him.group.mark, him.group.saw], ["?", false], "he heard something")


func test_a_noise_is_looked_at_once() -> void:
	for how in 2:
		var m := fresh()
		var s := ours(m, 12, 1)
		var him := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(20, 7), 0)
		m.look_round()
		if how == 0:
			m.act(s.id, "distract", m.level.at(16, 7))
		else:
			Notice.noise(m, 1, m.level.at(17, 7), s)
		s.hex = m.level.at(43, 23)
		m.end_turn()
		same([him.group.mark, him.errand], ["?", "back"], "he comes to look")
		m.end_turn()
		same([him.group.mark, him.hex], ["", him.post], "and gives up")


func test_a_stone_ends_the_search() -> void:
	for turns: int in [1, 2]:
		var m := fresh()
		var s := ours(m, 43, 23)
		var him := guard(m)
		for t in turns:
			m.end_turn()
		same(him.errand, "search", "he looks")
		s.hex = m.level.at(20, 1)
		var stone := m.level.at(20, 6)
		m.act(s.id, "distract", stone)
		same([him.group.mark, him.errand, m.ghosts()[0].hex], ["?", "go", stone], "the stone draws him")
		s.hex = m.level.at(43, 23)
		m.end_turn()
		same([him.hex, him.errand], [stone, "back"], "he goes there")
		m.end_turn()
		same([him.group.mark, him.hex], ["", him.post], "and that was it")


func test_anything_else_he_notices_makes_him_know() -> void:
	for how in 3:
		var m := fresh()
		var s := ours(m, 43, 23)
		var him := guard(m)
		m.end_turn()
		if how < 2:  # Steps, or two stones.
			Notice.noise(m, 1, m.level.at(18, 7), s, how == 1)
			same(him.group.mark, "!" if how == 0 else "?", "a noise, but not a stone")
			Notice.noise(m, 1, m.level.at(18, 6), s, how == 1)
		else:
			Notice.suspect(m, him.group, m.level.at(18, 7), true)
		same(him.group.mark, "!", "%d: now he knows" % how)


func test_who_does_not_search() -> void:
	var m := fresh()
	ours(m, 43, 23)
	var him := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(24, 7), 0)
	him.stays = true
	Notice.suspect(m, him.group, m.level.at(16, 7), true)
	for t in 3:
		m.end_turn()
		same([him.hex, him.group.mark], [him.post, ""], "an old hand stays")
	# The reserve that is sent to look.
	m = fresh()
	m.alarm = Alarm.from_data({}, m.level)
	ours(m, 43, 23)
	him = guard(m)
	him.group.role = "reserve"
	m.alarm._search(m, m.level.at(20, 7))
	m.end_turn()
	same([him.hex, him.errand], [m.level.at(20, 7), "back"], "a missing man is no sight of you")


func test_the_alarm_ends_it() -> void:
	var m := fresh()
	m.alarm = Alarm.from_data({}, m.level)
	ours(m, 43, 23)
	var him := guard(m)
	m.end_turn()
	same(him.errand, "search", "he looks")
	m.alarm._raise(m)
	same([him.group.mark, him.errand], ["!", "back"], "to his post")
	m.alarm._calm_down(m)
	m.end_turn()
	same([him.group.mark, him.hex], ["", him.post], "and nothing is left of it")


func test_nowhere_to_hide_is_as_before() -> void:
	var m := fresh({"ground": []})
	ours(m, 43, 23)
	var him := guard(m)
	m.end_turn()
	same(him.hex, m.level.at(16, 7), "to the place")
	same(m.ghosts().size() <= 1, true, "you may know him")
	same(Guards.next_step(m, him).path[-1], him.post, "his ghost goes back")
	m.end_turn()
	same([him.group.mark, him.hex], ["", him.post], "nothing to look at")


func test_he_goes_no_further_than_his_leash() -> void:
	var m := fresh()
	ours(m, 43, 23)
	var him := guard(m, true, 31, 7)
	him.group.place = m.level.at(17, 7)
	for t in 4:
		m.end_turn()
		yes(m.level.distance(him.hex, him.post) <= Guards.LEASH, "turn %d" % t)


func test_he_looks_into_a_house() -> void:
	var m := fresh({"ground": [], "houses": [HOUSE]})
	ours(m, 43, 23)
	var him := guard(m)
	m.end_turn()
	m.end_turn()
	same(m.level.house[him.hex], 0, "inside")


func test_the_ghost_knows_where() -> void:
	for parts: Dictionary in [{}, {"houses": [HOUSE]}, {"ground": [], "houses": [HOUSE]}]:
		var m := fresh(parts)
		ours(m, 43, 23)
		var him := guard(m)
		m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(15, 11), 3)  # A friend in the corn.
		m.look_round()
		for t in 5:
			him.spotted = true
			var ghost: Dictionary = m.ghosts().filter(func(g: Dictionary) -> bool: return g.id == him.id)[0]
			m.end_turn()
			same([him.hex, him.facing], [ghost.hex, ghost.facing], "turn %d" % t)


func test_two_who_walk_together_look_in_two_places() -> void:
	var m := fresh()
	ours(m, 43, 23)
	var a := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(22, 7), 0, "", "pair")
	var b := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(23, 7), 0, "", "pair")
	Notice.suspect(m, a.group, m.level.at(16, 7), true)
	for t in 4:
		for s: Squad in [a, b]:
			s.spotted = true
		var ghosts := m.ghosts().map(func(g: Dictionary) -> int: return g.hex)
		m.end_turn()
		same([a.hex, b.hex], ghosts, "turn %d: as their ghosts" % t)
		yes(a.hex != b.hex, "apart")
	same([a.errand, b.errand, a.group.mark], ["", "", ""], "both are back")


func test_the_first_of_two_waits_for_the_other() -> void:
	var m := fresh()
	ours(m, 43, 23)
	var a := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(22, 7), 0, "", "pair")
	var b := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(31, 7), 0, "", "pair")
	Notice.suspect(m, a.group, m.level.at(16, 7), true)
	for t in 3:
		m.end_turn()
		same(a.group.mark, "?", "turn %d: they aren't done" % t)
	same([a.errand, b.errand], ["back", "search"], "one still looks")


## He only knows the place (ADR-006).
func test_he_does_not_know_where_you_are() -> void:
	var ways := []
	for at: Array in [[43, 23], [11, 15], [17, 15], [10, 14]]:
		var m := fresh()
		ours(m, at[0], at[1])
		var him := guard(m)
		var way := []
		for t in 4:
			way.append(Guards.next_step(m, him).path)
			m.end_turn()
		ways.append(way)
	for i in range(1, ways.size()):
		same(ways[i], ways[0], "the same way, whoever hides where")


func test_right_next_to_him_he_finds_you() -> void:
	var m := fresh()
	ours(m, 43, 23)
	var him := guard(m)
	m.end_turn()
	var to: int = Guards.next_step(m, him).path[-1]
	for d in range(-1, 6):  # -1: on the very hex he goes to.
		m = fresh()
		var s := ours(m, 43, 23, "rifleman")
		him = guard(m)
		m.end_turn()
		s.hex = m.level.next[to * 6 + d] if d >= 0 else to
		if m.level.distance(s.hex, him.hex) <= 1 or not m.level.hides(s.hex):
			continue
		s.spotted = true
		him.spotted = true
		same([m.is_hidden(s.id), Array(m.risks(s.id).later)], [true, [him.id]], "%d: hidden now, but his ghost comes by" % d)
		yes(m.ahead() != "", "your turns don't run on")
		m.end_turn()
		same([him.group.mark, s.strength, m.drawn], ["!", 10, 0], "%d: he finds you, and doesn't shoot yet" % d)
		m.end_turn()
		yes(m.drawn > 0, "%d: a turn later he does" % d)


func test_it_goes_through_json() -> void:
	var m := fresh()
	ours(m, 43, 23)
	guard(m)
	for t in 5:
		var back := again(m)
		same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "turn %d: the same state" % t)
		same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "turn %d: and the same turn" % t)
	var old := m.to_dict()
	for g: Dictionary in old.groups:
		g.erase("saw")
		g.erase("searched")
	for s: Dictionary in old.soldiers:
		s.erase("search")
	yes(Mission.from_dict(JSON.parse_string(JSON.stringify(old)), m.level) != null, "without it he just isn't searching")


## He comes round a corner, and would only bump into him.
func test_the_risk_is_told_in_a_house_too() -> void:
	var told := 0
	for hex in fresh({"ground": [], "houses": [HOUSE]}).level.count:
		var m := fresh({"ground": [], "houses": [HOUSE]})
		if m.level.house[hex] != 0 or not m.level.can_stand(hex):
			continue
		var s := ours(m, 43, 23)
		var him := guard(m)
		m.end_turn()
		s.hex = hex
		him.spotted = true
		if not m.is_hidden(s.id):
			continue
		var warned: bool = him.id in m.risks(s.id).later
		m.end_turn()
		same(him.group.mark == "!" and not warned, false, "%d,%d: nobody is found without a warning" % [m.level.column(hex), m.level.row(hex)])
		told += 1 if warned else 0
	yes(told > 0, "and there are such places")
