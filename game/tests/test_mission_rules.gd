extends TestSuite
## Moving, shooting and turns (design, sections 4 and 5), previews, and saving (ADR-061).

const OPEN := {"name": "Test", "cols": 16, "rows": 12}


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := OPEN.duplicate()
	data.merge(parts)
	var m := Mission.on(Level.from_data(data), 1)
	m.is_open = true
	return m


static func place(m: Mission, side: int, type: String, c: int, r: int, facing: int = 0) -> Squad:
	return m.add(side, type, m.level.at(c, r), facing)


static func ours(m: Mission, type: String, c: int, r: int) -> Squad:
	return place(m, Squad.OURS, type, c, r)


static func theirs(m: Mission, type: String, c: int, r: int) -> Squad:
	return place(m, Squad.THEIRS, type, c, r, 3)


static func text(m: Mission) -> String:
	return JSON.stringify(m.to_dict())


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


# Moving


func test_walk_and_sneak_by_distance() -> void:
	for want: Array in [["rifleman", 10, 5], ["gunner", 8, 4], ["scout", 12, 6], ["engineer", 10, 5]]:
		var m := fresh()
		var s := ours(m, want[0], 0, 5)
		var reach := m.reach(s.id)
		same([reach.has(m.level.at(want[1], 5)), reach.has(m.level.at(want[1] + 1, 5))], [true, false], want[0] + " speed")
		same([reach.pace(m.level.at(want[2], 5)), reach.pace(m.level.at(want[2] + 1, 5))], ["sneak", "walk"], want[0] + " sneaks half")
	var odd := SquadType.new()
	odd.speed = 9
	same(odd.sneak(), 5, "half is rounded up")


func test_move() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 2, 5)
	var events := m.move(s.id, m.level.at(2, 7))
	same(events.size(), 1, "one event")
	same([events[0].kind, events[0].id, events[0].pace, events[0].path.size(), events[0].path[0], events[0].path[-1]],
			["move", s.id, "sneak", 3, m.level.at(2, 5), m.level.at(2, 7)], "the event")
	same(s.hex, m.level.at(2, 7), "it is there")
	same(s.facing, m.level.direction(events[0].path[1], s.hex), "it looks the way it moved")


func test_the_path_is_straight() -> void:
	var m := fresh()
	var s := ours(m, "scout", 1, 6)
	var path := m.reach(s.id).path(m.level.at(8, 2))
	var line := m.level.centre(path[-1]) - m.level.centre(path[0])
	for hex in path:
		yes(absi(Geometry.cross(line, m.level.centre(hex) - m.level.centre(path[0]))) <= 100 * Geometry.length(line), "within a metre of the line")


func test_one_move_one_action_and_no_move_after_it() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 2, 5)
	var other := ours(m, "rifleman", 2, 7)
	var enemy := theirs(m, "enemy_rifleman", 9, 5)
	enemy.strength = 100
	same(m.move(s.id, m.level.at(3, 5)).size(), 1, "it moves")
	same([m.move(s.id, m.level.at(4, 5)).size(), m.preview(s.id, "move", m.level.at(4, 5)).problem], [0, "Has moved"], "not twice")
	same(m.act(other.id, "shoot", enemy.id)[0].kind, "shot", "another goes first")
	same(m.act(s.id, "shoot", enemy.id)[0].kind, "shot", "the action waited")
	same([m.act(s.id, "shoot", enemy.id).size(), m.preview(s.id, "shoot", enemy.id).problem], [0, "Has acted"], "no second action")
	same([m.move(other.id, m.level.at(3, 7)).size(), m.reach(other.id).hexes.size()], [0, 0], "no move after an action")
	same(m.turn_to(other.id, 2).size(), 0, "no turning after an action")
	var before := text(m)
	m.move(enemy.id, m.level.at(9, 6))
	m.act(enemy.id, "shoot", s.id)
	same(text(m), before, "an enemy can't be moved")
	enemy.strength = 1
	enemy.hex = m.level.at(0, 0)
	m.end_turn()
	same([m.turn, m.side, m.reach(s.id).hexes.is_empty(), m.preview(s.id, "shoot", enemy.id).problem], [2, 0, false, ""], "all again next turn")


