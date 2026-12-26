extends TestSuite
## A tank: as wide as a street, deaf and loud, and only a charge or a grenade from close by stops it (design, section 6).


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 30, "rows": 16}
	data.merge(parts)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func theirs(m: Mission, type: String, c: int, r: int, facing: int = 3) -> Squad:
	return m.add(Squad.THEIRS, type, m.level.at(c, r), facing)


static func tank(m: Mission, c: int, r: int, facing: int = 3, stops: Array = []) -> Squad:
	var t := theirs(m, "enemy_tank", c, r, facing)
	for stop: Array in stops:
		t.route.append(Vector2i(m.level.at(stop[0], stop[1]), stop[2] if stop.size() > 2 else -1))
	return t


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


# Its body


func test_it_takes_up_seven_hexes() -> void:
	var m := fresh()
	ours(m, "engineer", 7, 6)
	var t := tank(m, 10, 6)
	m.look_round()
	var reach := m.reach(0)
	for hex in m.level.count:
		if m.level.distance(hex, t.hex) <= 1:
			yes(not reach.has(hex), "nobody comes there")
	yes(reach.has(m.level.at(8, 6)) and reach.has(m.level.at(12, 6)), "but right in front of it and behind it")
	m.soldiers[0].hex = m.level.at(8, 6)
	same(m.preview(0, "charge", m.level.at(9, 6)).problem, "No room", "nor does a charge")
	t.strength = 0
	yes(not m.reach(0).has(t.hex) and not m.reach(0).has(m.level.at(9, 6)), "the wreck stays where it is")


func test_nobody_sees_or_shoots_through_it() -> void:
	var m := fresh()
	ours(m, "rifleman", 7, 6, "Harker")
	var t := tank(m, 10, 6, 0)
	var guard := theirs(m, "enemy_rifleman", 13, 6, 3)
	m.look_round()
	yes(not m.sees(m.soldiers[0].hex, guard.hex, false) and not guard.spotted, "it stands between them")
	yes(m.level.at(7, 6) not in m.red(guard.id).dark and m.is_hidden(0), "so he is hidden behind it")
	yes(m.sees(m.soldiers[0].hex, t.hex, false) and m.sees(m.level.at(7, 9), guard.hex, false), "he sees the tank, and from the side the guard")
	t.strength = 0
	yes(not m.sees(m.soldiers[0].hex, guard.hex, false), "the wreck does the same")


func test_it_goes_only_where_it_has_room() -> void:
	# A wall with a gap of one hex.
	for type: String in ["enemy_rifleman", "enemy_tank"]:
		var m := fresh({"lines": [{"kind": "low_wall", "points": [[1800, 0], [1800, 2245]], "gaps": [{"at": 914, "width": 160}]}]})
		var who := theirs(m, type, 8, 6, 0)
		who.route = [Vector2i(who.hex, -1), Vector2i(m.level.at(13, 6), -1)]
		m.end_turn()
		same(who.hex == m.level.at(13, 6), type == "enemy_rifleman", "%s, now at column %d" % [type, m.level.column(who.hex)])


# What you know of it, and what it knows of you


func test_you_always_hear_where_it_is() -> void:
	var m := fresh({"houses": [{"id": "h", "x": 520, "y": 289, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}]})
	ours(m, "scout", 1, 3, "Corin")
	var t := tank(m, 20, 3, 3, [[20, 3], [16, 3], [20, 3]])
	m.look_round()
	yes(not m.sees(m.soldiers[0].hex, t.hex, false) and t.spotted, "behind a house, and known")
	same(m.ghosts().map(func(g: Dictionary) -> Array: return [g.id, g.hex]), [[1, m.level.at(16, 3)]], "and where it will be")
	var move: Array = m.end_turn().filter(func(e: Dictionary) -> bool: return e.kind == "move")
	same([move.size(), move[0].path.size()], [1, 5], "all of its way is told")
	same([t.hex, t.spotted], [m.ghosts()[0].path[0], true], "it is still known")


