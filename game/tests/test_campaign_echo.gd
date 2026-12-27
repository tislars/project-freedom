extends TestSuite
## Every result echoes: what became of a mission changes the next one, and only that one (design, section 9).

const Way := preload("res://tests/test_campaign.gd")
const THREE := ["Corin", "Vale", "Marek"]


## The real missions. This one has just been played, and the next is on the page.
static func after(id: String, won: bool, habit: String = "", to: String = "") -> Campaign:
	var c := Campaign.fresh(7)
	c.at = to if to != "" else c.ways(id)[0] if won else c.node(id).failed
	c.echo = {"from": id, "won": won, "habit": habit}
	return c


static func begin(c: Campaign, which: int = -1) -> Mission:
	c.begin(Array(c.briefing(which).proposed), "", which)
	return c.mission


## The next mission in one set of routes, with the echo and nothing else.
static func filled(id: String, won: bool, i: int, rested: bool = false, to: String = "") -> Dictionary:
	var c := after(id, won, "", to)
	var data := Setup.fill(Setup.read(c.at), 1, {"set": i})
	c._prepare(data, -1, rested)
	return data


## Every echo of the road: [the mission that causes it, won or not, what it does, where it leads].
static func all() -> Array:
	var list := []
	for d: Dictionary in Campaign.story.missions:
		if d.get("echo", {}).has("won"):
			for to: String in Campaign.fresh(1).ways(d.id):
				list.append([d.id, true, d.echo.get(to, d.echo.won), to])
		if d.get("echo", {}).has("failed"):
			list.append([d.id, false, d.echo.failed, d.failed])
	return list


static func reserve(m: Mission) -> Array:
	return m.soldiers.filter(func(s: Squad) -> bool: return s.group != null and s.group.role == "reserve")


func back(c: Campaign) -> Campaign:
	var it := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)
	same(JSON.stringify(it.to_dict()), JSON.stringify(c.to_dict()), "the same after saving")
	return it


func test_which_result_does_what() -> void:
	same(all().map(func(one: Array) -> Array: return [one[0], one[3] if one[1] else "", one[2].keys().filter(func(key: String) -> bool: return key != "text")[0]]), [
			["halden", "ostrel", "late"], ["halden", "sorrel", "late"], ["ostrel", "orrin", "told"], ["ostrel", "", "signs"], ["sorrel", "orrin", "late"], ["sorrel", "", "signs"],
			["orrin", "corvane", "told"], ["orrin", "keldrow", "late"], ["corvane", "wendrel", "instead"], ["corvane", "kestrane", "instead"], ["corvane", "", "old_hand"],
			["keldrow", "wendrel", "told"], ["keldrow", "kestrane", "told"], ["keldrow", "", "old_hand"], ["wendrel", "brannock", "told"], ["wendrel", "", "early"],
			["kestrane", "brannock", "instead"], ["kestrane", "", "early"]], "the table of the design")


## Whatever it does, it does it in both sets, because the briefing says it before you know which one it is.
func test_every_echo_works_where_it_leads() -> void:
	for one: Array in all():
		var by: Dictionary = one[2]
		var c := after(one[0], one[1], "", one[3])
		same(by.size(), 2, "%s: one effect and its sentence" % one[0])
		yes(by.text.length() in range(20, 80) and by.text.ends_with("."), "%s: a short sentence" % one[0])
		same(c.briefing().echo, [by.text] as Array[String], "%s: the briefing says it" % one[0])
		for i in Setup.sets(c.at):
			var what := "%s to %s, set %d" % [one[0], c.at, i]
			var plain := Setup.fill(Setup.read(c.at), 1, {"set": i})
			var with := filled(one[0], one[1], i, false, one[3])
			var m := Mission.from_data(with, 1)
			var usual := Mission.from_data(plain, 1)
			yes(m.alarm != null and not m.alarm.wave.is_empty(), what + ": it has an alarm and reinforcements")
			same([m.alarm.signs, m.alarm.early], [int(by.get("signs", 0)), int(by.get("early", 0)) - int(by.get("late", 0))], what + ": signs and turns")
			var types := usual.alarm.wave.map(func(d: Dictionary) -> String: return d.type)
			yes("enemy_gunner" in types, what + ": they bring a machine gun as a rule")
			same(m.alarm.wave.map(func(d: Dictionary) -> String: return d.type), types.map(func(type: String) -> String: return by.get("instead", {}).get(type, type)), what + ": who comes")
			same(m.told().map(func(d: Dictionary) -> int: return d.id), reserve(m).filter(func(s: Squad) -> bool: return not s.spotted).map(func(s: Squad) -> int: return s.id) if by.has("told") else [], what + ": who you know of but for who you see")
			yes(not by.has("told") or not m.told().is_empty(), what + ": somebody you didn't see")
			yes(reserve(m).size() >= 2, what + ": there is a reserve")
			var hands := func(of: Mission) -> int: return of.soldiers.filter(func(s: Squad) -> bool: return s.stays).size()
			same(hands.call(m) - hands.call(usual), 1 if by.has("old_hand") else 0, what + ": old hands more")


