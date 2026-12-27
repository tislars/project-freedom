extends SceneTree
## Plays missions or whole campaigns many times with the real rules, and prints a line of JSON for each. With "sum" and files of such lines it prints the tables. Run it with balance.sh.
## Arguments: map, way, how many, first seed. A map is a mission, with "_b" for the second set of routes, "_c" for the third and so on, or "campaign".
## Ways: "quiet", "ambush", "open" and "wait" play tests/routes/<map>_<way>.txt and let the commander finish it, "fight" is the commander alone, "camp" lets him lie in wait until he is found and then fight, "lie" lets him shoot from where he lies for the first turns. "mixed", only for a campaign, draws one of the first three for each mission.
## RESTED=1 starts every mission as after a rest, HURT=2 with two of yours at half strength. In a campaign REST=2 rests when two or more are wounded, and ROAD=second takes the second way wherever the road forks after a victory.
## TEAM="Tove Joss Ilse Rusk Petra Quill" begins a campaign with those six, and TEAM=new with the six that aren't the usual ones.
## HABIT=pairs starts every mission as after that habit (Habits), and says so when it has nothing prepared for it.
## DAY=rain starts every mission on that kind of day (Day). DAY=none keeps every day of a campaign an ordinary one.
## FIND=1 has the commander fetch what lies off his way (Finds) before he does the job.
## SKILL=smoke gives that skill to each of yours who can learn it. The commander uses only smoke, and only throws it to break their view of who they know of.
## TUNE changes numbers of data/units.json for this run only, as in TUNE="senses.noise.2=6 types.enemy_rifleman.damage.1=4".

const MISSIONS := 14  ## A campaign that takes longer counts as not finished.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] == "sum":
		_sum(args.slice(1))
		quit()
		return
	Commander.fetches = _number("FIND") > 0
	for change in OS.get_environment("TUNE").split(" ", false):
		_tune(change)
	for i in args[2].to_int():
		var number := args[3].to_int() + i
		var line := _campaign(args[1], number) if args[0] == "campaign" else _mission(args[0], args[1], number)
		line.merge({"map": args[0], "way": args[1], "seed": number})
		print(JSON.stringify(line))
	quit()


## Changes one number in what is loaded, before anything is played. The file stays as it is.
func _tune(change: String) -> void:
	var keys := change.get_slice("=", 0).split(".")
	var it: Variant = SquadType.data
	for key in keys.slice(0, -1):
		if it is Array and not key.is_valid_int():
			it = it.filter(func(d: Dictionary) -> bool: return d.id == key)[0]
		else:
			it = it[key.to_int() if it is Array else key]
	var last: Variant = keys[-1].to_int() if it is Array else keys[-1]
	if it is Dictionary and not it.has(last):
		push_error("No such number: " + change)
		quit(1)
		return
	it[last] = change.get_slice("=", 1).to_int()
	SquadType.all = SquadType._load()


func _mission(map: String, way: String, number: int) -> Dictionary:
	var set_number := 0 if map[-2] != "_" else map.unicode_at(map.length() - 1) - 97
	var mission := map if set_number == 0 else map.left(-2)
	var text := _route(mission, set_number, way)
	var choice := {"set": set_number}
	if _head(text, "start") != "":
		choice.start = _head(text, "start")
	var data := Setup.fill(Setup.read(mission), number, choice)
	if _number("RESTED") > 0 and data.has("alarm"):
		data.alarm.merge(Campaign.story.rest, true)
	var habit := OS.get_environment("HABIT")
	if habit != "" and not Habits.adapt(data, habit):
		push_error("%s has nothing prepared for %s" % [map, habit])
	data.day = OS.get_environment("DAY")
	var m := Mission.from_data(data, number)
	m.id = mission
	_learn(m)
	var fit := m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS)
	for i in mini(_number("HURT"), fit.size()):  # Chance says who.
		var s: Squad = fit.pop_at(Odds.draw(number, 6000 + i) % fit.size())
		@warning_ignore("integer_division")
		s.strength = (s.type.strength + 1) / 2
	var line := Tally.of(m, text, false, way if way in ["camp", "lie"] else "").result()
	line.habit = Habits.of(m)
	line.find = Finds.state(m)
	return line


