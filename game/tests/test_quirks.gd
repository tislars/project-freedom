extends TestSuite
## Another six (design, section 9): what each of the new ones can do that others can't, and the price of it. The six of a campaign and its save too.

const Way := preload("res://tests/test_campaign.gd")
const FILE := "user://test_six.json"
const NEW := ["Tove", "Joss", "Ilse", "Rusk", "Petra", "Quill"]


## Someone at (5,5) with this quirk, one of the same type without it at (5,8), and an enemy who looks away.
static func fresh(quirk: String, parts: Dictionary = {}, enemy: Array = [20, 5]) -> Mission:
	var data := {"name": "Test", "cols": 30, "rows": 14}
	data.merge(parts)
	var type: String = Quirks.of(quirk).type
	return Mission.from_data({"name": "Test", "alarm": {}, "soldiers": [{"name": "New", "type": type, "hex": [5, 5], "facing": 0, "quirk": quirk}, {"name": "Usual", "type": type, "hex": [5, 8], "facing": 0}],
			"enemies": [{"type": "enemy_rifleman", "hex": enemy, "facing": 0}]}, 1, Level.from_data(data))


static func bar(m: Mission, id: int) -> Array:
	return m.actions(id).map(func(a: Dictionary) -> String: return a.action)


static func left(m: Mission, id: int, action: String) -> int:
	return m.actions(id).filter(func(a: Dictionary) -> bool: return a.action == action)[0].left


func test_the_data_is_whole() -> void:
	var types: Dictionary = SquadType.data.actions
	for id: String in Quirks.all:
		var d := Quirks.of(id)
		yes(SquadType.all.has(d.type) and d.text.length() < 80 and d.text.count(".") == 2, id + ": a gift and a price, in two short sentences")
		for action: String in d.get("without", []) + d.get("numbers", {}).keys():
			yes(action in SquadType.all[d.type].actions or Skills.of_type(d.type).any(func(one: Dictionary) -> bool: return one.id == action), "%s: %s is of his type" % [id, action])
			for what: String in d.get("numbers", {}).get(action, {}):
				yes(types[action].has(what), "%s: %s has a number %s" % [id, action, what])
		for key: String in d:
			yes(key in ["id", "type", "text", "without", "numbers", "hears", "sneak", "guns_on"], "%s: a rule for %s, and never a better chance or more strength" % [id, key])
		for skill in Skills.of_type(d.type):
			yes(SquadType.data.actions[skill.id].get("takes", "") not in d.get("without", []), "%s: %s has what it takes" % [id, skill.id])


func test_who_has_none_is_as_before() -> void:
	for type: String in ["scout", "rifleman", "gunner", "engineer"]:
		var s := Mission.on(Level.from_data({"name": "Test", "cols": 10, "rows": 10}), 1).add(Squad.OURS, type, 11)
		same([s.actions(), s.sneak(), s.ears, s.guns_on()], [Array(s.type.actions), s.type.sneak(), 0, false], type)
		for action in s.type.actions:
			for what: String in SquadType.data.actions[action]:
				if SquadType.data.actions[action][what] is float:
					same(s.number(action, what), SquadType.number(action, what), action)


func test_nobody_has_more_than_six_actions() -> void:
	for id: String in Quirks.all:
		var m := fresh(id)
		same(bar(m, 0), bar(m, 1).filter(func(a: String) -> bool: return a not in Quirks.of(id).get("without", [])), id + ": the bar has what he can do")
		yes(bar(m, 0).size() <= 6, id)
		for action: String in Quirks.of(id).get("without", []):
			var shown := m.preview(0, action, 2)
			same([shown.problem, shown.tip], ["Can't do", "New can't do that."], id + ": and not " + action)
			same([m.act(0, action, 2), m.places(0, action).size()], [[] as Array[Dictionary], 0], "nor by asking")


