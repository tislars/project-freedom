extends TestSuite
## What they see and hear, hiding, and what you know of them (design, section 7).


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 14}
	data.merge(parts)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func theirs(m: Mission, type: String, c: int, r: int, facing: int = 3) -> Squad:
	return m.add(Squad.THEIRS, type, m.level.at(c, r), facing)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


## What a guard at (12,5) that looks west makes of someone some hexes in front of it: [moving, still].
func eyes(m: Mission, guard: Squad, far: int) -> Array:
	var hex := m.level.at(12 - far, 5)
	return [Senses.perceives(m, guard, hex, false, true), Senses.perceives(m, guard, hex, true, true)]


func test_the_table_of_what_they_see() -> void:
	var m := fresh()
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	for far in range(1, 5):
		same(eyes(m, guard, far), [Senses.SEEN, Senses.SEEN], "in the open, %d away" % far)
	for far in range(5, 9):
		same(eyes(m, guard, far), [Senses.NOTICED, Senses.NOTICED], "in the open, %d away" % far)
	same(eyes(m, guard, 9), [0, 0], "too far")
	for far in range(1, 9):
		m = fresh({"things": [{"kind": "tree", "x": 0, "y": 0}], "lines": [{"kind": "hedge", "points": [[2080 - 160 * far + 80, 700], [2080 - 160 * far + 80, 850]]}]})
		guard = theirs(m, "enemy_rifleman", 12, 5)
		var want := [0, 0]
		if far == 1:
			want = [Senses.NOTICED, Senses.NOTICED]
		elif far <= 4:
			want = [Senses.NOTICED, 0]
		same(eyes(m, guard, far), want, "in cover, %d away" % far)


func test_they_look_to_the_front() -> void:
	var m := fresh()
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	var level := m.level
	for d in 6:
		var hex: int = level.next[guard.hex * 6 + d]
		same(Senses.perceives(m, guard, hex, true, true) == Senses.SEEN, d in [2, 3, 4], "next to it, direction %d" % d)
	same(Senses.perceives(m, guard, level.at(15, 5), false, false), 0, "nothing behind its back")


func test_walls_windows_and_doors() -> void:
	var house := {"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}], "windows": [{"side": "w", "at": 208}]}
	var m := fresh({"houses": [house]})
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	same(Senses.perceives(m, guard, m.level.at(8, 5), false, false), Senses.SEEN, "through the window")
	same(Senses.perceives(m, guard, m.level.at(9, 5), false, false), Senses.NOTICED, "right under it he has cover")
	same(Senses.perceives(m, guard, m.level.at(9, 3), false, false), 0, "not beside it")
	m = fresh({"lines": [{"kind": "wall", "points": [[1640, 0], [1640, 2000]]}]})
	guard = theirs(m, "enemy_rifleman", 12, 5)
	same(Senses.perceives(m, guard, m.level.at(9, 5), false, false), 0, "behind a house")


func test_crops_hide_who_sneaks_or_is_still() -> void:
	var m := fresh({"ground": [{"kind": "crops", "points": [[0, 0], [2000, 0], [2000, 2000], [0, 2000]]}]})
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	same(Senses.perceives(m, guard, m.level.at(9, 5), false, true), 0, "sneaking")
	same(Senses.perceives(m, guard, m.level.at(9, 5), false, false), Senses.NOTICED, "walking")
	same(Senses.perceives(m, guard, m.level.at(11, 5), true, true), Senses.NOTICED, "right in front of it")


func test_red_is_where_it_sees_you() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1000, 0], [1000, 700]]}]})
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	ours(m, "rifleman", 20, 5)
	same(m.red(guard.id).dark.size(), 0, "nothing for one you don't know")
	m.look_round()
	var red := m.red(guard.id)
	for hex in m.level.count:
		var what := Senses.perceives(m, guard, hex, false, false) if hex != guard.hex else 0
		same([hex in red.dark, hex in red.light], [what == Senses.SEEN, what == Senses.NOTICED], "hex %d" % hex)