func test_turning_is_free_before_the_action() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 2, 5)
	same(m.turn_to(s.id, 4), [{"kind": "turn", "id": s.id, "facing": 4}] as Array[Dictionary], "it turns")
	yes(m.move(s.id, m.level.at(3, 5)).size() == 1 and m.turn_to(s.id, 1).size() == 1, "before and after moving")


func test_nobody_passes_anyone() -> void:
	var m := fresh({"lines": [{"kind": "wire", "points": [[520, 0], [520, 1720]], "gaps": [{"at": 775, "width": 140}]}]})
	var s := ours(m, "scout", 1, 5)
	yes(m.reach(s.id).has(m.level.at(5, 5)), "through the gap")
	ours(m, "rifleman", 3, 5)
	yes(not m.reach(s.id).has(m.level.at(3, 5)), "a hex holds one person")
	ours(m, "rifleman", 2, 5)
	yes(not m.reach(s.id).has(m.level.at(5, 5)), "a friend in the gap closes it")


func test_the_way_goes_round() -> void:
	var m := fresh({"lines": [{"kind": "wire", "points": [[520, 0], [520, 1300]]}]})
	var s := ours(m, "scout", 2, 7)
	var path := m.reach(s.id).path(m.level.at(3, 7))
	yes(path.size() > 4, "round the end of the wire")
	same(m.reach(s.id).path(m.level.at(15, 0)).size(), 0, "no way that far")
	for i in path.size() - 1:
		yes(path[i + 1] in m.level.next.slice(path[i] * 6, path[i] * 6 + 6), "every step is allowed")


func test_finding_the_way_is_fast() -> void:
	var lines: Array = []
	for i in 9:
		lines.append({"kind": "hedge", "points": [[600 + 640 * i, 300], [600 + 640 * i, 3900]], "gaps": [{"at": 1000 + 200 * i, "width": 300}]})
	var level := Level.from_data({"name": "Large", "cols": 40, "rows": 30, "lines": lines})
	for on_level: Level in [level, Level.from_data({"name": "Open", "cols": 40, "rows": 30})]:
		var m := Mission.on(on_level, 1)
		m.is_open = true
		var s := m.add(Squad.OURS, "scout", on_level.at(20, 15))
		for i in 12:
			m.add(Squad.THEIRS, "enemy_rifleman", on_level.at(3 * i, 2))
		var times: Array[int] = []
		for i in 21:
			var began := Time.get_ticks_usec()
			var reach := m.reach(s.id)
			reach.path(reach.hexes[-1])
			times.append(Time.get_ticks_usec() - began)
		times.sort()
		yes(times[10] < 5000, "less than 5 ms, took %d us" % times[10])


# Shooting


func test_the_shot_table() -> void:
	same(Odds.chance([]), 75, "in the open")
	same(Odds.chance(["light"]), 60, "light cover")
	same(Odds.chance(["heavy"]), 45, "heavy cover")
	same(Odds.chance(["heavy", "heavy", "heavy", "heavy"]), 5, "never below 5")
	for want: Array in [["", 75, "in the open"], ["hedge", 60, "behind a hedge"], ["low_wall", 45, "behind a low wall"], ["wire", 75, "in the open"]]:
		var m := fresh({"lines": [] if want[0] == "" else [{"kind": want[0], "points": [[1600, 500], [1600, 780]]}]})
		var s := ours(m, "rifleman", 2, 4)
		var enemy := theirs(m, "enemy_rifleman", 10, 4)
		var shot := m.preview(s.id, "shoot", enemy.id)
		same([shot.problem, shot.chance, shot.why, shot.min, shot.max], ["", want[1], want[2], 3, 5], "at " + want[0])
	var side := fresh({"lines": [{"kind": "low_wall", "points": [[1600, 500], [1600, 780]]}]})
	var flank := ours(side, "rifleman", 10, 0)
	var behind := theirs(side, "enemy_rifleman", 10, 4)
	var from_side := side.preview(flank.id, "shoot", behind.id)
	same([from_side.chance, from_side.why], [75, "from the side"], "walk round it, and the wall is gone")