func test_veterans_with_a_quirk_learn_the_same() -> void:
	for id: String in Quirks.all:
		for skill in Skills.of_type(Quirks.of(id).type):
			var m := fresh(id)
			m.soldiers[0].learn(skill.id)
			yes(skill.id in bar(m, 0), "%s with %s" % [id, skill.id])
			same(m.soldiers[0].left(skill.id) != 0, true, "and has what it takes")


func test_saved_and_back() -> void:
	for id: String in Quirks.all:
		var m := fresh(id)
		var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
		same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), id)
		same([bar(back, 0), back.soldiers[0].ears, back.soldiers[0].sneak()], [bar(m, 0), m.soldiers[0].ears, m.soldiers[0].sneak()], "he is who he was")
		var old := m.to_dict()
		for s: Dictionary in old.soldiers:
			s.erase("quirk")
		same(Mission.from_dict(old, m.level).soldiers[0].quirk, "", "an older save has none")


## A house without a window at (8,5), with a man in it.
func test_ears() -> void:
	var house := {"houses": [{"id": "h", "x": 1300, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}]}
	var m := fresh("ears", house, [8, 5])
	var him := m.soldiers[2]
	yes(m.level.house[him.hex] >= 0 and not m.sees(m.soldiers[0].hex, him.hex, false), "a wall is in between")
	yes(m.level.distance(m.soldiers[0].hex, him.hex) == 3 and him.spotted, "she hears him from 3 hexes")
	same(m.preview(0, "shoot", him.id).problem, "No view", "but hearing is no shot")
	m.soldiers[0].hex = m.level.at(3, 5)
	m.end_turn()
	yes(not him.spotted, "not from 5")
	var events := m.move(0, m.level.at(5, 5))
	same([him.spotted, events.any(func(e: Dictionary) -> bool: return e.kind == "spotted")], [true, true], "again when she comes near")
	m.soldiers[0].hex = m.level.at(0, 0)
	m.soldiers[1].hex = m.level.at(5, 5)
	m.end_turn()
	yes(not him.spotted, "someone else hears nothing")


## A preview never tells whom she would hear, and she stops when she does.
func test_ears_tell_only_when_she_is_there() -> void:
	var house := {"houses": [{"id": "h", "x": 1900, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}]}
	var there := fresh("ears", house, [11, 5])
	var empty := fresh("ears", house, [29, 13])
	empty.soldiers[2].spotted = false
	empty.soldiers[2].last_hex = -1
	yes(not there.soldiers[2].spotted and there.level.house[there.soldiers[2].hex] >= 0, "he is in there, and she doesn't know")
	var goal := there.level.at(9, 5)
	same(JSON.stringify(there.preview(0, "move", goal)), JSON.stringify(empty.preview(0, "move", goal)), "the preview is the same without him")
	there.move(0, goal)
	same([there.soldiers[2].spotted, there.level.distance(there.soldiers[0].hex, there.soldiers[2].hex), there.soldiers[0].moved], [true, 4, false], "she stops when she hears him, and may go on")


func test_soft_feet() -> void:
	var m := fresh("soft")
	same([m.preview(0, "move", m.level.at(12, 5)).pace, m.preview(0, "move", m.level.at(13, 5)).pace], ["sneak", "walk"], "7 hexes in silence")
	same(m.preview(1, "move", m.level.at(11, 8)).pace, "walk", "5 for the others")
	yes(not m.reach(0).has(m.level.at(16, 5)) and m.reach(0).has(m.level.at(15, 5)), "and no further in all")


func test_a_strong_arm() -> void:
	var m := fresh("arm")
	for one: Array in [["distract", 11, 8], ["grenades", 9, 6]]:
		for id in 2:
			var from := m.soldiers[id].hex
			var far: int = one[1 + id]
			var row := m.level.row(from)
			same([m.preview(id, one[0], m.level.at(5 + far, row)).problem, m.preview(id, one[0], m.level.at(6 + far, row)).problem], ["", "Too far"], "%s up to %d" % [one[0], far])
			yes(m.places(id, one[0]).has(m.level.at(5 + far, row)) and not m.places(id, one[0]).has(m.level.at(6 + far, row)), "and the map says the same")
	same([left(m, 0, "grenades"), left(m, 1, "grenades")], [1, 2], "one grenade")
	m.act(0, "grenades", m.level.at(14, 5))
	m.end_turn()
	same(m.preview(0, "grenades", m.level.at(14, 5)).problem, "None left", "and then none")


