extends TestSuite
## A different day (design, section 7): rain hushes who walks and keeps his track in the crops, fog lets nobody see further than 6 hexes.

const CROPS := {"kind": "crops", "points": [[0, 0], [1600, 0], [1600, 3000], [0, 3000]]}  ## The west of the field, up to column 9.


static func fresh(day: String, parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 30, "rows": 14}
	data.merge(parts)
	var m := Mission.on(Level.from_data(data), 1)
	m.day = Day.named(day)
	return m


static func ours(m: Mission, type: String, c: int, r: int) -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, "Corin")


static func guard(m: Mission, c: int, r: int, facing: int = 3) -> Squad:
	var s := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(c, r), facing)
	m.look_round()
	return s


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


## Everything that chance or a rule could make different, without the day itself.
static func state(m: Mission) -> String:
	var d := m.to_dict()
	d.erase("day")
	return JSON.stringify(d)


# The day itself.


func test_an_ordinary_day_changes_nothing() -> void:
	var day := Day.named("")
	same([day.id, day.sight, day.noise_of("walk"), day.noise_of("sneak"), day.keeps_tracks], ["", Day.FAR, 1, 0, false], "as always")
	same(Day.named("hail").id, "", "and so is one that nobody knows")
	same(Day.all.keys(), ["", "rain", "fog"], "there are two others")
	for id: String in ["rain", "fog"]:
		yes(Day.named(id).name != "" and Day.named(id).words != "" and Day.named(id).help != "", "with words: " + id)


func test_the_day_is_of_one_mission() -> void:
	var foggy := fresh("fog")
	var clear := fresh("")
	for m: Mission in [foggy, clear]:
		ours(m, "scout", 4, 5)
		guard(m, 12, 5)
	same([Senses.sight(foggy, 0), Senses.sight(clear, 0)], [6, 8], "each its own, also side by side")


func test_the_day_and_the_tracks_are_saved() -> void:
	var m := fresh("rain", {"ground": [CROPS]})
	var s := ours(m, "scout", 2, 5)
	m.move(s.id, m.level.at(5, 5))
	var data: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	var back := Mission.from_dict(data, m.level)
	same([back.day.id, back.tracks], ["rain", m.tracks], "after JSON, in whole numbers")
	same(back.to_dict(), m.to_dict(), "all of it")
	data.erase("day")
	data.erase("tracks")
	back = Mission.from_dict(data, m.level)
	same([back.day.id, back.tracks.size()], ["", 0], "an older save has an ordinary day")


func test_the_mission_data_name_it() -> void:
	var data := Setup.fill(Setup.read("halden"), 1)
	same(Mission.from_data(data, 1).day.id, "", "none is an ordinary one")
	data.day = "fog"
	same(Mission.from_data(data, 1).day.id, "fog", "or the one it names")


# Fog.


func test_in_the_fog_nobody_sees_further_than_6() -> void:
	for far in range(1, 10):
		var m := fresh("fog")
		var s := ours(m, "rifleman", 12 - far, 5)
		var him := guard(m, 12, 5)
		var want := Senses.SEEN if far <= 4 else Senses.NOTICED if far <= 6 else Senses.NOTHING
		same(Senses.perceives(m, him, s.hex, false, false), want, "what he sees %d away" % far)
		same(him.spotted, far <= 6, "and what you see %d away" % far)
		him.group.mark = "!"
		same(Senses.perceives(m, him, s.hex, false, false), Senses.SEEN if far <= 6 else Senses.NOTHING, "one who knows, %d away" % far)


func test_red_is_as_deep_as_the_fog() -> void:
	var m := fresh("fog")
	ours(m, "scout", 8, 2)
	var him := guard(m, 12, 5)
	var red := m.red(him.id)
	for hex in m.level.count:
		var what := Senses.perceives(m, him, hex, false, false) if hex != him.hex else 0
		same([hex in red.dark, hex in red.light], [what == Senses.SEEN, what == Senses.NOTICED], "hex %d" % hex)


