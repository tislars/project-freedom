extends TestSuite
## What the enemy hears of a mission, and the report made of it afterwards (design, section 9).

const Way := preload("res://tests/test_campaign.gd")
const Missing := preload("res://tests/test_campaign_missing.gd")
const Reports := preload("res://tools/reports.gd")
const D := preload("res://tests/test_diary.gd")
const ROUTES := "res://tests/routes/"
const FACTS := {"why": "none", "where": "", "sure": false, "alarm": false, "seen": 0, "loud": 0, "men": 0, "found": false, "alone": false, "done": true, "tried": false, "fell": 0}


static func guard(col: int, row: int, facing: int = 0, called: String = "Guard") -> Dictionary:
	return {"name": called, "type": "enemy_rifleman", "hex": [col, row], "facing": facing}


## The facts at the end, however far it is.
static func end(m: Mission) -> Dictionary:
	m.over = "won"
	return m.hearsay.facts(m)


static func entry(facts: Dictionary, more: Dictionary = {}) -> Dictionary:
	return {"id": "halden", "won": true, "soldiers": [{"name": "Vale", "fate": "home"}], "found": {}, "theirs": FACTS.merged(facts, true)}.merged(more, true)


static func keys(one: Dictionary) -> Array:
	return ReportWords._tell(one).map(func(it: Dictionary) -> String: return it.key)


# What he hears.


func test_nobody_noticed_anything() -> void:
	var m := D.field({}, [guard(28, 5)])
	m.end_turn()
	same(m.hearsay.facts(m), {}, "nothing of it before the end")
	same(end(m), FACTS, "and then nothing happened")


func test_a_shot() -> void:
	var m := D.field({}, [guard(9, 1), guard(27, 1, 0, "Friend")])
	m.soldiers[2].hex = m.level.at(3, 1)
	m.look_round()
	yes(not m.act(2, "shoot", 3).is_empty(), "he shoots")
	for i in 3:
		m.end_turn()
	var facts := end(m)
	yes(m.alarm.is_on() and facts.alarm and facts.sure, "the alarm")
	yes(facts.why in ["shot", "attack"], "and why: %s" % [facts])
	same([facts.loud, facts.seen], [1, 1], "from one place, by one man")


## Two shots from nearly the same place are one place.
func test_places_that_are_loud() -> void:
	var m := D.field({}, [guard(28, 5)])
	for at: Array in [[2, 5, 1], [3, 5, 1], [9, 5, 2]]:
		m.hearsay.follow(m, {"kind": "shot", "id": 0})
		Notice.noise(m, 3, m.level.at(at[0], at[1]), m.soldiers[0])
		same(m.hearsay.loud.size(), at[2], str(at))
	m.hearsay.follow(m, {"kind": "blast", "id": 1, "job": 1})
	Notice.noise(m, 3, m.level.at(20, 5), m.soldiers[0])
	same(m.hearsay.loud.size(), 2, "the big charge is the job, and doesn't count")


func test_what_a_noise_is() -> void:
	for want: Array in [[{"kind": "stone", "id": 0, "knock": 0}, "stone"], [{"kind": "stone", "id": 0, "knock": 1}, "knock"], [{"kind": "bell", "id": 0}, "bell"], [{"kind": "move", "id": 0}, "steps"], [{"kind": "cackle"}, "geese"], [{"kind": "load", "id": 0}, "accident"], [{"kind": "something new", "id": 0}, ""], [{"kind": "move", "id": 3}, ""]]:
		var m := D.field({}, [guard(28, 5)])
		m.hearsay.follow(m, want[0])
		Notice.noise(m, 2, m.level.at(26, 5), m.soldiers[0])
		same(m.hearsay.notes.map(func(one: Dictionary) -> String: return one.why), [want[1]], str(want[0]))
		same(end(m).sure, false, "a noise alone is nobody")


