extends TestSuite
## Choose your road: after a victory you pick the next mission where the road forks, after a failure they pick it for you (design, section 9).

const Way := preload("res://tests/test_campaign.gd")
const THREE := ["Corin", "Vale", "Marek"]


## On the road, on the small test level, right after this mission.
func after(id: String, won: bool = true, fates: Dictionary = {}) -> Campaign:
	var c := Way.fresh()
	c.at = id
	same(c.begin(Array(c.briefing().proposed)), "", "it begins: " + id)
	Way.end(c, won, fates)
	return c


## The same with the real missions, without playing.
static func real(id: String, won: bool = true) -> Campaign:
	var c := Campaign.fresh(7)
	c.history.append({"id": id, "won": won, "setup": {}, "team": c.to_dict().team, "came": [], "soldiers": [], "joined": ""})
	c.at = c.ways(id)[0] if won else c.node(id).failed
	c.echo = {"from": id, "won": won, "habit": ""}
	return c


static func ids(c: Campaign) -> Array:
	return c.choices().map(func(d: Dictionary) -> String: return d.id)


func back(c: Campaign) -> Campaign:
	var it := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)
	same(JSON.stringify(it.to_dict()), JSON.stringify(c.to_dict()), "the same after saving")
	return it


func test_where_the_road_forks() -> void:
	for want: Array in [["millbrook", []], ["halden", ["ostrel", "sorrel"]], ["ostrel", []], ["sorrel", []], ["orrin", ["corvane", "keldrow"]], ["corvane", ["wendrel", "kestrane"]], ["keldrow", ["wendrel", "kestrane"]], ["wendrel", []], ["kestrane", []], ["brannock", []]]:
		var c := after(want[0])
		same(ids(c), want[1], "after %s" % want[0])
		if not want[1].is_empty():
			same([c.at, c.choices().map(func(d: Dictionary) -> bool: return d.chosen)], [want[1][0], [true, false]], "the first is proposed")
		same(ids(after(want[0], false)), [], "a failure at %s chooses for you" % want[0])


## Every way through is as long: seven missions, whatever you win and choose.
func test_every_road_is_seven_missions_long() -> void:
	var c := Campaign.fresh(7)
	var roads: Array = [["millbrook"]]
	var seen := {}
	while not roads.is_empty():
		var road: Array = roads.pop_back()
		for next: String in c.ways(road[-1]) + ([c.node(road[-1]).failed] if road[-1] != "brannock" else []):
			if next == "":
				same([road.size(), road[-1]], [7, "brannock"], " ".join(PackedStringArray(road)))
				seen[" ".join(PackedStringArray(road))] = true
			else:
				roads.append(road + [next])
	same(seen.size(), 8, "eight ways home")


func test_each_way_says_what_it_offers() -> void:
	for id: String in ["halden", "orrin", "corvane", "keldrow"]:
		var c := real(id)
		for d in c.choices():
			var it := c.node(d.id)
			yes(d.name != "" and d.job != "" and d.offer.length() in range(10, 50) and d.offer.ends_with("."), "%s: one short line" % d.id)
			same(it.has("joins"), it.has("joins") and it.joins.name in d.offer, "%s: who hides there is named" % d.id)


func test_you_can_change_your_mind_until_it_begins() -> void:
	var c := after("halden")
	var before := c.to_dict()
	same([c.choose("orrin"), c.choose("halden"), c.choose(""), c.at], [false, false, false, "ostrel"], "only where the road goes")
	yes(c.choose("sorrel"), "the other way")
	same([c.at, c.briefing().id, ids(c), c.choices()[1].chosen], ["sorrel", "sorrel", ["ostrel", "sorrel"], true], "the page is about that one")
	same(c.road().filter(func(d: Dictionary) -> bool: return d.state in ["now", "choice"]).map(func(d: Dictionary) -> Array: return [d.id, d.state]), [["ostrel", "choice"], ["sorrel", "now"]], "and both are marked on the map")
	yes(c.choose("ostrel"), "and back")
	same(c.to_dict(), before, "all is as it was")
	c.choose("sorrel")
	same(c.begin(THREE), "", "off they go")
	same([ids(c), c.choose("ostrel"), c.at], [[], false, "sorrel"], "too late")
	Way.end(c, true)
	same([c.history[-1].id, c.at, c.road()[2].state], ["sorrel", "orrin", "passed"], "the roads come together again")


func test_it_is_saved() -> void:
	var c := after("halden")
	c.choose("sorrel")
	c = back(c)
	same([c.at, ids(c), c.choose("ostrel")], ["sorrel", ["ostrel", "sorrel"], true], "he can still choose")
	c.choose("sorrel")
	c.begin(THREE)
	c = back(c)
	same([c.at, ids(c), c.mission != null], ["sorrel", [], true], "and in the mission not any more")