func test_a_light_gun() -> void:
	var m := fresh("light_gun", {}, [15, 5])
	var near := m.level.at(8, 5)
	var far := m.level.at(10, 5)
	same([m.preview(0, "suppress", 2, near).problem, m.preview(0, "suppress", 2, far).problem], ["", "Has moved"], "after a sneak, not after a walk")
	same(m.preview(1, "suppress", 2, m.level.at(6, 8)).problem, "Has moved", "nobody else")
	m.move(0, near)
	same(m.preview(0, "suppress", 2).problem, "", "as the preview said")
	yes(not m.act(0, "suppress", 2).is_empty() and m.soldiers[2].pinned != Squad.FREE, "and it pins")
	m = fresh("light_gun", {}, [15, 5])
	m.move(0, far)
	var shown := m.preview(0, "suppress", 2)
	same([shown.problem, shown.tip], ["Has moved", "New can do it after a sneak, but not after a walk."], "it says why")


func test_a_sapper() -> void:
	var m := fresh("sapper")
	same([left(m, 0, "charge"), left(m, 1, "charge")], [3, 2], "three charges")
	m.act(0, "charge", m.level.at(6, 5))
	same(left(m, 0, "charge"), 2, "one less")


func test_quick_hands() -> void:
	for kind: String in ["wire", "door", "telephone"]:
		var parts := {"lines": [{"kind": "wire", "points": [[1000, 0], [1000, 1967]]}]}
		if kind == "door":
			parts = {"houses": [{"id": "h", "x": 1000, "y": 567, "w": 640, "d": 417, "doors": [{"side": "w", "at": 208, "locked": true}, {"side": "e", "at": 208}]}]}
		var m := fresh("quick", parts)
		var there := m.level.at(6, 5)
		if kind == "telephone":
			there = m.level.at(4, 5)
			m.level.telephone = there
		same([m.preview(0, "open", there).problem, m.preview(0, "open", there).turns], ["", 0], kind + ": the preview says at once")
		var events := m.act(0, "open", there)
		yes(events.any(func(e: Dictionary) -> bool: return e.kind == "opened"), kind + ": it is open")
		same(m.level.is_cut_off if kind == "telephone" else m.level.is_next(m.soldiers[0].hex, there), true, kind + ": in the same turn")
		same([m.opening.size(), left(m, 0, "charge")], [0, 1], "and there is one charge")
	var usual := fresh("quick", {"lines": [{"kind": "wire", "points": [[1000, 0], [1000, 1967]]}]})
	usual.act(1, "open", usual.level.at(6, 8))
	same([usual.opening.size(), usual.preview(1, "open", usual.level.at(6, 8)).problem], [1, "Has acted"], "the others need a turn")


# The campaign


## Petra stands where Harker could have struck, and can't knock anyone out.
func test_together_asks_what_she_can_do() -> void:
	for quirk: String in ["", "sapper"]:
		var m := Mission.on(Level.from_data({"name": "Test", "cols": 30, "rows": 14}), 1)
		m.add(Squad.OURS, "scout", m.level.at(11, 5), 0, "Corin")
		m.add(Squad.OURS, "engineer", m.level.at(21, 5), 3, "Petra")
		m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 5), 0)
		m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(20, 5), 3)
		m.soldiers[1].quirk = quirk
		m.look_round()
		var can := m.pairs(0, "takedown", 2).map(func(w: Dictionary) -> String: return w.action)
		same(can.has("knock_out"), quirk == "", "only who can knock out is offered for it: '%s'" % quirk)