## A lone rifleman who stands, and with him never more than two. A guard of who is held there doesn't count, as in the mission files.
func test_who_becomes_an_old_hand() -> void:
	for id: String in ["corvane", "keldrow"]:
		for i in 2:
			var with := filled(id, false, i)
			var who: Array = with.enemies.filter(func(d: Dictionary) -> bool: return d.name == with.old_hand)
			same([who.size(), who[0].type, who[0].stays], [1, "enemy_rifleman", true], "one rifleman")
			yes(["route", "role", "tells", "slips", "group"].all(func(key: String) -> bool: return not who[0].has(key)), "who has nothing else to do")
			yes(with.enemies.filter(func(d: Dictionary) -> bool: return d.has("stays")).size() <= 2, "two at most")


## Exactly what you know after somebody let it slip.
func test_you_know_where_the_reserve_waits() -> void:
	for won: bool in [true, false]:
		var m := begin(after("ostrel", won))
		for s: Squad in reserve(m):
			same([s.told, s.group.observed, s.spotted, s.last_hex, m.orders(s.id).is_empty()], [won, won, false, s.hex if won else -1, not won], "won %s: %s" % [won, s.name])
			yes(s not in m.known(Squad.OURS), "but you don't see him")
		same(m.soldiers.any(func(s: Squad) -> bool: return s.group != null and s.group.slips != ""), not won, "nobody has a secret that you know already")
	var m := begin(after("wendrel", true))
	same(JSON.stringify(Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict()))).told()), JSON.stringify(m.told()), "and it is saved")


## Nothing else of what you can ask differs: it tells of nobody but the reserve.
func test_it_tells_of_nobody_else() -> void:
	var seen := []
	for told: bool in [true, false]:
		var data := Setup.fill(Setup.read("orrin"), 1, {"set": 0})
		if told:
			data.told = "reserve"
		var m := Mission.from_data(data, 1)
		var others := m.soldiers.filter(func(s: Squad) -> bool: return s not in reserve(m)).map(func(s: Squad) -> int: return s.id)
		seen.append([m.lamp(), m.known(Squad.OURS).map(func(s: Squad) -> int: return s.id), others.map(func(id: int) -> Array: return [m.orders(id), m.red(id)]), m.remembered().filter(func(d: Dictionary) -> bool: return d.id in others)])
	same(seen[0], seen[1], "the others are as unknown as ever")


## In a mission that starts suspicious nobody has sent the reserve yet, so what you know of it still holds.
func test_the_reserve_still_waits_after_a_rest() -> void:
	var m := Mission.from_data(filled("ostrel", true, 0, true), 1)
	same([m.alarm.state, m.told().size(), m.alarm.waits], [Alarm.SUSPICIOUS, 2, true], "it waits")
	m = Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	same(m.told().size(), 2, "also after loading")
	m.alarm._search(m, m.soldiers[0].hex)
	same(m.told().size(), 0, "until it goes looking")
	var d := m.to_dict()
	d.alarm.erase("waits")
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(d))).told().size(), 0, "a mission saved before this")


