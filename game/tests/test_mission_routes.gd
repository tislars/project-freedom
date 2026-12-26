extends TestSuite
## Ways through a mission, written down and played out (design, section 8, rules for a mission map), and the commander that plays by itself.

const FOLDER := "res://tests/routes/"


## A field with a hedge, a place in the east, and a guard on it who looks away.
static func meadow(win: Dictionary = {"kind": "take", "place": "spot"}, more: Array = []) -> Mission:
	var level := Level.from_data({"name": "Test", "cols": 30, "rows": 12, "places": [{"id": "spot", "hexes": [[20, 5]]}], "edges": [{"id": "west", "hexes": [[0, 4], [0, 5], [0, 6]]}],
			"lines": [{"kind": "hedge", "points": [[1000, 0], [1000, 1000]]}]})
	return Mission.from_data({"name": "The field", "win": win, "alarm": {},
			"soldiers": [{"name": "Corin", "type": "scout", "hex": [10, 5], "facing": 0}, {"name": "Marek", "type": "engineer", "hex": [9, 7], "facing": 0}],
			"enemies": [{"name": "Guard", "type": "enemy_rifleman", "hex": [19, 5], "facing": 0}] + more}, 5, level)


func test_a_route_is_played_as_written() -> void:
	var route := Route.on(meadow(), """
		# Behind his back.
		turn 1
		  Corin sneak 16,5
		  Marek creep 20,5
		turn 2
		  expect Guard unaware
		  Corin sneak 18,5; takedown Guard
		  expect Guard out
		  expect Corin hidden
		turn 3
		  Corin move 20,5
		turn 4
		expect won
		expect marks 0
		expect turns 3
		""")
	same(route.problems.size(), 0, route.report())
	same([route.won(), route.losses(), route.marks.size(), route.worst, route.alarm_turn, Array(route.idle), route.longest_idle()], [true, 0, 0, "quiet", 0, [1, 3], 1], "what came of it")
	yes("Corin takedown Guard" in route.report() and "== Turn 2, quiet" in route.report(), "and the story")


func test_what_goes_wrong_is_told_with_its_line() -> void:
	var route := Route.on(meadow(), """turn 1
		Corin sneak 19,8
		Nobody move 1,1
		Corin takedown Guard
		? Marek shoot Guard
		Marek move 9,8; storm Guard
		expect Guard out
		expect alarm alarm""")
	var lines := Array(route.problems).map(func(p: String) -> int: return p.get_slice(" ", 1).to_int())
	same(lines, [2, 3, 4, 6, 7, 8], route.report())
	yes("a walk" in route.problems[0] and "Not hidden" not in route.problems[2] and "Near" not in route.problems[2], route.problems[2])


func test_a_loud_way_brings_marks_and_the_alarm() -> void:
	var route := Route.on(meadow({"kind": "all_out"}, [{"name": "Friend", "type": "enemy_rifleman", "hex": [27, 5], "facing": 3}]), """
		turn 1
		  Corin move 13,5; shoot best
		turn 2
		  expect alarm alarm
		fight 12""")
	same([route.problems.size(), route.worst, route.alarm_turn], [0, "alarm", 1], route.report())
	yes(route.marks.size() >= 2, "both know")


func test_the_same_seed_gives_the_same_story() -> void:
	var file := FOLDER + "village_fight_wait.txt"
	var first := Route.play(file).report()
	same(Route.play(file).report() == first, true, "twice the same")
	yes(Route.play(file, 2).report() != first, "another seed is another story")


func test_the_map() -> void:
	var m := meadow()
	var text := Route.draw(m)
	var lines := Array(text.split("\n")).filter(func(line: String) -> bool: return line.strip_edges().is_valid_int() or not line.begins_with(" "))
	same(lines.size(), 12, "a line for each row")
	yes("cor" in lines[5] and "2>" in lines[5] and "*" in lines[5] and "|" in lines[5], lines[5])
	same(lines[5].find("cor"), 4 + 2 + 40, "in the column it says")


func test_who_waits_takes_a_loner_and_nobody_with_a_friend() -> void:
	for friend in 2:
		var m := meadow({"kind": "all_out"}, [{"name": "Friend", "type": "enemy_rifleman", "hex": [22, 5], "facing": 0}] if friend == 1 else [])
		m.soldiers[0].hex = m.level.at(15, 5)
		m.look_round()
		Commander.wait(m, m.soldiers[0])
		same(m.soldiers[2].is_out(), friend == 0, "friend %d" % friend)


func test_the_commander_can_do_every_job() -> void:
	for win: Dictionary in [{"kind": "all_out"}, {"kind": "take", "place": "spot"}, {"kind": "take", "place": "spot", "get_out": true}, {"kind": "blow_up", "place": "spot"},
			{"kind": "free", "place": "spot", "soldiers": [{"name": "Lena", "type": "rifleman", "hex": [20, 5]}]}, {"kind": "break_out", "edge": "west", "count": 2}]:
		var route := Route.on(meadow(win), "fight 25\nexpect won")
		same(route.problems.size(), 0, "%s: %s" % [win, route.report()])


## The rules for a mission map. A mission takes part once it has its routes: <mission>_quiet, _ambush and _open, and _wait for the one that only waits.
func test_the_ways_through_each_mission() -> void:
	var ways := {}
	for file in DirAccess.get_files_at(FOLDER):
		var route := Route.play(FOLDER + file)
		same(route.problems.size(), 0, "%s: %s" % [file, route.report()])
		ways[file.get_basename()] = route
	yes(ways.size() > 0, "it finds them")
	for name: String in ways:
		if not name.ends_with("_quiet"):
			continue
		var mission := name.trim_suffix("_quiet")
		for way: String in ["quiet", "ambush", "open"]:
			var route: Route = ways["%s_%s" % [mission, way]]
			yes(route.won(), "%s %s wins: %s" % [mission, way, route.summary()])
			yes(route.longest_idle() <= 1 and not (1 in route.idle and 2 in route.idle), "%s %s: something to do in every other turn: %s" % [mission, way, route.summary()])
			yes(route.cost() < ways[mission + "_wait"].cost(), "%s %s does better than waiting: %s" % [mission, way, route.summary()])


