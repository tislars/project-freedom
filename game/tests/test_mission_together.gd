extends TestSuite
## Two of yours strike in the same moment, so neither of the two enemies sees the other fall (design, section 6).

const HARKER := {"id": 1, "action": "knock_out", "target": 3}


## Two guards who face each other, at (12,5) and (20,5): as far as they see, so not yours behind them. Corin is behind the one and Harker behind the other. `groups`: the names of their groups.
static func fresh(groups: Array = ["", ""]) -> Mission:
	var m := Mission.on(Level.from_data({"name": "Test", "cols": 30, "rows": 14}), 1)
	m.add(Squad.OURS, "scout", m.level.at(11, 5), 0, "Corin")
	m.add(Squad.OURS, "rifleman", m.level.at(21, 5), 3, "Harker")
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 5), 0, "", groups[0])
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(20, 5), 3, "", groups[1])
	m.look_round()
	return m


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


static func marks(m: Mission) -> Array:
	return m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS).map(func(s: Squad) -> String: return s.group.mark)


static func again(m: Mission) -> Mission:
	return Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)


func test_one_by_one_the_other_sees_it() -> void:
	var m := fresh()
	same(Array(m.preview(0, "takedown", 2).seen_by), [3], "the preview says so")
	m.act(0, "takedown", 2)
	same(marks(m), ["", "!"], "and he knows")


func test_together_nobody_does() -> void:
	var m := fresh()
	same(m.pairs(0, "takedown", 2), [HARKER], "Harker can strike the other")
	var before := JSON.stringify(m.to_dict())
	var shown := m.preview_together(0, "takedown", 2, HARKER)
	same([shown.problem, Array(shown.seen_by), shown.first.chance, shown.second.chance], ["", [], 100, 100], "sure, and nobody sees it")
	same(JSON.stringify(m.to_dict()), before, "a preview changes nothing")
	var events := m.act_together(0, "takedown", 2, HARKER)
	same(events[0], {"kind": "together", "ids": [0, 1], "targets": [2, 3]}, "it is told first")
	same(kinds(events), ["together", "takedown", "hurt", "out", "knock_out", "pinned", "cold"], "then both, without a mark or a noise")
	yes(m.soldiers[2].is_out() and m.soldiers[3].is_cold(), "both are down")
	same(marks(m), ["", ""], "and nobody knows")
	yes(m.soldiers[0].acted and m.soldiers[1].acted, "it took the action of both")
	yes(m.is_hidden(0) and m.is_hidden(1), "who are still hidden")
	yes(m.act(1, "shoot", 3).is_empty(), "and can do no more")


func test_it_works_from_both_sides() -> void:
	var m := fresh()
	same(m.pairs(1, "knock_out", 3), [{"id": 0, "action": "takedown", "target": 2}], "Corin can strike with Harker too")
	m.act_together(1, "knock_out", 3, m.pairs(1, "knock_out", 3)[0])
	same([m.soldiers[2].is_out(), m.soldiers[3].is_cold(), marks(m)], [true, true, ["", ""]], "with the same end")


func test_two_men_of_one_group() -> void:
	var m := fresh(["pair", "pair"])
	same(Array(m.preview_together(0, "takedown", 2, HARKER).seen_by), [], "the preview")
	m.act_together(0, "takedown", 2, HARKER)
	same(marks(m), ["", ""], "they count as two")


## In a group of his own, and in that of the first who falls.
func test_a_third_who_looks_sees_it() -> void:
	for group: String in ["", "pair"]:
		var m := fresh(["pair", ""])
		m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(10, 8), 0, "", group)
		m.look_round()
		var third := m.soldiers[4]
		yes(Notice.sees_fall(m, third, m.soldiers[2]) and m.is_hidden(0) and m.is_hidden(1), "he looks at the man, and not at yours")
		same(Array(m.preview_together(0, "takedown", 2, HARKER).seen_by), [4], "the preview names him, and only him")
		var events := m.act_together(0, "takedown", 2, HARKER)
		same([third.group.mark, m.soldiers[3].group.mark], ["!", ""], "he knows")
		yes(kinds(events).find("mark") > kinds(events).find("cold"), "after both have fallen")


func test_a_third_you_dont_know_isnt_given_away() -> void:
	var m := fresh()
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(10, 8), 0)
	m.look_round()
	m.soldiers[4].spotted = false
	same(Array(m.preview_together(0, "takedown", 2, HARKER).seen_by), [], "the preview says nothing of him")
	m.act_together(0, "takedown", 2, HARKER)
	same(m.soldiers[4].group.mark, "!", "but he saw it")


