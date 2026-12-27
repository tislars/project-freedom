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
	var near := theirs(m, 25, 6, 0)
	var far := theirs(m, 26, 6, 0)
	var old := theirs(m, 1, 6, 3)
	old.stays = true
	var knows := theirs(m, 20, 10, 0)
	knows.group.mark = "!"
	m.look_round()
	var shown := m.preview(s.id, "use", m.level.bell)
	same([shown.problem, shown.noise[0].reach, shown.noise[0].at], ["", 14, m.level.bell], "the first tap says how far")
	var events := m.act(s.id, "use", m.level.bell)
	same(kinds(events).slice(0, 1), ["bell"], str(kinds(events)))
	same([near.group.mark, near.facing, near.errand], ["?", 3, "go"], "14 hexes away, through the wall: he turns and comes")
	same([far.group.mark, far.facing], ["", 0], "15 is too far")
	same([old.group.mark, old.facing, old.errand], ["?", 0, ""], "an old hand only turns")
	same([knows.group.mark, m.level.in_front(knows.hex, knows.facing, m.level.bell)], ["!", true], "who knows turns, and still knows")
	yes(not s.exposed, "it doesn't give him away")
	m.end_turn()
	yes(m.level.distance(near.hex, m.level.bell) < 14 and old.hex == m.level.at(1, 6), "one comes, the other stays")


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