## He heard it, and then he was gone. So nobody tells of it.
func test_a_man_who_can_tell_nothing_any_more() -> void:
	for tells: bool in [false, true]:
		var m := D.field({}, [guard(26, 5), guard(28, 11, 0, "Friend")])
		m.hearsay.because(m, m.soldiers[3].group, "seen", m.soldiers[0].hex)
		if tells:
			m.hearsay.tell(m.soldiers[3].group)
		m.soldiers[3].strength = 0
		var facts := end(m)
		same([facts.why, facts.sure, facts.men], ["seen", true, 1] if tells else ["none", false, 1], "told: %s" % tells)


func test_a_man_who_is_missed() -> void:
	var m := D.field({}, [guard(26, 5), guard(24, 1, 0, "Second"), guard(28, 11, 0, "Friend")])
	m.soldiers[3].strength = 0
	m.soldiers[4].strength = 0
	m.alarm._take_reports(m)
	yes(m.alarm.is_on(), "two are missed")
	same([m.hearsay.alarm.why, end(m).sure], ["missed", true], "that is why, and now he knows")


func test_the_first_reason_of_who_calls() -> void:
	var m := D.field({}, [guard(26, 5), guard(28, 11, 0, "Friend")])
	var g := m.soldiers[3].group
	m.hearsay.because(m, g, "stone", 0)
	Notice.suspect(m, g, 0)
	m.turn += 1
	m.hearsay.because(m, g, "glimpse", 0)
	Notice.suspect(m, g, 0)
	same(g.mark, "!", "the second time he knows")
	m.hearsay.because(m, g, "shot", 0)
	m.alarm._take_calls(m, [g] as Array[Group])
	same(m.hearsay.alarm.why, "glimpse", "what made him sure, and not what came after it")
	m.hearsay.because(m, m.soldiers[4].group, "bell", 0)
	same(m.hearsay.notes.size(), 2, "after the alarm nothing is added")


## No rule and nothing on the screen reads it: without it a whole mission goes the same way, and nothing is given before the end.
func test_nobody_reads_it_before_the_end() -> void:
	for file: String in ["halden_quiet", "orrin_open"]:
		var text := FileAccess.get_file_as_string(ROUTES + file + ".txt")
		var with := Route.on(Route.begin(text), text).m
		var without := Route.begin(text)
		without.hearsay.alarm = {"why": "", "where": ""}  # As if it was all over for him already, so he notes nothing.
		Route.on(without, text)
		var states := [with, without].map(func(m: Mission) -> Dictionary:
			var d := m.to_dict()
			d.erase("hearsay")
			return d)
		yes(JSON.stringify(with.hearsay.to_dict()) != JSON.stringify(without.hearsay.to_dict()), file + ": they differ")
		same(JSON.stringify(states[0]), JSON.stringify(states[1]), file + ": and the mission doesn't")
	for folder: String in ["res://sim/mission", "res://sim/campaign", "res://view/mission", "res://view/campaign", "res://view/home"]:
		for name: String in DirAccess.get_files_at(folder):
			if name.ends_with(".gd") and name not in ["hearsay.gd", "mission.gd"]:
				for line in FileAccess.get_file_as_string(folder + "/" + name).split("\n"):
					for call_: String in line.split("hearsay.").slice(1):
						yes(["because(", "knows(", "tell(", "sign(", "raise(", "sound(", "geese(", "facts("].any(func(may: String) -> bool: return call_.begins_with(may)), "%s: %s" % [name, line])


func test_it_is_saved_in_the_middle() -> void:
	var text := FileAccess.get_file_as_string(ROUTES + "halden_b_quiet.txt")
	var m := Route.begin(text)
	m.hearsay.because(m, m._enemies()[0].group, "glimpse", 5)
	m.hearsay.seen.append(["", 1])
	m.hearsay.loud.append(["shot", 7])
	var it := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	same(JSON.stringify(it.hearsay.to_dict()), JSON.stringify(m.hearsay.to_dict()), "the same, in whole numbers")
	var d: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	d.erase("hearsay")
	it = Mission.from_dict(d)
	it.end_turn()
	same(end(it), {}, "an older save has no report")


