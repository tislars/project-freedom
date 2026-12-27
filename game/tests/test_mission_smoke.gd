extends TestSuite
## Smoke: a wall for sight, for both sides and for two turns (design, section 9).


## Vale throws from (5,5), Brandt stands at (5,8), and an enemy at (12,5) looks at them. `open` is a plain fight, where everyone knows everyone.
static func fresh(open: bool = false, parts: Dictionary = {}, facing: int = 3) -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 14}
	data.merge(parts)
	return Mission.from_data({"name": "Test", "open": open, "alarm": {}, "soldiers": [{"name": "Vale", "type": "rifleman", "hex": [5, 5], "facing": 0, "skill": "smoke"}, {"name": "Brandt", "type": "gunner", "hex": [5, 8], "facing": 0}],
			"enemies": [{"type": "enemy_rifleman", "hex": [12, 5], "facing": facing}]}, 1, Level.from_data(data))


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


func test_it_takes_a_grenade_and_gives_nobody_away() -> void:
	var m := fresh(false, {}, 0)
	same(m.preview(0, "smoke", m.level.at(12, 5)).problem, "Too far", "7 hexes")
	same(m.preview(1, "smoke", m.level.at(8, 5)).problem, "Can't do", "only who learnt it")
	var shown := m.preview(0, "smoke", m.level.at(8, 5))
	same([shown.problem, shown.hits, shown.noise[0].level, shown.noise[0].at, shown.hears], ["", [], 2, m.level.at(8, 5), [2]], "it hurts nobody, and is heard where it lands")
	var event := m.act(0, "smoke", m.level.at(8, 5))[0]
	same([event.kind, event.at, event.left, m.soldiers[0].uses.grenades, m.soldiers[0].acted], ["smoke", m.level.at(8, 5), 1, 1, true], "one grenade less")
	same([m.soldiers[0].exposed, m.soldiers[2].group.mark, m.soldiers[2].facing], [false, "?", 3], "he only hears something, and looks there")
	m.soldiers[0].acted = false
	same(m.preview(0, "smoke", m.level.at(8, 5)).problem, "No need", "not twice in one place")
	m.act(0, "smoke", m.level.at(8, 8))
	m.soldiers[0].acted = false
	same([m.preview(0, "smoke", m.level.at(6, 5)).problem, m.preview(0, "grenades", m.level.at(8, 5)).problem], ["None left", "None left"], "both are gone")


## Ilse throws 3 hexes further, and has one grenade for either (Quirks).
func test_who_throws_far_throws_smoke_far() -> void:
	var m := fresh(false, {}, 0)
	m.soldiers[0].take("arm")
	same([m.preview(0, "smoke", m.level.at(14, 5)).problem, m.preview(0, "smoke", m.level.at(15, 5)).problem], ["", "Too far"], "9 hexes")
	yes(m.level.at(14, 5) in m.places(0, "smoke"), "all of them are offered")
	m.act(0, "smoke", m.level.at(14, 5))
	m.soldiers[0].acted = false
	same(m.preview(0, "grenades", m.level.at(8, 5)).problem, "None left", "it was the only one")


func test_nobody_sees_into_out_of_or_through_it() -> void:
	var m := fresh()
	var at := func(c: int, r: int = 5) -> int: return m.level.at(c, r)
	Smoke.put(m, at.call(8))
	for case: Array in [[5, 12, false, "through"], [5, 8, false, "into the middle"], [5, 7, false, "into the edge"], [9, 12, false, "out of it"], [7, 9, false, "inside it"], [7, 8, true, "next to him, inside it"], [6, 7, true, "next to him, from outside"], [5, 6, true, "before it"], [10, 14, true, "behind it"]]:
		for way: Array in [[case[0], case[1]], [case[1], case[0]]]:
			same(m.sees(at.call(way[0]), at.call(way[1]), false), case[2], "%s: %d to %d" % [case[3], way[0], way[1]])
	yes(m.sees(at.call(5, 8), at.call(12, 8), false), "past it")
	yes(m.sees(at.call(5, 2), at.call(12, 2), false), "and on the other side")


func test_there_is_no_gap_between_its_hexes() -> void:
	var m := fresh()
	Smoke.put(m, m.level.at(8, 5))
	for from in 14:
		for to in 14:
			var a := m.level.at(3, from)
			var b := m.level.at(14, to)
			if Geometry.passes(m.level.centre(a), m.level.centre(b), m.level.centre(m.level.at(8, 5)), 160):
				yes(not m.sees(a, b, false), "from row %d to row %d" % [from, to])