func _learn(m: Mission) -> void:
	var skill := OS.get_environment("SKILL")
	for s in m.soldiers:
		if s.side == Squad.OURS and Skills.of_type(s.type.id).any(func(d: Dictionary) -> bool: return d.id == skill):
			s.learn(skill)


func _number(key: String) -> int:
	return OS.get_environment(key).to_int()


## Who a campaign begins with: TEAM, or nobody for the usual six.
func _team() -> Array:
	var names := Array(OS.get_environment("TEAM").split(" ", false))
	if names == ["new"]:
		names = Campaign.candidates().filter(func(d: Dictionary) -> bool: return not d.usual).map(func(d: Dictionary) -> String: return d.name)
	var why := Campaign.problem_of_six(names) if not names.is_empty() else ""
	if why != "":
		push_error("TEAM: " + why)
		quit(1)
	return names


## A whole campaign: the soldiers it proposes, a green one for each who is lost, and no skills. A route that doesn't fit who is left goes over to the commander.
func _campaign(way: String, number: int) -> Dictionary:
	var road := Campaign.story
	if OS.get_environment("DAY") == "none":
		road = road.duplicate(true)
		road.other_days = 0
	var c := Campaign.fresh(number, road, _team())
	var began := c.team.map(func(s: Soldier) -> String: return s.type)
	var played := []
	while c.over == "" and played.size() < MISSIONS:
		for one: Dictionary in c.lost + ([] if c.missing.is_empty() else [c.missing]):
			if c.can_call().has(one.type) and c.team.filter(func(s: Soldier) -> bool: return s.type == one.type).size() < began.count(one.type):
				c.call_in(one.type)
		if _number("REST") > 0 and c.rest_choice().get("who", []).size() >= _number("REST"):
			c.rest(true)
		if not c.can_treat().is_empty():
			c.treat(c.can_treat()[0])
		var names: Array = c.briefing().proposed
		var this: String = ["quiet", "ambush", "open"][Odds.draw(number, 5000 + played.size()) % 3] if way == "mixed" else way
		var why := c.begin(names, _head(_route(c.at, 0, this), "start"))
		if why != "":  # Nobody left who may go.
			played.append({"id": c.at, "problem": why})
			break
		var text := _route(c.at, int(c.mission.setup.get("set", 0)), this)
		if _head(text, "start") != "" and _head(text, "start") != c.mission.setup.get("start", ""):
			c.mission = null
			c.begin(names, _head(text, "start"))
		_learn(c.mission)
		var tally := Tally.of(c.mission, _with_names(text, c), true)
		if c.mission.over == "":
			c.mission.give_up()
		var it := {"id": c.at, "way": this, "day": c.mission.day.id, "rested": 1 if c.rests else 0, "men": c.came.size(), "wounded": c.team.filter(func(s: Soldier) -> bool: return s.name in c.came and s.is_wounded).size(), "turns": tally.m.turn}
		var page := c.close()
		if OS.get_environment("ROAD") == "second" and not c.choices().is_empty():
			c.choose(c.choices()[1].id)
		it.won = 1 if page.won else 0
		it.brought = page.brought.get("kind", "")
		it.lost = page.soldiers.filter(func(s: Dictionary) -> bool: return s.fate == "lost").size()
		it.missing = page.soldiers.filter(func(s: Dictionary) -> bool: return s.fate == "missing").size()
		it.held = 0 if page.found.is_empty() else 1
		it.freed = 1 if page.found.get("fate", "") in ["home", "wounded"] else 0
		it.left = c.team.size()
		played.append(it)
	return {"over": c.over, "won": 1 if c.over == "won" else 0, "team": c.team.size(), "wounded": c.team.filter(func(s: Soldier) -> bool: return s.is_wounded).size(), "lost": c.lost.size(), "green": int(c.data.replacements) - c.replacements, "missions": played}


