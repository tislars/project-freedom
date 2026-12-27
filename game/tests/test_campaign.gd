extends TestSuite
## The campaign: who comes, who comes home, and which road you take (design, section 9).

const MISSION := "test_walk"


## The real road, with every mission played on the small test level.
static func fresh(with_seed: int = 7) -> Campaign:
	var road: Dictionary = Campaign.story.duplicate(true)
	for d: Dictionary in road.missions:
		d.file = MISSION
	return Campaign.fresh(with_seed, road)


## Ends the mission that is going on: `fates` says who is lost or wounded, the others get home.
static func end(c: Campaign, won: bool, fates: Dictionary = {}) -> Dictionary:
	var m := c.mission
	for s in m.soldiers:
		if fates.get(s.name, "") == "lost":
			s.strength = 0
			m._lose(s)
		s.fallen = fates.get(s.name, "") == "wounded"
	if won:
		for s in m._enemies():
			s.strength = 0
		for s in m.soldiers:
			if s.side == Squad.OURS and not s.is_out():
				s.hex = m.objective().hexes[0]
				break
		m.end_turn()
	else:
		m.give_up()
	return c.close()


static func names(c: Campaign) -> Array:
	return c.team.map(func(s: Soldier) -> String: return s.name)


## Plays the next mission with who is proposed.
func play(c: Campaign, won: bool, fates: Dictionary = {}, who: Array = []) -> Dictionary:
	same(c.begin(who if not who.is_empty() else Array(c.briefing().proposed)), "", "it begins: " + c.at)
	var page := end(c, won, fates)
	same(page.get("won"), won, "it ends as it should")
	return page


func test_the_road_is_whole() -> void:
	var story := Campaign.story
	var ids: Array = story.missions.map(func(d: Dictionary) -> String: return d.id)
	yes(story.first in ids, "it begins somewhere")
	same(story.team.size(), 6, "six soldiers")
	yes(story.green.size() >= int(story.replacements), "a name for each replacement")
	var all: Array = story.team.map(func(d: Dictionary) -> String: return d.name) + story.green
	for d: Dictionary in story.missions:
		var ways := Campaign.fresh(1).ways(d.id)
		yes(ways.all(func(id: String) -> bool: return id in ids + [""]) and d.failed in ids, "%s: roads that exist" % d.id)
		yes(d.name != "" and d.job != "" and d.place != "" and d.text != "" and d.text.length() < 200, "%s: a short briefing" % d.id)
		var other: Dictionary = d.get("after_win", {})
		yes(other.get("text", "").length() < 200, "%s: and after a victory" % d.id)
		yes(int(d.most) >= int(story.least), "%s: enough can come" % d.id)
		if d.has("joins"):
			all.append(d.joins.name)
	for d: Dictionary in story.team:
		yes(Skills.of_type(d.type).size() >= 2, "%s can learn something" % d.name)
	for name: String in all:
		same(all.count(name), 1, "one " + name)


## Those that are there. The others are still to be made.
func test_every_mission_that_has_a_file_fits_the_campaign() -> void:
	for road: Dictionary in [Campaign.story, fresh().data]:
		for d: Dictionary in road.missions:
			var c := Campaign.fresh(3, road)
			c.at = d.id
			if not c.is_made(d.id):
				yes(c.briefing().problem != "" and c.begin(["Corin", "Harker", "Vale"]) != "", d.id + ": it says so")
				continue
			var with := Setup.read(d.get("file", d.id))
			yes(with.win.get("kind", "") != "", d.id + ": something to do")
			yes(c.briefing().most >= int(d.most), "%s: a place for %d" % [d.id, d.most])
			yes(Setup.sets(d.get("file", d.id)) >= 2, d.id + ": other routes for another way")
			for start: Dictionary in c.briefing().starts + ([{"id": ""}] if c.briefing().starts.is_empty() else []):
				c.mission = null
				same(c.begin(Array(c.briefing().proposed), start.id), "", "%s: from %s" % [d.id, start.id])
				var places := {}
				for s in c.mission.soldiers:
					yes(c.mission.level.can_stand(s.hex) and not places.has(s.hex), "%s: a place of his own for %s" % [d.id, s.name])
					places[s.hex] = true


