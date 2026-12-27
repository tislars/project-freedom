extends TestSuite
## Loose ends: something small lies off your way, and it helps in the next mission (design, sections 8 and 9).

const Jobs := preload("res://tests/test_mission_job.gd")
const Way := preload("res://tests/test_campaign.gd")
const THREE := ["Corin", "Vale", "Marek"]
const ROUTES := "res://tests/routes/"


static func field(kind: String = "chest") -> Mission:
	var m := Jobs.fresh({"kind": "take", "place": "spot", "get_out": true})
	m.find = {"kind": kind, "hex": [6, 7], "where": "in the grass"}
	Jobs.theirs(m)
	return m


## A mission of the campaign in which one of yours has just taken it, unless he is called "".
static func with_find(c: Campaign, kind: String, who: String, team: Array = THREE) -> void:
	c.begin(team)
	c.mission.find = {"kind": kind, "hex": [2, 2], "where": "in the grass"}
	for s in c.mission.soldiers:
		if s.name == who:
			c.mission.find.by = s.id


## Has just brought something from a mission, and Vale is wounded.
static func after(kind: String, id: String = "wendrel", won: bool = true) -> Campaign:
	var c := Way.fresh()
	c.at = id
	with_find(c, kind, "Corin")
	Way.end(c, won, {"Vale": "wounded"})
	return c


## The real mission that comes after one, with something from it.
static func really(id: String, kind: String, won: bool = true, way: int = 0, names: Array = []) -> Campaign:
	var c := Campaign.fresh(7, Campaign.story, names)
	c.at = c.ways(id)[way] if won else c.node(id).failed
	c.finds.assign([kind])
	return c


func back(c: Campaign) -> Campaign:
	var it := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)
	same(JSON.stringify(it.to_dict()), JSON.stringify(c.to_dict()), "the same after saving")
	return it


func through_json(m: Mission) -> void:
	var it := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same(str(it.loose_end()), str(m.loose_end()), "saved")


# In the mission.


func test_who_stands_on_it_takes_it() -> void:
	var m := field()
	var s := Jobs.ours(m, "rifleman", 4, 7, "Vale")
	var at := m.level.at(6, 7)
	same(m.loose_end(), {"kind": "chest", "name": "Medical chest", "hex": at, "state": "there", "by": -1}, "you know where it lies")
	through_json(m)
	same(Jobs.one(m.move(s.id, m.level.at(5, 7)), "took"), {}, "not from the next hex")
	m.end_turn()
	same(Jobs.one(m.move(s.id, at), "took"), {"kind": "took", "id": s.id, "at": at, "find": "chest"}, "but on it")
	same([m.loose_end().state, m.loose_end().by, s.acted, m.job.state], ["carried", s.id, false, ""], "it takes no action, and isn't the job")
	through_json(m)
	m.end_turn()
	same(Jobs.one(m.move(s.id, m.level.at(7, 7)), "took"), {}, "once")


func test_it_is_yours_when_he_gets_home() -> void:
	for fate: String in ["home", "lost", "rescued"]:
		var m := field()
		var s := Jobs.ours(m, "rifleman", 6, 7, "Vale")
		var friend := Jobs.ours(m, "rifleman", 6, 8)
		m._check_end()
		m._hurt(s, 20 if fate != "home" else 0)
		same(m.loose_end().state, "carried", "also while he lies there")
		if fate == "rescued":
			m.act(friend.id, "rescue", s.id)
		elif fate == "lost":
			m._lose(s)
		m.give_up()
		same(m.loose_end().state, "lost" if fate == "lost" else "home", fate)


## Where nobody has to get out, everyone is home at the end.
func test_it_is_home_when_the_mission_ends_at_once() -> void:
	var m := field()
	m.win.get_out = false
	var s := Jobs.ours(m, "rifleman", 6, 7)
	m._check_end()
	s.hex = m.level.at(10, 5)
	m.end_turn()
	same([m.over, m.loose_end().state], ["won", "home"], "with who carries it")