## The route speaks of the soldiers of the mission file. Whoever has the same work now gets their lines.
func _with_names(text: String, c: Campaign) -> String:
	var free := c.mission.soldiers.slice(0, c.came.size())
	var swaps := []
	for d: Dictionary in Setup.read(c.at).soldiers:
		var who: Array = free.filter(func(s: Squad) -> bool: return s.name == d.name)
		if who.is_empty():
			who = free.filter(func(s: Squad) -> bool: return s.type.id == d.type)
		if not who.is_empty():
			swaps.append([d.name, who[0].name])
			free.erase(who[0])
	if c.mission.setup.get("after_win", false):  # Others sit there than in the mission file.
		var names: Dictionary = Setup.read(c.at).after_win.get("names", {})
		for name: String in names:
			swaps.append([name, names[name]])
	for i in swaps.size():
		text = text.replace(swaps[i][0], "<%d>" % i)
	for i in swaps.size():
		text = text.replace("<%d>" % i, swaps[i][1])
	return text


func _route(mission: String, set_number: int, way: String) -> String:
	return "" if way in ["fight", "camp", "lie"] else FileAccess.get_file_as_string(Route.file_of(mission, set_number, way))


## A word at the top of a route, "" when it isn't there.
func _head(text: String, key: String) -> String:
	for line in text.split("\n"):
		if line.begins_with(key + " "):
			return line.get_slice(" ", 1)
	return ""


# The tables.


func _sum(files: PackedStringArray) -> void:
	var games := {}
	var campaigns := {}
	var deeds := {}
	var felled := {}
	var shots := {}
	for file in files:
		for text in FileAccess.get_file_as_string(file).split("\n", false):
			var line: Dictionary = JSON.parse_string(text)
			var to := campaigns if line.map == "campaign" else games
			var key := "%-12s %-7s" % [line.map, line.way]
			if not to.has(key):
				to[key] = []
			to[key].append(line)
			for deed: String in line.get("deeds", {}):
				for all: String in [deed, "%s|all" % line.way + "|" + deed]:
					deeds[all] = _add(deeds.get(all, [0, 0, 0, 0]), line.deeds[deed])
			for who: String in line.get("felled", {}):
				felled[who] = felled.get(who, 0) + line.felled[who]
			for shot: String in line.get("from_where", {}):
				var row := "%s | %s" % [line.way, " | ".join(shot.split("|"))]
				shots[row] = shots.get(row, 0) + line.from_where[shot]
	if not games.is_empty():
		_print_games(games)
		_print_deeds(deeds, felled)
		print("\n| Way | Side | Chance | From | Shots |\n| --- | --- | --- | --- | --- |")
		for row: String in _sorted(shots):
			print("| %s | %d |" % [row, shots[row]])
	if not campaigns.is_empty():
		_print_campaigns(campaigns)