## Four missions came later between Orrin and Brannock.
func test_a_campaign_saved_before_a_mission_was_added() -> void:
	var c := Campaign.fresh(7)
	c.at = "brannock"
	for id: String in ["millbrook", "halden", "ostrel", "orrin"]:
		c.history.append({"id": id, "won": true})
	var saved: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	yes(Campaign.fits(saved), "it still fits")
	var again := Campaign.from_dict(saved)
	for one in again.road():
		same(one.state, "won" if one.id in ["millbrook", "halden", "ostrel", "orrin"] else "now" if one.id == "brannock" else "passed", "%s: who is at Brannock passes it by" % one.id)
	same(again.begin(Array(again.briefing().proposed)), "", "and it goes on")


func test_the_level_that_comes_next() -> void:
	var c := Campaign.fresh(7)
	same(c.next_level(), Setup.read(c.node(c.at).get("file", c.at)).level, "the pictures that are read beforehand")
	c.over = "end"
	same(c.next_level(), "", "after the end")


func test_the_first_mission_is_for_three() -> void:
	var c := fresh()
	var page := c.briefing()
	same([page.id, page.fixed, page.most, Array(page.proposed)], ["millbrook", true, 3, ["Corin", "Harker", "Brandt"]], "the lesson")
	yes(c.begin(["Corin", "Harker", "Vale"]) != "", "they go and nobody else")
	same(c.begin(page.proposed), "", "off they go")
	same([c.mission.soldiers.slice(0, 3).map(func(s: Squad) -> String: return s.name), c.mission.id], [["Corin", "Harker", "Brandt"], MISSION], "three on the map")


func test_choosing_who_comes() -> void:
	var c := fresh()
	play(c, true)
	for want: Array in [[["Corin", "Harker"], "At least 3"], [names(c), "At most 5"], [["Corin", "Corin", "Vale"], "Not in the team"], [["Corin", "Vale", "Nobody"], "Not in the team"], [["Marek", "Vale", "Corin"], ""]]:
		same(c.problem(want[0]), want[1], str(want[0]))
	c.team.append(Soldier.make("Tully", "scout"))
	same(c.problem(["Corin", "Tully", "Vale"]), "One scout at most", "two scouts")
	same(c.briefing().starts.map(func(s: Dictionary) -> String: return s.id), ["road", "field"], "where to start")
	same(c.begin(["Marek", "Vale", "Corin"], "field"), "", "chosen")
	var m := c.mission
	same(m.soldiers.slice(0, 3).map(func(s: Squad) -> Array: return [s.name, s.type.id, m.level.column(s.hex), m.level.row(s.hex)]), [["Corin", "scout", 5, 11], ["Vale", "rifleman", 4, 11], ["Marek", "engineer", 4, 12]], "in the order of the team, where he said")
	yes(c.begin(["Marek", "Vale", "Corin"]) != "", "one mission at a time")
	same(c.close(), {}, "and it isn't over yet")


func test_wounds() -> void:
	var c := fresh()
	play(c, true, {"Corin": "wounded", "Harker": "wounded"})
	same(c.roster().filter(func(d: Dictionary) -> bool: return d.wounded).map(func(d: Dictionary) -> Array: return [d.name, d.strength, d.full]), [["Corin", 4, 8], ["Harker", 5, 10]], "half their strength")
	yes("Corin" not in c.briefing().proposed and "Harker" not in c.briefing().proposed, "better let them rest")
	c.begin(["Corin", "Vale", "Marek"])
	same(c.mission.soldiers[0].strength, 4, "Corin comes along hurt")
	end(c, true)
	same(c.team.filter(func(s: Soldier) -> bool: return s.is_wounded).size(), 0, "after one mission both are well, whether they rested or not")
	play(c, true, {"Vale": "wounded"}, ["Corin", "Vale", "Marek"])
	play(c, false, {"Vale": "wounded"}, ["Corin", "Vale", "Marek"])
	yes(c.roster()[2].wounded, "hurt again")


## Two wounded, and the next mission has an alarm.
func hurt() -> Campaign:
	var c := fresh()
	same(c.briefing().rest, {}, "nobody is wounded, so nothing to choose")
	yes(not c.rest(true) and not c.rests, "and no rest")
	play(c, true, {"Corin": "wounded", "Harker": "wounded"})
	return c