func test_its_engine_drowns_small_noises() -> void:
	var m := fresh()
	ours(m, "rifleman", 10, 9, "Harker")
	var guard := theirs(m, "enemy_rifleman", 10, 12, 1)
	var t := tank(m, 10, 5, 5)
	m.look_round()
	var walk := m.level.at(16, 7)
	yes(m.preview(0, "distract", m.level.at(10, 10)).hears.is_empty() == (m.level.distance(t.hex, m.level.at(10, 10)) <= 5), "near it nobody hears a knock")
	same(m.preview(0, "distract", m.level.at(11, 9)).noise, [], "and it says so")
	same(m.preview(0, "distract", m.level.at(12, 13)).hears, [guard.id], "further away a stone is heard as always, but not by the crew")
	yes(walk >= 0 and not Senses.hears(m, t, 2, m.level.at(16, 5)) and Senses.hears(m, t, 3, m.level.at(16, 5)), "the crew only hears shots")
	yes(Senses.hears(m, guard, 3, m.soldiers[0].hex), "a shot is never drowned")
	t.strength = 0
	same(m.preview(0, "distract", m.level.at(11, 9)).hears, [guard.id], "once it is a wreck it is quiet")


func test_it_sees_to_its_front_and_drives_on_at_a_question_mark() -> void:
	var m := fresh()
	var harker := ours(m, "rifleman", 6, 6, "Harker")
	var t := tank(m, 13, 6, 3, [[13, 6], [16, 8], [19, 8]])
	m.look_round()
	yes(harker.hex in m.red(1).light and m.level.at(12, 6) not in m.red(1).dark and m.level.at(17, 6) not in m.red(1).light, "only to its front, and not under itself")
	m.end_turn()
	same([t.hex, t.group.mark], [m.level.at(16, 8), ""], "it goes on with its round")


func test_it_drives_over_nobody() -> void:
	var m := fresh({"ground": [{"kind": "bushes", "points": [[900, 700], [1300, 700], [1300, 1000], [900, 1000]]}]})
	var harker := ours(m, "rifleman", 6, 6, "Harker")
	var t := tank(m, 12, 6, 3, [[12, 6], [7, 6]])
	m.look_round()
	yes(m.is_hidden(0), "he lies in the bushes")
	same(Array(m.risks(0).later), [t.id], "but it comes his way, and that is told")
	m.end_turn()
	same([m.level.distance(t.hex, harker.hex), harker.strength, harker.exposed, t.group.mark], [2, 10, true, "!"], "it stops right in front of him, and knows")
	t.group.mark = ""
	t.group.knows = {}
	harker.strength = 0
	harker.down_till = 9
	m.end_turn()
	same(m.level.distance(t.hex, harker.hex), 2, "nor does it drive over who is down")


func test_a_friend_in_its_way_stops_it() -> void:
	var m := fresh()
	var t := tank(m, 12, 6, 3, [[12, 6], [8, 6], [4, 6]])
	var guard := theirs(m, "enemy_rifleman", 9, 6, 0)
	m.end_turn()
	same([t.hex, t.errand], [m.level.at(11, 6), "back"], "until there")
	guard.hex = m.level.at(20, 2)
	m.end_turn()
	same(t.hex, m.level.at(8, 6), "and then on, without leaving out a stop")


# What it does


func test_it_shoots_only_to_its_front_and_turning_takes_its_turn() -> void:
	var m := fresh()
	m.alarm = Alarm.new()
	m.alarm.state = Alarm.ALARM
	m.alarm.heard = 1
	var harker := ours(m, "rifleman", 17, 6, "Harker")
	harker.exposed = true
	var t := tank(m, 10, 6, 3)
	t.group.mark = "!"
	t.group.knows = {0: harker.hex}
	t.group.place = harker.hex
	m.look_round()
	same(m.preview(0, "distract", m.level.at(17, 7)).threats, [], "he is behind it")
	var events := m.end_turn()
	yes("shot" not in kinds(events) and "suppress" not in kinds(events), "so it can't shoot")
	same(t.facing, 0, "but turns")
	same(m.preview(0, "distract", m.level.at(17, 7)).threats.map(func(x: Dictionary) -> int: return x.id), [1], "now it can")
	events = m.end_turn()
	yes("shot" in kinds(events), "and does")


