extends TestSuite
## What stands in a village and works for you: the bell of a church (design, section 6).


## An open field with a small church, whose rope hangs at (11,6), and its door in the east.
static func field(more: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 40, "rows": 14, "houses": [{"id": "church", "x": 1640, "y": 706, "w": 480, "d": 556, "doors": [{"side": "e", "at": 208}],
			"things": [{"kind": "bell", "x": 1840, "y": 914}]}]}
	data.merge(more)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func theirs(m: Mission, c: int, r: int, facing: int = 3) -> Squad:
	return m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(c, r), facing)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


static func has(m: Mission, s: Squad, action: String) -> bool:
	return m.actions(s.id).any(func(one: Dictionary) -> bool: return one.action == action)


static func again(m: Mission, level: Level) -> Mission:
	return Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), level)


# The bell


func test_the_rope_is_only_for_who_stands_next_to_it() -> void:
	var m := field()
	var rope := m.level.bell
	same(rope, m.level.at(11, 6), "a marked hex in the church")
	yes(m.level.can_stand(rope), "where he can also stand")
	var s := ours(m, "scout", 13, 6)
	yes(not has(m, s, "use"), "nothing in the bar from further away")
	for at: Array in [[12, 6], [11, 6], [11, 7]]:
		s.hex = m.level.at(at[0], at[1])
		yes(has(m, s, "use"), "beside it or on it: %s" % [at])
		same(m.places(s.id, "use"), PackedInt32Array([rope]), "it is the rope he uses")
	s.hex = m.level.at(9, 6)
	yes(not has(m, s, "use"), "and not through the wall")


func test_the_bell_is_a_stone_with_a_wide_reach() -> void:
	var m := field()
	var s := ours(m, "rifleman", 11, 6)
	var near := theirs(m, 26, 6, 0)
	var far := theirs(m, 27, 6, 0)
	var old := theirs(m, 1, 6, 3)
	old.stays = true
	var knows := theirs(m, 20, 10, 0)
	knows.group.mark = "!"
	m.look_round()
	var shown := m.preview(s.id, "use", m.level.bell)
	same([shown.problem, shown.noise[0].reach, shown.noise[0].at], ["", 15, m.level.bell], "the first tap says how far")
	var events := m.act(s.id, "use", m.level.bell)
	same(kinds(events).slice(0, 1), ["bell"], str(kinds(events)))
	same([near.group.mark, near.facing, near.errand], ["?", 3, "go"], "15 hexes away, through the wall: he turns and comes")
	same([far.group.mark, far.facing], ["", 0], "16 is too far")
	same([old.group.mark, old.facing, old.errand], ["?", 0, ""], "an old hand only turns")
	same([knows.group.mark, m.level.in_front(knows.hex, knows.facing, m.level.bell)], ["!", true], "who knows turns, and still knows")
	yes(not s.exposed, "it doesn't give him away")
	m.end_turn()
	yes(m.level.distance(near.hex, m.level.bell) < 15 and old.hex == m.level.at(1, 6), "one comes, the other stays")


func test_the_preview_of_the_bell_only_tells_of_who_you_know() -> void:
	var m := field()
	var s := ours(m, "rifleman", 11, 6)
	theirs(m, 20, 3, 0)
	m.look_round()
	same(m.preview(s.id, "use", m.level.bell).hears, [], "he is behind the wall, and nobody has seen him")


func test_it_ends_a_search_as_a_stone_does() -> void:
	var m := field()
	var s := ours(m, "rifleman", 11, 6)
	var guard := theirs(m, 20, 6, 0)
	guard.group.mark = "?"
	guard.group.noticed = 1
	guard.group.saw = true
	guard.group.place = guard.hex
	guard.errand = "search"
	guard.search = 2
	m.turn = 3
	m.act(s.id, "use", m.level.bell)
	same([guard.group.mark, guard.errand, guard.group.saw], ["?", "go", false], "he leaves it, and doesn't know")


func test_it_rings_once() -> void:
	var m := field()
	var level := m.level
	var s := ours(m, "rifleman", 11, 6)
	var other := ours(m, "rifleman", 11, 7)
	m.act(s.id, "use", level.bell)
	yes(not has(m, other, "use") and m.preview(other.id, "use", level.bell).problem != "", "nobody else can")
	var saved := again(m, level)
	yes(saved.level.is_rung and not has(saved, saved.soldiers[1], "use"), "nor after loading")
	yes(not level.is_rung, "the level itself is as it was")


