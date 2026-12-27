extends TestSuite
## Which mission has another kind of day (design, section 9): from the seed, told before you choose who goes, and never two in a row.

const Way := preload("res://tests/test_campaign.gd")


## A campaign on the real road, played with these results, as [id, day] for each mission.
static func days(with_seed: int, wins: Array) -> Array:
	var c := Way.fresh(with_seed)
	var list := []
	while c.over == "" and list.size() < wins.size():
		var page := c.briefing()
		c.begin(Array(page.proposed))
		list.append([c.at, page.day.get("id", ""), c.mission.day.id])
		Way.end(c, wins[list.size() - 1])
	return list


static func back(c: Campaign) -> Campaign:
	return Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)


## The first seed that has another kind of day in the third mission.
static func on_a_day(id: String = "") -> Campaign:
	for i in 200:
		var c := Way.fresh(i)
		for two in 2:
			c.begin(Array(c.briefing().proposed))
			Way.end(c, true)
		if c.day_of() != "" and id in ["", c.day_of()]:
			return c
	return null


func test_the_road_names_days_that_exist() -> void:
	for d: Dictionary in Campaign.story.missions:
		for id: String in d.get("days", []):
			yes(Day.all.has(id) and id != "", "%s: %s" % [d.id, id])
			if id == "rain":  # Else it only makes the mission easier.
				var level := Level.named(Setup.read(d.id).level)
				yes(Array(level.ground).count("crops") >= 10, "%s has crops that keep a track: %d" % [d.id, Array(level.ground).count("crops")])
		same(d.has("days"), d.id not in ["millbrook", "halden", "kestrane"], "%s: never while you still learn to play, and nothing for the halt" % d.id)
		if "fog" in d.get("days", []):
			yes(not Level.named(Setup.read(d.id).level).is_night, "%s: no fog at night, that only hurts you" % d.id)


func test_what_the_page_says_is_so() -> void:
	for i in 6:
		for one: Array in days(i, [i % 2 == 0, i % 3 > 0, true, i % 5 > 0, true]):
			same(one[1], one[2], "seed %d, %s: the page and the mission" % [i, one[0]])


## Without playing it: only what the history says of the days before.
func test_never_twice_in_a_row_and_one_in_three() -> void:
	var count := {"": 0, "rain": 0, "fog": 0}
	var c := Campaign.fresh(0)
	for i in 300:
		c.seed_number = i
		c.history.clear()
		var before := ""
		for id: String in ["millbrook", "halden", "ostrel", "orrin", "corvane", "kestrane", "brannock", "brannock"]:
			c.at = id
			var day := c.day_of()
			yes(before == "" or day == "", "seed %d, %s: %s after %s" % [i, id, day, before])
			yes(day == "" or day in c.node(id).get("days", []), "%s can have %s" % [id, day])
			c.history.append({"id": id, "day": day})
			before = day
			if id not in ["millbrook", "halden"]:
				count[day] += 1
	var all: int = count[""] + count.rain + count.fog
	yes(count[""] * 100 / all in range(60, 80), "about one in three is another day: %s" % [count])
	yes(mini(count.rain, count.fog) * 100 / all >= 10, "and both come: %s" % [count])


func test_at_a_fork_each_way_tells_its_day() -> void:
	var c := Campaign.fresh(0)
	c.at = "corvane"
	c.history.append({"id": "orrin", "won": true, "day": ""})
	c.echo = {"from": "corvane", "won": true, "habit": ""}
	c.history.append({"id": "corvane", "won": true, "day": ""})
	c.at = "wendrel"
	var seen := {}
	for i in 60:
		c.seed_number = i
		var told: Array = c.choices().map(func(one: Dictionary) -> String: return one.day)
		same(told[0], Day.named(c.day_of()).name, "the way that is proposed")
		c.choose("kestrane")
		same(told[1], Day.named(c.day_of()).name, "and the other")
		c.choose("wendrel")
		seen[told] = true
	same(seen.keys().map(func(two: Array) -> String: return ",".join(PackedStringArray(two))).filter(func(two: String) -> bool: return two not in [",", "Rain,", "Fog,"]), [], "nothing but an ordinary day at Kestrane")
	same(seen.size(), 3, "all three come")


func test_the_same_seed_has_the_same_days() -> void:
	same(days(5, [true, true, true, true]), days(5, [true, true, true, true]), "twice")


func test_the_day_is_on_the_page_and_stays() -> void:
	var c := on_a_day()
	var day := c.day_of()
	same(c.briefing().day, {"id": day, "name": Day.named(day).name, "words": Day.named(day).words}, "with its words")
	c = back(c)
	same(c.day_of(), day, "after saving")
	c.begin(Array(c.briefing().proposed))
	same([c.day_of(), c.mission.day.id], [day, day], "while it goes on")
	c = back(c)
	same([c.day_of(), c.mission.day.id], [day, day], "and after saving halfway")
	Way.end(c, true)
	same(back(c).history.map(func(one: Dictionary) -> String: return one.day), ["", "", day], "and it is in the history")


func test_another_way_has_the_day_it_had() -> void:
	for id: String in ["rain", "fog"]:
		var c := on_a_day(id)
		c.begin(Array(c.briefing().proposed))
		Way.end(c, true)
		same(c.briefing(2).day.get("id", ""), id, "the page")
		same(c.begin(Array(c.briefing(2).proposed), "", 2), "", "it begins")
		same(c.mission.day.id, id, "the mission")
		same(c.day_of(), "", "and what comes next is as it was")
		same(c.briefing(1).day, {}, "an ordinary one stays ordinary")


func test_an_older_save_goes_on() -> void:
	var c := on_a_day()
	c.begin(Array(c.briefing().proposed))
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	d.mission.erase("day")
	d.mission.erase("tracks")
	for one: Dictionary in d.history:
		one.erase("day")
	var old := Campaign.from_dict(d, c.data)
	same([old.mission.day.id, old.day_of(), old.briefing(1).day], ["", "", {}], "on an ordinary day")
	Way.end(old, true)
	same(old.history[-1].day, "", "until it is over")


## A quiet way is left on each kind of day a mission can have, without anyone lost: the written one, or another for the rain.
func test_a_quiet_way_is_left() -> void:
	for d: Dictionary in Campaign.story.missions:
		for day: String in d.get("days", []):
			for of_set: String in ["", "_b"]:
				var file := "res://tests/routes/%s%s_%%s.txt" % [d.id, of_set]
				var other := file % day
				var route := Route.play(other if FileAccess.file_exists(other) else file % "quiet", -1, false, false, day)
				same([route.m.day.id, route.won(), route.losses(), route.downs], [day, true, 0, 0], "%s%s, %s: %s" % [d.id, of_set, day, route.report()])