func test_who_can_go() -> void:
	var all := Campaign.candidates()
	same([all.size(), all.filter(func(d: Dictionary) -> bool: return d.usual).size()], [12, 6], "six from twelve")
	var story := Campaign.story
	var taken: Array = story.green + story.missions.filter(func(d: Dictionary) -> bool: return d.has("joins")).map(func(d: Dictionary) -> String: return d.joins.name)
	for d in all:
		same([d.text == "", d.usual], [d.usual, d.text == ""], d.name + ": a new one has a gift and a price")
		yes(d.name.length() <= 8 and d.name not in taken, d.name + ": a name of his own")
		same(all.filter(func(o: Dictionary) -> bool: return o.name == d.name).size(), 1, d.name)
		if d.quirk != "":
			same(Quirks.of(d.quirk).type, d.type, d.name + ": what fits his type")
	var usual: Array = all.filter(func(d: Dictionary) -> bool: return d.usual).map(func(d: Dictionary) -> String: return d.name)
	same(usual, story.team.map(func(d: Dictionary) -> String: return d.name), "in the same order as always")
	same([Campaign.problem_of_six(usual), Campaign.problem_of_six(NEW)], ["", ""], "the present six, and the new six")


func test_a_team_that_works() -> void:
	for want: Array in [
			[["Corin", "Harker", "Vale", "Brandt"], "Choose 2 more"],
			[["Corin", "Harker", "Vale", "Brandt", "Marek", "Ansel", "Tove"], "1 too many"],
			[["Joss", "Harker", "Vale", "Brandt", "Marek", "Ansel"], "At least one scout"],
			[["Corin", "Tove", "Vale", "Brandt", "Marek", "Ansel"], "At least two riflemen"],
			[["Corin", "Joss", "Harker", "Vale", "Marek", "Ansel"], "At least one machine gunner"],
			[["Corin", "Tove", "Harker", "Vale", "Brandt", "Rusk"], "At least one engineer"],
			[["Corin", "Tove", "Harker", "Vale", "Brandt", "Quill"], ""],
			[["Corin", "Harker", "Vale", "Brandt", "Marek", "Nobody"], "Not one of them"]]:
		same(Campaign.problem_of_six(want[0]), want[1], str(want[0]))


func test_the_first_campaign_is_as_it_was() -> void:
	var c := Campaign.fresh(7)
	same(c.team.map(func(s: Soldier) -> Array: return [s.name, s.type, s.quirk]), Campaign.story.team.map(func(d: Dictionary) -> Array: return [d.name, d.type, ""]), "the present six")
	same(Array(c.briefing().proposed), ["Corin", "Harker", "Brandt"], "and to the mill go who always went")


func test_the_mill_with_other_people() -> void:
	var c := Campaign.fresh(7, Campaign.story, NEW)
	same(c.team.map(func(s: Soldier) -> String: return s.name), NEW, "the new six")
	same([Array(c.briefing().proposed), c.briefing().fixed], [["Tove", "Joss", "Rusk"], true], "one of each")
	same(c.begin(c.briefing().proposed), "", "off they go")
	same(c.mission.soldiers.slice(0, 3).map(func(s: Squad) -> Array: return [s.name, s.type.id, s.quirk]), [["Tove", "scout", "ears"], ["Joss", "rifleman", "soft"], ["Rusk", "gunner", "light_gun"]], "with what sets them apart")
	c = Campaign.fresh(7, Campaign.story, ["Quill", "Rusk", "Vale", "Tove", "Harker", "Corin"])
	same(c.team.map(func(s: Soldier) -> String: return s.name), ["Corin", "Tove", "Harker", "Vale", "Rusk", "Quill"], "in the order of a team, whoever was tapped first")
	same(Array(c.briefing().proposed), ["Corin", "Harker", "Rusk"], "one scout")
	c.at = "halden"
	same([Array(c.briefing().proposed), c.problem(["Corin", "Tove", "Vale"])], [["Corin", "Harker", "Vale", "Rusk", "Quill"], "One scout at most"], "also later")


