extends TestSuite
## A load that someone lets fall: logs that roll, and bricks that drop from a hoist (design, section 6).

const Village := preload("res://tests/test_mission_use.gd")
const LOGS := {"kind": "logs", "x": 1200, "y": 914, "hits": [[8, 6], [9, 6], [10, 6], [11, 6]]}  # At (7,6): they roll east.
const HOIST := {"kind": "hoist", "x": 1200, "y": 914, "hits": [[10, 6]]}


static func field(thing: Dictionary = LOGS, more: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 40, "rows": 14, "things": [thing]}
	data.merge(more)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return Village.ours(m, type, c, r, called)


static func theirs(m: Mission, c: int, r: int, facing: int = 0) -> Squad:
	return Village.theirs(m, c, r, facing)


static func hexes(m: Mission, list: Array) -> PackedInt32Array:
	return PackedInt32Array(list.map(func(v: Array) -> int: return m.level.at(v[0], v[1])))


# Who, and how often


func test_anyone_beside_it_lets_it_go_and_only_once() -> void:
	for type: String in ["rifleman", "gunner", "scout", "engineer"]:
		var m := field()
		var pile := m.level.at(7, 6)
		var s := ours(m, type, 5, 6)
		yes(not m.level.can_stand(pile) and not Village.has(m, s, "use"), "%s: not from further away" % type)
		s.hex = m.level.at(6, 6)
		same([m.places(s.id, "use"), Use.what(m, pile)], [PackedInt32Array([pile]), "logs"], "the pile is what he uses")
		same(m.preview(s.id, "use", pile).hexes, hexes(m, LOGS.hits), "and where it goes is shown")
		m.act(s.id, "use", pile)
		same([Use.things(m), m.preview(s.id, "use", pile).problem != ""], [PackedInt32Array(), true], "spent")
		yes(not m.level.can_stand(pile) and m.level.can_stand(m.level.at(11, 6)), "nothing new stands in the way, and nothing is opened")


## They come to the place, so he may still get away from it, as at the bell. Not when he had moved.
func test_who_let_it_go_may_still_leave() -> void:
	for first: bool in [false, true]:
		var m := field()
		var s := ours(m, "scout", 5, 6)
		if first:
			m.move(s.id, m.level.at(6, 6))
		else:
			s.hex = m.level.at(6, 6)
		m.act(s.id, "use", m.level.at(7, 6))
		same(m.reach(s.id).hexes.is_empty(), first, "moved before: %s" % first)
		if not first:
			m.move(s.id, m.level.at(4, 6))
			same([s.hex, m.reach(s.id).hexes.is_empty()], [m.level.at(4, 6), true], "once")


func test_a_wall_keeps_him_from_it() -> void:
	var m := field(LOGS, {"lines": [{"kind": "low_wall", "points": [[1120, 800], [1120, 1020]]}]})
	var s := ours(m, "rifleman", 6, 6)
	yes(not Village.has(m, s, "use"), "not through a wall")


# What it does


func test_it_takes_everyone_on_its_hexes_yours_too() -> void:
	var m := field()
	var s := ours(m, "rifleman", 6, 6)
	var friend := ours(m, "gunner", 8, 6)
	var last := theirs(m, 11, 6)
	var beside := theirs(m, 12, 6)
	m.look_round()
	var plan := m.preview(s.id, "use", m.level.at(7, 6))
	same(plan.hits.map(func(hit: Dictionary) -> Array: return [hit.id, hit.min, hit.max, hit.pins]), [[friend.id, 6, 6, 0], [last.id, 6, 6, 0]], "who it hits, and how hard")
	m.act(s.id, "use", m.level.at(7, 6))
	same([last.strength, friend.strength, beside.strength], [0, 4, 6], "six for each on its hexes, and nothing beside them")


