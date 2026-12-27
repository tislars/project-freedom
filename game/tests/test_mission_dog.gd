extends TestSuite
## A handler and his dog: it smells who hides, and follows who walked (design, section 7).

const BUSHES := {"kind": "bushes", "points": [[0, 0], [4800, 0], [4800, 2300], [0, 2300]]}
const HOUSE := {"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}


## Bushes everywhere, so nobody is seen unless he is right next to someone.
static func fresh(parts: Dictionary = {"ground": [BUSHES]}) -> Mission:
	var data := {"name": "Test", "cols": 30, "rows": 16}
	data.merge(parts, true)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, c: int, r: int, type: String = "scout") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r))


static func dog(m: Mission, c: int, r: int, facing: int = 0, stops: Array = []) -> Squad:
	var s := m.add(Squad.THEIRS, "enemy_handler", m.level.at(c, r), facing)
	for stop: Array in stops:
		s.route.append(Vector2i(m.level.at(stop[0], stop[1]), stop[2] if stop.size() > 2 else -1))
	m.look_round()
	return s


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


# What it smells


func test_it_smells_three_hexes_all_round() -> void:
	var m := fresh()
	ours(m, 2, 2)
	var him := dog(m, 15, 8)
	for hex in m.level.count:
		var near := m.level.distance(hex, him.hex)
		same(hex in m.nose(him.id), near in [1, 2, 3], "%d hexes away" % near)


func test_only_walls_stop_it() -> void:
	var m := fresh({"houses": [HOUSE], "lines": [{"kind": "hedge", "points": [[1500, 1200], [2600, 1200]]}]})
	ours(m, 2, 2)
	var him := dog(m, 12, 7)
	yes(m.level.at(12, 9) in m.nose(him.id), "through the hedge")
	yes(m.level.at(12, 5) not in m.nose(him.id) and m.level.distance(m.level.at(12, 5), him.hex) == 2, "not into the house")


func test_you_always_hear_where_it_is() -> void:
	var m := fresh({"houses": [HOUSE]})
	ours(m, 12, 5)
	var him := dog(m, 2, 12, 0, [[2, 12], [8, 12]])
	yes(him.spotted and not m.sees(m.soldiers[0].hex, him.hex, false), "out of sight and known")
	m.end_turn()
	same([him.spotted, him.hex], [true, m.level.at(8, 12)], "also when it walks")


func test_an_ordinary_guard_smells_nothing() -> void:
	var m := fresh()
	ours(m, 10, 8)
	var him := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 8))
	m.look_round()
	m.end_turn()
	same([him.group.mark, m.nose(him.id).size()], ["", 0], "he looks the other way")


# When it finds you


func test_who_comes_too_near_is_smelled_and_stays_hidden() -> void:
	var m := fresh()
	var s := ours(m, 9, 8)
	var him := dog(m, 15, 8)
	var plan := m.preview(s.id, "move", m.level.at(12, 8))
	same([Array(plan.smelled_by), plan.hidden, plan.hears], [[him.id], 1, []], "the first tap tells")
	var events := m.move(s.id, m.level.at(12, 8))
	same(kinds(events), ["move", "smelled", "mark", "turn"], "and so it goes")
	same([him.group.mark, him.group.place, him.group.saw, him.facing, m.is_hidden(s.id)], ["?", s.hex, false, 3, true], "he looks that way, but sees nobody")
	same(Array(m.preview(m.add(Squad.OURS, "scout", m.level.at(9, 12)).id, "move", m.level.at(11, 10)).smelled_by), [], "4 hexes away")


func test_a_patrol_that_comes_by_stops_at_who_lies_still() -> void:
	var m := fresh()
	var s := ours(m, 12, 5)
	var him := dog(m, 4, 8, 0, [[4, 8], [14, 8]])
	same([Array(m.risks(s.id).smells), Array(m.risks(s.id).later)], [[him.id], []], "you are told: nobody sees him, the dog smells him")
	yes(m.ahead() != "", "so turns don't run by themselves")
	var events := m.end_turn()
	yes("smelled" in kinds(events), "it did")
	same([him.group.mark, m.level.distance(him.hex, s.hex), m.is_hidden(s.id)], ["?", 3, true], "he stops where it smells him")


func test_you_can_get_away_from_it() -> void:
	var m := fresh()
	var s := ours(m, 12, 5)
	var him := dog(m, 4, 8, 0, [[4, 8], [14, 8]])
	m.end_turn()
	same(m.move(s.id, m.level.at(16, 1)).size(), 1, "he sneaks off, and nothing happens on the way")
	same([Array(m.risks(s.id).smells), him.group.mark], [[], "?"], "far enough")
	m.end_turn()
	same([him.group.mark, him.hex, him.errand], ["?", m.level.at(12, 5), "back"], "he looks where he lay")
	m.end_turn()
	same(him.group.mark, "", "and gives up")


func test_who_stays_is_found() -> void:
	var m := fresh()
	var s := ours(m, 12, 5)
	var him := dog(m, 4, 8, 0, [[4, 8], [14, 8]])
	m.end_turn()
	same(Array(m.risks(s.id).smells), [him.id], "you are told again")
	m.end_turn()
	same(him.group.mark, "!", "the second time he knows")


# The trail


