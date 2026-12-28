extends TestSuite
## Geese that cackle at whoever comes near (design, section 6).

const AT := [15, 6]


## An open field with a flock at (15,6). Nobody is on it yet.
static func field(more: Dictionary = {}, flocks: Array = [AT], alarm: bool = false) -> Mission:
	var data := {"name": "Test", "cols": 40, "rows": 14}
	data.merge(more)
	var mission := {"name": "Test", "soldiers": [], "enemies": [], "geese": flocks}
	if alarm:
		mission.alarm = {}
	return Mission.from_data(mission, 1, Level.from_data(data))


static func ours(m: Mission, c: int, r: int, type: String = "rifleman") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0)


static func theirs(m: Mission, c: int, r: int, facing: int = 0, type: String = "enemy_rifleman") -> Squad:
	return m.add(Squad.THEIRS, type, m.level.at(c, r), facing)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


static func cackles(events: Array[Dictionary]) -> int:
	return kinds(events).count("cackle")


func test_nobody_walks_onto_them_and_they_are_no_cover() -> void:
	var m := field()
	var flock := m.level.at(15, 6)
	var s := ours(m, 12, 6)
	yes(not m.level.can_stand(flock) and not m.reach(s.id).has(flock), "their hex is taken")
	same([m.level.cover(m.level.at(14, 6), m.level.at(20, 6)).cover, m.sees(m.level.at(12, 6), m.level.at(20, 6), false)], ["", true], "no cover, and one sees over them")
	yes(field({}, []).level.can_stand(flock), "without them it is free")
	yes(m.changes.is_empty(), "nothing was broken")


func test_a_walk_sets_them_off_from_two_hexes_and_a_sneak_from_one() -> void:
	for case: Array in [[8, 9, 18, 9, 0, "a walk 3 hexes off"], [8, 8, 18, 8, 1, "a walk 2 hexes off"], [12, 8, 16, 8, 0, "a sneak 2 hexes off"], [12, 7, 16, 7, 1, "a sneak right beside them"]]:
		var m := field()
		var s := ours(m, case[0], case[1])
		var to := m.level.at(case[2], case[3])
		var shown := m.preview(s.id, "move", to)
		same(shown.pace, "walk" if "walk" in case[5] else "sneak", case[5])
		if case[4] == 1:
			# It would go round, so take the straight way.
			var path := m.reach(s.id).path(to)
			same(Geese.on_way(m, path, shown.pace).size(), 1, case[5])
			m._events = []
			Deeds.walk(m, s, path, shown.pace)
			same(cackles(m._events), 1, "%s: once" % case[5])
		else:
			same([shown.cackles, cackles(m.move(s.id, to))], [[], 0], case[5])


func test_a_way_goes_round_them_when_it_can() -> void:
	var m := field()
	var s := ours(m, 13, 5)
	var to := m.level.at(17, 5)
	yes(not Geese.on_way(m, m.reach(s.id).path(to), "sneak").is_empty(), "straight on would set them off")
	var shown := m.preview(s.id, "move", to)
	same([shown.cackles, shown.pace], [[], "sneak"], "a hex further round")
	same(cackles(m.move(s.id, to)), 0, "and he does what it shows")
	m = field()
	s = ours(m, 13, 5)
	m.flocks[0].till = 1
	same(m.preview(s.id, "move", to).path, m.reach(s.id).path(to), "a quiet flock is no reason")
	m = field()
	s = ours(m, 13, 6)
	shown = m.preview(s.id, "move", m.level.at(16, 6))
	same(shown.cackles, [{"at": m.level.at(15, 6), "step": 1}], "who ends beside them can't help it")
	same(shown.cackles.size(), 1, "and it says so")


func test_who_hears_it_does_as_after_a_stone() -> void:
	var m := field()
	var s := ours(m, 5, 6)
	var near := theirs(m, 24, 6)
	var far := theirs(m, 25, 6)
	var old := theirs(m, 20, 11)
	old.stays = true
	var knows := theirs(m, 20, 1)
	knows.group.mark = "!"
	m.look_round()
	var to := m.level.at(13, 6)
	var shown := m.preview(s.id, "move", to)
	same(shown.cackles, [{"at": m.level.at(15, 6), "step": 8}], "the first tap says which, and where on the way")
	same(shown.noise.back(), {"level": 2, "at": m.level.at(15, 6), "reach": 9}, "and how far")
	same(shown.hears, [near.id, old.id, knows.id], "and who of those you know")
	var events := m.move(s.id, to)
	same([cackles(events), events.filter(func(e: Dictionary) -> bool: return e.kind == "cackle")[0]], [1, {"kind": "cackle", "at": m.level.at(15, 6)}], str(kinds(events)))
	same([near.group.mark, near.facing, near.errand, near.group.place], ["?", 3, "go", m.level.at(15, 6)], "9 hexes away: he turns and comes to the flock")
	same([far.group.mark, far.facing], ["", 0], "10 is too far")
	same([old.group.mark, m.level.in_front(old.hex, old.facing, m.level.at(15, 6)), old.errand], ["?", true, ""], "an old hand only turns")
	same([knows.group.mark, m.level.in_front(knows.hex, knows.facing, m.level.at(15, 6))], ["!", true], "who knows turns, and still knows")
	yes(not s.exposed, "it doesn't give him away")
	s.hex = m.level.at(0, 0)
	m.end_turn()
	yes(m.level.distance(near.hex, m.level.at(15, 6)) <= 1, "he stands beside them")
	same(old.hex, m.level.at(20, 11), "the old hand stays")