func test_rest_or_march() -> void:
	var c := hurt()
	same(c.briefing().rest, {"who": [{"name": "Corin", "strength": 4, "full": 8}, {"name": "Harker", "strength": 5, "full": 10}], "rests": false, "signs": 1, "now": 0, "signs_most": 2, "early": 1}, "both sides of the choice")
	var before := c.to_dict()
	yes(c.rest(true), "rest")
	same([c.roster().any(func(d: Dictionary) -> bool: return d.wounded), c.roster()[0].strength, "Corin" in c.briefing().proposed], [false, 8, true], "all are well, and proposed again")
	same([c.briefing().rest.rests, c.briefing().rest.who.size()], [true, 2], "it still says for whom")
	yes(c.rest(false), "until it begins he can change his mind")
	same(c.to_dict(), before, "and all is as it was")
	c.rest(true)
	same(c.begin(["Corin", "Harker", "Marek"]), "", "off they go")
	same([c.mission.soldiers[0].strength, c.mission.soldiers[1].strength, c.mission.alarm.state, c.mission.alarm.signs, c.mission.alarm.early], [8, 10, "suspicious", 1, 1], "well, and they are looked for")
	same([c.rest(false), c.rest_choice()], [false, {}], "too late to change")
	end(c, true)
	same([c.rests, c.history[-1].rested, c.team.any(func(s: Soldier) -> bool: return s.is_wounded)], [false, true, false], "it was for one mission")
	c.begin(Array(c.briefing().proposed))
	same([c.mission.alarm.state, c.mission.alarm.signs], ["quiet", 0], "the next starts as always")


func test_who_marches_is_as_before() -> void:
	var c := hurt()
	c.begin(["Corin", "Harker", "Marek"])
	same([c.mission.soldiers[0].strength, c.mission.alarm.state, c.mission.alarm.signs], [4, "quiet", 0], "half his strength, and nobody knows")


func test_no_rest_where_nobody_has_an_alarm() -> void:
	var c := hurt()
	c.node(c.at).file = "village_fight"
	same([c.rest_choice(), c.rest(true)], [{}, false], "it would cost nothing")


func test_rest_again_for_the_last_mission() -> void:
	var c := fresh()
	c.at = "brannock"
	for i in 2:
		play(c, false, {"Corin": "wounded"}, ["Corin", "Vale", "Marek"])
		same([c.at, c.rests, c.rest(true)], ["brannock", false, true], "each time he can choose")
		c.begin(["Corin", "Vale", "Marek"])
		same([c.mission.alarm.signs, c.mission.soldiers[0].strength], [1, 8], "one sign, never two")
		end(c, false)


## Saved before the depot was on the road: who had passed it goes on, and who was at the ferry meets it next.
func test_a_campaign_from_before_the_depot_goes_on() -> void:
	var old := Campaign.story.duplicate(true)
	for d: Dictionary in old.missions:
		d.file = MISSION
	old.missions = old.missions.filter(func(d: Dictionary) -> bool: return d.id != "corvane")
	for d: Dictionary in old.missions:
		if d.id == "orrin":
			d.won = "wendrel"
	for count in [3, 4]:
		var c := Campaign.fresh(7, old)
		for i in count:
			play(c, true)
		var back := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), fresh().data)
		same(back.at, ["orrin", "wendrel"][count - 3], "it stands where it stood")
		play(back, true)
		same(back.at, ["corvane", "brannock"][count - 3], "and goes on")


func test_another_way_starts_as_it_did_then() -> void:
	var c := hurt()
	c.rest(true)
	play(c, true, {"Vale": "wounded"}, ["Corin", "Vale", "Marek"])
	same([c.briefing(1).rest, c.briefing(1).team[0].strength], [{}, 8], "they had rested, that can't be changed")
	c.begin(["Corin", "Vale", "Marek"], "", 1)
	same([c.mission.alarm.signs, c.mission.soldiers[0].strength], [1, 8], "so they are looked for")
	end(c, false)
	c.rest(true)
	c.begin(["Corin", "Harker", "Brandt"], "", 0)
	same(c.mission.alarm.signs, 0, "the mill was quiet")
	end(c, false)
	yes(c.rests, "and what was chosen for the road stands")


