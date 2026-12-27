extends TestSuite
## The campaign writes itself down: what is kept of a mission, and the sentences made of it (design, section 9).

const Way := preload("res://tests/test_campaign.gd")
const Missing := preload("res://tests/test_campaign_missing.gd")
const THREE := ["Corin", "Vale", "Marek"]
const ROUTES := "res://tests/routes/"


## A field with nobody near, a farm and a bridge.
static func field(win: Dictionary = {}, enemies: Array = [], more: Dictionary = {}) -> Mission:
	var level := Level.from_data({"name": "Test", "cols": 30, "rows": 12, "places": [{"id": "spot", "hexes": [[20, 5]]}], "edges": [{"id": "west", "hexes": [[0, 4], [0, 5], [0, 6]]}],
			"houses": [{"id": "farm", "x": 800, "y": 400, "w": 480, "d": 560, "ridge": "x", "doors": [{"side": "s", "at": 240}], "windows": []}]})
	return Mission.from_data({"name": "The field", "win": win, "alarm": {},
			"soldiers": [{"name": "Corin", "type": "scout", "hex": [1, 5], "facing": 0}, {"name": "Marek", "type": "engineer", "hex": [1, 6], "facing": 0}, {"name": "Vale", "type": "rifleman", "hex": [1, 7], "facing": 0}],
			"enemies": enemies}.merged(more), 5, level)


static func whats(m: Mission) -> Array:
	return m.diary.notes.map(func(n: Dictionary) -> String: return n.what)


static func first(m: Mission, what: String) -> Dictionary:
	for n in m.diary.notes:
		if n.what == what:
			return n
	return {}


## An entry of the history with these notes.
static func entry(notes: Array, more: Dictionary = {}) -> Dictionary:
	return {"id": "halden", "won": true, "soldiers": THREE.map(func(name: String) -> Dictionary: return {"name": name, "fate": "home"}), "joined": "", "found": {},
			"diary": {"notes": notes, "ways": [], "size": [40, 30], "whole": true, "unseen": false, "cause": {}}}.merged(more, true)


## The sentence of this kind in this entry, in any of its ways, or "".
func said(one: Dictionary, say: String) -> String:
	for it in DiaryWords._tell(one):
		if it.say == say:
			return DiaryWords._sentence(it, "blew up the bridge", 0)
	return ""


# What is kept.


func test_who_went_down_and_who_went_back() -> void:
	var m := field()
	m.soldiers[2].hex = m.level.at(6, 6)
	m.soldiers[1].hex = m.level.at(5, 6)
	m._hurt(m.soldiers[2], 20)
	same(first(m, "down"), {"what": "down", "who": "Vale", "hex": m.level.at(6, 6), "where": "in farm"}, "where he lies")
	m.act(1, "rescue", 2)
	same(first(m, "rescued"), {"what": "rescued", "who": "Vale", "by": "Marek"}, "who went back")
	m._hurt(m.soldiers[2], 20)
	same(whats(m), ["down", "rescued", "lost"], "the second time is the last")


func test_where_somebody_was() -> void:
	var m := field()
	same([Diary._where(m.level, m.level.at(6, 6)), Diary._where(m.level, m.level.at(20, 6))], ["in farm", ""], "in it, and in the open")
	var beside := range(m.level.count).filter(func(hex: int) -> bool: return m.level.house[hex] < 0 and m.level.distance(hex, m.level.at(6, 6)) <= 2)
	yes(not beside.is_empty() and beside.all(func(hex: int) -> bool: return Diary._where(m.level, hex) == "by farm"), "beside it")


func test_the_way_is_one_hex_for_each_turn() -> void:
	var m := field()
	var start := m.soldiers[0].hex
	m.move(0, m.level.at(3, 5))
	m.end_turn()
	m.end_turn()
	m.move(0, m.level.at(4, 4))
	m.end_turn()
	same(m.diary.ways[0], {"name": "Corin", "hexes": [start, m.level.at(3, 5), m.level.at(4, 4)]}, "the start, and where he stood, without the turn he stayed")
	same(m.diary.ways[1].hexes.size(), 1, "Marek never moved")
	same(m.diary.size, [30, 12], "and how large the level is")