func test_a_preview_only_tells_of_who_you_know() -> void:
	var m := field({"houses": [{"id": "house", "x": 2840, "y": 150, "w": 480, "d": 1112, "doors": [{"side": "e", "at": 208}]}]})
	var s := ours(m, 5, 6)
	var hidden := theirs(m, 22, 6)
	m.look_round()
	var shown := m.preview(s.id, "move", m.level.at(13, 6))
	same([shown.cackles.size(), shown.hears], [1, []], "he is behind the walls, and nobody has seen him")
	m.move(s.id, m.level.at(13, 6))
	same(hidden.group.mark, "?", "but he hears it")


func test_what_the_preview_says_of_hiding_holds() -> void:
	var differs := 0
	for facing in 6:
		for r in [2, 4, 8, 10]:
			for c in [10, 12, 14, 16, 18]:
				var m := field()
				var s := ours(m, 9, 7)
				theirs(m, 20, 6, facing)
				m.look_round()
				if not m.reach(s.id).has(m.level.at(c, r)):
					continue
				var shown := m.preview(s.id, "move", m.level.at(c, r))
				var events := m.move(s.id, m.level.at(c, r))
				same(cackles(events), shown.cackles.size(), "%d,%d facing %d: cackles" % [c, r, facing])
				same(1 if m.is_hidden(s.id) else 0, shown.hidden, "%d,%d facing %d: hidden" % [c, r, facing])
				differs += shown.cackles.size()
	yes(differs > 10, "and it often does cackle: %d" % differs)


func test_afterwards_they_are_quiet_for_two_turns_of_the_enemy() -> void:
	var m := field()
	var s := ours(m, 13, 6)
	same(cackles(m.move(s.id, m.level.at(14, 6))), 1, "off they go")
	var other := ours(m, 13, 8)
	same(cackles(m.move(other.id, m.level.at(14, 7))), 0, "not twice")
	m.end_turn()
	same([Array(Geese.ready(m)), cackles(m.move(s.id, m.level.at(15, 5)))], [[], 0], "nor in your next turn")
	m.end_turn()
	same(Array(Geese.ready(m)), [m.level.at(15, 6)], "then they mind again")
	same(m.preview(s.id, "move", m.level.at(15, 7)).cackles.size(), 1, "and it says so")


func test_a_stone_among_them_is_heard_as_far_as_they_are() -> void:
	for spot: Array in [[15, 6], [16, 6]]:
		var m := field()
		var s := ours(m, 9, 6)
		var foe := theirs(m, 24, 6)
		m.look_round()
		var at := m.level.at(spot[0], spot[1])
		yes(at in m.places(s.id, "distract") and at in m.touching(s.id, "distract"), "he can throw it there, and somebody hears it")
		var shown := m.preview(s.id, "distract", at)
		same([shown.cackles, shown.noise, shown.hears], [[{"at": m.level.at(15, 6), "step": 1}], [{"level": 2, "at": m.level.at(15, 6), "reach": 9}], [foe.id]], "one noise, from the flock")
		var events := m.act(s.id, "distract", at)
		same([cackles(events), kinds(events).count("noise"), foe.group.mark, foe.group.place], [1, 1, "?", m.level.at(15, 6)], "%s: he comes to them" % [spot])
	var m := field()
	var s := ours(m, 9, 6)
	theirs(m, 24, 6)
	m.look_round()
	same([m.preview(s.id, "distract", m.level.at(17, 6)).cackles, m.preview(s.id, "distract", m.level.at(17, 6)).noise[0].reach], [[], 7], "two hexes off is an ordinary stone")
	m.flocks[0].till = 1
	same(m.preview(s.id, "distract", m.level.at(15, 6)).noise[0].reach, 7, "and so is one among a quiet flock")