func test_range_and_view() -> void:
	for want: Array in [["rifleman", 12], ["scout", 10], ["engineer", 8]]:
		var m := fresh()
		var s := ours(m, want[0], 0, 5)
		var near := theirs(m, "enemy_rifleman", want[1], 5)
		var far := theirs(m, "enemy_rifleman", want[1] + 1, 5)
		same(m.preview(s.id, "shoot", near.id).problem, "", want[0] + " in range")
		same(m.preview(s.id, "shoot", far.id).tip, "%d away, range %d." % [want[1] + 1, want[1]], want[0] + " out of range")
		same(m.act(s.id, "shoot", far.id).size(), 0, "and it doesn't fire")
	same(SquadType.all.gunner.reach, 16, "the machine gun")
	var walled := fresh({"lines": [{"kind": "wall", "points": [[960, 0], [960, 1720]], "gaps": []}]})
	var s := ours(walled, "rifleman", 2, 4)
	var enemy := theirs(walled, "enemy_rifleman", 9, 4)
	same(walled.preview(s.id, "shoot", enemy.id).problem, "No view", "no shot through a wall")
	same(walled.preview(s.id, "shoot", s.id).problem, "No target", "not at yourself")


func test_through_a_window() -> void:
	var house := {"id": "house", "x": 1120, "y": 428, "w": 480, "d": 417, "windows": [{"side": "w", "at": 208}]}
	var m := fresh({"houses": [house]})
	var s := ours(m, "rifleman", 2, 4)
	var enemy := theirs(m, "enemy_rifleman", 7, 4)
	var shot := m.preview(s.id, "shoot", enemy.id)
	same([shot.problem, shot.chance, shot.why], ["", 45, "behind a window"], "at the window")
	enemy.hex = m.level.at(8, 4)
	same(m.preview(s.id, "shoot", enemy.id).chance, 75, "deeper in the room")
	enemy.hex = m.level.at(7, 5)
	s.hex = m.level.at(2, 7)
	same(m.preview(s.id, "shoot", enemy.id).problem, "No view", "beside the window")


func test_crops_hide_who_keeps_low() -> void:
	var m := fresh({"ground": [{"kind": "crops", "points": [[1000, 500], [1800, 500], [1800, 800], [1000, 800]]}]})
	var s := ours(m, "rifleman", 2, 4)
	var enemy := theirs(m, "enemy_rifleman", 8, 4)
	same(m.preview(s.id, "shoot", enemy.id).problem, "No view", "still in the crops")
	enemy.pace = "sneak"
	same(m.preview(s.id, "shoot", enemy.id).problem, "No view", "sneaking")
	enemy.pace = "walk"
	same(m.preview(s.id, "shoot", enemy.id).chance, 60, "walking")
	enemy.pace = ""
	enemy.attacked = true
	same(m.preview(s.id, "shoot", enemy.id).chance, 60, "after an attack")
	enemy.attacked = false
	s.hex = m.level.at(7, 4)
	same(m.preview(s.id, "shoot", enemy.id).chance, 60, "right next to it")