func test_won_and_failed_and_only_once() -> void:
	for won: bool in [true, false]:
		var c := Way.fresh()
		same([c.echo, c.briefing().echo.size()], [{}, 0], "nothing before the first")
		for id: String in ["millbrook", "halden"]:
			c.begin(Array(c.briefing().proposed))
			Way.end(c, true)
		same(c.at, "ostrel", "both won")
		c.begin(THREE)
		same(c.mission.alarm.early, -1, "a turn later")
		Way.end(c, won)
		same([c.echo.from, c.echo.won, c.briefing().echo], ["ostrel", won, [c.node("ostrel").echo["won" if won else "failed"].text] as Array[String]], "now it is about Ostrel")
		c.begin(THREE)
		same([c.mission.alarm.early, c.mission.alarm.signs], [0, 0 if won else 1], "and no longer about Halden")
		Way.end(c, won)
		same(c.echo.from, "orrin", "and on")


func test_the_last_mission_again_has_no_echo() -> void:
	var c := after("wendrel", false)
	same(begin(c).alarm.early, 1, "the first time")
	c.mission.give_up()
	c.close()
	same([c.at, c.briefing().echo.size(), begin(c).alarm.early], ["brannock", 0, 0], "the second time nothing")


## Resting comes on top of it, and what the page says of it is true.
func test_it_adds_up_with_a_rest() -> void:
	for one: Array in [["halden", true, 0, 1, 1, -1], ["ostrel", false, 1, 1, 1, 0], ["wendrel", false, 0, 1, 1, 1], ["corvane", true, 0, 1, 1, 0]]:
		var c := after(one[0], one[1])
		c.team[1].is_wounded = true
		var rest := c.rest_choice()
		same([rest.now, rest.signs, rest.early], one.slice(2, 5), "after %s: what the page says" % one[0])
		for rests: bool in [false, true]:
			c.mission = null
			c.rest(rests)
			var alarm := begin(c).alarm
			same([alarm.signs, alarm.early], [rest.signs if rests else rest.now, one[5] + (rest.early if rests else 0)], "after %s, rested %s" % [one[0], rests])
			yes(not alarm.is_on(), "it never starts in the alarm")


func test_never_too_many_signs_and_never_at_once() -> void:
	var data := Setup.fill(Setup.read("brannock"), 1)
	for i in 5:
		Setup.change(data, {"signs": 1, "early": 1})
	var m := Mission.from_data(data, 1)
	same([m.alarm.signs, m.alarm.state, m.alarm.wave_in - m.alarm.early], [1, Alarm.SUSPICIOUS, 2], "one sign, and two turns")
	m.alarm._raise(m)
	same(m.alarm.due - m.turn, 2, "after the call")
	data = Setup.fill(Setup.read("brannock"), 1)
	Setup.change(data, {"late": 1})
	m = Mission.from_data(data, 1)
	m.alarm._raise(m)
	same(m.alarm.due - m.turn, int(Alarm.numbers.wave) + 1, "a turn later")


func test_a_mission_file_stays_as_it_was() -> void:
	var data := Setup.read("kestrane")
	var before := JSON.stringify(data)
	Setup.change(Setup.fill(data, 1), {"signs": 1, "old_hand": true, "instead": {"enemy_gunner": "enemy_rifleman"}})
	same(JSON.stringify(data), before, "only the filled one changes")


func test_it_is_saved() -> void:
	var c := back(after("ostrel", false))
	same([c.briefing().echo.size(), begin(c).alarm.signs], [1, 1], "before it begins")
	var d := back(c).to_dict()
	d.level = "changed"
	c = Campaign.from_dict(JSON.parse_string(JSON.stringify(d)))
	same([c.mission, begin(c).alarm.signs], [null, 1], "a mission that begins again keeps it")