func test_an_enemy_doesnt_take_it() -> void:
	var m := field()
	Jobs.ours(m, "rifleman", 2, 2)
	Jobs.theirs(m, 6, 7)
	m._check_end()
	same(m.loose_end().state, "there", "it stays")


func test_a_mission_without_one() -> void:
	var m := Jobs.fresh({"kind": "take", "place": "spot"})
	same(m.loose_end(), {}, "nothing")
	var old := field().to_dict()
	old.erase("find")
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(old)), field().level).loose_end(), {}, "nor in an older save")


# In the campaign.


func test_what_comes_home_is_told_and_saved() -> void:
	for kind: String in Finds.all:
		var c := Way.fresh()
		c.at = "wendrel"
		with_find(c, kind, "Corin")
		var page := Way.end(c, true)
		same([page.brought.kind, page.brought.name, page.brought.text.begins_with("Corin brought ")], [kind, "Corin", true], kind)
		same(Array(back(c).finds), [kind], "yours")
		yes(c.diary()[0].text.any(func(line: String) -> bool: return "Corin" in line) or c.diary()[0].text.size() == DiaryWords.MOST, "the diary has it: %s" % [c.diary()[0].text])


func test_nothing_when_it_stays_or_is_lost() -> void:
	for who: String in ["", "Vale"]:
		var c := Way.fresh()
		c.at = "wendrel"
		with_find(c, "chest", who)
		same(Way.end(c, true, {"Vale": "lost"}).brought, {}, "taken by '%s'" % who)
		same(c.finds.size(), 0, "nothing")


## A mission that failed can still have been worth something.
func test_it_counts_after_a_failure_too() -> void:
	var c := after("map", "halden", false)
	same([c.at, Array(c.finds)], ["sorrel", ["map"]], "on the other road")


func test_the_chest_makes_one_well() -> void:
	var c := after("chest")
	same(Array(c.can_treat()), ["Vale"], "who is wounded")
	yes(not c.treat("Corin"), "not who is well")
	yes(c.treat("Vale"), "Vale")
	var vale: Dictionary = c.roster().filter(func(s: Dictionary) -> bool: return s.name == "Vale")[0]
	same([vale.strength, vale.wounded, vale.treated], [10, false, true], "it shows at once")
	same(c.rest_choice(), {}, "nobody is left who has to rest")
	c = back(c)
	yes(c.treat("") and c.roster().any(func(s: Dictionary) -> bool: return s.wounded), "until it begins he can change his mind")
	c.treat("Vale")
	c.begin(THREE)
	same([c.mission.soldiers[1].name, c.mission.soldiers[1].strength, c.finds.size(), c.treats], ["Vale", 10, 0, ""], "and then it is used")
	same(c.mission.alarm.signs if c.mission.alarm else 0, 0, "and they know nothing")
	Way.end(back(c), true)
	Way.end(c, false)
	c.begin(THREE, "", c.history.size() - 1)
	same(c.mission.soldiers[1].strength, 10, "another way has him well too")


func test_the_chest_is_only_used_on_who_goes() -> void:
	var c := after("chest")
	c.treat("Vale")
	c.begin(["Corin", "Harker", "Marek"])
	same([Array(c.finds), c.treats], [["chest"], ""], "he stayed, so it is still there")
	Way.end(c, false, {"Marek": "wounded"})
	same([Array(c.finds), Array(c.can_treat())], [["chest"], ["Marek"]], "and it stays until somebody needs it")


## Who rests needs no chest.
func test_the_chest_and_a_rest() -> void:
	var c := Campaign.fresh(7)
	c.at = "brannock"
	c.finds.assign(["chest"])
	for name: String in ["Harker", "Vale"]:
		c._named(name, c.team).is_wounded = true
	c.treat("Vale")
	same(c.rest_choice().who.map(func(s: Dictionary) -> String: return s.name), ["Harker"], "a rest is for the others")
	c.rest(true)
	same([c.treats, Array(c.can_treat()), c.treat("Vale")], ["", [], false], "after a rest nobody needs it")
	c.begin(Array(c.briefing().proposed))
	same(Array(c.finds), ["chest"], "so it is kept")