func test_the_choice_is_saved() -> void:
	var c := hurt()
	c.rest(true)
	c = _back(c, c.data)
	yes(c.rests and c.roster()[0].strength == 8, "before it begins")
	c.begin(["Corin", "Harker", "Marek"])
	c = _back(c, c.data)
	same([c.rests, c.mission.alarm.signs], [true, 1], "and in it")
	var d := c.to_dict()
	d.level = "changed"
	c = Campaign.from_dict(JSON.parse_string(JSON.stringify(d)), c.data)
	same([c.mission, c.rest_choice().rests, c.roster()[0].strength], [null, true, 8], "a mission that begins again keeps it, and he can still choose")
	d.erase("rests")
	d.history[0].erase("rested")
	c = Campaign.from_dict(JSON.parse_string(JSON.stringify(d)), c.data)
	same([c.rests, c.roster()[0].strength, c.briefing(0).team[0].strength], [false, 4, 8], "a save from before there was a choice")


func test_scars_stay() -> void:
	var c := fresh()
	play(c, true, {"Corin": "wounded"})
	same(c.scars("Corin"), ["millbrook"], "where he was hurt")
	play(c, true)
	same(c.scars("Corin"), ["millbrook"], "rested, but the scar stays")
	same(c.scars("Harker"), [], "he was never hurt")


func test_lost_is_lost_and_command_sends_some() -> void:
	var c := fresh()
	same(c.can_call().size(), 0, "nobody is missing")
	same(c.call_in("rifleman"), "", "so nobody comes")
	var page := play(c, false, {"Corin": "lost", "Harker": "lost"})
	same(page.soldiers, [{"name": "Corin", "fate": "lost"}, {"name": "Harker", "fate": "lost"}, {"name": "Brandt", "fate": "home"}], "what to show")
	same([names(c), c.lost], [["Vale", "Brandt", "Marek", "Ansel"], [{"name": "Corin", "type": "scout", "mission": "millbrook"}, {"name": "Harker", "type": "rifleman", "mission": "millbrook"}] as Array[Dictionary]], "gone")
	same(Array(c.can_call()), ["scout", "rifleman", "gunner", "engineer"], "command can send any")
	same([c.call_in("enemy_rifleman"), c.call_in("scout"), c.call_in("rifleman"), c.call_in("rifleman")], ["", "Tully", "Wren", ""], "until there are six")
	same([c.replacements, c.roster()[-1].missions, c.roster()[-1].strength], [int(c.data.replacements) - 2, 0, 10], "green, but as good as anyone")


func test_a_veteran_chooses_one_skill_for_good() -> void:
	var c := fresh()
	play(c, true)
	yes(not c.learn("Corin", "knife"), "not after one")
	play(c, false, {}, ["Corin", "Vale", "Marek"])
	same(c.roster().filter(func(d: Dictionary) -> bool: return not d.learns.is_empty()).map(func(d: Dictionary) -> String: return d.name), ["Corin"], "after two, also when one failed")
	yes(not c.learn("Corin", "climb") and not c.learn("Vale", "climb"), "of his own type, and only a veteran")
	yes(c.learn("Corin", "knife") and not c.learn("Corin", "pull"), "one, for good")
	c.begin(["Corin", "Vale", "Marek"])
	same([c.mission.soldiers[0].skill, c.mission.soldiers[0].left("knife"), c.mission.soldiers[1].skill], ["knife", 1, ""], "and he has it in the next")


func test_the_roads() -> void:
	var c := fresh()
	play(c, true)
	same(c.road().map(func(d: Dictionary) -> String: return d.state), ["won", "now", "ahead", "ahead", "ahead", "ahead", "ahead", "ahead", "ahead", "ahead"], "both roads are open")
	same(play(c, true).next, "ostrel", "won")
	same(c.road().map(func(d: Dictionary) -> String: return d.state), ["won", "won", "now", "choice", "ahead", "ahead", "ahead", "ahead", "ahead", "ahead"], "you can still go the other way")
	play(c, true)
	same(c.road()[3].state, "passed", "until you have gone")
	for won in 2:
		c = fresh()
		play(c, false)
		same(play(c, false).next, "sorrel", "failed: the harder road")
		same([play(c, won == 1).joined, "Lena" in names(c), c.at], ["", false, "orrin"], "nobody met her")


func test_a_failed_ferry_leads_to_the_brickworks() -> void:
	for won in 2:
		var c := fresh()
		c.at = "orrin"
		same(play(c, won == 1).next, "corvane" if won == 1 else "keldrow", "won %d" % won)
	for won in 2:
		var c := fresh()
		c.at = "keldrow"
		same(play(c, won == 1).next, "wendrel" if won == 1 else "kestrane", "and on, won %d" % won)