# What he makes of it.


func test_how_many() -> void:
	for want: Array in [[{}, "nobody"], [{"sure": true}, "one"], [{"sure": true, "seen": 1}, "one"], [{"sure": true, "seen": 3}, "few"], [{"sure": true, "seen": 1, "loud": 1, "men": 1}, "ten"], [{"sure": true, "seen": 3, "loud": 3, "men": 3}, "twenty"], [{"sure": true, "seen": 5, "loud": 7, "men": 5}, "platoon"],
			[{"sure": true, "seen": 5, "loud": 12, "men": 8}, "company"], [{"sure": true, "alone": true, "men": 3}, "ten"]]:
		same(ReportWords.guess(FACTS.merged(want[0], true), want[0].get("sure", false)), want[1], str(want[0]))


func test_what_he_tells() -> void:
	same(keys(entry({"men": 2})), ["job halden", "gone", "how_many", "closed"], "men who are away")
	same(keys(entry({"sure": true, "why": "seen", "seen": 1, "men": 2})), ["job halden", "first seen", "how_many", "dead", "searched"], "men who are dead")
	same(keys(entry({"why": "stone"})), ["job halden", "soft stone", "how_many", "closed"], "a stone")
	same(keys(entry({"why": "seen", "fell": 2}, {"soldiers": [{"name": "Vale", "fate": "missing"}, {"name": "Corin", "fate": "lost"}]})), ["job halden", "held", "killed", "first seen", "how_many"], "one of yours is there, so somebody was")
	same(keys(entry({}, {"found": {"name": "Ansel", "fate": "held"}})), ["job halden", "how_many", "kept", "closed"], "and who they had already")
	same(keys(entry({"tried": true, "done": false, "sure": true}))[0], "tried", "freed, and then nobody got away")
	same(keys(entry({"why": "something new", "sure": true})).size(), 4, "a reason nobody has heard of")
	for sure: bool in [false, true]:
		yes(not "{" in " ".join(ReportWords.of(entry({"why": "something new", "sure": sure}), 7, 0)), "has words too")


## One of yours is always in it, also when there is much to tell.
func test_who_stayed_is_always_told() -> void:
	for place in 12:
		var one := entry({"why": "seen", "where": "by inn", "sure": true, "loud": 9, "seen": 5, "men": 8, "fell": 2}, {"soldiers": [{"name": "Vale", "fate": "missing"}, {"name": "Corin", "fate": "lost"}]})
		var text := ReportWords.of(one, 7, place)
		yes(text.any(func(line: String) -> bool: return line in ReportWords.data.held) and text.any(func(line: String) -> bool: return line in ReportWords.data.killed.one), str(text))


## Every sentence: no holes, no digits, no names, nobody of yours guessed to be a man, and short enough.
func test_the_sentences() -> void:
	var all := {}
	var walk := func(it: Variant, path: String, again: Callable) -> void:
		if it is Dictionary:
			for key: String in it:
				if key not in ["guess", "numbers"]:
					again.call(it[key], path + "/" + key, again)
		else:
			yes(it.size() >= 2, path + ": more than one way")
			for text: String in it:
				yes(not all.has(text), "only once: " + text)
				all[text] = path
				var most := 2 if path.ends_with("/nobody") or path.begins_with("/soft") else 1
				yes(text.ends_with(".") and text.count(".") <= most and text.length() < 125, "%s: %s" % [path, text])
				yes(RegEx.create_from_string("[0-9]|  |Tolmark").search(text) == null, text)
				var filled := text.format({"where": "", "number": "two", "Number": "Two"})
				yes(not "{" in filled and filled[0] == filled[0].to_upper(), filled)
	walk.call(ReportWords.data, "", walk)
	for path: String in ["held", "killed"]:
		for text: String in all:
			yes(all[text].trim_prefix("/").get_slice("/", 0) != path or RegEx.create_from_string(" (him|he|his|she|her|man)[ .,]").search(text) == null, text)
	for id: String in Campaign.story.missions.map(func(d: Dictionary) -> String: return d.id):
		yes(ReportWords.data.done.has(id) and ReportWords.data.undone.has(id), id + ": words for its job")
	for why: String in Hearsay.SOUNDS.values() + Hearsay.HARD + ["glimpse", "coat", "dog", "track", "lamp", "cold", "missed", "phone", "silence", ""]:
		yes(ReportWords.data.first.has(why), "why: " + why)
	for why: String in ["stone", "knock", "bell", "steps", "work", "geese", "accident", "glimpse", "coat", "dog", "track", "lamp", "cold", "phone", "job", "none", ""]:
		yes(ReportWords.data.soft.has(why), "and why not: " + why)