## Before there was a choice, nothing more was saved than now: the road and what was played.
func test_older_saves_go_on() -> void:
	var c := real("orrin")
	var d := c.to_dict()
	d.erase("echo")
	c = Campaign.from_dict(JSON.parse_string(JSON.stringify(d)))
	yes(Campaign.fits(d), "it fits")
	same([c.at, ids(c)], ["corvane", ["corvane", "keldrow"]], "who had just won may choose")
	c = real("orrin")
	c.at = "wendrel"  # From before the depot was on the road.
	same([ids(c), c.begin(THREE)], [[], ""], "who stands further on goes on from there")


func test_rest_and_who_is_held_follow_the_choice() -> void:
	var c := real("orrin")
	c.team[1].is_wounded = true
	c.missing = Soldier.make("Tully", "rifleman").to_dict().merged({"mission": "orrin"})
	same([c.held_there().get("name", ""), c.choices().map(func(d: Dictionary) -> String: return d.held.get("name", ""))], ["Tully", ["Tully", ""]], "he is held at the depot")
	c.rest(true)
	c.choose("keldrow")
	same([c.held_there(), c.rests, c.rest_choice().signs, c.next_level()], [{}, true, 1, "keldrow"], "but not at the brickworks. Resting stands")
	c.data = c.data.duplicate(true)
	c.choose("corvane")
	c.node("keldrow").file = "village_fight"
	c.choose("keldrow")
	same([c.rests, c.roster()[1].strength], [false, 5], "nobody rests where it would cost nothing")


## Keldrow after a failed ferry has the tank crew. After a won one they are home already.
func test_after_a_victory_the_words_fit() -> void:
	for won: bool in [false, true]:
		var c := real("orrin", won)
		c.choose("keldrow")
		same([c.at, "crew" in c.briefing().job, "crew" in c.briefing().text, c.told("keldrow").job], ["keldrow", not won, not won, c.briefing().job], "won %s: the page" % won)
		for i in 2:
			c.mission = null
			c.seed_number += 1
			c.begin(THREE)
			var words := Setup.words(c.mission)
			same(c.mission.win.soldiers.map(func(d: Dictionary) -> String: return d.name), ["Sabin", "Ilse"] if won else ["Merrick", "Tess"], "who sits there")
			for what: String in ["briefing", "goal", "won", "lost"]:
				yes(words[what] != "" and not (won and ("crew" in words[what] or "ferry" in words[what])), "won %s: %s" % [won, words[what]])
			same(Setup.words(Mission.from_dict(JSON.parse_string(JSON.stringify(c.mission.to_dict())))), words, "also after loading")
	var c := real("halden")
	c.choose("sorrel")
	yes("blew up the bridge" in c.briefing().text and "blew up the bridge" not in c.node("sorrel").text, "the ring has a reason")
	yes("tank crew" in c.told("keldrow").job, "of what is further on nobody knows yet how you will come there")


## The other words are the only difference.
func test_the_mission_itself_is_the_same() -> void:
	for id: String in ["sorrel", "keldrow"]:
		for i in Setup.sets(id):
			var plain := Setup.fill(Setup.read(id), 1, {"set": i})
			var other := Setup.fill(Setup.read(id), 1, {"set": i, "after_win": true})
			yes(other.setup.after_win, id + ": it has its own words")
			for d: Dictionary in other.win.get("soldiers", []) + plain.win.get("soldiers", []):
				d.erase("name")
			other.setup.erase("after_win")
			same(other, plain, "%s, set %d" % [id, i])
	yes(not Setup.fill(Setup.read("ostrel"), 1, {"after_win": true}).setup.has("after_win"), "most missions have only one story")


func test_another_way_tells_the_story_of_then() -> void:
	for won: bool in [false, true]:
		var c := real("orrin", won)
		c.choose("keldrow")
		c.begin(THREE)
		c.mission.give_up()
		c.close()
		same([c.at, ids(c), "crew" in c.briefing(1).text, "crew" in c.told("keldrow").job], ["kestrane", [], not won, not won], "the page of then")
		c.begin(THREE, "", 1)
		same(c.mission.win.soldiers[0].name, "Sabin" if won else "Merrick", "and who sits there")


func test_another_way_leaves_the_choice_open() -> void:
	var c := after("halden")
	c.choose("sorrel")
	c.begin(THREE, "", 0)
	same(ids(c), [], "not during a mission")
	Way.end(c, false)
	same([c.at, ids(c).size()], ["sorrel", 2], "but after it as before")


## The page says what the last mission changes there, and so it is.
func test_the_echo_belongs_to_the_way() -> void:
	for want: Array in [["halden", "sorrel", "won"], ["orrin", "keldrow", "keldrow"], ["corvane", "kestrane", "kestrane"], ["keldrow", "kestrane", "won"]]:
		var c := real(want[0])
		same(c.briefing().echo, [c.node(want[0]).echo.won.text] as Array[String], "%s: the first way" % want[0])
		c.choose(want[1])
		same(c.briefing().echo, [c.node(want[0]).echo[want[2]].text] as Array[String], "%s: the other" % want[0])
		c.begin(THREE)
		c.mission.give_up()
		c.close()
		same(c.briefing(1).echo, [c.node(want[0]).echo[want[2]].text] as Array[String], "%s: and played another way" % want[0])