func test_what_set_off_the_alarm() -> void:
	var far := {"name": "Guard", "type": "enemy_rifleman", "hex": [28, 5], "facing": 0}
	for want: Array in [[["exposed"], "seen", "Vale"], [["exposed", "shot"], "attack", "Vale"], [["exposed", "exposed_other", "shot"], "seen", "Vale"], [["blast"], "blast", ""], [["sign"], "missed", ""], [["phone"], "phone", ""], [[], "", ""],
			[["exposed", "hidden"], "", ""], [["exposed", "later"], "", ""]]:
		var m := field({}, [far])
		for what: String in want[0]:
			match what:
				"exposed", "hidden":
					m._say({"kind": what, "id": 2})
				"exposed_other":
					m._say({"kind": "exposed", "id": 0})
				"shot":
					m._say({"kind": "shot", "id": 2, "target": 3})
				"blast":
					m._say({"kind": "blast", "id": 1, "job": 0})
				"later":
					m.turn += 2
				_:
					m._say({"kind": "sign", "signs": 2, "phone": 1 if what == "phone" else 0})
		m.alarm._set_state(m, Alarm.ALARM)
		same(first(m, "alarm"), {"what": "alarm", "why": want[1], "who": want[2]}, str(want[0]))
		m.alarm._set_state(m, Alarm.SUSPICIOUS)
		m.alarm._set_state(m, Alarm.ALARM)
		same(whats(m), ["alarm"], "and only the first")


## With the real rules: one shot, and he calls.
func test_a_shot_and_then_the_alarm() -> void:
	var m := field({}, [{"name": "Guard", "type": "enemy_rifleman", "hex": [9, 1], "facing": 0}, {"name": "Friend", "type": "enemy_rifleman", "hex": [27, 1], "facing": 0}])
	m.soldiers[2].hex = m.level.at(3, 1)
	m.look_round()
	yes(not m.act(2, "shoot", 3).is_empty(), "he shoots")
	for i in 3:
		m.end_turn()
	same([first(m, "alarm").get("why"), first(m, "alarm").get("who"), m.diary.is_unseen], ["attack", "Vale", false], "the diary knows why")


## Nothing is kept of what the screen didn't get.
func test_only_what_you_saw() -> void:
	var m := field({}, [{"name": "Guard", "type": "enemy_rifleman", "hex": [28, 5], "facing": 0}])
	m.soldiers[3].spotted = false  # As if something stood between.
	var before := JSON.stringify(m.diary.to_dict())
	m._say({"kind": "call", "id": 3, "at": m.soldiers[3].hex})
	m._say({"kind": "shot", "id": 3, "target": 0, "from": 1, "at": 2})
	m._hurt(m.soldiers[3], 20)
	same(JSON.stringify(m.diary.to_dict()), before, "nothing of him")
	for file: String in ["halden_quiet", "halden_open", "orrin_open", "corvane_ambush"]:
		var it := Route.play(ROUTES + file + ".txt").m
		var ours := it.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS).map(func(s: Squad) -> String: return s.name) + [""]
		for n in it.diary.notes:
			for name: Variant in (n.get("who", "") if n.get("who", "") is Array else [n.get("who", "")]) + [n.get("by", "")]:
				yes(name in ours, "%s: %s tells of nobody of theirs" % [file, n])
		yes(it.diary.ways.keys().all(func(id: int) -> bool: return it.soldiers[id].side == Squad.OURS), file + ": and no way of theirs")


func test_who_did_the_job_and_who_was_last() -> void:
	var m := Route.play(ROUTES + "halden_quiet.txt").m
	var job := first(m, "job")
	same([job.who.size(), whats(m).count("job"), m.soldiers.any(func(s: Squad) -> bool: return s.name == job.who[0] and s.side == Squad.OURS)], [1, 1, true], "one set off the bridge")
	same(whats(m).count("home"), 5, "five got home")
	m = Route.play(ROUTES + "millbrook_quiet.txt").m
	yes(not first(m, "job").who.is_empty(), "somebody stood in the mill")
	m = Route.play(ROUTES + "orrin_quiet.txt").m
	yes(not first(m, "job").who.is_empty() and "Tess" not in first(m, "job").who, "the crew didn't free itself")
	yes("joined" not in whats(m), "and is the job, not somebody met on the way")
	m = Route.play(ROUTES + "halden_held.txt").m
	same(first(m, "found"), {"what": "found", "who": "Ansel"}, "who had been missing")


func test_a_diary_is_saved_in_the_middle() -> void:
	var m := field({}, [{"name": "Guard", "type": "enemy_rifleman", "hex": [28, 5], "facing": 0}])
	m.move(0, m.level.at(3, 5))
	m._say({"kind": "exposed", "id": 0})
	m.end_turn()
	m._hurt(m.soldiers[1], 20)
	var it := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same(it.diary.to_dict(), m.diary.to_dict(), "the same, in whole numbers")
	it.end_turn()
	m.end_turn()
	same(it.diary.to_dict(), m.diary.to_dict(), "and it goes on the same")
	yes(JSON.stringify(m.diary.to_dict()).length() < 1500, "it is small")


func test_a_mission_of_an_older_save() -> void:
	var m := field()
	var d: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	d.erase("diary")
	var it := Mission.from_dict(d, m.level)
	it.end_turn()
	same([it.diary.is_whole, it.diary.ways.size(), it.diary.notes], [false, 3, []], "it begins here, and knows that it missed something")