func test_ten_hexes_away_it_harms_nobody() -> void:
	for far: int in [10, 11]:
		var m := fresh()
		m.alarm = Alarm.new()
		m.alarm.state = Alarm.ALARM
		m.alarm.heard = 1
		var harker := ours(m, "rifleman", 5 + far, 6, "Harker")
		harker.exposed = true
		var t := tank(m, 5, 6, 0)
		t.group.mark = "!"
		t.group.knows = {0: harker.hex}
		t.group.place = harker.hex
		m.look_round()
		same(m.preview(0, "distract", m.level.at(5 + far, 7)).threats.size(), 1 if far == 10 else 0, "%d hexes away" % far)


func test_its_gun_pins_two() -> void:
	var m := fresh()
	m.alarm = Alarm.new()
	m.alarm.state = Alarm.ALARM
	m.alarm.heard = 1
	for i in 2:
		ours(m, "rifleman", 20, 6 + i).exposed = true
	var t := tank(m, 10, 6, 0)
	t.group.mark = "!"
	t.group.knows = {0: m.soldiers[0].hex, 1: m.soldiers[1].hex}
	m.look_round()
	yes("suppress" in kinds(m.end_turn()) and m.soldiers[0].pinned and m.soldiers[1].pinned, "both")


func test_in_the_alarm_it_drives_to_its_post() -> void:
	var m := fresh()
	m.alarm = Alarm.new()
	var t := tank(m, 20, 6, 3, [[20, 6], [24, 6]])
	t.alarm_post = Vector2i(m.level.at(12, 6), 3)
	ours(m, "rifleman", 2, 14)
	Notice.know(m, t.group, m.level.at(2, 14))
	for i in 3:
		m.end_turn()
	same([t.hex, t.facing, t.watching], [m.level.at(12, 6), 3, true], "and waits there")


# What harms it


func test_bullets_and_hands_do_nothing() -> void:
	var m := fresh()
	for type: String in ["rifleman", "gunner", "scout", "engineer"]:
		ours(m, type, 12, 5 + m.soldiers.size())
	var t := tank(m, 10, 6, 3)
	var guard := theirs(m, "enemy_rifleman", 10, 8, 3)
	m.look_round()
	for id in 4:
		for action in m.soldiers[id].type.actions:
			if action in Tank.HARMLESS:
				same(m.preview(id, action, t.id).problem, "Armoured", action)
				yes(m.act(id, action, t.id).is_empty(), "and nothing happens")
	for skill: String in ["knife", "pull"]:
		m.soldiers[2].learn(skill)
		same(m.preview(2, skill, t.id).problem, "Armoured", skill)
		yes(m.act(2, skill, t.id).is_empty() and not m.within_reach(2, skill).has(t.id), "and nothing happens")
	same(m.preview(2, "observe", t.id).problem, "", "but he can observe it")
	same(m.preview(1, "suppress", guard.id).hits.map(func(h: Dictionary) -> int: return h.id), [guard.id], "nor is it pinned beside someone who is")
	var lane := m.lane_target(m.level.at(12, 9), 0)
	m.soldiers[1].lane = Plans.lane_hexes(m, lane)
	same(Deeds._lanes_at(m, t).size(), 0, "a fire lane leaves it alone")