func test_the_table_of_what_they_hear() -> void:
	var m := fresh({"cols": 40})
	var guard := theirs(m, "enemy_rifleman", 0, 5)
	for want: Array in [[0, 0], [1, 4], [2, 7]]:
		var far: int = want[1]
		same([Senses.hears(m, guard, want[0], m.level.at(maxi(far, 1), 5)), Senses.hears(m, guard, want[0], m.level.at(far + 1, 5))], [far > 0, false], "noise %d" % want[0])
	yes(Senses.hears(m, guard, 3, m.level.at(39, 13)), "noise 3 carries over the whole level")


func test_noise_of_what_you_do() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 2, 5)
	var guard := theirs(m, "enemy_rifleman", 12, 5, 0)
	m.look_round()
	same(m.preview(s.id, "move", m.level.at(7, 5)).noise, [], "sneaking is silent")
	var walk := m.preview(s.id, "move", m.level.at(8, 5))
	same([walk.noise, walk.hears], [[{"level": 1, "at": m.level.at(8, 5), "reach": 4}], [guard.id]], "a walk is heard where it ends")
	same(m.preview(s.id, "move", m.level.at(2, 11)).hears, [], "but not from afar")
	var stone := m.preview(s.id, "distract", m.level.at(8, 2))
	same([stone.problem, stone.noise[0].at, stone.noise[0].level, stone.hears], ["", m.level.at(8, 2), 2, [guard.id]], "a stone is heard where it lands")
	same(m.preview(s.id, "distract", m.level.at(11, 5)).problem, "Too far", "8 hexes at most")
	same(kinds(m.act(s.id, "distract", m.level.at(8, 2))), ["stone", "noise", "mark", "turn"], "thrown")
	yes(not s.exposed and m.is_hidden(s.id), "and it gives nothing away")
	same(kinds(m.move(s.id, m.level.at(8, 5))), [], "the action is done")


# Hiding


func test_from_hiding_a_shot_is_sure_and_pins() -> void:
	var m := fresh({"lines": [{"kind": "low_wall", "points": [[1960, 0], [1960, 2000]]}]})
	var harker := ours(m, "rifleman", 3, 5, "Harker")
	var vale := ours(m, "rifleman", 3, 7, "Vale")
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	guard.strength = 20
	m.look_round()
	yes(m.is_hidden(harker.id) and m.is_hidden(vale.id), "9 away: in nobody's red")
	var shown := m.preview(harker.id, "shoot", guard.id)
	same([shown.chance, shown.why, shown.hits[0].pins, shown.if_unseen], [100, "hidden", 1, 1], "sure, and it pins")
	var events := m.act(harker.id, "shoot", guard.id)
	same(kinds(events), ["exposed", "shot", "pinned", "mark", "noise"], "he gives himself away")
	same([events[1].hit, events[1].damage >= 3, m.drawn], [1, true, 2], "a hit, and still two numbers")
	yes(not m.is_hidden(harker.id) and m.is_hidden(vale.id), "Vale is still hidden")
	same(m.preview(vale.id, "shoot", guard.id).chance, 100, "so his shot is sure too")


func test_who_is_pinned_gets_nothing_for_hiding() -> void:
	var m := fresh()
	var harker := ours(m, "rifleman", 3, 5, "Harker")
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	m.look_round()
	harker.pinned = Squad.PINNED
	yes(m.is_hidden(harker.id), "hidden, but pinned")
	var shown := m.preview(harker.id, "shoot", guard.id)
	same([shown.chance, shown.why, shown.hits[0].pins, shown.get("if_unseen", 0)], [25, "Harker is pinned", 0, 0], "75 less 50, and it doesn't pin")
	same(m.act(harker.id, "shoot", guard.id)[1].chance, 25, "and so it is")