func test_a_lost_depot_leads_to_the_halt() -> void:
	for won in 2:
		var c := fresh()
		c.at = "corvane"
		same(play(c, won == 1).next, "wendrel" if won == 1 else "kestrane", "won %d" % won)


func test_there_is_room_for_all_who_can_join() -> void:
	var data: Dictionary = Campaign.story
	yes(data.team.size() + data.missions.filter(func(d: Dictionary) -> bool: return d.has("joins")).size() <= int(data.most), "room for all")


## At Keldrow the driver joins. The crew you free goes home, not into the team.
func test_the_driver_of_the_tank() -> void:
	var c := fresh()
	c.at = "keldrow"
	c.begin(Array(c.briefing().proposed))
	Job._join(c.mission, {"name": "Ivo", "type": "rifleman", "hex": [2, 2]})
	Job._join(c.mission, {"name": "Merrick", "type": "rifleman", "hex": [3, 2]})
	same([end(c, true).joined, "Ivo" in names(c), "Merrick" in names(c), c.team.size()], ["Ivo", true, false, 7], "seven of you")


## Who waited on the way comes along if you met her and she got home.
func test_a_soldier_to_win() -> void:
	for became: String in ["home", "wounded", "lost"]:
		var c := fresh()
		c.at = "sorrel"
		c.begin(Array(c.briefing().proposed))
		Job._join(c.mission, {"name": "Lena", "type": "gunner", "hex": [2, 2]})
		var page := end(c, true, {"Lena": became})
		same([page.joined, "Lena" in names(c)], ["" if became == "lost" else "Lena", became != "lost"], became)
		yes(not page.soldiers.any(func(d: Dictionary) -> bool: return d.name == "Lena"), "she is told of on her own")
		if became != "lost":
			var lena: Soldier = c.team[-1]
			same([lena.type, lena.is_wounded, lena.missions], ["gunner", became == "wounded", 0], "as she came home")


func test_the_last_mission_until_it_is_won() -> void:
	var c := fresh()
	for i in 6:
		play(c, true)
	same(c.at, "brannock", "the last one")
	c.begin(Array(c.briefing().proposed))
	var first: int = c.mission.setup.set
	end(c, false)
	same([c.at, c.over], ["brannock", ""], "again")
	c.begin(Array(c.briefing().proposed))
	yes(c.mission.setup.set != first, "against other routes")
	same([end(c, true).over, c.over, c.at], ["won", "won", ""], "home")
	yes(c.begin(["Corin", "Harker", "Vale"]) != "" and c.briefing().problem != "", "nothing comes after")


func test_it_ends_badly_with_fewer_than_three() -> void:
	var c := fresh()
	play(c, false, {"Corin": "lost", "Harker": "lost", "Brandt": "lost"})
	same([c.over, c.team.size()], ["", 3], "three left")
	play(c, false, {"Vale": "lost"})
	same([c.over, c.briefing().problem], ["", "Call for replacements first"], "two, but command can help")
	for i in 4:
		yes(c.call_in("rifleman") != "", "here they come")
	c.replacements = 0  # Say the others were called before.
	same([c.replacements, c.can_call().size(), c.team.size()], [0, 0, 6], "no more")
	play(c, false, {}, ["Marek", "Ansel", "Tully"])
	play(c, true, {"Marek": "lost", "Ansel": "lost", "Tully": "lost", "Wren": "lost"}, ["Marek", "Ansel", "Tully", "Wren", "Osric"])
	same([c.over, names(c), c.road()[5].state], ["lost", ["Osric", "Pell"], "passed"], "two left, and nobody comes")
	same(c.can_call().size(), 0, "it is over")


## A campaign of before Halden had more than two sets goes on, and what is new comes in its turn.
func test_another_way_after_an_older_save() -> void:
	var c := fresh()
	play(c, true)
	play(c, true)
	for was: int in Setup.sets("halden"):
		var data: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
		data.history[1].setup.set = was
		var older := Campaign.from_dict(data)
		older.begin(["Corin", "Vale", "Marek"], "road", 1)
		same(older.mission.setup.set, (was + 1) % Setup.sets("halden"), "after set %d" % was)
		same(Mission.from_dict(JSON.parse_string(JSON.stringify(older.mission.to_dict()))).setup, older.mission.setup, "and it is saved")