# What is said.


## Each sentence, with one name and with three, has no holes and no number.
func test_the_sentences() -> void:
	for say: String in DiaryWords.data.say:
		var by_how_many: Dictionary = DiaryWords.data.say[say]
		for how: String in by_how_many:
			yes(how in ["none", "one", "many"], "%s: %s" % [say, how])
			for i in by_how_many[how].size():
				var who: Array = {"none": [], "one": ["Vale"], "many": THREE}[how]
				var text := DiaryWords._sentence({"say": say, "who": who, "by": "Corin", "where": "by inn"}, "blew up the bridge", i)
				yes(text.ends_with(".") and text.count(".") == 1 and text.length() < 90 and not "{" in text and not "  " in text and text[0] == text[0].to_upper(), text)
				yes(RegEx.create_from_string("[0-9]| (him|he|his|she|her) ").search(text) == null, "no number, and nobody is guessed to be a man: " + text)
				for name: String in who:
					yes(name in text, "%s is in it: %s" % [name, text])
				if how == "many":
					yes(not RegEx.create_from_string("Marek (was|is|has|does) ").search(text), "for more than one: " + text)
	same(DiaryWords._sentence({"say": "lost", "who": ["Vale"], "where": ""}, "", 0), "Vale was lost.", "without a place")
	same(DiaryWords.list_of(THREE), "Corin, Vale and Marek", "names")


## Whatever _tell can say, there are words for it, for as many as it can be.
func test_there_are_words_for_everything() -> void:
	for id: String in Campaign.story.missions.map(func(d: Dictionary) -> String: return d.id):
		yes(DiaryWords.data.did.has(id), "%s: what you did there" % id)
	for file in DirAccess.get_files_at("res://data/levels"):
		if file.ends_with(".json"):
			for house in Level.named(file.get_basename()).houses:
				yes(DiaryWords.data.houses.has(house), "%s: a name for the house %s" % [file, house])
	for why: String in ["_seen", "_attack", "_blast", "_missed", "_phone", ""]:
		yes(DiaryWords.data.say.has("alarm" + why), "why" + why)


func test_the_most_telling_first_and_at_most_four() -> void:
	var notes := [{"what": "alarm", "why": "seen", "who": "Corin"}, {"what": "down", "who": "Vale", "hex": 5, "where": "by inn"}, {"what": "rescued", "who": "Vale", "by": "Corin"}, {"what": "joined", "who": "Lena"},
			{"what": "down", "who": "Marek", "hex": 7, "where": "in boats"}, {"what": "lost", "who": "Marek", "hex": 7, "where": "in boats"}, {"what": "job", "who": ["Corin"]}, {"what": "home", "who": "Vale", "how": "slip", "turn": 8}, {"what": "home", "who": "Corin", "how": "slip", "turn": 9}]
	var one := entry(notes, {"soldiers": [{"name": "Corin", "fate": "home"}, {"name": "Vale", "fate": "wounded"}, {"name": "Marek", "fate": "lost"}]})
	same(DiaryWords._tell(one).map(func(d: Dictionary) -> String: return d.say), ["lost", "rescued", "joined", "alarm_seen", "job", "last_slip"], "in this order")
	same(DiaryWords.of(one, 7, 1).size(), 4, "and no more than four")
	same([said(one, "lost"), said(one, "rescued"), said(one, "job"), said(one, "last_slip")], ["Marek was lost in the boathouse.", "Vale went down by the inn, and Corin went back.", "Corin blew up the bridge.", "Corin was the last to slip away."], "what it says")
	same(DiaryWords.marks(one), [{"name": "Vale", "hex": 5, "what": "down"}, {"name": "Marek", "hex": 7, "what": "lost"}], "one mark for each")


func test_missing_is_not_lost() -> void:
	var one := entry([{"what": "down", "who": "Vale", "hex": 5, "where": "by inn"}, {"what": "broke_off"}, {"what": "lost", "who": "Vale", "hex": 5, "where": "by inn"}], {"won": false, "soldiers": [{"name": "Vale", "fate": "missing"}, {"name": "Corin", "fate": "home"}]})
	same([said(one, "missing"), said(one, "lost"), said(one, "broke_off")], ["Vale was left behind by the inn, still alive.", "", "We broke it off."], "he may still be freed")
	same(DiaryWords.marks(one)[0].what, "missing", "also on the map")


