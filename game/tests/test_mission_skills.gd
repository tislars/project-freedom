extends TestSuite
## What a veteran learnt (design, section 9). Each is something new to do.


## Someone with a skill at (5,5), Harker next to him, and an enemy at (12,5) who looks away.
static func fresh(type: String, skill: String, parts: Dictionary = {}, facing: int = 0) -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 14}
	data.merge(parts)
	var m := Mission.from_data({"name": "Test", "alarm": {}, "soldiers": [{"name": "Vet", "type": type, "hex": [5, 5], "facing": 0, "skill": skill}, {"name": "Harker", "type": "rifleman", "hex": [4, 5], "facing": 0}],
			"enemies": [{"type": "enemy_rifleman", "hex": [12, 5], "facing": facing}]}, 1, Level.from_data(data))
	return m


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


static func bar(m: Mission, id: int) -> Array:
	return m.actions(id).map(func(a: Dictionary) -> String: return a.action)


func goes_through_json(m: Mission) -> void:
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "the same after JSON")


func test_each_type_has_two_and_only_who_learnt_it_can_do_it() -> void:
	for type: String in ["scout", "rifleman", "gunner", "engineer"]:
		var two := Skills.of_type(type)
		same(two.size(), 2, type)
		for d in two:
			yes(d.id in Skills.ALL and SquadType.data.actions.has(d.id) and d.text != "", d.id)
			var m := fresh(type, d.id)
			yes(d.id in bar(m, 0) and d.id not in bar(m, 1), "%s is in the bar of who learnt it" % d.id)
			same(m.preview(1, d.id, m.soldiers[0].hex).problem, "Can't do", "and nobody else has it")
			goes_through_json(m)


func test_knife() -> void:
	var m := fresh("scout", "knife")
	same(m.preview(0, "knife", 2).problem, "Too far", "7 hexes")
	m.soldiers[0].hex = m.level.at(8, 5)
	var shown := m.preview(0, "knife", 2)
	same([shown.problem, shown.chance, shown.min, shown.if_unseen, shown.noise], ["", 100, 6, 1, []], "sure and silent")
	same(kinds(m.act(0, "knife", 2)).slice(0, 3), ["knife", "hurt", "out"], "he falls")
	yes(not m.soldiers[0].exposed, "and nobody knows")
	m.end_turn()
	same(m.preview(0, "knife", 2).problem, "None left", "once per mission")
	m = fresh("scout", "knife", {}, 3)
	m.soldiers[0].hex = m.level.at(8, 5)
	same(m.preview(0, "knife", 2).problem, "Not hidden", "never in his red")


func test_who_is_pulled_in_lies_with_the_scout() -> void:
	for action: String in ["takedown", "pull"]:
		var m := fresh("scout", "pull")
		m.soldiers[0].hex = m.level.at(11, 5)
		var to := m.level.at(11 if action == "pull" else 12, 5)
		var shown := m.preview(0, action, 2)
		same([shown.problem, shown.chance, shown.min, shown.get("lies", -1)], ["", 100, 6, to if action == "pull" else -1], action + ": the preview says where he will lie")
		same(shown.noise.map(func(n: Dictionary) -> int: return n.level), [1] if action == "pull" else [], "only the pull is heard")
		same(shown.hears, [], "and not by him")
		var events := m.act(0, action, 2)
		same(kinds(events).slice(0, 3), [action, "hurt", "out"], "he falls")
		same([m.soldiers[2].hex, "dragged" in kinds(events), m.soldiers[0].exposed], [to, action == "pull", false], "and lies there")
		goes_through_json(m)


## Corin is in a house at (6,5) and a guard stands right outside, at (5,5), with his back to him.
static func inside(opening: String) -> Mission:
	var house := {"id": "house", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}
	house[opening] = house.get(opening, []) + [{"side": "w", "at": 208}]
	var m := fresh("scout", "pull", {"houses": [house]}, 3)
	m.soldiers[0].hex = m.level.at(6, 5)
	m.soldiers[1].hex = m.level.at(23, 0)
	m.soldiers[2].hex = m.level.at(5, 5)
	return m


func test_a_body_is_found_where_it_lies() -> void:
	for action: String in ["takedown", "pull"]:
		var m := inside("doors")
		m.look_round()
		yes(not m.act(0, action, 2).is_empty(), action)
		var other := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(5, 11), 4)  # He sees where the guard stood, and not into the house.
		m.end_turn()
		same(other.group.mark, "?" if action == "takedown" else "", action + ": found only when he lies where he stood")


func test_a_friend_who_looks_sees_him_go() -> void:
	var m := inside("windows")
	var other := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(5, 11), 4)
	var away := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(7, 11), 1)
	m.look_round()
	same(Array(m.preview(0, "pull", 2).seen_by), [other.id], "the preview warns")
	m.act(0, "pull", 2)
	same([other.group.mark, away.group.mark, m.soldiers[2].hex], ["!", "", m.level.at(6, 5)], "and he knows, the other doesn't")