func test_no_chest_no_cure() -> void:
	var c := after("map")
	same([Array(c.can_treat()), c.treat("Vale")], [[], false], "only with a chest")


## It works in both sets of every mission it can be brought to, and the page before it says so.
func test_the_map_and_the_grenades() -> void:
	for d: Dictionary in Campaign.story.missions:
		var find: Dictionary = Setup.read(d.id).get("find", {})
		if find.is_empty() or Finds.all[find.kind].get("keeps", false):
			continue
		for way in Campaign.story.missions.filter(func(one: Dictionary) -> bool: return one.id == d.id)[0].won.size() + 1:  # Every way of the fork, and the one after a failure.
			var c := really(d.id, find.kind, way > 0, maxi(way - 1, 0))
			yes(Finds.all[find.kind].text in c.briefing().echo, "%s: the briefing says it" % d.id)
			for i in Setup.sets(c.at):
				var data := Setup.fill(Setup.read(c.at), 1, {"set": i})
				c._prepare(data, -1, false)
				var m := Mission.from_data(data, 1)
				var what := "%s to %s, set %d" % [d.id, c.at, i]
				if find.kind == "map":
					yes(m.told().all(func(one: Dictionary) -> bool: return m.soldiers[one.id].group.role == "reserve") and m._enemies().all(func(s: Squad) -> bool: return s.group.role != "reserve" or s.told or s.spotted), what + ": where the reserve waits, or you see it")
				else:
					for s in m.soldiers:
						if s.side == Squad.OURS:
							same(s.left("grenades"), 3 if s.type.id == "rifleman" else -1, "%s: %s" % [what, s.name])


## Who can carry less gets one more as well, and who has none gets none. The card of a quirk stays true about the rest.
func test_the_grenades_and_a_quirk() -> void:
	var c := really("orrin", "grenades", true, 0, ["Corin", "Ilse", "Joss", "Brandt", "Petra", "Quill"])
	var data := Setup.fill(Setup.read(c.at), 1, {})
	data.soldiers = c.team.map(func(s: Soldier) -> Dictionary: return {"name": s.name, "type": s.type, "strength": 10, "skill": "", "quirk": s.quirk, "hex": data.soldiers[0].hex, "facing": 0})
	c._prepare(data, -1, false)
	var m := Mission.from_data(data, 1)
	var left := {}
	for s in m.soldiers:
		if s.side == Squad.OURS:
			left[s.name] = [s.left("grenades"), s.left("charge")]
	same([left.Ilse[0], left.Joss[0], left.Petra, left.Quill], [2, 3, [-1, 3], [-1, 1]], "one more grenade, and as many charges as before")


## At the fork you still choose, and what you found counts on both roads.
func test_a_find_and_the_fork() -> void:
	var c := really("orrin", "grenades")
	c.finds.append("chest")
	c.history.append({"id": "orrin", "won": true, "setup": {}, "team": []})
	c._named("Vale", c.team).is_wounded = true
	c.treat("Vale")
	for one in c.choices():
		c.choose(one.id)
		same([c.treats, Array(c.finds), Finds.all.grenades.text in c.briefing().echo], ["Vale", ["grenades", "chest"], true], one.id)
		same(back(c).treats, "Vale", "saved at " + one.id)


func test_it_holds_for_one_mission() -> void:
	var c := after("grenades", "orrin")
	c.begin(THREE)
	same(c.mission.soldiers[1].left("grenades"), 3, "Vale has one more")
	same(back(c).mission.soldiers[1].left("grenades"), 3, "saved")
	Way.end(c, true)
	same([c.finds.size(), c.history[-1].finds], [0, ["grenades"]], "used, and written down")
	c = back(c)
	c.begin(THREE)
	same(c.mission.soldiers[1].left("grenades"), 2, "not in the one after it")
	c.mission = null
	c.begin(THREE, "", c.history.size() - 1)
	same(c.mission.soldiers[1].left("grenades"), 3, "but when that one is played another way")