func test_shots_previews_and_chances_agree() -> void:
	var m := fresh(true)
	m.soldiers[1].hex = m.level.at(10, 9)
	same([m.preview(0, "shoot", 2).problem, m.preview(0, "move", m.level.at(6, 5)).threats.size()], ["", 1], "before")
	var shown := m.preview(0, "smoke", m.level.at(9, 5))
	same([shown.saves, shown.threats], [[0], []], "it says whom it saves: Brandt still stands in view")
	yes(m.smokes.is_empty(), "and leaves nothing behind")
	m.act(0, "smoke", m.level.at(9, 5))
	m.soldiers[0].acted = false
	same(m.preview(0, "shoot", 2).problem, "No view", "neither shoots")
	same(m.preview(0, "move", m.level.at(6, 5)).threats, [], "nor does he")
	same(m.targets(0)[0].problem, "No view", "no tag")
	same(m.act(0, "shoot", 2), [] as Array[Dictionary], "nothing happens")
	same(m.preview(1, "suppress", 2).problem, "", "Brandt sees past it")


func test_red_and_hiding() -> void:
	var m := fresh()
	m.soldiers[0].hex = m.level.at(8, 5)
	m.soldiers[1].hex = m.level.at(0, 13)
	var here := m.level.at(8, 5)
	yes(here in m.red(2).dark and not m.is_hidden(0), "he stands in red")
	var shown := m.preview(0, "smoke", m.level.at(9, 5))
	same(shown.hidden, 1, "the preview: hidden then")
	yes(here not in m.red(2, m.level.at(9, 5)).dark and here in m.red(2).dark, "and what is left of the red")
	m.act(0, "smoke", m.level.at(9, 5))
	yes(m.is_hidden(0), "and he is")
	yes(m.level.at(11, 5) in m.red(2).dark and here not in m.red(2).dark and here not in m.red(2).light, "the red stops there")


## His last enemy turn in smoke: it lifts before they look for the last time, and the preview says so.
func test_it_hangs_for_two_turns_of_both_sides() -> void:
	var m := fresh()
	m.soldiers[0].hex = m.level.at(8, 5)
	m.soldiers[1].hex = m.level.at(0, 13)
	m.soldiers[2].stays = true
	m.act(0, "smoke", m.level.at(9, 5))
	same(Array(m.risks(0).later), [], "nothing to fear this turn")
	var events := m.end_turn()
	same(["smoke_lifts" in kinds(events), m.smokes.size(), m.soldiers[0].exposed], [false, 1, false], "it hangs there in your next turn")
	same(m.ahead(), "Your smoke won't last", "no turns by themselves now")
	same(Array(m.risks(0).later), [2], "a warning: it lifts")
	yes(m.is_hidden(0), "he is still hidden now")
	events = m.end_turn()
	same([kinds(events).count("smoke_lifts"), m.smokes.size(), m.soldiers[0].exposed, m.turn], [1, 0, true, 3], "then it is gone, and he is seen")
	yes("shot" not in kinds(events), "but not shot at: you have a turn first")


func test_who_was_found_is_hidden_again() -> void:
	var m := fresh()
	m.soldiers[2].stays = true
	m.soldiers[1].hex = m.level.at(0, 13)
	Notice.expose(m, m.soldiers[0])
	Notice.know(m, m.soldiers[2].group, m.soldiers[0].hex, m.soldiers[0])
	m.act(0, "smoke", m.level.at(7, 5))
	var events := m.end_turn()
	yes("shot" not in kinds(events) and "hidden" in kinds(events) and not m.soldiers[0].exposed, "nobody shoots, and they lose him")


func test_you_lose_sight_too() -> void:
	var m := fresh(false, {}, 0)
	m.soldiers[1].hex = m.level.at(5, 6)
	yes(m.soldiers[2].spotted, "in view")
	m.soldiers[2].stays = true
	m.act(0, "smoke", m.level.at(9, 5))
	yes(m.soldiers[2].spotted, "in your own turn you remember")
	var events := m.end_turn()
	yes("lost" in kinds(events) and not m.soldiers[2].spotted, "then he is gone from your map")
	events = m.end_turn()
	yes("spotted" in kinds(events) and m.soldiers[2].spotted, "and back when it lifts")


func test_a_wall_keeps_it_out() -> void:
	var m := fresh(false, {"houses": [{"id": "house", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}]})
	var hexes := Smoke.hexes(m.level, m.level.at(5, 5))
	yes(m.level.at(6, 5) not in hexes and m.level.at(4, 5) in hexes, "not into the house: %s" % hexes)
	Smoke.put(m, m.level.at(5, 5))
	yes(m.sees(m.level.at(6, 5), m.level.at(8, 5), false), "so they see each other in there")
	same(m.preview(0, "smoke", m.level.at(8, 5)).problem, "No view", "nor can it be thrown through one")