func test_when_it_cant_be_done() -> void:
	var cases := {
		"Harker has acted": func(m: Mission) -> void: m.soldiers[1].acted = true,
		"Corin has acted": func(m: Mission) -> void: m.soldiers[0].acted = true,
		"Harker isn't hidden": func(m: Mission) -> void: m.soldiers[1].exposed = true,
		"Corin isn't hidden": func(m: Mission) -> void: m.soldiers[0].exposed = true,
		"Harker isn't hidden, though his man is out cold": func(m: Mission) -> void:
			m.soldiers[1].exposed = true
			m.soldiers[3].cold = 1,
		"Harker isn't next to him": func(m: Mission) -> void: m.soldiers[1].hex = m.level.at(22, 5),
		"you don't know of the other": func(m: Mission) -> void: m.soldiers[3].spotted = false,
		"it is their turn": func(m: Mission) -> void: m.side = Squad.THEIRS,
	}
	for why: String in cases:
		var m := fresh()
		(cases[why] as Callable).call(m)
		var before := JSON.stringify(m.to_dict())
		yes(m.pairs(0, "takedown", 2).is_empty(), why)
		yes(m.preview_together(0, "takedown", 2, HARKER).problem != "", why + ": the preview")
		yes(m.act_together(0, "takedown", 2, HARKER).is_empty(), why + ": nothing happens")
		same(JSON.stringify(m.to_dict()), before, why + ": and nothing changes")


func test_two_men_two_enemies_and_no_noise() -> void:
	var m := fresh()
	m.soldiers[1].hex = m.level.at(12, 6)
	same(m.preview(1, "knock_out", 2).problem, "", "Harker can reach him too")
	yes(m.pairs(0, "takedown", 2).is_empty(), "but not both the same man")
	yes(m.act_together(0, "takedown", 2, {"id": 1, "action": "knock_out", "target": 2}).is_empty(), "nor when asked")
	m = fresh()
	yes(m.act_together(0, "takedown", 2, {"id": 0, "action": "takedown", "target": 3}).is_empty(), "nobody strikes twice")
	same(m.preview(1, "storm", 3).problem, "", "Harker could storm")
	yes(m.act_together(0, "takedown", 2, {"id": 1, "action": "storm", "target": 3}).is_empty(), "but that isn't silent")
	yes(m.pairs(1, "storm", 3).is_empty(), "nor can he begin with it")


func test_the_skills_of_a_scout() -> void:
	var m := fresh()
	m.soldiers[0].learn("knife")
	m.soldiers[0].hex = m.level.at(9, 5)
	m.act_together(0, "knife", 2, HARKER)
	same([m.soldiers[2].is_out(), m.soldiers[0].left("knife"), marks(m)], [true, 0, ["", ""]], "a knife, and it is gone")
	m = fresh()
	m.soldiers[0].learn("pull")
	same(m.pairs(1, "knock_out", 3).map(func(one: Dictionary) -> String: return one.action), ["takedown", "pull"], "a plain takedown comes first")
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(10, 8), 0)
	m.look_round()
	var events := m.act_together(1, "knock_out", 3, {"id": 0, "action": "pull", "target": 2})
	same([m.soldiers[2].hex, kinds(events).count("dragged")], [m.soldiers[0].hex, 1], "the body comes along")
	same([m.soldiers[4].group.mark, m.soldiers[4].group.place], ["!", m.level.at(12, 5)], "who saw it knows where he fell")


func test_save_and_seed() -> void:
	var a := fresh()
	var b := again(a)
	same(b.pairs(0, "takedown", 2), [HARKER], "it can still be done after loading")
	for m: Mission in [a, b]:
		m.act_together(0, "takedown", 2, HARKER)
	same(JSON.stringify(a.to_dict()), JSON.stringify(b.to_dict()), "the same start, the same end")
	same(a.drawn, 0, "and no chance in it")
	b = again(a)
	same(str(a.end_turn()), str(b.end_turn()), "also in the turn after it")


func test_it_can_end_the_mission() -> void:
	var m := fresh()
	m.win = {"kind": "all_out"}
	m.soldiers[3].cold = 2
	same(kinds(m.act_together(0, "takedown", 2, HARKER))[-1], "end", "the last two fell")
	same(m.over, "won", "won")