func test_play_another_way_changes_nothing() -> void:
	var c := fresh()
	play(c, true)
	c.begin(["Corin", "Vale", "Marek"], "road")
	var routes: int = c.mission.setup.set
	end(c, true, {"Corin": "lost", "Vale": "wounded"})
	var before := c.to_dict()
	var page := c.briefing(1)
	same([page.id, page.team.size(), page.team[0].name], ["halden", 6, "Corin"], "with the soldiers of then")
	same(c.begin(["Corin", "Harker", "Ansel"], "field", 1), "", "others may go this time")
	same([c.mission.setup, c.again], [{"start": "field", "set": (routes + 1) % Setup.sets("halden")}, 1], "against the other routes")
	var first := c.mission.seed_number
	var result := end(c, false, {"Harker": "lost"})
	same([result.again, result.soldiers[1].fate, result.next], [true, "lost", "ostrel"], "what came of it")
	var after := c.to_dict()
	same(after.replays, 1, "only this is counted")
	after.replays = 0
	same(after, before, "and nothing else has changed")
	c.begin(["Corin", "Harker", "Ansel"], "field", 1)
	yes(c.mission.seed_number != first, "chance differs each time")


func test_breaking_off_counts_as_failed() -> void:
	var c := fresh()
	c.begin(Array(c.briefing().proposed))
	var m := c.mission
	m.soldiers[0].exposed = true
	m._hurt(m.soldiers[1], 20)
	var events := m.give_up()
	same([events[-1].kind, m.over, m.give_up().size()], ["end", "lost", 0], "it is over")
	same(c.close().soldiers.map(func(d: Dictionary) -> String: return d.fate), ["wounded", "missing", "home"], "who they know of gets away hurt, and who is down stays behind")


func test_nothing_is_told_of_the_routes() -> void:
	var c := fresh()
	yes("set" not in JSON.stringify(c.briefing()) and "Guard" not in JSON.stringify(c.briefing()), "the briefing knows no enemies")
	c.begin(Array(c.briefing().proposed))
	yes("set" not in JSON.stringify(end(c, true)).replace("\"setup\"", ""), "nor does the page after it")


## The commander plays whole campaigns, on the real rules. After every step it is saved and read back.
func test_a_whole_campaign_with_every_step_saved() -> void:
	var ends := {}
	var seen := {}
	for i in 6:
		var c := fresh(i)
		var road := c.data
		var steps := 0
		while c.over == "" and c.history.size() < 12:
			for d in c.roster():
				if not d.learns.is_empty():
					c.learn(d.name, d.learns[i % 2].id)
					seen.skill = true
			while not c.can_call().is_empty():
				c.call_in(c.can_call()[c.team.size() % c.can_call().size()])
				seen.called = true
				c = _back(c, road)
			same(c.begin(Array(c.briefing().proposed), ["road", "field"][i % 2]), "", "seed %d: %s" % [i, c.at])
			c = _back(c, road)
			var luck := Odds.draw(i, 500 + c.history.size()) % 5
			for t in 1 if luck < 2 else 3 + luck:
				for s: Squad in c.mission.soldiers.duplicate():
					if s.side == Squad.OURS and c.mission.over == "":
						Commander.play(c.mission, c.mission.soldiers[s.id])
				if luck < 2 and c.mission.over == "":  # A bad day.
					c.mission._hurt(c.mission.soldiers[t % c.came.size()], 20 if not c.mission.soldiers[t % c.came.size()].is_out() else 0)
					c.mission._check_end()
				c = _back(c, road)
				if c.mission.over == "":
					c.mission.end_turn()
				c = _back(c, road)
				steps += 1
			if c.mission.over == "" or luck < 2:
				c.mission.give_up()
				c = _back(c, road)
			var page := c.close()
			c = _back(c, road)
			seen[page.next if page.next != "" else "end"] = true
			for one: Dictionary in page.soldiers:
				seen[one.fate] = true
		ends[c.over] = true
		yes(steps > 4, "it was played")
	for what: String in ["skill", "called", "home", "wounded", "lost", "ostrel", "sorrel", "brannock", "end"]:
		yes(seen.has(what), "came up: " + what)
	yes(ends.has("won"), "and someone got home: %s" % [ends.keys()])


func _back(c: Campaign, road: Dictionary) -> Campaign:
	var back := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), road)
	same(JSON.stringify(back.to_dict()) == JSON.stringify(c.to_dict()), true, "the same after saving: %s" % c.at)
	return back