func test_who_rang_may_still_go() -> void:
	var m := field()
	var s := ours(m, "rifleman", 11, 6)
	m.act(s.id, "use", m.level.bell)
	same(s.acted, true, "it is his action")
	yes(m.reach(s.id).has(m.level.at(16, 6)), "and then he gets out")
	yes(again(m, m.level).reach(0).has(m.level.at(16, 6)), "also after loading")
	m.move(s.id, m.level.at(16, 6))
	same([s.hex, m.reach(s.id).hexes.size()], [m.level.at(16, 6), 0], "once")
	m = field()
	s = ours(m, "rifleman", 14, 6)
	m.move(s.id, m.level.at(11, 6))
	m.act(s.id, "use", m.level.bell)
	same(m.reach(s.id).hexes.size(), 0, "not when he had moved already")
	m = field()
	s = ours(m, "rifleman", 11, 6)
	m.act(s.id, "distract", m.level.at(12, 6))
	same(m.reach(s.id).hexes.size(), 0, "and not after anything else")
	m.end_turn()
	yes(m.reach(s.id).has(m.level.at(16, 6)), "a turn later as always")


# The lamps


## A lamp at (6,5) in the dark, one of yours beside it and nobody else.
static func night(time: String = "night") -> Mission:
	var m := Mission.on(Level.from_data({"name": "Test", "cols": 30, "rows": 14, "time": time, "things": [{"kind": "lamp", "x": 1120, "y": 775}]}), 1)
	ours(m, "rifleman", 5, 5)
	return m


static func lamp_of(m: Mission) -> int:
	return m.level.at(6, 5)


func test_a_lamp_can_be_put_out() -> void:
	var m := night()
	var level := m.level
	same(Array(m.places(0, "use")), [lamp_of(m)], "the lamp beside him")
	yes(not level.is_dark(level.at(5, 5)), "he stands in its light")
	var shown := m.preview(0, "use", lamp_of(m))
	same([shown.problem, shown.noise, shown.notices], ["", [], []], "silent, and nobody looks at it")
	same(kinds(m.act(0, "use", lamp_of(m))).slice(0, 2), ["lamp", "opened"], "he puts it out")
	yes(m.level.is_dark(level.at(5, 5)) and m.level.lit.is_empty(), "and it is dark there")
	yes(not level.is_dark(level.at(5, 5)), "the level itself is as it was")
	yes(not m.soldiers[0].exposed and m.reach(0).hexes.is_empty(), "it doesn't give him away, and he is done")
	yes(again(m, level).level.is_dark(level.at(5, 5)), "also after loading")
	m.end_turn()
	yes(not has(m, m.soldiers[0], "use"), "it can't be put out twice")
	yes(not has(night("day"), night("day").soldiers[0], "use"), "and by day it doesn't burn")


func test_who_looks_at_a_lamp_goes_to_light_it_again() -> void:
	var m := night()
	var guard := theirs(m, 13, 5, 3)
	var away := theirs(m, 13, 9, 0)
	var far := theirs(m, 16, 5, 3)
	var old := theirs(m, 6, 12, 4)
	old.stays = true
	m.look_round()
	same(m.preview(0, "use", lamp_of(m)).notices, [guard.id, old.id], "7 and 7 hexes away, and looking at it")
	m.act(0, "use", lamp_of(m))
	same([guard.group.mark, away.group.mark, far.group.mark, old.group.mark], ["?", "", "", "?"], "not who looks away, nor from 10 hexes")
	same([guard.errand, old.errand], ["go", ""], "an old hand only looks")
	m.soldiers[0].hex = m.level.at(0, 0)
	m.end_turn()
	yes(m.level.distance(guard.hex, lamp_of(m)) <= 1 and m.level.is_dark(lamp_of(m)), "he is there, and stands in the dark")
	var level := m.level
	var events := m.end_turn()
	yes("lit" in kinds(events) and not m.level.is_dark(lamp_of(m)), "a turn later it burns again")
	yes(m.level.distance(guard.hex, lamp_of(m)) <= 1, "that took his turn")
	m.end_turn()
	same([guard.group.mark, guard.hex], ["", guard.post], "and then he goes back")
	yes(guard.group.dark.is_empty(), "he forgets about it")


func test_a_patrol_finds_the_dark_lamp_later_and_only_once() -> void:
	var m := night()
	var guard := theirs(m, 13, 5, 0)
	m.act(0, "use", lamp_of(m))
	m.soldiers[0].hex = m.level.at(0, 0)
	m.end_turn()
	same(guard.group.mark, "", "he looks the other way")
	guard.facing = 3
	guard.post_facing = 3
	m.end_turn()
	same(guard.group.mark, "?", "now he looks at it")
	guard.stays = true
	guard.errand = ""
	m.end_turn()
	m.end_turn()
	same(guard.group.mark, "", "and doesn't wonder about the same lamp again")


