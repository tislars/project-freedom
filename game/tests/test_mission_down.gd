extends TestSuite
## Down, rescue and gone for good (design, section 5).


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 14}
	data.merge(parts)
	var m := Mission.on(Level.from_data(data), 1)
	m.win = {"kind": "all_out"}
	return m


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


## Corin down next to nobody, Harker some way off, and an enemy too far to do anything.
static func with_corin_down() -> Mission:
	var m := fresh({"lines": [{"kind": "wall", "points": [[2920, 0], [2920, 1967]]}]})
	ours(m, "scout", 10, 5, "Corin")
	ours(m, "rifleman", 2, 5, "Harker")
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(22, 12), 0)
	m._hurt(m.soldiers[0], 20)
	return m


func test_down_for_two_of_your_turns_and_then_gone() -> void:
	for in_their_turn in 2:
		var m := with_corin_down()
		var corin := m.soldiers[0]
		if in_their_turn == 1:
			corin.strength = 8
			corin.fallen = false
			corin.down_till = 0
			m.side = Squad.THEIRS
			m._events = []
			m._hurt(corin, 20)
			same(kinds(m._events), ["hurt", "down"], "he goes down")
			m.side = Squad.OURS
		yes(corin.is_down() and corin.is_out() and corin.fate == "", "down, not gone")
		m.end_turn()
		same(m.down(), [{"id": 0, "hex": corin.hex, "turns": 2}] as Array[Dictionary], "his first turn")
		m.end_turn()
		same(m.down()[0].turns, 1, "his last")
		yes("out" in kinds(m.end_turn()), "too late")
		same([m.down().size(), corin.fate, m.over], [0, "lost", ""], "gone for good, and the mission goes on")


func test_nobody_shoots_at_who_is_down_or_walks_over_him() -> void:
	var m := fresh()
	var corin := ours(m, "scout", 8, 5)
	ours(m, "rifleman", 0, 13)
	var enemy := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(11, 5), 3)
	m.look_round()
	enemy.group.mark = "!"
	corin.exposed = true
	enemy.group.knows[0] = corin.hex
	m._hurt(corin, 20)
	yes(corin not in m.foes(enemy), "no target")
	yes("shot" not in kinds(m.end_turn()), "and nobody shoots")
	yes(not m.reach(enemy.id).has(corin.hex) and not m.reach(1).has(corin.hex), "his hex is taken")
	same(m.move(corin.id, m.level.at(8, 6)), [] as Array[Dictionary], "he does nothing")
	same(m.preview(corin.id, "move", m.level.at(8, 6)).problem, "Is down", "and it says why")


func test_a_friend_next_to_him_rescues_him() -> void:
	var m := with_corin_down()
	var corin := m.soldiers[0]
	var near := m.level.at(9, 5)
	yes("rescue" in m.actions(1).map(func(a: Dictionary) -> String: return a.action), "the bar offers it")
	same(m.preview(1, "rescue", 0).problem, "Not near", "too far")
	same([m.preview(1, "rescue", 0, near).problem, m.targets(1, near, "rescue")[0].id], ["", 0], "from next to him")
	m.move(1, near)
	var events := m.act(1, "rescue", 0)
	same([kinds(events), events[0].target, events[0].strength], [["rescued"], 0, 3], "back with 3")
	same([corin.strength, corin.is_out(), m.reach(0).hexes.size(), m.down().size()], [3, false, 0, 0], "but he does nothing yet")
	yes("rescue" not in m.actions(1).map(func(a: Dictionary) -> String: return a.action), "nobody left to help")
	m.end_turn()
	yes(m.reach(0).hexes.size() > 0, "next turn he can")
	m._hurt(corin, 3)
	same([corin.is_down(), corin.fate], [false, "lost"], "the second time is the last")


func test_nobody_shoots_at_him_until_he_can_move() -> void:
	for alarm: Dictionary in [{}, {"wave": []}]:
		for i in 10:
			var m := fresh()
			m.seed_number = i
			if not alarm.is_empty():
				m.alarm = Alarm.new()
				m.alarm.state = "alarm"
			var corin := ours(m, "scout", 8, 5, "Corin")
			var harker := ours(m, "rifleman", 7, 5, "Harker")
			var enemy := m.add(Squad.THEIRS, "enemy_gunner", m.level.at(14, 5), 3)
			m.look_round()
			m._hurt(corin, 20)
			Notice.sense(m, enemy)
			m.act(harker.id, "rescue", corin.id)
			enemy.group.found = 0
			enemy.group.mark = "!"
			enemy.group.knows = {corin.id: corin.hex, harker.id: harker.hex}
			corin.exposed = true
			harker.exposed = true
			yes(corin.spared and corin not in m.foes(enemy) and harker in m.foes(enemy), "his friend is a target, he isn't")
			yes(corin not in Plans.burst(m, enemy, harker.hex), "a burst at his friend doesn't pin him")
			yes(Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level).soldiers[0].spared, "also after loading")
			var events := m.end_turn()
			yes(events.any(func(e: Dictionary) -> bool: return e.kind in ["shot", "suppress"]), "the enemy does shoot")
			yes(not events.any(func(e: Dictionary) -> bool: return e.kind == "shot" and e.target == corin.id), "but not at him")
			same([corin.strength, corin.pinned, corin.spared], [3, Squad.FREE, false], "whole, and from now on a target like any other")
			yes(corin in m.foes(enemy) or not m.knows(enemy, corin), "for who knows of him")


func test_no_rescue_across_a_wall() -> void:
	var m := fresh({"lines": [{"kind": "hedge", "points": [[1640, 700], [1640, 850]]}]})
	ours(m, "scout", 10, 5)
	ours(m, "rifleman", 9, 5)
	m._hurt(m.soldiers[0], 20)
	same(m.preview(1, "rescue", 0).problem, "Not near", "a hedge is in between")


func test_what_became_of_everyone() -> void:
	var m := with_corin_down()
	var vale := ours(m, "rifleman", 2, 7, "Vale")
	vale.fallen = true
	var enemy := m.soldiers[2]
	enemy.hex = m.level.at(3, 5)
	enemy.pinned = Squad.PINNED
	enemy.facing = 0
	m.look_round()
	var events := m.act(1, "storm", enemy.id)
	same([m.over, events[-1].won], ["won", 1], "the last enemy")
	same(events[-1].soldiers, [{"id": 0, "fate": "wounded"}, {"id": 1, "fate": "home"}, {"id": 3, "fate": "wounded"}] as Array[Dictionary], "nobody is left to harm who lies there, and who was down is wounded too")


func test_all_down_is_the_end() -> void:
	var m := with_corin_down()
	m._hurt(m.soldiers[1], 20)
	m._check_end()
	same([m.over, m.soldiers[0].fate, m.soldiers[1].fate], ["lost", "lost", "lost"], "nobody is left to help")


func test_down_goes_through_json() -> void:
	var m := with_corin_down()
	m.end_turn()
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "the same state")
	for t in 2:
		same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "and the same turns after it")
	same(back.soldiers[0].fate, "lost", "gone")