func test_hidden_again_after_an_enemy_turn_in_nobodys_red() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 6, 5)
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	guard.strength = 50
	m.look_round()
	yes(not m.is_hidden(s.id), "in light red you aren't hidden")
	same(m.preview(s.id, "shoot", guard.id).chance, 75, "nor sure")
	m.act(s.id, "shoot", guard.id)
	m.end_turn()
	yes(s.exposed, "still in its red")
	m.move(s.id, m.level.at(5, 5))  # Not where he shot from.
	guard.facing = 0
	guard.pinned = Squad.PINNED
	m.end_turn()
	guard.pinned = Squad.PINNED
	guard.facing = 0
	s.exposed = true
	yes("hidden" in kinds(m.end_turn()), "a turn behind its back")
	yes(m.is_hidden(s.id), "hidden again")


func test_who_attacked_stays_exposed_until_he_leaves_that_hex() -> void:
	for goes in 2:
		var m := fresh()
		var s := ours(m, "rifleman", 1, 5)
		theirs(m, "enemy_rifleman", 12, 5).strength = 50
		m.look_round()
		m.act(s.id, "shoot", 1)
		m.end_turn()
		yes(s.exposed, "nobody sees him, but they know where the shot came from")
		m = Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
		s = m.soldiers[0]
		if goes == 1:
			m.move(s.id, m.level.at(0, 5))
		m.end_turn()
		same([s.exposed, m.is_hidden(s.id)], [goes == 0, goes == 1], "goes away: %d" % goes)
		if goes == 0:
			yes(m.preview(s.id, "shoot", 1).why != "hidden", "so no sure shot either")


func test_walking_through_dark_red_exposes() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 9, 0)
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	m.look_round()
	var shown := m.preview(s.id, "move", m.level.at(10, 5))
	yes(shown.eyes.any(func(e: Dictionary) -> bool: return e.id == guard.id and e.sees == 1), "the preview warns")
	same(shown.hidden, 0, "and says he won't be hidden")
	yes("exposed" in kinds(m.move(s.id, m.level.at(10, 5))), "seen")
	yes(s.exposed, "exposed")


func test_preview_of_eyes_is_what_happens() -> void:
	var level := Level.named("test_yard")
	var free: Array = range(level.count).filter(level.can_stand)
	var exposed := 0
	for i in 400:
		var m := Mission.on(level, i)
		for n in 5:
			var hex: int = free[Odds.draw(i, n) % free.size()]
			if m.soldiers.all(func(s: Squad) -> bool: return s.hex != hex):
				m.add(0 if n == 0 else 1, "rifleman" if n == 0 else "enemy_rifleman", hex, Odds.draw(i, n + 10) % 6)
		m.look_round()
		for s in m.soldiers:
			s.last_hex = s.hex  # Nobody is a surprise, so nobody stops him.
			s.spotted = true
		var hexes := m.reach(0).hexes
		if hexes.is_empty():
			continue
		var to := hexes[Odds.draw(i, 20) % hexes.size()]
		var shown := m.preview(0, "move", to)
		m.move(0, to)
		same(m.soldiers[0].exposed, shown.eyes.any(func(e: Dictionary) -> bool: return e.sees == 1), "%d: seen" % i)
		same(1 if m.is_hidden(0) else 0, shown.hidden, "%d: hidden" % i)
		exposed += 1 if m.soldiers[0].exposed else 0
	yes(exposed > 40 and exposed < 360, "both happen: %d" % exposed)


func test_takedown() -> void:
	var m := fresh()
	var s := ours(m, "scout", 15, 5, "Corin")
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	m.look_round()
	same(m.preview(s.id, "takedown", guard.id).problem, "Not near", "too far")
	same(m.preview(s.id, "takedown", guard.id, m.level.at(13, 5)).problem, "", "from behind")
	same(m.preview(s.id, "takedown", guard.id, m.level.at(11, 5)).problem, "Not hidden", "not from the front")
	m.move(s.id, m.level.at(13, 5))
	same(kinds(m.act(s.id, "takedown", guard.id)), ["takedown", "hurt", "out"], "silent")
	yes(not s.exposed and m.is_hidden(s.id), "a takedown doesn't expose")
	same([s.hex, m.drawn], [m.level.at(13, 5), 0], "he stays where he is, and it is no luck")