func test_damage_and_strength() -> void:
	same(["rifleman", "gunner", "engineer", "scout", "enemy_rifleman", "enemy_gunner"].map(func(t: String) -> int: return SquadType.all[t].strength),
			[10, 10, 10, 8, 6, 6], "strength")
	var found := {}
	for type: String in ["rifleman", "scout"]:
		for i in 200:
			var m := fresh()
			m.seed_number = i
			var s := ours(m, type, 2, 4)
			var enemy := theirs(m, "enemy_rifleman", 6, 4)
			var shot := m.act(s.id, "shoot", enemy.id)[0]
			same(m.drawn, 2, "every shot draws two numbers")
			same(enemy.strength, 6 - int(shot.damage), "it loses that")
			if shot.hit == 1:
				found["%s %d" % [type, shot.damage]] = true
			else:
				same(shot.damage, 0, "a miss does nothing")
	var all := found.keys()
	all.sort()
	same(all, ["rifleman 3", "rifleman 4", "rifleman 5", "scout 3"], "3 to 5, from scouts always 3")


func test_the_target_turns_and_falls() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 6, 4)
	var enemy := place(m, Squad.THEIRS, "enemy_rifleman", 10, 4, 0)
	enemy.strength = 50
	var events := m.act(s.id, "shoot", enemy.id)
	same(kinds(events), ["shot", "turn"], "hit or missed, it turns")
	same([enemy.facing, s.facing], [3, 0], "to each other")
	enemy.strength = 1
	s.start_turn()
	while not enemy.is_out():
		events = m.act(s.id, "shoot", enemy.id)
		s.start_turn()
	same(kinds(events), ["shot", "out"], "at 0 it is out")
	same(m.targets(s.id).size(), 0, "and no target any more")
	yes(m.reach(s.id).has(enemy.hex), "its hex is free")


# The enemy's turn


func test_the_enemy_takes_the_best_shot() -> void:
	var m := fresh({"lines": [{"kind": "low_wall", "points": [[640, 0], [640, 700]]}]})
	var hidden := ours(m, "rifleman", 3, 4)
	var bare := ours(m, "rifleman", 5, 8)
	theirs(m, "enemy_rifleman", 10, 4)
	var events := m.end_turn()
	same(kinds(events).slice(0, 2), ["side", "shot"], "it shoots")
	same([events[1].target, events[1].chance], [bare.id, 75], "at the one in the open")
	same([events[-1].kind, events[-1].side, events[-1].turn], ["side", 0, 2], "and then it is your turn")
	bare.strength = 0
	events = m.end_turn()
	same([events[1].target, events[1].chance], [hidden.id, 45], "45% is enough")


func test_the_enemy_needs_45() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 3, 4)
	theirs(m, "enemy_rifleman", 10, 4)
	var numbers := Odds.numbers
	Odds.numbers = numbers.duplicate()
	Odds.numbers.base = 44
	same(kinds(m.end_turn()), ["side", "watch", "side"], "44% is not enough, so it watches")
	Odds.numbers.base = 45
	same(kinds(m.end_turn()).slice(0, 2), ["side", "shot"], "45% is")
	Odds.numbers = numbers
	yes(s.strength > 0, "still there")


func test_who_is_out_does_nothing() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 3, 4)
	theirs(m, "enemy_rifleman", 10, 4).strength = 0
	same(kinds(m.end_turn()), ["side", "side"], "no shot")
	s.strength = 0
	same([m.move(s.id, m.level.at(4, 4)).size(), m.preview(s.id, "move", m.level.at(4, 4)).problem], [0, "Is out"], "no move")


# Previews