func test_a_room_is_unseen_in_smoke() -> void:
	var m := fresh(false, {"houses": [{"id": "house", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "w", "at": 208}]}]}, 0)
	var before: Array = m.rooms()
	yes(not before.is_empty() and m.level.at(8, 5) not in before[0].unseen, "he looks in through the door")
	Smoke.put(m, m.level.at(7, 5))
	yes(m.level.at(8, 5) in m.rooms()[0].unseen, "and sees nothing of it")


func test_stones_and_grenades_go_through_it() -> void:
	var m := fresh()
	var last := m.soldiers[2]
	last.hex = m.level.at(10, 5)
	Smoke.put(m, m.level.at(8, 5))
	same([m.preview(0, "distract", m.level.at(11, 5)).problem, m.preview(0, "grenades", m.level.at(10, 5)).hits.size()], ["", 1], "both")


func test_a_lane_and_a_watcher_are_blind() -> void:
	for smoke in 2:
		var m := fresh(true)
		var foe := m.soldiers[2]
		m.soldiers[1].lane = PackedInt32Array([m.level.at(10, 8), m.level.at(11, 8)])
		if smoke:
			Smoke.put(m, m.level.at(8, 8))
		foe.hex = m.level.at(12, 8)
		m.side = Squad.THEIRS
		m._events = []
		m.walk_now(foe, PackedInt32Array([m.level.at(12, 8), m.level.at(11, 8)]))
		same("lane_fires" in kinds(m._events), smoke == 0, "the lane, smoke %d" % smoke)
		m = fresh(true)
		m.soldiers[2].watching = true
		if smoke:
			Smoke.put(m, m.level.at(9, 5))
		same(m.preview(0, "move", m.level.at(6, 5)).watchers.size(), 1 - smoke, "the preview, smoke %d" % smoke)
		same("shot" in kinds(m.move(0, m.level.at(6, 5))), smoke == 0, "who watches, smoke %d" % smoke)


## A tank takes up its hex and the six round it, so who stands beside it is two hexes from its middle.
func test_a_tank_in_smoke() -> void:
	var m := fresh(true)
	var tank := m.add(Squad.THEIRS, "enemy_tank", m.level.at(12, 9), 3)
	yes(m.sees(tank.hex, m.level.at(5, 9), false), "before")
	Smoke.put(m, tank.hex)
	yes(not m.sees(tank.hex, m.level.at(5, 9), false, tank) and not m.sees(m.level.at(5, 9), tank.hex, false), "neither sees the other")
	yes(m.sees(tank.hex, m.level.at(10, 9), false, tank) and m.sees(m.level.at(10, 9), tank.hex, false), "but who stands beside it does")
	yes(tank in m.known(Squad.OURS), "and you hear it")


## What they do in their turn never tells of someone they can't see: the same turns, with Vale in the smoke or not there at all.
func test_the_enemy_knows_nothing_of_who_is_in_it() -> void:
	var ways := []
	for there in 2:
		var m := fresh()
		m.soldiers[1].hex = m.level.at(0, 13)
		m.soldiers[0].hex = m.level.at(9, 5) if there else m.level.at(0, 0)
		Smoke.put(m, m.level.at(9, 5))
		m.soldiers[2].hex = m.level.at(14, 5)
		m.soldiers[2].stays = true
		m.end_turn()
		ways.append([m.soldiers[2].hex, m.soldiers[2].facing, m.soldiers[2].group.mark, m.alarm.state])
	same(ways[0], ways[1], "the same turn")


func test_it_is_saved() -> void:
	var m := fresh()
	m.act(0, "smoke", m.level.at(8, 5))
	var text := JSON.stringify(m.to_dict())
	var back := Mission.from_dict(JSON.parse_string(text), m.level)
	same(JSON.stringify(back.to_dict()), text, "the same after JSON")
	yes(not back.sees(m.level.at(5, 5), m.level.at(12, 5), false), "and it still hangs there")
	var old: Dictionary = JSON.parse_string(text)
	old.erase("smokes")
	same(Mission.from_dict(old, m.level).smokes.size(), 0, "a save from before has none")
	same([JSON.stringify(m.end_turn()), JSON.stringify(m.to_dict())], [JSON.stringify(back.end_turn()), JSON.stringify(back.to_dict())], "both go on in the same way")