## A stone after a walk that set them off already is an ordinary stone, and the preview of both says so.
func test_a_walk_and_then_a_stone() -> void:
	var m := field()
	var s := ours(m, 8, 6)
	theirs(m, 24, 6)
	m.look_round()
	var shown := m.preview(s.id, "distract", m.level.at(16, 6), m.level.at(14, 6))
	same(shown.noise.map(func(one: Dictionary) -> int: return one.reach), [4, 9, 7], "steps, geese, stone")
	same(m.preview(s.id, "distract", m.level.at(16, 6), m.level.at(13, 6)).noise.map(func(one: Dictionary) -> int: return one.reach), [9], "after a sneak it is the stone that does it")
	same(Array(Geese.ready(m)).size(), 1, "it leaves nothing behind")


func test_a_stone_ends_a_search_and_so_do_they() -> void:
	for geese in 2:
		var m := field()
		var s := ours(m, 9, 6)
		var foe := theirs(m, 20, 6, 0)
		foe.group.mark = "?"
		foe.group.noticed = 1
		foe.group.saw = true
		foe.errand = "search"
		foe.search = 2
		m.turn = 3
		m.look_round()
		m.act(s.id, "distract", m.level.at(16 if geese else 17, 6))
		same([foe.group.mark, foe.errand, foe.group.saw], ["?", "go", false], "geese %d" % geese)


func test_a_grenade_sets_them_off_but_the_bang_is_louder() -> void:
	var m := field()
	var s := ours(m, 10, 6)
	var foe := theirs(m, 24, 6)
	m.look_round()
	var shown := m.preview(s.id, "grenades", m.level.at(15, 5))
	same([shown.cackles.size(), shown.noise.size(), shown.noise[0].level], [1, 1, 3], "the preview")
	var events := m.act(s.id, "grenades", m.level.at(15, 5))
	same([cackles(events), kinds(events).count("noise"), foe.group.mark, Array(Geese.ready(m))], [1, 1, "!", []], "they are quiet after it")


func test_only_the_wall_of_a_house_keeps_them_from_noticing() -> void:
	for wall in 2:
		var more := {"houses": [{"id": "house", "x": 1840, "y": 706, "w": 480, "d": 556, "doors": [{"side": "w", "at": 208}]}]} if wall else {"lines": [{"kind": "hedge", "points": [[2360, 0], [2360, 1900]]}]}
		var m := field(more, [[15, 6]] if wall else [[15, 6]])
		var s := ours(m, 13, 6)
		m._events = []
		Geese.step(m, s, "walk")
		same(cackles(m._events), 1 - wall, "wall %d" % wall)


func test_theirs_set_them_off_too_and_only_you_care() -> void:
	var m := field({"houses": [{"id": "house", "x": 1000, "y": 150, "w": 480, "d": 1112, "doors": [{"side": "w", "at": 208}]}]})
	ours(m, 7, 6)
	var walker := theirs(m, 22, 6, 3)
	walker.route.assign([Vector2i(m.level.at(22, 6), -1), Vector2i(m.level.at(17, 6), 0)])
	var friend := theirs(m, 20, 10, 0)
	m.look_round()
	yes(not walker.spotted, "nobody sees him")
	var events := m.end_turn()
	same(walker.hex, m.level.at(17, 6), "he walked by")
	same(events.filter(func(e: Dictionary) -> bool: return e.kind == "cackle"), [{"kind": "cackle", "at": m.level.at(15, 6)}], "you hear them, and nothing of who it was")
	yes(not events.any(func(e: Dictionary) -> bool: return e.kind in ["move", "noise", "mark", "spotted"]), str(kinds(events)))
	same([walker.group.mark, friend.group.mark, friend.facing], ["", "", 0], "they don't care")
	same(Array(Geese.ready(m)), [], "and the flock is quiet for you too")


func test_nobody_cares_in_the_alarm() -> void:
	var m := field({}, [AT], true)
	var s := ours(m, 5, 6)
	var foe := theirs(m, 24, 6)
	m.look_round()
	m.alarm.state = Alarm.ALARM
	var shown := m.preview(s.id, "move", m.level.at(13, 6))
	same([shown.cackles.size(), shown.hears, shown.noise.size()], [1, [], 1], "only his steps count")
	same([cackles(m.move(s.id, m.level.at(13, 6))), foe.group.mark, foe.facing], [1, "", 0], "it is just noise")