## Turns are those of the games that were won, the rest is of all. The way out is how many turns came after the job, and how many of those were empty, see Tally.
func _print_games(games: Dictionary) -> void:
	print("| Mission | Way | Games | Won % | As written % | Turns | Lost | Down | Strength lost % | Alarm % | On turn | Enemies out % | Way out | Empty | Lost on it | Found % |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	for key: String in _sorted(games):
		var all: Array = games[key]
		var words := key.split(" ", false)
		var alarmed := all.filter(func(d: Dictionary) -> bool: return d.alarm > 0)
		print("| %s | %s | %d | %.0f | %.0f | %.1f | %.2f | %.2f | %.0f | %.0f | %.1f | %.0f | %.1f | %.2f | %.2f | %.0f |" % [words[0], words[1], all.size(), 100 * _mean(all, "won"), 100 * _mean(all, "written"), _mean(all.filter(func(d: Dictionary) -> bool: return d.won == 1), "turns"),
				_mean(all, "lost"), _mean(all, "downs"), 100 * _mean(all, "strength") / _mean(all, "full"), 100.0 * alarmed.size() / all.size(), _mean(alarmed, "alarm"), 100 * _mean(all, "felled_enemies") / _mean(all, "enemies"),
				_mean(all.filter(func(d: Dictionary) -> bool: return d.after >= 0), "after"), _mean(all, "empty"), _mean(all, "lost_after"), 100.0 * all.filter(func(d: Dictionary) -> bool: return d.get("find", "") == Finds.HOME).size() / all.size()])


func _print_deeds(deeds: Dictionary, felled: Dictionary) -> void:
	var tables := {"by": {}, "chance": {}, "way": {}}
	for key: String in deeds:
		var part := key.split("|")
		if part[1] == "all":  # way|all|side|type|how|chance
			if part[4] in ["shot", "watch"]:
				_into(tables.way, "%s | %s" % [part[0], part[2]], deeds[key], part[5].to_int())
			continue
		_into(tables.by, "%s | %s | %s" % [part[0], part[1], part[2]], deeds[key], part[3].to_int())
		if part[2] in ["shot", "watch"]:
			_into(tables.chance, "%s | %3d" % [part[0], part[3].to_int()], deeds[key], part[3].to_int())
	for table: Array in [["by", "Side | Who | What"], ["way", "Way | Side"], ["chance", "Side | Chance shown"]]:
		print("\n| %s | Times | Chance %% | Hit %% | Damage each | Damage in all | Fell |\n| %s |" % [table[1], " | ".join(PackedStringArray(range(table[1].count("|") + 7).map(func(_i: int) -> String: return "---")))])
		for key: String in _sorted(tables[table[0]]):
			var it: Array = tables[table[0]][key]
			print("| %s | %d | %.1f | %.1f | %.2f | %d | %d |" % [key, it[0], it[4] / it[0], 100.0 * it[1] / it[0], it[2] / it[0], it[2], it[3]])
	print("\n| Who | Felled whom | Times |\n| --- | --- | --- |")
	for key: String in _sorted(felled):
		print("| %s | %s | %d |" % [key.get_slice(">", 0), key.get_slice(">", 1), felled[key]])


## Adds up times, hits, damage and who fell, with the chances for the average.
func _into(table: Dictionary, key: String, deed: Array, chance: int) -> void:
	table[key] = _add(table.get(key, [0, 0, 0, 0, 0.0]), deed + [chance * float(deed[0])])


func _print_campaigns(campaigns: Dictionary) -> void:
	print("\n| Campaigns | Number | Won % | Lost % | Missions | Failed | Men lost | Green called | Men left when won | Fell short at | Missing | Held | Freed |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	var by := {}
	for key: String in _sorted(campaigns):
		var all: Array = campaigns[key]
		var won := all.filter(func(d: Dictionary) -> bool: return d.won == 1)
		var short := {}
		for one: Dictionary in all:
			one.count = one.missions.size()
			one.failed = one.missions.filter(func(d: Dictionary) -> bool: return d.get("won", 0) == 0).size()
			if one.won == 0:
				short[one.missions[-1].id] = short.get(one.missions[-1].id, 0) + 1
			for what: String in ["missing", "held", "freed"]:
				one[what] = one.missions.reduce(func(sum: int, d: Dictionary) -> int: return sum + int(d.get(what, 0)), 0)
			for d: Dictionary in one.missions:
				var row := "%s | %s" % [key.split(" ", false)[1], d.id]
				by[row] = _add(by.get(row, [0, 0, 0, 0, 0]), [1, d.get("won", 0), d.get("lost", 0), d.get("men", 0), d.get("left", 0)])
		print("| %s | %d | %.0f | %.0f | %.1f | %.1f | %.1f | %.1f | %.1f | %s | %.2f | %.2f | %.2f |" % ([key.split(" ", false)[1], all.size(), 100 * _mean(all, "won"), 100.0 * all.filter(func(d: Dictionary) -> bool: return d.over == "lost").size() / all.size(),
				_mean(all, "count"), _mean(all, "failed"), _mean(all, "lost"), _mean(all, "green"), _mean(won, "team"), " ".join(PackedStringArray(short.keys().map(func(id: String) -> String: return "%s %d" % [id, short[id]])))] + ["missing", "held", "freed"].map(func(what: String) -> float: return _mean(all, what))))
	print("\n| Campaigns | Mission | Played | Won % | Lost each | Men who went | Team after |\n| --- | --- | --- | --- | --- | --- | --- |")
	for row: String in _sorted(by):
		var it: Array = by[row]
		print("| %s | %d | %.0f | %.2f | %.1f | %.1f |" % [row, it[0], 100.0 * it[1] / it[0], float(it[2]) / it[0], float(it[3]) / it[0], float(it[4]) / it[0]])


func _add(a: Array, b: Array) -> Array:
	return range(b.size()).map(func(i: int) -> float: return a[i] + b[i])


func _mean(list: Array, key: String) -> float:
	var sum := 0.0
	for one: Dictionary in list:
		sum += one[key]
	return sum / maxi(list.size(), 1)


func _sorted(table: Dictionary) -> Array:
	var keys := table.keys()
	keys.sort()
	return keys