func test_a_grenade_from_right_beside_or_behind_it() -> void:
	# Where he stands, and whether it helps. It looks west.
	for case: Array in [[8, 6, false], [12, 6, true], [11, 4, true], [13, 6, false]]:
		var m := fresh()
		m.alarm = Alarm.new()
		ours(m, "rifleman", case[0], case[1], "Harker")
		var t := tank(m, 10, 6, 3)
		m.look_round()
		var shown := m.preview(0, "grenades", t.hex)
		same(shown.hits.map(func(h: Dictionary) -> Array: return [h.id, h.min]), [[t.id, 3]] if case[2] else [], "from %d,%d" % [case[0], case[1]])
		same(shown.problem, "" if case[2] else "Armoured", "and why not")
		same(m.touching(0, "grenades").has(t.hex), case[2], "and it is marked")
		var events := m.act(0, "grenades", t.hex)
		same([t.is_out(), "out" in kinds(events)], [case[2], case[2]], "so it does")
		same(m.soldiers[0].strength, 10, "and he isn't hurt himself")


func test_a_grenade_on_a_tank_is_for_who_stands_beside_it() -> void:
	var m := fresh()
	ours(m, "rifleman", 5, 6, "Harker")
	var t := tank(m, 10, 6, 3)
	var other := theirs(m, "enemy_rifleman", 8, 6)
	m.look_round()
	var shown := m.preview(0, "grenades", m.level.at(9, 6))
	same([shown.problem, shown.hits.size()], ["", 1], "the one beside it")
	m.act(0, "grenades", m.level.at(9, 6))
	same([other.strength, t.strength], [3, 3], "and it doesn't touch the tank")


func test_a_charge_under_it_or_next_to_it() -> void:
	for far: int in [0, 1, 2, 3]:
		var m := fresh()
		ours(m, "engineer", 2, 2, "Marek")
		var t := tank(m, 10, 6, 3)
		m.charges.append({"hex": m.level.at(10 + far, 6), "turn": 0, "job": 0})
		m.look_round()
		same(m.preview(0, "set_off", m.level.at(10 + far, 6)).hits.size(), 1 if far < 3 else 0, "%d from its middle" % far)
		m.act(0, "set_off", m.level.at(10 + far, 6))
		same(t.is_out(), far < 3, "and it is a wreck")


func test_it_drives_onto_a_tripwire() -> void:
	var m := fresh()
	ours(m, "rifleman", 2, 2, "Harker")
	var t := tank(m, 14, 6, 3, [[14, 6], [9, 6]])
	m.traps.append({"hex": m.level.at(10, 7), "id": 0})
	m.look_round()
	var events := m.end_turn()
	yes("trap_fires" in kinds(events) and t.is_out() and m.traps.is_empty(), "its tracks are wide enough")


func test_its_loss_is_a_missing_report() -> void:
	var m := fresh()
	m.alarm = Alarm.new()
	ours(m, "engineer", 2, 2, "Marek")
	var t := tank(m, 20, 6, 0)
	m.look_round()
	t.strength = 0
	for i in 4:
		m.end_turn()
	same(m.alarm.signs, 1, "one sign, as for anyone")


func test_a_mission_with_one_is_saved_as_it_is() -> void:
	var m := Mission.start("brannock", 3, {"set": 1})
	same(m.tanks.size(), 1, "it is in the second set")
	m.end_turn()
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	same(back.tanks, [back.soldiers[m.tanks[0].id]] as Array[Squad], "and still one")
	for i in 5:
		same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "and goes on the same")
	same(Mission.start("brannock", 3, {"set": 0}).tanks.size(), 0, "the first set has none")


func test_every_tank_in_a_mission_has_room_where_it_stops() -> void:
	for file in DirAccess.get_files_at("res://data/missions"):
		var id := file.get_basename()
		for i in maxi(1, Setup.sets(id)):
			var m := Mission.start(id, 1, {"set": i})
			for t in m.tanks:
				var full := Tank.no_room(m)
				for stop in t.route + ([t.alarm_post] if t.alarm_post.x >= 0 else []):
					yes(not full[stop.x], "%s, set %d: room at %d,%d" % [id, i, m.level.column(stop.x), stop.x / m.level.cols])