func test_who_lets_the_bricks_fall_can_be_under_them() -> void:
	var m := field({"kind": "hoist", "x": 1200, "y": 914, "hits": [[8, 6]]})
	var s := ours(m, "rifleman", 6, 6)
	same(m.preview(s.id, "use", m.level.at(7, 6), m.level.at(6, 6)).hits, [], "not from here")
	var there := m.preview(s.id, "use", m.level.at(7, 6), m.level.at(8, 6))
	same([there.problem, there.hits.size()], ["", 1], "but from there he is")


func test_a_tank_does_not_feel_it() -> void:
	var m := field()
	var s := ours(m, "rifleman", 6, 6)
	var tank := m.add(Squad.THEIRS, "enemy_tank", m.level.at(10, 6), 0)
	m.look_round()
	same(m.preview(s.id, "use", m.level.at(7, 6)).hits, [], "nor does the first tap say so")
	m.act(s.id, "use", m.level.at(7, 6))
	same(tank.strength, 3, "whole")


func test_the_first_tap_only_tells_of_who_you_know() -> void:
	var wall := {"lines": [{"kind": "wall", "points": [[1600, 0], [1600, 1900]]}]}
	var m := field({"kind": "hoist", "x": 1200, "y": 914, "hits": [[10, 6]]}, wall)
	var s := ours(m, "rifleman", 6, 6)
	var man := theirs(m, 10, 6)
	theirs(m, 14, 6, 3)
	m.look_round()
	var plan := m.preview(s.id, "use", m.level.at(7, 6))
	same([plan.hits, plan.hears, plan.notices], [[], [], []], "you have seen nobody there")
	m.act(s.id, "use", m.level.at(7, 6))
	same(man.strength, 0, "but he was")


# An accident


func test_it_gives_nobody_away_and_they_only_wonder() -> void:
	var m := field(HOIST)
	var s := ours(m, "rifleman", 6, 6)
	var man := theirs(m, 10, 6)
	var sees := theirs(m, 14, 6, 3)
	var hears := theirs(m, 15, 9, 0)
	var far := theirs(m, 18, 6, 0)
	sees.group.mark = ""
	m.look_round()
	var plan := m.preview(s.id, "use", m.level.at(7, 6))
	same([plan.noise.map(func(one: Dictionary) -> Array: return [one.level, one.at]), plan.hears, plan.notices], [[[2, m.level.at(10, 6)]], [sees.id, hears.id], [sees.id]], "the first tap says who hears it and who sees it")
	var was := s.exposed
	m.act(s.id, "use", m.level.at(7, 6))
	same([man.is_out(), sees.group.mark, hears.group.mark, far.group.mark], [true, "?", "?", ""], "who sees him fall wonders too, and doesn't know")
	same([sees.group.place, hears.group.place], [m.level.at(10, 6), m.level.at(10, 6)], "they look where it fell, not where he stands")
	same([s.exposed, s.attacked, s.gave_away, s.is_marked()], [was, false, -1, false], "it was no attack")


func test_who_only_sees_it_wonders() -> void:
	var m := field({"kind": "logs", "x": 1200, "y": 914, "hits": [[8, 6]]})
	var s := ours(m, "rifleman", 6, 6)
	var far := theirs(m, 16, 6, 3)
	m.look_round()
	yes(Senses.sight(m, m.level.at(8, 6)) >= 8, "he can see that far")
	var plan := m.preview(s.id, "use", m.level.at(7, 6))
	same([plan.hears, plan.notices], [[], [far.id]], "too far to hear")
	m.act(s.id, "use", m.level.at(7, 6))
	same(far.group.mark, "?", "but he saw it roll")


func test_who_saw_you_anyway_still_did() -> void:
	var m := field(HOIST)
	var s := ours(m, "rifleman", 8, 6)
	var sees := theirs(m, 11, 6, 3)
	m.look_round()
	Notice.sense(m, sees)
	same([s.exposed, sees.group.mark], [true, "!"], "in the open, right before him")
	m.act(s.id, "use", m.level.at(7, 6))
	same([s.exposed, sees.group.mark], [true, "!"], "and that stays so")