func test_whoever_is_taken_at_the_lamp_leaves_it_dark() -> void:
	var m := night()
	var guard := theirs(m, 13, 5, 3)
	m.act(0, "use", lamp_of(m))
	m.soldiers[0].hex = m.level.at(0, 0)
	m.end_turn()
	guard.cold = m.turn + 2
	m.end_turn()
	yes(m.level.is_dark(lamp_of(m)), "nobody to light it")


func test_nobody_lights_a_lamp_once_he_knows() -> void:
	var m := night()
	var guard := theirs(m, 7, 5, 3)
	m.act(0, "use", lamp_of(m))
	guard.group.mark = "!"
	m.end_turn()
	yes(m.level.is_dark(lamp_of(m)), "he has something better to do")


func test_the_preview_of_a_lamp_only_tells_of_who_you_know() -> void:
	var data := {"name": "Test", "cols": 30, "rows": 14, "time": "night", "things": [{"kind": "lamp", "x": 1120, "y": 775}], "lines": [{"kind": "wall", "points": [[1040, 560], [1040, 735]]}]}
	var m := Mission.on(Level.from_data(data), 1)
	ours(m, "rifleman", 5, 5)
	var guard := theirs(m, 9, 1, 2)
	m.look_round()
	same([guard.spotted, m.preview(0, "use", lamp_of(m)).notices], [false, []], "a wall hides him, and the preview is silent")
	m.act(0, "use", lamp_of(m))
	same(guard.group.mark, "?", "he does see it")


func test_a_group_that_misses_a_lamp_is_saved() -> void:
	var m := night()
	var guard := theirs(m, 13, 5, 3)
	m.act(0, "use", lamp_of(m))
	var saved := again(m, Level.from_data({"name": "Test", "cols": 30, "rows": 14, "time": "night", "things": [{"kind": "lamp", "x": 1120, "y": 775}]}))
	same([saved.soldiers[1].group.dark, saved.level.lamps.size()], [guard.group.dark, 0], "what he knows is out")


# With an officer


## One of the reserve and the officer, both in earshot of the bell.
static func led(m: Mission, reserve_at: Array, officer_at: Array) -> Array[Squad]:
	m.alarm = Alarm.from_data({}, m.level)
	var one := theirs(m, reserve_at[0], reserve_at[1], 3)
	one.group.role = "reserve"
	return [one, m.add(Squad.THEIRS, "enemy_officer", m.level.at(officer_at[0], officer_at[1]), 3)]


func test_the_reserve_comes_to_the_bell_also_without_an_officer() -> void:
	for falls: String in ["never", "before", "after"]:
		var m := field()
		var s := ours(m, "rifleman", 11, 6)
		var pair := led(m, [24, 6], [22, 12])
		if falls == "before":
			m._hurt(pair[1], 99)
		m.act(s.id, "use", m.level.bell)
		same([pair[0].group.mark, pair[0].errand, pair[0].group.sent], ["?", "go", false], "officer falls %s: nobody sent him, he heard it" % falls)
		if falls == "never":
			same([pair[1].group.mark, pair[1].errand], ["?", "go"], "the officer comes himself")
		if falls == "after":
			m._hurt(pair[1], 99)
			same([pair[0].group.mark, pair[0].errand], ["?", "go"], "and he goes on")


func test_who_was_sent_and_then_hears_the_bell_comes_for_the_bell() -> void:
	var m := field()
	var s := ours(m, "rifleman", 11, 6)
	var pair := led(m, [24, 6], [22, 12])
	m.alarm._search(m, m.level.at(30, 6))
	yes(pair[0].group.sent, "he is on his way for the officer")
	m.act(s.id, "use", m.level.bell)
	m._hurt(pair[1], 99)
	same([pair[0].group.place, pair[0].errand], [m.level.bell, "go"], "now he wants to know himself")


func test_the_reserve_lights_a_lamp_also_without_an_officer() -> void:
	var m := night()
	var pair := led(m, [13, 5], [20, 12])
	m._hurt(pair[1], 99)
	m.act(0, "use", lamp_of(m))
	same([pair[0].group.mark, pair[0].errand], ["?", "go"], "he misses its light by himself")
	m.soldiers[0].hex = m.level.at(0, 0)
	m.end_turn()
	m.end_turn()
	yes(not m.level.is_dark(lamp_of(m)), "and lights it")