## Lying in wait until they find you, and then fighting, costs more than going in (issue 183). A few games here, many with tools/balance.sh.
func test_lying_in_wait_pays_less_than_going_in() -> void:
	var cost := {"": 0, "camp": 0}
	for seed_ in [1, 2, 3]:
		for camps: String in cost:
			var text := FileAccess.get_file_as_string(FOLDER + "halden_open.txt") if camps == "" else ""
			cost[camps] += Tally.of(Mission.start("halden", seed_, {"start": "south", "set": 0}), text, false, camps).cost()
	yes(cost[""] < cost.camp, "going in and lying in wait: %s" % cost)


## A mission can begin in more than one way, and a saved one remembers how.
func test_where_yours_start_and_which_routes_they_walk() -> void:
	var data := {"name": "Test", "level": "test_yard", "soldiers": [{"name": "Corin", "type": "scout"}], "starts": [{"id": "west", "name": "West", "hexes": [[1, 1, 2], [2, 1, 0]]}, {"id": "east", "name": "East", "hexes": [[3, 1, 4]]}],
			"sets": [{"enemies": [{"type": "enemy_rifleman", "hex": [5, 1], "facing": 0}]}, {"enemies": []}]}
	for want: Array in [[4, {}, 1, 2, 1, "west", 0], [5, {}, 1, 2, 0, "west", 1], [5, {"start": "east", "set": 0}, 3, 4, 1, "east", 0], [4, {"start": "nowhere", "set": 3}, 1, 2, 0, "west", 1]]:
		var m := Mission.from_data(Setup.fill(data, want[0], want[1]), want[0])
		same([m.level.column(m.soldiers[0].hex), m.soldiers[0].facing, m.soldiers.size() - 1, m.setup], [want[2], want[3], want[4], {"start": want[5], "set": want[6]}], "seed %d, %s" % [want[0], want[1]])
		same(Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict()))).setup, m.setup, "saved")
	yes(not data.has("setup") and not data.soldiers[0].has("hex"), "the data stays as it was")


## Places, posts and stops that a mission names must be there.
func test_all_missions_name_what_is_there() -> void:
	for file in DirAccess.get_files_at("res://data/missions"):
		if not file.ends_with(".json"):
			continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/" + file))
		var level := Level.named(data.level)
		var win: Dictionary = data.get("win", {})
		if not Campaign.story.missions.filter(func(d: Dictionary) -> bool: return d.id + ".json" == file).is_empty():
			yes(["briefing", "goal", "won", "lost"].all(func(key: String) -> bool: return data.get(key, "") is String and data.get(key, "") != "") and data.get("goal", "").length() <= 40, file + ": words for the screen")
		for one: Dictionary in [win] + data.get("sets", []).filter(func(d: Dictionary) -> bool: return d.has("win")).map(func(d: Dictionary) -> Dictionary: return d.win):
			yes(one.get("kind", "all_out") in ["all_out", "take", "blow_up", "free", "break_out"], file + ": a job that exists")
			if one.has("place") or one.get("kind", "") in ["take", "blow_up", "free"]:
				yes(level.places.has(one.get("place", "")), "%s: the place of the job" % file)
			if one.has("among"):
				yes(one.place in one.among and one.among.all(func(id: String) -> bool: return level.places.has(id)), "%s: the places it can be" % file)
		if win.get("kind", "") == "break_out":
			yes(level.edges.has(win.get("edge", "")) and int(win.get("count", 0)) in range(1, data.soldiers.size() + data.get("stray", []).size() + 1), "%s: the edge of the job" % file)
		if win.get("get_out", win.get("kind", "") in Job.GET_OUT):
			yes(not level.edges.is_empty(), file + ": a way out")
		for edge: String in data.get("exits", []):
			yes(level.edges.has(edge), "%s: exit %s" % [file, edge])
		var spots: Array = (win.get("soldiers", []) + data.get("stray", [])).map(func(d: Dictionary) -> Array: return d.hex)
		for enemies: Array in [data.get("enemies", [])] + data.get("sets", []).map(func(one: Dictionary) -> Array: return one.enemies):
			yes(enemies.filter(func(d: Dictionary) -> bool: return d.has("stays")).size() <= 2, file + ": at most two old hands")
			for d: Dictionary in enemies:
				yes(d.get("role", "") in ["", "reserve"], file + ": a role that exists")
				yes(not d.has("stays") or d.type == "enemy_rifleman" and not d.has("route") and not d.has("role"), "%s: %s can be an old hand" % [file, d.get("name", d.type)])
				spots.append_array(d.get("route", []) + ([d.alarm_post] if d.has("alarm_post") else []))
		for d: Dictionary in data.get("alarm", {}).get("wave", []):
			yes(d.get("role", "") in ["", "reserve"], file + ": a role that exists")
			spots.append_array([d.hex, d.goal])
		var pairs := {}
		for d: Dictionary in data.get("alarm", {}).get("wave", []):
			pairs[d.group] = level.at(int(d.hex[0]), int(d.hex[1]))
		for a: String in pairs:
			for b: String in pairs:
				yes(a == b or level.distance(pairs[a], pairs[b]) >= 8, file + ": the reinforcements come from more than one side")
		for spot: Array in spots:
			yes(level.can_stand(level.at(int(spot[0]), int(spot[1]))), "%s: %s is free" % [file, spot])