func test_storm_from_hiding() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 15, 5)
	var guard := theirs(m, "enemy_rifleman", 12, 5)
	m.look_round()
	m.move(s.id, m.level.at(13, 5))
	same(m.preview(s.id, "storm", guard.id).why, "hidden", "it needn't be pinned")
	m.act(s.id, "storm", guard.id)
	same([guard.is_out(), s.hex, s.exposed], [true, m.level.at(12, 5), true], "but it exposes")


func test_a_scout_sneaks_up_along_the_wall_of_the_yard() -> void:
	var m := Mission.on(Level.named("test_yard"), 1)
	var corin := m.add(Squad.OURS, "scout", m.level.at(12, 9), 0, "Corin")
	var guard := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(14, 10), 0)
	m.look_round()
	same(m.known(Squad.OURS).size(), 1, "the wall hides them from each other")
	var events := m.move(corin.id, m.level.at(13, 11))
	yes("spotted" in kinds(events), "round the corner he sees the guard")
	if not corin.moved:
		events += m.move(corin.id, m.level.at(13, 11))
	same([corin.hex, corin.pace, "exposed" in kinds(events)], [m.level.at(13, 11), "sneak", false], "behind it, unseen")
	m.act(corin.id, "takedown", guard.id)
	yes(guard.is_out() and not corin.exposed, "and nobody knows")


# What you know


func test_coming_upon_an_unknown_enemy() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1000, 0], [1000, 1300]]}]})
	var s := ours(m, "rifleman", 4, 7)
	var guard := theirs(m, "enemy_rifleman", 9, 2, 0)
	m.look_round()
	same(m.targets(s.id).size(), 0, "unknown")
	var to := m.level.at(9, 11)
	var events := m.move(s.id, to)
	same(kinds(events), ["move", "spotted", "noise"], "he stops, and was heard so far")
	same([events[1].id, events[1].new], [guard.id, 1], "a new one")
	yes(s.hex != to and not s.moved and not s.acted, "with the rest of his move and his action")
	var left := s.type.speed - s.steps
	var reach := m.reach(s.id)
	same(reach.steps[reach.hexes[-1]], left, "the rest and no more")
	same(m.move(s.id, reach.hexes[-1]).is_empty(), false, "he goes on")
	yes(s.moved, "once")


func test_you_know_who_was_in_view_until_the_enemy_moves() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1000, 0], [1000, 1300]]}]})
	var s := ours(m, "rifleman", 6, 10)
	var guard := theirs(m, "enemy_rifleman", 9, 2, 0)
	m.look_round()
	yes(guard in m.known(Squad.OURS), "in view")
	m.move(s.id, m.level.at(2, 5))
	yes(guard in m.known(Squad.OURS), "he can't have gone")
	var events := m.end_turn()
	yes("lost" in kinds(events) and guard not in m.known(Squad.OURS), "now he can")
	same(m.remembered(), [{"id": guard.id, "hex": m.level.at(9, 2), "facing": 0, "turn": 1}] as Array[Dictionary], "where he was")


func test_an_unknown_enemy_changes_nothing_in_any_preview() -> void:
	var level := Level.named("test_yard")
	var free: Array = range(level.count).filter(level.can_stand)
	var compared := 0
	for i in 60:
		var m := Mission.on(level, i)
		for n in 6:
			var hex: int = free[Odds.draw(i, n) % free.size()]
			if m.soldiers.all(func(s: Squad) -> bool: return s.hex != hex):
				m.add(n % 2, [["rifleman", "gunner", "scout"], ["enemy_rifleman", "enemy_gunner", "enemy_rifleman"]][n % 2][Odds.draw(i, n + 10) % 3], hex, Odds.draw(i, n + 20) % 6)
		m.look_round()
		var unknown := m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS and not s.spotted)
		if unknown.is_empty():
			continue
		var before := all_previews(m)
		var there: Array = free.filter(func(hex: int) -> bool:
			return m.soldiers.all(func(s: Squad) -> bool: return s.hex != hex and (s.side == Squad.THEIRS or not level.clear(s.hex, hex))))
		if there.is_empty():
			continue
		unknown[0].hex = there[Odds.draw(i, 30) % there.size()]
		unknown[0].facing = Odds.draw(i, 31) % 6
		unknown[0].watching = true
		same(all_previews(m) == before, true, "%d: all previews are the same" % i)
		compared += 1
	yes(compared > 20, "enough compared: %d" % compared)