func test_nobody_shoots_at_what_he_does_not_see() -> void:
	for far: int in [6, 7]:
		var m := fresh("fog")
		var s := ours(m, "gunner", 12 - far, 5)
		var him := guard(m, 12, 5)
		him.spotted = true  # A friend sees him.
		him.last_hex = him.hex
		for action: String in ["shoot", "suppress"]:
			var plan := m.preview(s.id, action, him.id)
			same(plan.problem, "" if far == 6 else "Too far", "%s from %d away" % [action, far])
			yes(far == 6 or "fog" in plan.tip, "and it says why: " + plan.tip)
		Notice.expose(m, s)
		Notice.know(m, him.group, s.hex, s)
		m.side = Squad.THEIRS
		same(Plans.of(m, him, "shoot", s.id, him.hex).problem == "", far == 6, "nor does he from %d away" % far)


func test_a_lane_lies_where_he_sees() -> void:
	var m := fresh("fog")
	var s := ours(m, "gunner", 2, 5)
	yes(not m.places(s.id, "lane").is_empty(), "there is room for one")
	for lane in m.places(s.id, "lane"):
		yes(Array(Plans.lane_hexes(m, lane)).all(func(hex: int) -> bool: return m.level.distance(s.hex, hex) <= 6), "all of it within 6")
	same(m.preview(s.id, "lane", m.lane_target(m.level.at(3, 5), 0)).problem, "", "right before him")
	same(m.preview(s.id, "lane", m.lane_target(m.level.at(4, 5), 0)).problem, "No view", "not a hex further")


func test_cutting_down_needs_sight_too() -> void:
	for far: int in [6, 7]:
		var m := fresh("fog", {"lines": [{"kind": "hedge", "points": [[1960, 0], [1960, 2000]]}]})
		var s := ours(m, "gunner", 12 - far, 5)
		s.learn("cut_down")
		yes(Skills.line_before(m, m.level.at(12, 5), s.hex) != null, "there is a hedge before it")
		same(m.preview(s.id, "cut_down", m.level.at(12, 5)).problem, "" if far == 6 else "Too far", "%d away" % far)


func test_noise_goes_as_far_in_the_fog() -> void:
	var m := fresh("fog")
	var him := guard(m, 12, 5)
	for noise in 4:
		same(Senses.hears(m, him, noise, m.level.at(5, 5)), noise >= 2, "a noise of %d, 7 away" % noise)


func test_a_fall_in_the_fog_is_seen_from_6() -> void:
	for far: int in [6, 7]:
		var m := fresh("fog")
		var s := ours(m, "scout", 11, 5)
		var him := guard(m, 12, 5, 0)
		var friend := guard(m, 12 + far, 5, 3)
		friend.last_hex = friend.hex
		m.act(s.id, "takedown", him.id)
		same([him.is_out(), friend.group.mark], [true, "!" if far == 6 else ""], "a friend %d away" % far)


func test_who_goes_into_the_fog_is_lost_from_view() -> void:
	var m := fresh("fog")
	ours(m, "scout", 6, 5)
	var him := guard(m, 11, 5, 0)
	him.route = [Vector2i(m.level.at(11, 5), 0), Vector2i(m.level.at(17, 5), 0)] as Array[Vector2i]
	yes(him.spotted, "in view")
	m.end_turn()
	same([him.spotted, m.level.distance(m.soldiers[0].hex, him.last_hex)], [false, 6], "he walks out of it, and you know where that was")


func test_a_room_is_seen_as_far_as_the_fog_allows() -> void:
	var house := {"id": "house", "x": 1640, "y": 200, "w": 1600, "d": 900, "windows": [{"side": "w", "at": 565}]}
	for day: String in ["", "fog"]:
		var m := fresh(day, {"houses": [house]})
		var s := ours(m, "scout", 9, 5)
		var rooms := m.rooms()
		same(rooms.size(), 1, "he looks in")
		var far := Array(rooms[0].unseen).filter(func(hex: int) -> bool: return m.level.row(hex) == 5 and m.level.distance(s.hex, hex) > 6)
		same(far.is_empty(), day == "", "what is deep in the room: %s" % [far])