func test_a_preview_says_who_can_shoot_there() -> void:
	var m := fresh({"lines": [{"kind": "low_wall", "points": [[640, 500], [640, 780]]}]})
	var s := ours(m, "rifleman", 3, 6)
	var front := theirs(m, "enemy_rifleman", 10, 4)
	var flank := theirs(m, "enemy_rifleman", 3, 0)
	theirs(m, "enemy_rifleman", 15, 11).type = SquadType.all.engineer
	var shown := m.preview(s.id, "move", m.level.at(3, 4))
	same([shown.problem, shown.from, shown.pace, shown.path.size()], ["", m.level.at(3, 4), "sneak", 3], "the move")
	same(shown.threats.map(func(t: Dictionary) -> Array: return [t.id, t.chance, t.why]), [[flank.id, 75, "from the side"], [front.id, 45, "behind a low wall"]], "who can shoot there, the best first")
	var shot := m.preview(s.id, "shoot", front.id, m.level.at(3, 4))
	same([shot.problem, shot.chance, shot.path, shot.threats], ["", 75, shown.path, shown.threats], "move and shoot")
	same(m.targets(s.id, m.level.at(3, 4)).map(func(t: Dictionary) -> int: return t.chance), [75, 75, 0], "the tags from there")
	same(m.preview(s.id, "shoot", front.id, m.level.at(15, 0)).problem, "Too far", "too far")


func test_preview_and_result_agree() -> void:
	var level := Level.named("test_yard")
	var free: Array = range(level.count).filter(level.can_stand)
	var types := [["rifleman", "gunner", "scout", "engineer"], ["enemy_rifleman", "enemy_gunner"]]
	var shots := 0
	var enemy_shots := 0
	for i in 1000:
		var luck := [0]
		var pick := func(below: int) -> int:
			luck[0] += 1
			return Odds.draw(i, luck[0]) % below
		var m := Mission.on(level, i)
		m.is_open = true
		for n in 8:
			var hex: int = free[pick.call(free.size())]
			if m.soldiers.all(func(s: Squad) -> bool: return s.hex != hex):
				var side: int = n % 2
				var s := m.add(side, types[side][pick.call(types[side].size())], hex, pick.call(6))
				s.strength = 1 + pick.call(s.type.strength)
				s.pace = ["", "sneak", "walk"][pick.call(3)] if side == 1 else ""
		var s: Squad = m.soldiers[0]
		var before := text(m)
		var reach := m.reach(s.id)
		var from := s.hex if reach.hexes.is_empty() or pick.call(3) == 0 else reach.hexes[pick.call(reach.hexes.size())]
		var targets := m.targets(s.id, from)
		targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chance > b.chance)
		var target: int = targets[0].id
		var shown := m.preview(s.id, "shoot", target, from)
		var stay := m.preview(s.id, "move", from)
		if text(m) != before:
			failures.append("%d: a preview changed the state" % i)
		if from != s.hex:
			var moved := m.move(s.id, from)[0]
			same([moved.path, moved.pace], [stay.path, stay.pace], "%d: the move" % i)
		var copy := Mission.from_dict(m.to_dict(), level)
		var events := m.act(s.id, "shoot", target)
		same(events.is_empty(), shown.problem != "", "%d: whether it can" % i)
		same([shown.chance, shown.min, shown.max], [targets[0].chance, targets[0].min, targets[0].max], "%d: the tag" % i)
		if not events.is_empty():
			shots += 1
			var shot := events[0]
			same([shot.chance, shot.why], [shown.chance, shown.why], "%d: the shot" % i)
			yes(shot.damage == 0 if shot.hit == 0 else shot.damage >= shown.min and shot.damage <= shown.max, "%d: the damage" % i)
			same(shot.hit == 1, Odds.draw(i, 1) % 100 < int(shown.chance), "%d: the first number decides" % i)
		# Who only moves is shot at in the enemy's turn with the chances the preview of the move gave.
		if stay.problem != "":
			continue
		var changed := {}  # Who moved or was pinned earlier in that turn.
		for e in copy.end_turn():
			if e.kind in ["pinned", "move"]:
				changed[e.id] = true
			if e.kind == "shot" and e.target == s.id:
				enemy_shots += 1
				var threat: Array = stay.threats.filter(func(t: Dictionary) -> bool: return t.id == e.id)
				if changed.has(s.id):
					same(threat.size() == 1 and e.chance == mini(100, threat[0].chance + 25), true, "%d: the threat, once pinned" % i)
				elif not changed.has(e.id):
					same(threat.size() == 1 and threat[0].chance == e.chance and threat[0].why == e.why, true, "%d: the threat" % i)
	yes(shots > 200 and enemy_shots > 50, "enough really happened: %d shots, %d by the enemy" % [shots, enemy_shots])