static func all_previews(m: Mission) -> String:
	var all: Array = [m.remembered()]
	for s in m.soldiers:
		if s.side != Squad.OURS:
			continue
		var reach := m.reach(s.id)
		all.append_array([Array(reach.hexes), m.is_hidden(s.id), m.actions(s.id), m.targets(s.id)])
		for i in range(0, reach.hexes.size(), 9):
			all.append(m.preview(s.id, "move", reach.hexes[i]))
			for action in s.type.actions:
				for target in m.targets(s.id, reach.hexes[i], action):
					all.append(m.preview(s.id, action, target.id, reach.hexes[i]))
		for hex in range(0, m.level.count, 11):
			all.append(m.preview(s.id, "grenades", hex))
			all.append(m.preview(s.id, "distract", hex))
	return JSON.stringify(all)


func test_no_event_tells_of_an_unknown_enemy() -> void:
	for i in 40:
		var m := Mission.start("test_yard", i)
		var known := {}
		for s in m.soldiers:
			known[s.id] = s.side == Squad.OURS or s.spotted
		for t in 6:
			var events: Array[Dictionary] = []
			for s in m.soldiers:
				if s.side != Squad.OURS or s.is_out() or m.over != "":
					continue
				var reach := m.reach(s.id)
				if not reach.hexes.is_empty():
					events += m.move(s.id, reach.hexes[Odds.draw(i, 100 * t + s.id) % reach.hexes.size()])
				for tag in m.targets(s.id):
					events += m.act(s.id, "shoot", tag.id)
			events += m.end_turn()
			for e in events:
				if e.kind == "spotted":
					known[e.id] = true
				for key: String in ["id", "target"]:
					if e.has(key) and int(e[key]) >= 0:
						yes(known[e[key]], "%d: %s of %s" % [i, e.kind, e[key]])
				if e.kind == "lost":
					known[e.id] = false


# The stone


const INN := {"houses": [{"id": "inn", "x": 1000, "y": 567, "w": 960, "d": 556, "doors": [], "windows": [{"side": "w", "at": 208}]}]}


func test_a_knock_is_for_the_next_room_and_a_stone_for_the_village() -> void:
	var m := fresh(INN)
	var s := ours(m, "rifleman", 12, 4)  # Against the east wall, which has no window.
	var in_room := theirs(m, "enemy_gunner", 9, 6, 3)
	var far := theirs(m, "enemy_rifleman", 20, 4, 0)
	m.look_round()
	in_room.spotted = true
	var wall := m.level.at(11, 4)
	yes(m.level.can_stand(wall) and not m.level.clear(s.hex, wall), "there is a wall between them")
	var knock := m.preview(s.id, "distract", wall)
	same([knock.problem, knock.noise, knock.hears], ["", [{"level": 1, "at": wall, "reach": 4}], [in_room.id]], "a knock wakes the room")
	same(m.preview(s.id, "distract", m.level.at(10, 4)).problem, "No view", "further away the wall is in between")
	yes(m.level.at(10, 4) not in m.places(s.id, "distract"), "so it is no place for a stone")
	var events := m.act(s.id, "distract", wall)
	same([events[0].kind, events[0].knock], ["stone", 1], "a knock")
	same([in_room.group.mark, in_room.facing, far.group.mark], ["?", m.level.direction(in_room.hex, wall), ""], "he turns to it, and nobody else")


func test_a_stone_goes_through_a_window() -> void:
	var m := fresh(INN)
	var s := ours(m, "rifleman", 3, 5)
	m.look_round()
	var inside := m.level.at(8, 5)
	yes(m.level.house[inside] >= 0, "in the room")
	same([m.preview(s.id, "distract", inside).problem, m.preview(s.id, "distract", inside).noise[0].level], ["", 2], "through the window")
	same(m.act(s.id, "distract", inside)[0].knock, 0, "a throw")