# Rain.


func test_nobody_hears_who_walks_in_the_rain() -> void:
	for day: String in ["", "rain"]:
		var m := fresh(day)
		var s := ours(m, "rifleman", 6, 5)
		var him := guard(m, 16, 5, 0)
		var plan := m.preview(s.id, "move", m.level.at(13, 5))
		same([plan.pace, plan.noise.size(), Array(plan.hears)], ["walk", 0 if day == "rain" else 1, [] if day == "rain" else [him.id]], "the preview")
		var events := m.move(s.id, m.level.at(13, 5))
		same(["noise" in kinds(events), him.group.mark], [day == "", "?" if day == "" else ""], "and so it is")


func test_good_ears_hear_nobody_in_the_rain() -> void:
	for day: String in ["", "rain", "fog"]:
		var level := Level.from_data({"name": "Test", "cols": 30, "rows": 14, "houses": [{"id": "h", "x": 1300, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}]})
		var m := Mission.from_data({"name": "Test", "win": {"kind": "all_out"}, "soldiers": [{"name": "Tove", "type": "scout", "quirk": "ears", "hex": [5, 5], "facing": 0}], "enemies": [{"type": "enemy_rifleman", "hex": [8, 5], "facing": 0}], "day": day}, 1, level)
		yes(not m.sees(m.soldiers[0].hex, m.soldiers[1].hex, false), "a wall is in between")
		same(m.soldiers[1].spotted, day != "rain", "she hears him: " + day)


func test_all_else_is_heard_in_the_rain() -> void:
	var m := fresh("rain")
	var s := ours(m, "rifleman", 6, 5)
	var him := guard(m, 14, 5, 0)
	m.act(s.id, "distract", m.level.at(11, 5))
	same(him.group.mark, "?", "a stone")
	m = fresh("rain")
	s = ours(m, "rifleman", 6, 5)
	him = guard(m, 14, 5, 0)
	var other := guard(m, 28, 12, 0)
	m.act(s.id, "shoot", him.id)
	same(other.group.mark, "!", "a shot")


func test_crops_keep_a_track_in_the_rain() -> void:
	for day: String in ["", "fog", "rain"]:
		var m := fresh(day, {"ground": [CROPS]})
		var s := ours(m, "scout", 6, 5)
		var to := m.level.at(9, 5)
		var plan := m.preview(s.id, "move", to)
		same(Array(plan.track), Array(plan.path.slice(1)) if day == "rain" else [], "the preview, " + day)
		m.move(s.id, to)
		same(m.tracks.map(func(t: Dictionary) -> Array: return t.hexes), [Array(plan.path.slice(1))] if day == "rain" else [], "and so it is, " + day)


func test_only_crops_keep_it() -> void:
	var m := fresh("rain", {"ground": [CROPS]})
	var s := ours(m, "scout", 8, 5)
	m.move(s.id, m.level.at(12, 5))
	same(m.tracks[0].hexes, [m.level.at(9, 5)], "the last of the crops, not the grass")
	m = fresh("rain", {"ground": [CROPS]})
	s = ours(m, "scout", 12, 5)
	m.move(s.id, m.level.at(14, 5))
	same(m.tracks, [] as Array[Dictionary], "none in the grass")
	var him := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(4, 9), 0)
	him.route = [Vector2i(m.level.at(4, 9), 0), Vector2i(m.level.at(7, 9), 0)] as Array[Vector2i]
	m.end_turn()
	same([him.hex, m.tracks], [m.level.at(7, 9), [] as Array[Dictionary]], "and theirs isn't kept")