func test_how_it_ended() -> void:
	var gone: Array = THREE.map(func(name: String) -> Dictionary: return {"name": name, "fate": "lost"})
	yes(said(entry([], {"won": false}), "failed") != "", "failed")
	yes(said(entry([], {"won": false, "soldiers": gone}), "nobody") != "", "nobody came back")
	yes(said(entry([{"what": "job", "who": ["Corin"]}], {"won": false, "soldiers": gone}), "vain") != "", "done, for nothing")
	yes(said(entry([]), "all_home") != "", "everyone is home")
	same(said(entry([{"what": "lost", "who": "Tess", "hex": 1, "where": ""}]), "all_home"), "", "not when one you met is lost")
	same(said(entry([], {"found": {"name": "Vale", "fate": "held"}}), "all_home"), "", "nor when one was left there")
	for together: bool in [true, false]:
		var homes := [{"what": "home", "who": "Vale", "how": "edge", "turn": 8}, {"what": "home", "who": "Corin", "how": "edge", "turn": 8 if together else 9}]
		same(said(entry(homes), "last_edge"), "" if together else "Corin was the last one out.", "the last, when it was one")


## Any mission, by any written way, gives two to four sentences, always the same.
func test_every_written_way_gives_a_page() -> void:
	var seen := {}
	for file in DirAccess.get_files_at(ROUTES):
		var id := file.get_slice("_", 0)
		if Campaign.story.missions.any(func(d: Dictionary) -> bool: return d.id == id) and not file.ends_with("_wait.txt"):
			var m := Route.play(ROUTES + file).m
			if m.over == "":
				m.give_up()
			var one := entry([], {"id": id, "won": m.over == "won", "diary": m.diary.to_dict(), "soldiers": m.fates().map(func(d: Dictionary) -> Dictionary: return {"name": m.soldiers[d.id].name, "fate": d.fate})})
			var text := DiaryWords.of(one, 7, 0)
			yes(text.size() >= 2 and text.size() <= 4 and DiaryWords.of(one, 7, 0) == text, "%s: %s" % [file, text])
			for line in text:
				yes(not "{" in line, line)
			for it in DiaryWords._tell(one):
				seen[it.say] = true
			print("  %s: %s" % [file.get_basename(), " ".join(text)]) if OS.has_environment("TELL") else null
	yes(seen.size() > 8, "and they differ: %s" % [seen.keys()])


func test_two_pages_dont_repeat_each_other() -> void:
	var a := DiaryWords.of(entry([]), 7, 0)
	var b := DiaryWords.of(entry([]), 7, 1)
	yes(a[-1] != b[-1], "%s and %s" % [a, b])


# In the campaign.


func test_a_page_for_each_mission() -> void:
	var c := Way.fresh()
	same(c.diary(), [] as Array[Dictionary], "nothing before the first")
	c.begin(Array(c.briefing().proposed))
	Way.end(c, true)
	Missing.leave(c, THREE, ["Vale"])
	var pages := c.diary()
	same(pages.map(func(p: Dictionary) -> Array: return [p.id, p.name, p.place, p.won, p.level]), [["millbrook", "The mill", "Millbrook", true, "test_yard"], ["halden", "Halden bridge", "Halden", false, "test_yard"]], "one after the other")
	same(pages[1].ways.map(func(way: Dictionary) -> String: return way.name), THREE, "who walked there")
	same(pages[1].marks.map(func(it: Dictionary) -> Array: return [it.name, it.what]), [["Vale", "missing"]], "and who stayed")
	yes("Vale" in pages[1].text[0], str(pages[1].text))
	var it := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)
	same(JSON.stringify(it.to_dict()), JSON.stringify(c.to_dict()), "saved")
	same(it.diary(), pages, "and it reads the same")


func test_another_way_is_not_written_down() -> void:
	var c := Way.fresh()
	c.begin(Array(c.briefing().proposed))
	Way.end(c, true)
	var before := c.diary()
	c.begin(Array(c.briefing(0).proposed), "", 0)
	c.mission.give_up()
	c.close()
	same(c.diary(), before, "the page stays as it was")


func test_older_saves_tell_what_they_know() -> void:
	var c := Way.fresh()
	c.begin(Array(c.briefing().proposed))
	Way.end(c, true, {"Harker": "lost"})
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	for key: String in ["diary", "found", "held"]:
		d.history[0].erase(key)
	d.history.append({"id": "halden", "won": true})  # Older still.
	d.history.append({"id": "ostrel", "won": false})
	yes(Campaign.fits(d), "it fits")
	var pages := Campaign.from_dict(d, c.data).diary()
	yes("Harker" in pages[0].text[0], str(pages[0].text))
	for page in pages:
		yes(page.text.size() >= 2 and page.ways.is_empty() and page.marks.is_empty(), "%s: sentences, and a map without a way" % [page.text])


func test_a_level_of_another_size_has_no_ways() -> void:
	var c := Way.fresh()
	c.begin(Array(c.briefing().proposed))
	Way.end(c, true)
	yes(not c.diary()[0].ways.is_empty(), "ways")
	c.history[0].diary.size = [50, 40]
	same(c.diary()[0].ways, [], "the hexes would be elsewhere")