# Chance and saving


func test_chance_is_fair() -> void:
	for start: int in [0, 1, 9007199254740993, -5]:
		var hits := 0
		for i in 10000:
			if Odds.draw(start, i + 1) % 100 < 75:
				hits += 1
		yes(absi(hits - 7500) < 200, "75%% of the numbers of seed %d: %d" % [start, hits])
	var first := 0
	for s in 10000:
		if Odds.draw(s, 1) % 100 < 75:
			first += 1
	yes(absi(first - 7500) < 200, "75%% of the first numbers of all seeds: %d" % first)
	same([Odds.draw(1, 1), Odds.draw(9007199254740993, 7), Odds.draw(-5, 2)], [471279212, 2287998124, 2707839688], "the same on every machine, or old saves change")
	yes(Odds.draw(9007199254740993, 1) != Odds.draw(9007199254740992, 1), "large seeds differ too")


## Plays some turns by a fixed recipe, and gives all events as text.
static func play(m: Mission, turns: int) -> String:
	var all: Array = []
	for t in turns:
		for s in m.soldiers:
			if s.side != Squad.OURS or s.is_out():
				continue
			var reach := m.reach(s.id)
			if not reach.hexes.is_empty():
				all.append_array(m.move(s.id, reach.hexes[Odds.draw(m.turn, s.id) % reach.hexes.size()]))
			for tag in m.targets(s.id):
				all.append_array(m.act(s.id, "shoot", tag.id))
		all.append_array(m.end_turn())
	return JSON.stringify(all)


func test_through_json_and_on() -> void:
	for start: int in [7, 9007199254740993, 9223372036854775807, -9223372036854775807]:
		var m := Mission.start("test_yard", start)
		play(m, 3)
		var s := m.soldiers[1]
		if not s.is_out():
			m.move(s.id, m.reach(s.id).hexes[-1])
		var back := Mission.from_dict(JSON.parse_string(text(m)))
		same(text(back), text(m), "the same state, seed %d" % start)
		same([back.seed_number, back.level == m.level, back.drawn > 0], [start, true, true], "the seed, the level and the counter")
		same(play(back, 4), play(m, 4), "and it goes on the same")
		same(text(back), text(m), "to the same end")


func test_the_same_seed_gives_the_same_mission() -> void:
	var a := Mission.start("test_yard", 42)
	var b := Mission.start("test_yard", 42)
	var told := play(a, 8)
	same(play(b, 8), told, "twice the same")
	same(text(a), text(b), "and the same state")
	yes("\"shot\"" in told, "with shots")
	yes(play(Mission.start("test_yard", 43), 8) != told, "another seed is another mission")


# The code


func test_the_new_game_never_uses_the_old() -> void:
	var old := RegEx.create_from_string("\\b(Battle|Unit|Order|AI|Forecast|BattleScreen)\\b")
	var comment := RegEx.create_from_string("(?m)(^|\\s)#.*$")
	yes(old.search("var x: Unit") != null and old.search("UnitType") == null, "the search works")
	var files := scripts("res://sim/mission") + scripts("res://sim/campaign") + scripts("res://view/mission")
	yes(files.size() >= 8, "it reads the files")
	for file: String in files:
		var found := old.search(comment.sub(FileAccess.get_file_as_string(file), "", true))
		same(found.get_string() if found else "", "", file)


static func scripts(folder: String) -> Array:
	if not DirAccess.dir_exists_absolute(folder):
		return []
	var list: Array = []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			list.append(folder + "/" + file)
	for inner in DirAccess.get_directories_at(folder):
		list.append_array(scripts(folder + "/" + inner))
	return list