func test_a_track_lasts_until_their_turn_is_over() -> void:
	var m := fresh("rain", {"ground": [CROPS]})
	var s := ours(m, "scout", 2, 5)
	m.move(s.id, m.level.at(5, 5))
	same(m.tracks.size(), 1, "in your turn")
	m.end_turn()
	same(m.tracks.size(), 0, "after theirs it has rained away")


## A guard on the grass who looks over the crops, and a scout who went through them and lies out of his sight.
func watched(day: String) -> Mission:
	var m := fresh(day, {"ground": [CROPS], "lines": [{"kind": "wall", "points": [[0, 640], [1100, 640]]}]})
	var s := ours(m, "scout", 6, 5)
	guard(m, 11, 5, 0)
	m.move(s.id, m.level.at(8, 5))
	m.soldiers[1].facing = 3
	m.look_round()
	return m


func test_who_sees_a_track_comes_to_look() -> void:
	for day: String in ["", "rain"]:
		var m := watched(day)
		same(m.is_hidden(0), true, "he sneaked, so nobody sees him in the crops")
		same(Array(m.risks(0).tracked), [1] if day == "rain" else [], "but you are warned")
		same(m.ahead() == "They see a track", day == "rain", "and turns don't run by themselves")
		var events := m.end_turn()
		same([m.soldiers[1].group.mark, "track" in kinds(events)], ["?", true] if day == "rain" else ["", false], "what he makes of it")
		if day == "rain":
			same(m.soldiers[1].group.saw, true, "he saw something, so he searches")


func test_a_track_is_not_seen_in_your_own_turn() -> void:
	var m := watched("rain")
	same([m.soldiers[1].group.mark, m.tracks[0].found], ["", []], "he only looks in his own turn")


func test_the_track_tells_a_place_and_not_who() -> void:
	var m := watched("rain")
	m.soldiers[0].hex = m.level.at(28, 12)  # As if he were far away by then.
	var events := m.end_turn()
	var found := events.filter(func(e: Dictionary) -> bool: return e.kind == "track")
	same(found.map(func(e: Dictionary) -> int: return e.at), [m.level.at(8, 5)], "the end of it")
	same([m.soldiers[1].group.place, m.soldiers[1].group.knows, m.soldiers[0].exposed], [m.level.at(8, 5), {}, false], "and nothing else")


func test_a_track_is_found_once() -> void:
	var m := watched("rain")
	var events := m.end_turn()
	same(kinds(events).count("track"), 1, "once for each group")
	same(m.soldiers[1].group.mark, "?", "so it doesn't make him know")


func test_a_preview_warns_for_the_track_it_would_leave() -> void:
	var m := fresh("rain", {"ground": [CROPS]})
	var s := ours(m, "scout", 4, 5)
	guard(m, 13, 5, 3)
	var plan := m.preview(s.id, "move", m.level.at(6, 5))
	same([plan.hidden, Array(m.risks(s.id, plan).tracked)], [1, [1]], "7 hexes before him")
	yes("track" in MissionWords.place(m, s, plan), MissionWords.place(m, s, plan))
	plan = m.preview(s.id, "move", m.level.at(4, 9))
	same(Array(m.risks(s.id, plan).tracked), [], "9 hexes away he doesn't see it")
	yes("leaves a track" in MissionWords.place(m, s, plan), MissionWords.place(m, s, plan))