func test_pulled_through_a_window() -> void:
	for kind: String in ["windows", "doors", "locked", "wall"]:
		var side := {"side": "w", "at": 208}
		var house := {"id": "house", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}
		if kind == "windows":
			house.windows = [side]
		elif kind == "doors":
			house.doors.append(side)
		elif kind == "locked":
			house.doors.append({"side": "w", "at": 208, "locked": true})
		var m := fresh("scout", "pull", {"houses": [house]})
		m.soldiers[2].hex = m.level.at(6, 5)
		m.look_round()
		if kind not in ["windows", "doors"]:
			same(m.preview(0, "pull", 2).problem, "No target" if not m.soldiers[2].spotted else "Not near", kind)
			continue
		same([m.preview(0, "takedown", 2).problem, m.preview(0, "pull", 2).problem], ["Not near" if kind == "windows" else "", ""], kind)
		m.act(0, "pull", 2)
		same([m.soldiers[2].is_out(), m.soldiers[2].hex, m.level.house[m.soldiers[2].hex]], [true, m.level.at(5, 5), -1], "he lies outside")


func test_he_goes_to_the_window_first() -> void:
	var m := fresh("scout", "pull", {"houses": [{"id": "house", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}], "windows": [{"side": "w", "at": 208}]}]})
	m.soldiers[2].hex = m.level.at(6, 5)
	m.soldiers[1].hex = m.level.at(0, 0)
	m.look_round()
	m.soldiers[0].hex = m.level.at(3, 5)
	same([m.within_reach(0, "pull"), m.within_reach(0, "takedown").has(2)], [{2: m.level.at(5, 5)}, false], "under the window, where a takedown can't")
	same(m.preview(0, "pull", 2, m.level.at(5, 5)).lies, m.level.at(5, 5), "and there he will lie")


func test_who_hid_bodies_pulls_them_in_now() -> void:
	same(Soldier.from_dict({"name": "Corin", "type": "scout", "skill": "stow", "missions": 3, "wounded": false}).skill, "pull", "an old save has the new skill")
	var c := Campaign.fresh(5)
	c.begin(c.briefing().proposed)
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	d.team[0].skill = "stow"
	d.mission.version = 5  # Halfway a mission by the old rules.
	d.mission.soldiers[0].skill = "stow"
	d.mission.soldiers[-1].stowed = true
	yes(Campaign.fits(d), "it can still be read")
	var back := Campaign.from_dict(d)
	same([back.mission, back.roster()[0].skill], [null, "pull"], "the mission begins again from its briefing, and he has the new skill")
	back.begin(back.briefing().proposed)
	yes(back.mission.soldiers[0].can("pull"), "and can use it")


func test_climb() -> void:
	for kind: String in ["low_wall", "hedge", "fence", "sandbags", "wire", "wall"]:
		var m := fresh("rifleman", "climb", {"lines": [{"kind": kind, "points": [[1000, 0], [1000, 1967]]}]})
		var to := m.level.at(6, 5)
		same(m.preview(0, "climb", to).problem, "" if kind in Skills.LOW else "Nothing there", kind)
		if kind not in Skills.LOW:
			continue
		var events := m.act(0, "climb", to)
		same([kinds(events), m.soldiers[0].hex], [["climb", "move", "noise"], to], "on the other side")
		same([events[2].level, m.reach(0).hexes.size()], [1, 0], "heard like a walk, and his turn is over")
	var seen := fresh("rifleman", "climb", {"lines": [{"kind": "hedge", "points": [[1000, 0], [1000, 1967]]}]}, 3)
	seen.soldiers[2].hex = seen.level.at(9, 5)
	seen.look_round()
	var shown := seen.preview(0, "climb", seen.level.at(6, 5))
	same([shown.eyes.size(), shown.hidden], [1, 0], "the preview looks at where he ends up")
	yes("exposed" in kinds(seen.act(0, "climb", seen.level.at(6, 5))), "and so it goes")


func test_climb_through_a_window() -> void:
	var m := fresh("rifleman", "climb", {"houses": [{"id": "house", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}], "windows": [{"side": "w", "at": 208}]}]})
	yes(not m.level.is_next(m.soldiers[0].hex, m.level.at(6, 5)), "nobody walks through it")
	m.act(0, "climb", m.level.at(6, 5))
	same(m.level.house[m.soldiers[0].hex], 0, "he is in the house")


func test_tripwire() -> void:
	var m := fresh("rifleman", "trap")
	var guard := m.soldiers[2]
	var at := m.level.at(6, 5)
	var events := m.act(0, "trap", at)
	same([events[0].kind, events[0].left, m.soldiers[0].uses.grenades], ["trap", 1, 1], "it takes a grenade")
	goes_through_json(m)
	m.soldiers[1].hex = m.level.at(0, 0)
	m.soldiers[0].hex = m.level.at(0, 13)
	guard.route = [Vector2i(m.level.at(12, 5), -1), Vector2i(m.level.at(3, 5), -1)] as Array[Vector2i]
	events = m.end_turn()
	same([guard.hex, guard.strength, m.traps.size()], [at, 3, 0], "it goes off under him, and he stops")
	yes("trap_fires" in kinds(events) and "noise" in kinds(events), "loud")
	yes(guard.group.mark == "!" and guard.group.knows.is_empty(), "he knows of someone, not who")