func test_his_body_is_found_but_makes_nobody_the_wiser() -> void:
	for crushed: bool in [true, false]:
		var m := field(HOIST)
		m.alarm = Alarm.from_data({}, m.level)
		var man := theirs(m, 10, 6)
		var finder := theirs(m, 14, 6, 3)
		man.strength = 0
		man.crushed = crushed
		finder.group.mark = "?"
		finder.group.noticed = 1
		m.turn = 2
		Notice.sense(m, finder)
		same([finder.group.body, finder.group.mark], [man.group.name, "?" if crushed else "!"], "crushed %s: he tells of the body either way" % crushed)
		m.alarm.begin(m)
		yes(man.group.counted and m.alarm.signs == 1, "and it is one sign")


func test_it_hurts_in_an_open_fight_too() -> void:
	var m := field()
	m.is_open = true
	var s := ours(m, "rifleman", 6, 6)
	var man := theirs(m, 10, 6)
	same(Use.things(m), hexes(m, [[7, 6]]), "a bell would be no use any more, this is")
	m.act(s.id, "use", m.level.at(7, 6))
	same(man.strength, 0, "out")


func test_it_is_saved() -> void:
	var m := field()
	var s := ours(m, "rifleman", 6, 6)
	var man := theirs(m, 10, 6)
	var before := Village.again(m, m.level)
	same(Use.things(before), hexes(m, [[7, 6]]), "still there")
	m.act(s.id, "use", m.level.at(7, 6))
	var after := Village.again(m, field().level)
	same([Use.things(after), after.soldiers[man.id].crushed], [PackedInt32Array(), true], "spent, and why he lies there")


# The levels


func test_mistakes_with_a_load_are_found() -> void:
	var ring := {"lines": [{"kind": "wire", "points": [[1000, 750], [1400, 750], [1400, 1080], [1000, 1080], [1000, 750]]}]}
	for want: Array in [["", LOGS, {}], ["", HOIST, {}], ["nobody can get at the hoist at (7,6)", HOIST, ring], ["come down where nobody can stand", {"kind": "logs", "x": 1200, "y": 914}, {}],
			["come down where nobody can stand", HOIST, {"houses": [{"id": "shed", "x": 1440, "y": 706, "w": 480, "d": 420}]}], ["don't roll", {"kind": "logs", "x": 1200, "y": 914, "hits": [[9, 6]]}, {}],
			["don't roll", LOGS, {"lines": [{"kind": "low_wall", "points": [[1600, 800], [1600, 1020]]}]}]]:
		var found := "; ".join(field(want[1], want[2]).level.problems())
		yes(found == "" if want[0] == "" else want[0] in found, "%s: %s" % [want[0], found])


## Nobody waits at a place where nobody comes: in each set of routes an enemy stands on its hexes at least twice in your first ten turns, when nothing disturbs them. And not in most of them, or there is nothing to wait for.
func test_somebody_comes_by_each_of_them() -> void:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at("res://data/missions/"):
		if file.begins_with("test_") or Level.named(Setup.read(file.get_basename()).level).loads.is_empty():
			continue
		found.append(file.get_basename())
		for set_ in Setup.sets(file.get_basename()):
			var m := Mission.start(file.get_basename(), 1, {"set": set_})
			var turns := {}
			for turn in range(1, 11):
				for hex: int in m.level.loads:
					if m._enemies().any(func(s: Squad) -> bool: return s.hex in m.level.loads[hex].hits and not s.type.is_tank):
						turns[hex] = turns.get(hex, []) + [turn]
				m.end_turn()
			for hex: int in m.level.loads:
				var when: Array = turns.get(hex, [])
				yes(when.size() >= 2 and when.size() <= 8, "%s, set %d, the %s: turns %s" % [file, set_, m.level.loads[hex].kind, when])
	same(found, PackedStringArray(["keldrow", "orrin"]), "where there is one")