func test_a_stone_or_grenade_can_go_where_you_know_nobody() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1240, 0], [1240, 1700]]}]})
	var s := ours(m, "rifleman", 2, 5)
	theirs(m, "enemy_rifleman", 12, 5)
	m.look_round()
	same(m.known(Squad.OURS).size(), 1, "nobody knows of him")
	for action: String in ["distract", "grenades"]:
		var where := m.places(s.id, action)
		yes(m.level.at(5, 5) in where and m.level.at(2, 9) in where, action + " can go anywhere in range")
		yes(m.level.at(8, 5) not in where, action + ", but not through a wall")
		same(m.touching(s.id, action).size(), 0, action + " touches nobody you know")
		same(m.actions(s.id).filter(func(one: Dictionary) -> bool: return one.action == action)[0].problem, "", action + " can be done")
	same(m.preview(s.id, "distract", m.level.at(5, 5)).hears, [], "nobody you know hears it")
	same(kinds(m.act(s.id, "distract", m.level.at(5, 5))), ["stone", "noise"], "and it doesn't tell of him")


func test_touching_is_where_one_you_know_hears_it() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 2, 5)
	var guard := theirs(m, "enemy_rifleman", 14, 5, 0)
	m.look_round()
	var those := m.touching(s.id, "distract")
	for hex in m.places(s.id, "distract"):
		same(hex in those, m.preview(s.id, "distract", hex).hears == [guard.id], "hex %d" % hex)
	yes(those.size() > 0 and those.size() < m.places(s.id, "distract").size(), "some of them")


func test_a_stone_after_a_move_counts_from_there() -> void:
	for out: bool in [true, false]:  # Out of his view behind the wall, or into it.
		var m := fresh({"lines": [{"kind": "wall", "points": [[1240, 0], [1240, 900]]}]})
		var s := ours(m, "rifleman", 5, 7 if out else 2)
		var guard := theirs(m, "enemy_rifleman", 12, 7, 0)
		m.look_round()
		guard.spotted = true
		guard.group.mark = "!"
		guard.group.knows[s.id] = s.hex
		var there := m.level.at(5, 2 if out else 7)
		var stone := m.level.at(6, 8)
		yes(m.sees(guard.hex, s.hex, false) == out and m.sees(guard.hex, there, false) != out, "the move changes what he sees")
		var hears := [guard.id] if out else []
		same([m.preview(s.id, "distract", stone, there).hears, stone in m.touching(s.id, "distract", there)], [hears, out], "the preview from there")
		m.move(s.id, there)
		same([s.hex, m.preview(s.id, "distract", stone).hears, stone in m.touching(s.id, "distract")], [there, hears, out], "is what it is once he is there")


func test_who_knows_turns_to_a_stone_unless_he_has_someone_in_view() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1240, 0], [1240, 900]]}]})
	var s := ours(m, "rifleman", 5, 2)
	var guard := theirs(m, "enemy_rifleman", 12, 7)
	guard.spotted = true
	Notice.know(m, guard.group, m.level.at(8, 7))
	Notice.settle(m)
	var stone := m.level.at(6, 8)
	same(m.preview(s.id, "distract", stone).hears, [guard.id], "he hears it")
	m.act(s.id, "distract", stone)
	same([guard.group.mark, guard.facing, guard.group.place], ["!", m.level.direction(guard.hex, stone), stone], "and turns to it")
	m = fresh()
	s = ours(m, "rifleman", 5, 7)
	guard = theirs(m, "enemy_rifleman", 12, 7)
	m.look_round()
	Notice.expose(m, s)
	Notice.know(m, guard.group, s.hex, s)
	Notice.settle(m)
	stone = m.level.at(9, 2)
	same(m.preview(s.id, "distract", stone).hears, [], "he has eyes for one of yours")
	yes(stone not in m.touching(s.id, "distract"), "so that is no good place")
	m.act(s.id, "distract", stone)
	same([guard.facing, guard.group.place], [3, s.hex], "nothing happens")