func test_a_tripwire_tells_nothing_of_who_you_dont_see() -> void:
	var m := fresh("rifleman", "trap", {"lines": [{"kind": "wall", "points": [[1320, 0], [1320, 1967]]}]})
	var guard := m.soldiers[2]
	m.traps.append({"hex": m.level.at(11, 5), "id": 0})
	guard.route = [Vector2i(m.level.at(12, 5), -1), Vector2i(m.level.at(9, 5), -1)] as Array[Vector2i]
	yes(not guard.spotted, "behind a wall")
	var events := m.end_turn()
	same(guard.strength, 3, "it went off")
	yes(events.all(func(e: Dictionary) -> bool: return e.get("id", -1) != guard.id and e.get("target", -1) != guard.id), "you hear it, and that is all")


func test_yours_dont_step_on_their_own_tripwire() -> void:
	var m := fresh("rifleman", "trap")
	m.act(0, "trap", m.level.at(6, 5))
	m.move(1, m.level.at(6, 5))
	same([m.soldiers[1].strength, m.traps.size()], [10, 1], "they know where it is")


func test_cut_down() -> void:
	for kind: String in ["hedge", "wire", "low_wall"]:
		var m := fresh("gunner", "cut_down", {"lines": [{"kind": kind, "points": [[2000, 0], [2000, 1967]]}]})
		var at := m.level.at(12, 5)
		same(m.preview(0, "cut_down", at).problem, "" if kind != "low_wall" else "Nothing there", kind)
		if kind == "low_wall":
			continue
		same(m.level.cover(at, m.soldiers[0].hex).cover, "light" if kind == "hedge" else "", "what he had")
		yes(at in m.places(0, "cut_down"), "a place for it")
		yes(kinds(m.act(0, "cut_down", at)).slice(0, 1) == ["exposed"] or "opened" in kinds(m._events), "a hole")
		same([m.level.cover(at, m.soldiers[0].hex).cover, m.level.is_next(m.level.at(11, 5), at)], ["", true], "no cover, and a way through")
		same(m.soldiers[2].group.mark, "!", "everyone heard it")
		yes(m.soldiers[0].exposed, "and it gives him away")
		goes_through_json(m)


func test_go() -> void:
	var m := fresh("gunner", "go")
	same(m.preview(0, "go", 1).problem, "No need", "he can still move himself")
	m.move(1, m.level.at(4, 10))
	same(m.reach(1).hexes.size(), 0, "he has moved")
	same(kinds(m.act(0, "go", 1)), ["go"], "cover him")
	same([m.reach(1).has(m.level.at(4, 0)), m.reach(1).pace(m.level.at(4, 5))], [true, "sneak"], "as far as before, and as quiet")
	goes_through_json(m)
	m.move(1, m.level.at(4, 5))
	same([m.reach(1).hexes.size(), m.soldiers[1].hex], [0, m.level.at(4, 5)], "but only once more")
	same(m.preview(1, "shoot", 2).problem in ["", "Too far"], true, "his action is still his")
	m.end_turn()
	m.act(1, "distract", m.level.at(8, 5))
	same(m.preview(0, "go", 1).problem, "Has acted", "not after his action")


func test_go_doesnt_make_a_gun_stand_still() -> void:
	var m := fresh("gunner", "go")
	var other := m.add(Squad.OURS, "gunner", m.level.at(4, 6))
	m.look_round()
	m.move(other.id, m.level.at(4, 7))
	m.act(0, "go", other.id)
	same(m.preview(other.id, "suppress", 2).problem, "Has moved", "it has moved all the same")


func test_time_fuse() -> void:
	var m := fresh("engineer", "fuse")
	var guard := m.soldiers[2]
	m.soldiers[0].hex = m.level.at(11, 6)
	guard.hex = m.level.at(12, 5)
	var at := m.level.at(12, 6)
	same(m.act(0, "fuse", at)[0].left, 1, "it takes a charge")
	same(m.places(0, "set_off").size(), 0, "nobody can hurry it")
	m.soldiers[0].hex = m.level.at(3, 8)
	goes_through_json(m)
	yes("blast" not in kinds(m.end_turn()), "not yet")
	var events := m.end_turn()
	yes("blast" in kinds(events) and guard.is_out(), "it goes off by itself")
	same([m.charges.size(), m.soldiers[0].exposed, m.turn], [0, false, 3], "and gives nobody away")


func test_patch_up() -> void:
	var m := fresh("engineer", "patch")
	same(m.preview(0, "patch", 1).problem, "Not hurt", "nothing to do")
	m.soldiers[1].strength = 5
	same(m.act(0, "patch", 1)[0].strength, 8, "3 more")
	m.end_turn()
	same(m.act(0, "patch", 1)[0].strength, 10, "never more than he has")
	m.end_turn()
	m.soldiers[1].strength = 5
	same(m.preview(0, "patch", 1).problem, "None left", "twice per mission")