## Any mission, by any written way: two to four sentences, always the same, and no sentence of the one before.
func test_every_written_way() -> void:
	var seen := {}
	var before: Array[String] = []
	var place := 0
	for file in DirAccess.get_files_at(ROUTES):
		if file.begins_with("village") or file.begins_with("bridge_guard") or file.ends_with("_wait.txt"):
			continue
		var m := Route.play(ROUTES + file).m
		if m.over == "":
			m.give_up()
		var one := Reports.entry(m)
		var text := ReportWords.of(one, 7, place)
		var count := " ".join(text).count(".")
		yes(count >= 2 and count <= 4 and text == ReportWords.of(one, 7, place), "%s: %s" % [file, text])
		for line in text:
			yes(line not in before, "%s says again: %s" % [file, line])
			yes(RegEx.create_from_string("reserve|patrol|route|officer|reinforcement").search(line) == null, line)
			for s in m.soldiers:
				yes(s.side == Squad.THEIRS and s.name == s.type.name or not RegEx.create_from_string("\\b%s\\b" % s.name).search(line), "%s: no names: %s" % [file, line])
		if file.ends_with("_open.txt"):
			yes(one.theirs.sure, "%s: a fight is somebody" % file)
		for it in ReportWords._tell(one):
			seen[it.key] = true
		before = text
		place += 1
	yes(seen.size() > 20, "and they differ: %s" % [seen.keys()])


# In the campaign.


func test_it_is_in_the_campaign() -> void:
	var c := Way.fresh()
	c.begin(Array(c.briefing().proposed))
	yes(not c.to_dict().mission.hearsay.is_empty(), "kept while it goes on")
	c.mission.over = "won"
	for s in c.mission.soldiers:
		if s.side == Squad.OURS:
			s.fate = "home"
	var page := c.close()
	yes(page.report.size() >= 2, str(page.report))
	same(c.diary()[0].report, page.report, "the diary has the same")
	var it := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)
	same(it.diary()[0].report, page.report, "also after it was saved")
	var before := JSON.stringify(c.history)
	c.begin(Array(c.briefing(0).proposed), "", 0)
	c.mission.give_up()
	yes(c.close().report.size() >= 2, "another way has one too")
	same(JSON.stringify(c.history), before, "and writes nothing down")
	c.history[0].erase("theirs")
	same(c.diary()[0].report, [] as Array[String], "an older save has none")


func test_who_is_missing_is_held_by_them() -> void:
	var c := Way.fresh()
	c.begin(Array(c.briefing().proposed))
	Way.end(c, true)
	Missing.leave(c, ["Corin", "Vale", "Marek"], ["Vale"])
	same(c.missing.get("name"), "Vale", "he is missing")
	var report: Array = c.diary()[-1].report
	yes(report.any(func(line: String) -> bool: return line in ReportWords.data.held), "they have him: %s" % [report])
	yes(not report.any(func(line: String) -> bool: return line in ReportWords.data.killed.one), "and don't call him dead")