## Command fills up to six again, with all types.
func test_replacements_for_other_people() -> void:
	var c := Campaign.fresh(7, Campaign.story, ["Quill", "Rusk", "Brandt", "Tove", "Harker", "Joss"])
	same(c.can_call(), PackedStringArray(), "nobody is lost")
	c.team.pop_back()
	same(c.can_call(), PackedStringArray(["scout", "rifleman", "gunner", "engineer"]), "any type")
	same([c.call_in("engineer"), c.team[-1].quirk, c.can_call().size()], ["Tully", "", 0], "green, without a gift or a price")


func test_the_six_are_saved() -> void:
	var road: Dictionary = Way.fresh().data
	CampaignSave.erase(FILE, true)
	var c := Campaign.fresh(7, road, NEW)
	c.begin(c.briefing().proposed)
	CampaignSave.write(c, FILE)
	var back := CampaignSave.read(FILE, road)
	same(JSON.stringify(back.to_dict()), JSON.stringify(c.to_dict()), "all of it")
	same([back.team[0].quirk, back.mission.soldiers[0].ears, back.roster()[0].about], ["ears", 4, Quirks.words("ears")], "also in the mission")
	Way.end(back, true)
	same(back.begin(["Tove", "Joss", "Rusk"], "", 0), "", "the mill another way, with who you had")
	same(back.mission.soldiers[0].quirk, "ears", "as they were")
	var old: Dictionary = JSON.parse_string(JSON.stringify(Way.fresh().to_dict()))
	for one: Dictionary in old.team:
		one.erase("quirk")
	yes(Campaign.fits(old, road), "an older save fits")
	same(Campaign.from_dict(old, road).team.map(func(s: Soldier) -> String: return s.quirk), ["", "", "", "", "", ""], "and goes on without")
	old.team[0].quirk = "wings"
	yes(not Campaign.fits(old, road), "one of a later version doesn't")
	CampaignSave.erase(FILE, true)


## Who was left behind comes back as he was.
func test_a_missing_one_keeps_it() -> void:
	var c := Campaign.fresh(7, Campaign.story, NEW)
	c.at = "halden"
	c.missing = c.team[1].to_dict().merged({"mission": "millbrook", "wounded": true}, true)
	c.team.remove_at(1)
	c.begin(c.briefing().proposed)
	var d: Dictionary = c.mission.stray.filter(func(one: Dictionary) -> bool: return one.name == "Joss")[0]
	var him := Job._join(c.mission, d)
	same([him.quirk, him.sneak(), him.uses.grenades, him.can("storm")], ["soft", 7, 0, false], "Joss is still Joss")


## The mark outlives the campaign, or the page would be gone with the first tap.
func test_one_has_ended() -> void:
	var road: Dictionary = Way.fresh().data
	for how: String in ["won", "lost"]:
		CampaignSave.erase(FILE, true)
		same(CampaignSave.has_ended(FILE, road), false, "never played")
		var c := Way.fresh()
		CampaignSave.write(c, FILE)
		same(CampaignSave.has_ended(FILE, road), false, "going on")
		CampaignSave.erase(FILE)
		same(CampaignSave.has_ended(FILE, road), false, "stopped halfway is no end")
		c.over = how
		CampaignSave.write(c, FILE)
		same(CampaignSave.has_ended(FILE, road), true, how)
		DirAccess.remove_absolute(FILE + CampaignSave.ENDED)
		same(CampaignSave.has_ended(FILE, road), true, "also when it ended before there was a mark")
		CampaignSave.write(Way.fresh(), FILE)
		c = Way.fresh()
		c.over = how
		CampaignSave.write(c, FILE)
		CampaignSave.erase(FILE)
		same([CampaignSave.read(FILE, road), CampaignSave.why(FILE, road), CampaignSave.has_ended(FILE, road)], [null, "none", true], "the campaign goes, the mark stays")
	CampaignSave.erase(FILE, true)
	same(CampaignSave.has_ended(FILE, road), false, "clean")