## The rain only hushes steps, and geese have eyes. An engine drowns them as any noise of 2.
func test_rain_and_an_engine() -> void:
	var m := field()
	m.day = Day.named("rain")
	var s := ours(m, 5, 6)
	var foe := theirs(m, 24, 6)
	m.look_round()
	same(m.preview(s.id, "move", m.level.at(13, 6)).hears, [foe.id], "in the rain")
	m = field()
	s = ours(m, 5, 6)
	foe = theirs(m, 20, 6)
	theirs(m, 15, 10, 0, "enemy_tank")
	m.look_round()
	var shown := m.preview(s.id, "move", m.level.at(13, 6))
	same([shown.cackles.size(), foe.id in shown.hears], [1, false], "beside a tank they still cackle, and nobody hears it")
	m.move(s.id, m.level.at(13, 6))
	same(foe.group.mark, "", "nor does he")


func test_a_storm_beside_them() -> void:
	var m := field()
	var s := ours(m, 18, 6)
	var foe := theirs(m, 17, 6, 0)
	foe.pinned = Squad.PINNED
	m.look_round()
	same(m.preview(s.id, "storm", foe.id).cackles.size(), 1, "he ends up 2 hexes from them")
	same(cackles(m.act(s.id, "storm", foe.id)), 1, "and they cackle")


## For their report: who hears both knows the geese from the steps.
func test_what_they_tell_of_it() -> void:
	var m := Mission.from_data({"name": "Test", "alarm": {}, "soldiers": [{"name": "Vale", "type": "rifleman", "hex": [5, 6], "facing": 0}], "enemies": [{"name": "Guard", "type": "enemy_rifleman", "hex": [15, 9], "facing": 0}], "geese": [AT]}, 1, Level.from_data({"name": "Test", "cols": 40, "rows": 14}))
	var events := m.move(0, m.level.at(13, 6))
	same(cackles(events), 1, "they cackle")
	same(m.hearsay.notes.map(func(one: Dictionary) -> String: return one.why), ["geese", "steps"], "first the geese, then he who walks")


func test_it_is_saved() -> void:
	var m := field()
	var s := ours(m, 13, 6)
	theirs(m, 22, 6, 0)
	m.look_round()
	m.move(s.id, m.level.at(14, 6))
	var plain := field({}, []).level
	var text := JSON.stringify(m.to_dict())
	var back := Mission.from_dict(JSON.parse_string(text), plain)
	same(JSON.stringify(back.to_dict()), text, "the same after JSON")
	same([Array(Geese.ready(back)), back.level.can_stand(back.level.at(15, 6))], [[], false], "quiet, and still in the way")
	var old: Dictionary = JSON.parse_string(text)
	old.erase("geese")
	same(Mission.from_dict(old, plain).flocks.size(), 0, "a save from before has none")
	same([JSON.stringify(m.end_turn()), JSON.stringify(m.to_dict())], [JSON.stringify(back.end_turn()), JSON.stringify(back.to_dict())], "both go on in the same way")


## Where they are in the missions: by day, and out of the way of everyone's posts and stops, in every set.
func test_the_flocks_in_the_missions() -> void:
	var with := PackedStringArray()
	for file in DirAccess.get_files_at("res://data/missions"):
		if not file.ends_with(".json"):
			continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/" + file))
		if not data.has("geese"):
			continue
		with.append(file.get_basename())
		var level := Level.named(data.level)
		yes(not level.is_night, file + ": they sleep at night, and have no picture")
		var spots: Array = data.get("starts", []).reduce(func(all: Array, d: Dictionary) -> Array: return all + d.hexes, [])
		for d: Dictionary in data.get("alarm", {}).get("wave", []):
			spots.append_array([d.hex, d.goal])
		for d: Dictionary in [data.get("held", {}), data.get("find", {})]:
			spots.append(d.get("hex", [-1, -1]))
		for one: Dictionary in data.get("sets", []):
			for d: Dictionary in one.enemies + [one.get("guard", {})] + one.get("learned", {}).get("pairs", []):
				spots.append_array([d.get("hex", [-1, -1])] + d.get("route", []) + ([d.alarm_post] if d.has("alarm_post") else []))
		for at: Array in data.geese:
			var hex := level.at(int(at[0]), int(at[1]))
			yes(level.can_stand(hex) and level.house[hex] < 0 and level.ground[hex] in ["grass", "yard", "path", "road", "field"], "%s: %s is open ground" % [file, at])
			yes(not spots.any(func(spot: Array) -> bool: return int(spot[0]) == int(at[0]) and int(spot[1]) == int(at[1])), "%s: nobody has to be at %s" % [file, at])
			yes(not level.places.values().any(func(hexes: PackedInt32Array) -> bool: return hex in hexes), "%s: not on the job" % file)
	same(Array(with), ["ostrel", "wendrel"], "two missions have one")