func test_another_way_has_nothing_to_find() -> void:
	var c := Campaign.fresh(7)
	c.at = "brannock"
	c.history.append({"id": "wendrel", "won": true, "setup": {"start": "west", "set": 0}, "team": c.team.map(func(s: Soldier) -> Dictionary: return s.to_dict())})
	same(c.briefing(0).find, "", "the page doesn't speak of it")
	c.begin(Array(c.briefing(0).proposed), "", 0)
	same(c.mission.loose_end(), {}, "nor is it there")
	c.mission.give_up()
	same([c.close().brought, c.finds.size()], [{}, 0], "nothing changes")


func test_a_campaign_saved_before_there_was_anything_to_find() -> void:
	var c := after("chest")
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	d.erase("finds")
	d.erase("treats")
	d.history[0].erase("finds")
	yes(Campaign.fits(d, c.data), "it fits")
	var it := Campaign.from_dict(d, c.data)
	same([it.finds.size(), it.treats, it.begin(THREE), it.mission.soldiers[1].strength], [0, "", "", 5], "and goes on without")
	Way.end(it, true)
	same(it.begin(THREE, "", 0), "", "also another way")


func test_with_an_echo_a_habit_and_a_rest() -> void:
	var c := really("halden", "map")
	c.echo = {"from": "halden", "won": true, "habit": Habits.PAIRS}
	c._named("Vale", c.team).is_wounded = true
	c.rest(true)
	same(c.briefing().echo.size(), 3, "a sentence each: %s" % [c.briefing().echo])
	same([c.rest_choice().signs, c.rest_choice().early], [1, 1], "resting costs the same")
	c.begin(Array(c.briefing().proposed))
	same([c.mission.alarm.signs, c.mission.alarm.early, c.mission.told().is_empty()], [1, 0, false], "all of it counts")


# On the maps.


func finders() -> Array:
	return Array(DirAccess.get_files_at("res://data/missions")).filter(func(file: String) -> bool: return file.ends_with(".json") and Setup.read(file.get_basename()).has("find")).map(func(file: String) -> String: return file.get_basename())


## A choice, so there is always somebody near, and it is never on the way.
func test_where_they_lie() -> void:
	same(finders().size(), 3, "a few good ones")
	for id: String in finders():
		var data := Setup.read(id)
		yes(Finds.all.has(data.find.kind), id + ": something that exists")
		yes(Finds.words(data.find).length() < 110 and not "{" in Finds.words(data.find), id + ": a short sentence")
		for i in Setup.sets(id):
			var m := Mission.start(id, 1, {"set": i})
			var at := Finds.hex(m)
			yes(m.level.can_stand(at) and at not in Job.hexes(m), "%s %d: a free hex that isn't the job" % [id, i])
			yes(m._enemies().any(func(s: Squad) -> bool: return m.level.distance(s.hex, at) <= 5), "%s %d: somebody is near" % [id, i])
			for start: Dictionary in Setup.starts(id):
				yes(Array(start.hexes).all(func(hex: int) -> bool: return m.level.distance(hex, at) >= 6), "%s: far from %s" % [id, start.id])


## The ways through a mission do without. The ones that fetch it are called _find.
func test_the_job_never_needs_it() -> void:
	for file in DirAccess.get_files_at(ROUTES):
		var mission := file.get_slice("_", 0)
		if mission in finders() and ("_quiet" in file or "_find" in file):
			var route := Route.play(ROUTES + file)
			same([route.won(), Finds.state(route.m)], [true, Finds.HOME if "_find" in file else Finds.THERE], "%s: %s" % [file, route.summary()])