func test_a_walk_leaves_a_trail_and_a_sneak_does_not() -> void:
	for far: int in [5, 9]:
		var m := fresh()
		var s := ours(m, 2, 6)
		var him := dog(m, 20, 6, 3, [[20, 6, 3], [11, 6, 3], [11, 6, 3]])
		var to := m.level.at(2 + far, 6)
		var plan := m.preview(s.id, "move", to)
		same(plan.pace, "sneak" if far == 5 else "walk", "as meant")
		m.move(s.id, to)
		m.soldiers[0].hex = m.level.at(2, 14)  # As if he were far away by now.
		same(m.trail_marks().size(), 0 if far == 5 else 1, "%d hexes" % far)
		var events := m.end_turn()
		same([him.group.mark, "trail" in kinds(events)], ["", false] if far == 5 else ["?", true], "what the dog makes of it")
		same(him.group.place, -1 if far == 5 else to, "it leads to where he stopped")
		same(m.trail_marks().size(), 0, "then it is gone")


func test_the_preview_tells_that_it_will_find_the_trail() -> void:
	var m := fresh()
	var s := ours(m, 3, 8)
	var him := dog(m, 16, 8, 3, [[16, 8, 3], [7, 8, 0]])
	var plan := m.preview(s.id, "move", m.level.at(8, 1))
	same(plan.pace, "walk", "as meant")
	same([Array(m.risks(s.id, plan).smells), Array(m.risks(s.id, plan).trail)], [[], [him.id]], "not him, but where he went")
	m.move(s.id, m.level.at(8, 1))
	same(Array(m.risks(s.id).trail), [him.id], "also after it")
	yes(m.ahead() != "", "so turns don't run by themselves")


func test_no_trail_without_a_dog_you_know() -> void:
	var m := fresh()
	var s := ours(m, 2, 6)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(25, 6))
	m.move(s.id, m.level.at(12, 6))
	same(m.trails.size(), 0, "nobody asks for it")


# What helps


func test_a_stone_holds_its_attention_for_a_turn() -> void:
	var m := fresh()
	var thrower := ours(m, 10, 4, "rifleman")
	var s := ours(m, 11, 8)
	var him := dog(m, 16, 8)
	m.act(thrower.id, "distract", m.level.at(17, 5))
	same([him.group.mark, m.nose(him.id).size()], ["?", 0], "it smells nothing else")
	m.move(s.id, m.level.at(15, 8))
	same(m.is_hidden(s.id), true, "so he can come up behind them")
	same(m.preview(s.id, "takedown", him.id).problem, "", "and take him")
	m.end_turn()
	yes(m.nose(him.id).size() > 0, "a turn later it is itself again")


func test_without_a_stone_nobody_comes_up_behind_them() -> void:
	var m := fresh()
	var s := ours(m, 11, 8)
	var him := dog(m, 16, 8)
	same(m.preview(s.id, "takedown", him.id, m.level.at(15, 8)).problem, "Not hidden", "the dog turns them round, and you are told")
	same(m.within_reach(s.id, "takedown"), {}, "and it isn't offered")


func test_who_is_out_has_no_dog() -> void:
	var m := fresh()
	ours(m, 2, 2)
	var him := dog(m, 16, 8)
	him.cold = 3
	same(m.nose(him.id).size(), 0, "out cold")
	him.cold = 0
	him.strength = 0
	same(m.nose(him.id).size(), 0, "out")


# Saving, and who may know


func test_it_is_saved() -> void:
	var m := fresh()
	var s := ours(m, 2, 6)
	var him := dog(m, 25, 6)
	him.lured = 7
	m.move(s.id, m.level.at(12, 6))
	var again := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same([again.trails, again.soldiers[him.id].lured], [m.trails, 7], "the trail and the stone")
	same(again.to_dict(), m.to_dict(), "and all the rest")
	var old := m.to_dict()
	old.erase("trails")
	for d: Dictionary in old.soldiers:
		d.erase("lured")
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(old)), m.level).trails.size(), 0, "an older save has none")


## In the alarm it finds who hides near where they look.
func test_who_knows_already_gets_news() -> void:
	var m := fresh()
	var s := ours(m, 9, 8)
	var him := dog(m, 15, 8)
	him.group.mark = "!"
	m.move(s.id, m.level.at(12, 8))
	same([him.group.news, him.group.place, him.group.knows.size()], [true, s.hex, 0], "where, not who")


func test_a_climb_ends_somewhere_too() -> void:
	var m := fresh({"lines": [{"kind": "hedge", "points": [[0, 1182], [2600, 1182]]}]})
	var s := ours(m, 12, 9, "rifleman")
	s.learn("climb")
	var him := dog(m, 12, 5)
	m._noticed.clear()
	var over := m.level.at(12, 7)
	s.hex = m.level.at(12, 8)
	if m.level.distance(s.hex, over) == 1 and not m.level.is_next(s.hex, over):
		same(Array(m.preview(s.id, "climb", over).smelled_by), [him.id], "you are told")
		m.act(s.id, "climb", over)
		same(him.group.mark, "?", "and it smells him")
	else:
		yes(false, "the hedge isn't in between")


## So the screen can draw it before it is too late, and gives nothing away: only from the ghost of a dog you know.
func test_you_see_where_it_will_smell() -> void:
	var m := fresh()
	ours(m, 2, 6)
	var him := dog(m, 16, 8, 3, [[16, 8], [12, 8]])
	var ghost: Dictionary = m.ghosts().filter(func(one: Dictionary) -> bool: return one.id == him.id)[0]
	var next := m.nose_next(him.id)
	yes(ghost.path.size() > 1, "it goes somewhere")
	yes(m.level.at(9, 8) in next and m.level.at(9, 8) not in m.nose(him.id), "three hexes before the place where it goes")
	yes(m.level.at(8, 8) not in next, "and no further")
	him.lured = m.turn
	same(m.nose_next(him.id).size(), 0, "not while it minds a stone")
	same(m.nose_next(m.soldiers[0].id).size(), 0, "yours have no nose")