## ADR-006: what you are told is the same, whether somebody you don't know sees it or not.
func test_the_warning_does_not_tell_of_who_you_do_not_know() -> void:
	var told: Array = []
	for there: bool in [false, true]:
		var m := fresh("rain", {"ground": [CROPS], "houses": [{"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417, "windows": [{"side": "w", "at": 208}]}]})
		var s := ours(m, "scout", 4, 5)
		if there:
			var him := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(11, 5), 3)
			him.spotted = false
		var plan := m.preview(s.id, "move", m.level.at(6, 5))
		told.append([Array(m.risks(s.id, plan).tracked), MissionWords.place(m, s, plan), m.ahead()])
	same(told[0], told[1], "the same words")


func test_who_knows_does_not_look_at_tracks() -> void:
	var m := watched("rain")
	Notice.know(m, m.soldiers[1].group, m.level.at(20, 5))
	var events := m.end_turn()
	same("track" in kinds(events), false, "he has something better to do")


## ADR-006: he goes to the end of the track, wherever who made it is.
func test_he_searches_the_same_wherever_you_are() -> void:
	var seen: Array = []
	for at: Array in [[2, 12], [28, 12], [28, 1]]:
		var m := watched("rain")
		m.soldiers[0].hex = m.level.at(at[0], at[1])
		var ways: Array = []
		for turn in 3:
			m.end_turn()
			ways.append([m.soldiers[1].hex, m.soldiers[1].facing])
		seen.append(ways)
	same([seen[1], seen[2]], [seen[0], seen[0]], "three places, one search")


# Whole missions.


func test_the_same_seed_gives_the_same_game() -> void:
	for day: String in ["rain", "fog"]:
		var games: Array = []
		for i in 2:
			var data := Setup.fill(Setup.read("ostrel"), 3)
			data.day = day
			var m := Mission.from_data(data, 3)
			for turn in 2:
				for s in Commander.order(m):
					Commander.play(m, s)
				m.end_turn()
			games.append(state(m))
		same(games[0], games[1], day)


func test_halfway_a_rainy_mission_goes_on_the_same() -> void:
	var m := watched("rain")
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	m.end_turn()
	back.end_turn()
	same(back.to_dict(), m.to_dict(), "with the track in it")


# Beside the dog, smoke and lamps.


func test_a_dog_and_a_track_are_one_thing_to_look_at() -> void:
	var m := fresh("rain", {"ground": [CROPS]})
	var s := ours(m, "rifleman", 2, 5)
	var him := m.add(Squad.THEIRS, "enemy_handler", m.level.at(10, 5), 3)
	him.route = [Vector2i(m.level.at(10, 5), 3), Vector2i(m.level.at(7, 5), 3)] as Array[Vector2i]
	m.look_round()
	m.move(s.id, m.level.at(6, 9))
	yes(not m.trails.is_empty() and not m.tracks.is_empty(), "he walked, so there are both")
	var events := m.end_turn()
	yes("track" in kinds(events) or "trail" in kinds(events), "found: %s" % [kinds(events)])
	same(him.group.mark, "?", "and the two together don't make him know")


func test_a_track_behind_smoke_is_not_seen() -> void:
	var m := watched("rain")
	Smoke.put(m, m.level.at(9, 5))
	same(Array(m.risks(0).tracked), [], "you aren't warned")
	m.end_turn()
	same(m.soldiers[1].group.mark, "", "and he doesn't come")


func test_smoke_hides_in_the_fog_too() -> void:
	var m := fresh("fog")
	ours(m, "rifleman", 6, 5)
	guard(m, 11, 5)
	var a := m.level.at(6, 5)
	var b := m.level.at(11, 5)
	yes(m.sees(b, a, false), "5 hexes is near enough")
	Smoke.put(m, m.level.at(8, 5))
	yes(not m.sees(b, a, false), "but not through smoke")


func test_a_dark_lamp_is_missed_as_far_as_the_fog_allows() -> void:
	for day: String in ["", "rain", "fog"]:
		var m := fresh(day, {"time": "night", "things": [{"kind": "lamp", "x": 1120, "y": 775}]})
		ours(m, "rifleman", 5, 5)
		var near := guard(m, 12, 5)
		var far := guard(m, 13, 5)
		var lamp := m.level.at(6, 5)
		same([m.level.distance(near.hex, lamp), m.level.distance(far.hex, lamp)], [6, 7], "where they stand")
		m.act(0, "use", lamp)
		same([near.group.mark, far.group.mark], ["?", "" if day == "fog" else "?"], "who misses it, day '%s'" % day)