func test_older_saves_have_none() -> void:
	var c := after("ostrel", false)
	begin(c)
	c.mission.give_up()
	c.close()
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	d.erase("echo")
	d.history[0].erase("echo")
	yes(Campaign.fits(d), "it fits")
	c = back(Campaign.from_dict(d))
	same([c.briefing().echo.size(), c.briefing(0).echo.size(), c.begin(Array(c.briefing().proposed)), c.mission.alarm.signs], [0, 0, "", 0], "it goes on without")


func test_another_way_under_the_same_echo() -> void:
	var c := after("ostrel", false)
	begin(c)
	c.mission.give_up()
	c.close()
	same(c.at, "keldrow", "the road goes on")
	same(c.briefing(0).echo, [c.node("ostrel").echo.failed.text] as Array[String], "the page of then")
	var before := c.echo.duplicate()
	c = back(c)
	same(begin(c, 0).alarm.signs, 1, "and the mission of then")
	c.mission.give_up()
	c.close()
	same([c.echo, begin(c).alarm.signs], [before, 0], "the next one keeps its own")


## The rule for each habit is in Habits, here only when it counts.
func test_a_habit_only_counts_after_a_mission_that_was_won() -> void:
	var c := Way.fresh()
	c.begin(Array(c.briefing().proposed))
	var habit := Habits.of(c.mission)
	Way.end(c, false)
	same([c.echo.won, c.echo.habit], [false, ""], "nothing to learn from")
	yes(habit is String, "it can be asked")


## Which habits work where can change. What the page says and what the mission does go together.
func test_a_habit_is_told_when_every_set_has_something_for_it() -> void:
	for habit: String in ["", Habits.PAIRS, Habits.OLD_HAND, Habits.SOONER, Habits.LOOKS, "nonsense"]:
		for id: String in ["halden", "ostrel", "orrin", "corvane", "wendrel"]:
			var c := after(id, true, habit)
			var works: bool = habit != "" and not (habit == Habits.SOONER and c.node(id).echo.won.has("late")) and range(Setup.sets(c.at)).all(func(i: int) -> bool: return Habits.adapt(Setup.fill(Setup.read(c.at), 1, {"set": i}), habit))
			var said: Array[String] = [c.node(id).echo.won.text]
			if works and Habits.words(habit) != "":
				said.append(Habits.words(habit))
			same([c.briefing().echo, c._habit(-1)], [said, habit if works else ""], "%s after %s" % [habit, id])
			same(back(c).echo.habit, habit, "saved")
			same(c.begin(Array(c.briefing().proposed)), "", "and it begins")


## Later because of what you did, and sooner because of how: that would cancel out, and the page would say both.
func test_an_opening_is_not_taken_back() -> void:
	var c := after("halden", true, Habits.SOONER)
	begin(c)
	same(c.mission.alarm.early, -1, "the bridge counts")
	c = after("ostrel", true, Habits.SOONER)
	begin(c)
	same(c.mission.alarm.early, 1, "at Orrin they are ready")


func test_the_mill_teaches_them_nothing() -> void:
	for habit: String in [Habits.PAIRS, Habits.OLD_HAND, Habits.SOONER, Habits.LOOKS]:
		same(after("millbrook", true, habit).briefing().echo, [] as Array[String], habit)


## The written quiet ways, under every echo that can come before them.
func test_the_quiet_ways_still_work() -> void:
	for one: Array in all():
		var id: String = one[3]
		for i in Setup.sets(id):
			var text := FileAccess.get_file_as_string("res://tests/routes/%s%s_quiet.txt" % [id, "_b" if i == 1 else ""])
			var head := {"seed": "1", "start": ""}
			for line in text.split("\n"):
				if line.get_slice(" ", 0) in head:
					head[line.get_slice(" ", 0)] = line.get_slice(" ", 1)
			var data := Setup.fill(Setup.read(id), head.seed.to_int(), {"set": i, "start": head.start})
			var c := after(one[0], one[1], "", id)
			c._prepare(data, -1, false)
			var route := Route.on(Mission.from_data(data, head.seed.to_int()), text)
			yes(route.won() and route.losses() == 0 and route.problems.is_empty(), "%s %s, then %s, set %d: %s, %s" % [one[0], "won" if one[1] else "failed", id, i, route.summary(), route.problems])
