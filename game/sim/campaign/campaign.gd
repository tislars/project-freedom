class_name Campaign
extends RefCounted
## The long way home: your task force, the road, and the mission you are in (design, section 9). The only class that changes them. The road itself is data/campaign.json.
## A screen asks, begins a mission, plays it through `mission`, and closes it when it is over (docs/CAMPAIGN-API.md).

static var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))

var data: Dictionary  ## The road: `story`, or another one in a test.
var seed_number: int
var team: Array[Soldier] = []
var lost: Array[Dictionary] = []  ## Who is gone for good: {"name", "type", "mission"}.
var replacements: int  ## How many green soldiers command can still send.
var at: String  ## The mission that comes next, or is going on. "" when the road ends.
var over: String = ""  ## "won" or "lost" once the campaign has ended.
var missing: Dictionary = {}  ## Who was left behind alive: a Soldier.to_dict() with "mission", where that was, and "stayed" when he held them off for the others. Held in the next mission that has a place for it. Empty when nobody is.
var taken: int = 0  ## How many have been missing up to now.
var history: Array[Dictionary] = []  ## What was played: {"id", "won", "setup", "team" as it was before, "came", "soldiers": [{"name", "fate"}], "joined", "rested"}, and "held", who was missing before, and "found", what became of him, when he was held there. "echo" is the one it was played under, "diary" what was written down, see Diary, and "theirs" what the enemy knows of it, see Hearsay.
var echo: Dictionary = {}  ## What the last mission does to the one that comes next, or that is going on: {"from", its id, "won", "habit", see Habits}. For that one mission only. Empty before the first.
var finds: Array[String] = []  ## What was brought from a mission and not used yet, see Finds. All but the chest are for the next one only.
var treats: String = ""  ## Who gets the medical chest when he goes along in the next mission. "" when nobody does.
var mission: Mission = null  ## The mission that is going on. Play it with its own functions.
var again: int = -1  ## Which one of the history it plays another way, or -1 when it counts.
var came: PackedStringArray = []  ## Who are in it. The first soldiers of the mission, in this order.
var rests: bool = false  ## The wounded rest before the mission that comes next, or that is going on: all are well, and it starts suspicious.
var replays: int = 0  ## How often something was played another way, so that chance differs.
var saves: int = 0  ## For CampaignSave.


## With the six it proposes, or with six others of candidates() for whom problem_of_six() has no objection.
static func fresh(with_seed: int, on_road: Dictionary = story, names: Array = []) -> Campaign:
	var c := Campaign.new()
	c.data = on_road
	c.seed_number = with_seed
	c.replacements = int(on_road.replacements)
	c.at = on_road.first
	for d: Dictionary in on_road.team if names.is_empty() else candidates(on_road).filter(func(one: Dictionary) -> bool: return one.name in names):
		c.team.append(Soldier.make(d.name, d.type, d.get("quirk", "")))
	return c


## Everyone a new campaign can begin with: {"name", "type", "quirk", "text", "usual"}. `text` is his gift and his price, "" without, and `usual` are the six it proposes. In the order of a team: first the scouts, then the riflemen, the gunners and the engineers.
static func candidates(on_road: Dictionary = story) -> Array[Dictionary]:
	var types: Array = on_road.six.keys()
	var list: Array[Dictionary] = []
	for type: String in types:
		for d: Dictionary in on_road.team + on_road.others:
			if d.type == type:
				list.append({"name": d.name, "type": type, "quirk": d.get("quirk", ""), "text": Quirks.words(d.get("quirk", "")), "usual": d in on_road.team})
	return list


## Why a campaign can't begin with these, "" when it can. How many of each type is in campaign.json, "six".
static func problem_of_six(names: Array, on_road: Dictionary = story) -> String:
	var who := candidates(on_road).filter(func(d: Dictionary) -> bool: return d.name in names)
	if who.size() != names.size():
		return "Not one of them"
	var short: int = on_road.team.size() - who.size()
	if short != 0:
		return "Choose %d more" % short if short > 0 else "%d too many" % -short
	for type: String in on_road.six:
		var count := who.filter(func(d: Dictionary) -> bool: return d.type == type).size()
		var called: String = (SquadType.all[type].name as String).to_lower()
		for one: Array in [["At least", int(on_road.six[type][0]), count < int(on_road.six[type][0])], ["At most", int(on_road.six[type][1]), count > int(on_road.six[type][1])]]:
			if one[2]:
				return "%s %s %s" % [one[0], ["no", "one", "two", "three", "four"][one[1]], called if one[1] == 1 else called.trim_suffix("man") + "men" if called.ends_with("man") else called + "s"]
	return ""


# What you can ask. Nothing here changes anything.


## A mission of the road by its id, as in campaign.json.
func node(id: String) -> Dictionary:
	for d: Dictionary in data.missions:
		if d.id == id:
			return d
	return {}


## The same, with the words that fit how you came to it, or would come to it now: after a victory some missions tell another story.
func told(id: String) -> Dictionary:
	var which := history.rfind_custom(func(one: Dictionary) -> bool: return one.id == id)
	return _told(id, which) if which >= 0 or id == at or choices().any(func(one: Dictionary) -> bool: return one.id == id) else node(id)


## Where a victory leads: one mission, or more to choose from. The first is proposed. [""] is home.
func ways(id: String) -> Array:
	var won: Variant = node(id).won
	return won if won is Array else [won]


## Where the road forks after a victory, until the mission begins: {"id", "name", "place", "job", "offer", "held" (see held_there), "day" (its name, "" for an ordinary one), "chosen"} for each way. Empty when there is nothing to choose.
func choices() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if mission or over != "" or not _after_win(-1) or ways(history[-1].id).size() < 2 or at not in ways(history[-1].id):
		return list
	for id: String in ways(history[-1].id):
		var it := _told(id, -1)
		list.append({"id": id, "name": it.name, "place": it.place, "job": it.job, "offer": it.get("offer", ""), "held": _held(id, missing), "day": Day.named(_day_at(id)).name, "chosen": id == at})
	return list


## The road for the route map: {"id", "name", "place", "at" in percent, "won" (a list, see ways), "failed", "state"}. `state` is "now", "choice" when you can go there instead, "won", "failed", "ahead", or "passed" when no road leads there any more.
func road() -> Array[Dictionary]:
	var ahead := {}
	var open := choices().map(func(one: Dictionary) -> String: return one.id)
	var next := [at] + open
	while not next.is_empty():
		var id: String = next.pop_back()
		if id != "" and not ahead.has(id) and over == "":
			ahead[id] = true
			next.append_array(ways(id) + [node(id).failed])
	var list: Array[Dictionary] = []
	for d: Dictionary in data.missions:
		var state := "ahead" if ahead.has(d.id) else "passed"
		for one in history:
			if one.id == d.id:
				state = "won" if one.won else "failed"
		if d.id == at and over == "":
			state = "now"
		elif d.id in open:
			state = "choice"
		list.append({"id": d.id, "name": d.name, "place": d.place, "at": Vector2i(int(d.at[0]), int(d.at[1])), "won": ways(d.id), "failed": d.failed, "state": state})
	return list


## Everything for the page before a mission: {"id", "name", "place", "job", "text", "least", "most", "fixed", "team" you can choose from (see roster), "proposed" names, "starts" to choose from (see Setup), "rest" (see rest_choice), "held" (see held_there), "echo" (sentences: what the last mission changes here, at most two, and what you found there), "find" (a sentence: what lies off your way, or ""), "day" ({"id", "name", "words"}, empty on an ordinary one), "problem" when it can't be played}.
## With `which` it is about one of the history, to play it another way with the soldiers you had then.
func briefing(which: int = -1) -> Dictionary:
	var it := _told(history[which].id if which >= 0 else at, which)
	if it.is_empty():
		return {"problem": "The road ends here"}
	var file := _file(it)
	var page := {"id": it.id, "name": it.name, "place": it.place, "job": it.job, "text": it.text, "least": int(data.least), "most": _most(it), "fixed": it.has("types"),
			"team": roster(which), "proposed": Array(_proposed(it, _soldiers(which))), "starts": Setup.starts(file) if is_made(it.id) else [] as Array[Dictionary], "rest": rest_choice() if which < 0 else {}, "held": held_there(which), "echo": _echo_words(which), "find": _find_words(it) if which < 0 else "", "day": {}, "problem": ""}
	var day := Day.named(day_of(which))
	if day.id != "":
		page.day = {"id": day.id, "name": day.name, "words": day.words}
	if not is_made(it.id):
		page.problem = "This mission isn't made yet"
	elif page.team.size() < page.least:
		page.problem = "Call for replacements first"
	return page


## What kind of day it is in the mission that comes next, or was in one of the history: an id of Day, "" for an ordinary one.
## Chance says so from the seed, so nothing of it is saved until it has been played. Never two such days in a row, and only the kinds that campaign.json gives this mission.
func day_of(which: int = -1) -> String:
	if which >= 0:
		return history[which].get("day", "")
	if mission and again < 0:
		return mission.day.id
	return _day_at(at)


## Where the road forks it is the same day on both, unless one of them can't have it.
func _day_at(id: String) -> String:
	var number := Odds.draw(seed_number, 500 + history.size())
	if number % 100 >= int(data.get("other_days", 0)) or (not history.is_empty() and history[-1].get("day", "") != ""):
		return ""
	var kinds := Day.all.keys().slice(1)
	@warning_ignore("integer_division")
	var day: String = kinds[number / 100 % kinds.size()]
	return day if day in node(id).get("days", []) else ""


## Rest or march, for the page before a mission: {"who" is wounded: [{"name", "strength", "full"}], "rests", "signs" they start with if you rest, "now" if you march, "signs_most", "early": how many turns sooner their reinforcements come than if you march}. Empty when there is nothing to choose.
func rest_choice() -> Dictionary:
	if mission or over != "" or not is_made(at) or not _has_alarm(_file(node(at))):
		return {}
	var who: Array[Dictionary] = []
	for s in team:
		if s.is_wounded and s.name != treats:
			who.append({"name": s.name, "strength": s.strength(), "full": int(SquadType.all[s.type].strength)})
	if who.is_empty():
		return {}
	var ways := [false, true].map(func(rested: bool) -> Dictionary:
		var filled := Setup.fill(Setup.read(_file(node(at))), 0)
		_prepare(filled, -1, rested)
		return Alarm.start_of(filled.get("alarm", {})))
	return {"who": who, "rests": rests, "signs": ways[1].signs, "now": ways[0].signs, "signs_most": int(Alarm.numbers.signs), "early": ways[1].early - ways[0].early}


## Who of yours is held in the mission that comes next, or was in one of the history: {"name", "type", "where"}. Empty when nobody is.
func held_there(which: int = -1) -> Dictionary:
	var who: Dictionary = history[which].get("held", {}) if which >= 0 else missing
	return _held(history[which].id if which >= 0 else at, who)


func _held(id: String, who: Dictionary) -> Dictionary:
	var place: Dictionary = Setup.read(_file(node(id))).get("held", {}) if not who.is_empty() and is_made(id) else {}
	return {"name": who.name, "type": who.type, "where": place.where} if not place.is_empty() else {}


## Whether the files of a mission are there.
func is_made(id: String) -> bool:
	var file := _file(node(id))
	return FileAccess.file_exists("res://data/missions/%s.json" % file) and FileAccess.file_exists("res://data/levels/%s.json" % Setup.read(file).level)


## The level of the mission that comes next, "" if there is none.
func next_level() -> String:
	return Setup.read(_file(node(at))).level if over == "" and is_made(at) else ""


## Your soldiers: {"name", "type", "strength" he would start with, "full", "wounded", "treated" (the medical chest is for him), "missions", "skill", "about", "learns"}: his gift and his price or "", and the skills he can choose from now, as in Skills.of_type().
func roster(which: int = -1) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in _soldiers(which):
		list.append({"name": s.name, "type": s.type, "strength": s.strength(), "full": SquadType.all[s.type].strength, "wounded": s.is_wounded, "treated": which < 0 and s.name == treats, "missions": s.missions,
				"skill": s.skill, "about": Quirks.words(s.quirk), "bond": Bonds.about(self, s), "once": Bonds.memories(self, s), "learns": Skills.of_type(s.type) if which < 0 and _may_learn(s) else [] as Array[Dictionary]})
	return list


## What command can send now: types, or none.
func can_call() -> PackedStringArray:
	var types := PackedStringArray()
	if replacements > 0 and mission == null and over == "" and team.size() < data.team.size():
		for d: Dictionary in data.team:
			if d.type not in types:
				types.append(d.type)
	return types


## Why these can't go, "" when they can.
func problem(names: Array, which: int = -1) -> String:
	if mission:
		return "A mission is going on"
	if which < 0 and over != "":
		return "It's over"
	var page := briefing(which)
	if page.problem != "":
		return page.problem
	var types := {}
	for name: String in names:
		var s := _named(name, _soldiers(which))
		if s == null or names.count(name) > 1:
			return "Not in the team"
		types[s.type] = types.get(s.type, 0) + 1
	if page.fixed and names.any(func(name: String) -> bool: return name not in page.proposed):
		return "For this one they go: " + ", ".join(PackedStringArray(page.proposed))
	if names.size() < page.least:
		return "At least %d" % page.least
	if names.size() > page.most:
		return "At most %d" % page.most
	if types.get("scout", 0) > 1:
		return "One scout at most"
	return ""


## The diary: a page for each mission of the history, the oldest first: {"id", "name", "place", "won", "level", "cols" of it, "text": two to four sentences, "report": the sentences of the enemy, or none in an older save, "ways": [{"name", "hexes"}], one hex for each turn in which he went on, "marks": [{"name", "hex", "what"}], "down", "missing" or "lost"}.
## `ways` and `marks` are empty when the level has another size now, or in an older save.
func diary() -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	for i in history.size():
		var it := node(history[i].id)
		var page := {"id": it.id, "name": it.name, "place": it.place, "won": history[i].won, "level": "", "cols": 0, "text": DiaryWords.of(history[i], seed_number, i), "report": ReportWords.of(history[i], seed_number, i), "ways": [], "marks": []}
		if is_made(it.id):
			page.level = Setup.read(_file(it)).level
			var size := Level.size_of(page.level)
			page.cols = size[0]
			var kept: Dictionary = history[i].get("diary", {})
			if kept.get("size", []) == size:
				page.ways = kept.ways.map(func(way: Dictionary) -> Dictionary: return {"name": way.name, "hexes": way.hexes})
				page.marks = DiaryWords.marks(history[i])
		pages.append(page)
	return pages


# What you can do. While a mission is going on, only the mission itself, and close() once it is over.


## Which way you go where the road forks. You can change your mind until the mission begins. Returns whether you can go there.
func choose(id: String) -> bool:
	if not choices().any(func(one: Dictionary) -> bool: return one.id == id):
		return false
	at = id
	rests = rests and not rest_choice().is_empty()
	return true


## Rest or march. You can change your mind until the mission begins. Returns whether there was a choice.
func rest(yes: bool) -> bool:
	if rest_choice().is_empty():
		return false
	rests = yes
	treats = "" if yes else treats  # Then nobody needs it.
	return true


## Who can get the medical chest: the names of the wounded. Nobody without one, or when all rest.
func can_treat() -> PackedStringArray:
	if "chest" not in finds or mission or over != "" or rests:
		return []
	return PackedStringArray(team.filter(func(s: Soldier) -> bool: return s.is_wounded).map(func(s: Soldier) -> String: return s.name))


## The medical chest makes him well before the mission that comes next. You can change your mind until it begins, "" is for nobody. It is only used when he goes along. Returns whether that can be.
func treat(name: String) -> bool:
	if name != "" and name not in can_treat():
		return false
	treats = name
	return true


## Begins the mission that comes next with these soldiers, from a start of its briefing, or with `which` one of the history another way. Returns why not, or "".
func begin(names: Array, start: String = "", which: int = -1) -> String:
	var why := problem(names, which)
	if why != "":
		return why
	var it := node(history[which].id if which >= 0 else at)
	var file := _file(it)
	var with := Setup.read(file)
	var spots: Array = with.soldiers
	with.soldiers = []
	came = []
	for s in _soldiers(which):  # In the order of the team, whoever was tapped first.
		if s.name in names:
			if which < 0 and s.name == treats:
				_named(treats, team).is_wounded = false  # For good, so the history has him well too.
				finds.erase("chest")
			var d := {"name": s.name, "type": s.type, "strength": s.strength(), "skill": s.skill, "quirk": s.quirk, "bond": s.bond.get("with", "")}
			if with.get("starts", []).is_empty():
				d.merge({"hex": spots[came.size()].hex, "facing": spots[came.size()].facing})
			with.soldiers.append(d)
			came.append(s.name)
	if which < 0:
		treats = ""
	var number := Odds.draw(seed_number, history.size() + 1 if which < 0 else 1000 + replays)
	var choice := {"start": start, "after_win": _after_win(which)}
	for i in history.size():  # The second time they walk other routes.
		if (i == which or (which < 0 and history[i].id == at)) and history[i].setup.has("set"):
			choice.set = int(history[i].setup.set) + 1
	var filled := Setup.fill(with, number, choice)
	_prepare(filled, which, rests if which < 0 else _rested(which))
	if which >= 0:
		filled.erase("find")  # Nothing you bring back would count.
	var held: Dictionary = history[which].get("held", {}) if which >= 0 else missing
	if not held.is_empty():
		var s := Soldier.from_dict(held)
		Setup.hold(filled, {"name": s.name, "type": s.type, "strength": s.strength(), "skill": s.skill, "quirk": s.quirk, "bond": s.bond.get("with", "")})
	filled.day = day_of(which)
	mission = Mission.from_data(filled, number)
	mission.id = file
	again = which
	if which >= 0:
		replays += 1
	return ""


## What would become of one of yours in the mission that is going on if he held them off for the others (Hold): "missing" or "lost". "" when it doesn't count, or he can't. It is tried on a copy, so it can't differ from what happens.
func if_he_holds(id: int) -> String:
	if mission == null or again >= 0:
		return ""
	var then := Campaign.from_dict(to_dict(), data)
	if then.mission == null or then.mission.act(id, "hold", then.mission.soldiers[id].hex).is_empty():
		return ""
	var name := mission.soldiers[id].name
	return "missing" if then.close().soldiers.any(func(one: Dictionary) -> bool: return one.name == name and one.fate == "missing") else "lost"


## The mission is over: who is hurt, lost or new, and which road you take. Returns what to show: {"id", "won", "again", "soldiers": [{"name", "fate"}], "joined": a name or "", "found", "stayed", "brought", "report", "next", "over"}.
## `found` is what became of who was held there: {"name", "fate"}, "held" when nobody freed him. Empty when nobody was. `brought` is what somebody took along and got home with: {"kind", "name", "text"}. Empty when nobody did. `stayed` is who held them off for the others, or "". `report` is what the enemy makes of it, in sentences, see ReportWords.
func close() -> Dictionary:
	if mission == null or mission.over == "":
		return {}
	var it := node(history[again].id if again >= 0 else at)
	var page := {"id": it.id, "won": mission.over == "won", "again": again >= 0, "soldiers": [], "joined": "", "found": _found(), "stayed": mission.soldiers[mission.holder].name if mission.holder >= 0 else "", "brought": _brought(), "bonds": [], "next": at, "over": over}
	for one in mission.fates().slice(0, came.size()):
		page.soldiers.append({"name": mission.soldiers[one.id].name, "fate": one.fate})
	var theirs := mission.hearsay.facts(mission)
	if again < 0:
		_go_on(it, page)
		history[-1].theirs = theirs
	page.report = ReportWords.of(page.merged({"theirs": theirs}), seed_number, history.size() - 1 if again < 0 else again)
	mission = null
	again = -1
	came = []
	return page


## What became of who was held in the mission.
func _found() -> Dictionary:
	var who: Dictionary = history[again].get("held", {}) if again >= 0 else missing
	if who.is_empty():
		return {}
	if mission.stray.any(func(d: Dictionary) -> bool: return d.name == who.name):
		return {"name": who.name, "fate": "held"}
	for one in mission.fates().slice(came.size()):
		if mission.soldiers[one.id].name == who.name:
			return {"name": who.name, "fate": one.fate}
	return {}


## What was taken along in the mission and is yours now.
func _brought() -> Dictionary:
	var it := mission.loose_end()
	if it.is_empty() or it.state != Finds.HOME:
		return {}
	var who: String = mission.soldiers[it.by].name
	return {"kind": it.kind, "name": who, "text": (Finds.all[it.kind].home as String).format({"who": who})}


## One of those who were left behind alive is only missing: the last who went down, if nobody else is, and not too often in one campaign.
func _taken() -> String:
	var who := Array(mission.left).filter(func(id: int) -> bool: return id < came.size())
	return mission.soldiers[who[0]].name if not who.is_empty() and taken < int(data.get("missing", 0)) else ""


## Whether a road goes from a won mission to one that has a place for who is missing.
func _has_place_after(id: String) -> bool:
	var ahead: Array = ways(id).duplicate()
	for next: String in ahead:  # It grows on the way.
		if next == "":
			continue
		if is_made(next) and not Setup.read(_file(node(next))).get("held", {}).is_empty():
			return true
		for on: String in ways(next) + [node(next).failed]:
			if on not in ahead:
				ahead.append(on)
	return false


func _go_on(it: Dictionary, page: Dictionary) -> void:
	var before := team.map(func(s: Soldier) -> Dictionary: return s.to_dict())
	var held := missing if not page.found.is_empty() else {}
	if not held.is_empty():
		missing = {}  # Free, or gone for good.
	var gone := _taken() if missing.is_empty() and (page.stayed == "" or _has_place_after(it.id)) else ""
	for s: Soldier in team.duplicate():
		s.is_wounded = false  # Who stayed behind has rested.
		for one: Dictionary in page.soldiers:
			if one.name == s.name:
				s.is_wounded = one.fate == "wounded"
				if one.name == gone:
					one.fate = "missing"
					taken += 1
					team.erase(s)
					missing = s.to_dict().merged({"wounded": true, "mission": it.id}, true)
					if page.stayed == s.name:
						missing.stayed = 1
				elif one.fate == "lost":
					team.erase(s)
					lost.append({"name": s.name, "type": s.type, "mission": it.id})
				else:
					s.missions += 1
	if not held.is_empty():
		if page.found.fate in ["home", "wounded"]:
			var s := Soldier.from_dict(held)
			s.is_wounded = page.found.fate == "wounded"
			team.append(s)
		else:
			lost.append({"name": held.name, "type": held.type, "mission": it.id})
	if it.has("joins") and team.size() < int(data.most):
		for one in mission.fates().slice(came.size()):  # Who you met on the way.
			if mission.soldiers[one.id].name == it.joins.name and one.fate != "lost":
				var s := Soldier.make(it.joins.name, it.joins.type)
				s.is_wounded = one.fate == "wounded"
				team.append(s)
				page.joined = s.name
	at = ways(it.id)[0] if page.won else it.failed
	if at == "":
		over = "won" if page.won else "lost"
	elif team.size() + replacements < int(data.least):
		over = "lost"
	if over != "" and not missing.is_empty():  # Nobody comes for him any more.
		lost.append({"name": missing.name, "type": missing.type, "mission": missing.mission})
		for one: Dictionary in page.soldiers:
			one.fate = "lost" if one.fate == "missing" else one.fate
		missing = {}
	history.append({"echo": echo, "id": it.id, "won": page.won, "setup": mission.setup.duplicate(), "team": before, "came": Array(came), "soldiers": page.soldiers.duplicate(true), "joined": page.joined, "rested": rests, "held": held, "found": page.found, "finds": _helps(-1), "diary": mission.diary.to_dict(), "day": mission.day.id})
	page.bonds = Bonds.after(self, it.id)
	history[-1].bonds = page.bonds.duplicate(true)
	echo = {"from": it.id, "won": page.won, "habit": Habits.of(mission) if page.won else ""}
	rests = false
	finds.assign(finds.filter(_is_kept) + ([page.brought.kind] if not page.brought.is_empty() else []))
	page.next = at
	page.over = over


## A veteran chooses, for good.
func learn(name: String, skill: String) -> bool:
	var s := _named(name, team)
	if s == null or not _may_learn(s) or not Skills.of_type(s.type).any(func(d: Dictionary) -> bool: return d.id == skill):
		return false
	s.skill = skill
	return true


## The missions this soldier was down in and lived, in order.
func scars(name_: String) -> Array:
	return history.filter(func(one: Dictionary) -> bool:
		return one.soldiers.any(func(s: Dictionary) -> bool: return s.name == name_ and s.fate in ["wounded", "missing"])).map(func(one: Dictionary) -> String: return one.id)


## Command sends someone green in the place of who was lost. Returns his name, or "".
func call_in(type: String) -> String:
	if type not in can_call():
		return ""
	var name: String = data.green[int(data.replacements) - replacements]
	team.append(Soldier.make(name, type))
	replacements -= 1
	return name


# Saving.


## Everything, with the mission that is going on, fit for JSON.
func to_dict() -> Dictionary:
	return {"seed": str(seed_number), "team": team.map(func(s: Soldier) -> Dictionary: return s.to_dict()), "lost": lost.duplicate(true), "missing": missing.duplicate(), "taken": taken, "replacements": replacements, "at": at, "over": over,
			"history": history.duplicate(true), "again": again, "came": Array(came), "rests": rests, "echo": echo.duplicate(), "finds": finds.duplicate(), "treats": treats, "replays": replays,
			"mission": mission.to_dict() if mission else {}, "level": _stamp(mission.level_id) if mission else ""}


## A mission whose level or rules have changed since is begun again from its briefing.
static func from_dict(d: Dictionary, on_road: Dictionary = story) -> Campaign:
	var c := Campaign.new()
	c.data = on_road
	c.seed_number = (d.seed as String).to_int()
	for one: Dictionary in d.team:
		c.team.append(Soldier.from_dict(one))
	c.lost.assign(d.lost)
	c.missing = Mission.whole(d.get("missing", {}))  # Older saves have nobody.
	c.taken = int(d.get("taken", 0))
	c.replacements = int(d.replacements)
	c.at = d.at
	c.over = d.over
	c.history.assign(Mission.whole(d.history))
	c.rests = d.get("rests", false)  # Older saves have none.
	c.echo = d.get("echo", {})  # And no echo.
	c.finds.assign(d.get("finds", []))  # Nor anything they found.
	c.treats = d.get("treats", "")
	c.replays = int(d.replays)
	if not d.mission.is_empty() and int(d.mission.version) == Mission.VERSION and d.level == _stamp(d.mission.level):
		c.mission = Mission.from_dict(d.mission)
		c.again = int(d.again)
		c.came = PackedStringArray(d.came)
	return c


## Whether this road still has everything a saved campaign names.
static func fits(d: Dictionary, on_road: Dictionary = story) -> bool:
	var ids: Array = on_road.missions.map(func(one: Dictionary) -> String: return one.id) + [""]
	return d.at in ids and d.get("finds", []).all(func(kind: String) -> bool: return Finds.all.has(kind)) and d.history.all(func(one: Dictionary) -> bool: return one.id in ids) and (d.team + ([d.missing] if d.get("missing", {}) else [])).all(func(one: Dictionary) -> bool:
		return SquadType.all.has(one.type) and (one.get("quirk", "") == "" or Quirks.all.has(one.quirk)) and (one.skill == "" or one.skill in Skills.ALL or Skills.WAS.has(one.skill)))


static func _stamp(level_id: String) -> String:
	return FileAccess.get_md5("res://data/levels/%s.json" % level_id)


## The soldiers as they would go. Who has rested is well.
func _soldiers(which: int) -> Array[Soldier]:
	if which < 0 and not rests and treats == "":
		return team
	var list: Array[Soldier] = []
	for d: Dictionary in history[which].team if which >= 0 else team.map(func(s: Soldier) -> Dictionary: return s.to_dict()):
		var s := Soldier.from_dict(d)
		s.is_wounded = s.is_wounded and not (rests or s.name == treats if which < 0 else _rested(which))
		list.append(s)
	return list


func _rested(which: int) -> bool:
	return history[which].get("rested", false)


## What the last mission, what you found there and a rest change in a filled one. It all adds up.
func _prepare(filled: Dictionary, which: int, rested: bool) -> void:
	var habit := _habit(which)
	if habit != "":
		Habits.adapt(filled, habit)
	Setup.change(filled, _effect(which))
	for kind in _helps(which):
		Setup.change(filled, Finds.all[kind])
	if rested:
		Setup.change(filled, data.rest)


## What was found and counts in this mission, by itself.
func _helps(which: int) -> Array:
	return history[which].get("finds", []) if which >= 0 else finds.filter(func(kind: String) -> bool: return not _is_kept(kind))


## The medical chest stays until somebody needs it.
static func _is_kept(kind: String) -> bool:
	return Finds.all[kind].get("keeps", false)


func _find_words(it: Dictionary) -> String:
	var find: Dictionary = Setup.read(_file(it)).get("find", {}) if is_made(it.id) else {}
	return Finds.words(find) if not find.is_empty() else ""


## Whether you came to it after a victory.
func _after_win(which: int) -> bool:
	var before := (which if which >= 0 else history.size()) - 1
	return before >= 0 and history[before].won


func _told(id: String, which: int) -> Dictionary:
	var it := node(id)
	return it.merged(it.get("after_win", {}), true) if _after_win(which) else it


func _echo(which: int) -> Dictionary:
	return history[which].get("echo", {}) if which >= 0 else echo


## What campaign.json says that the last mission does to this one. Empty when it does nothing. After a victory a way can have its own, under the id of where it leads.
func _effect(which: int) -> Dictionary:
	var it := _echo(which)
	if it.is_empty():
		return {}
	var all: Dictionary = node(it.from).get("echo", {})
	return all.get(history[which].id if which >= 0 else at, all.get("won", {})) if it.won else all.get("failed", {})


## What they learnt from the last mission, "" when this one has nothing prepared for it. Only when every set of routes has: the briefing says it, and may not tell which set it is.
func _habit(which: int) -> String:
	var habit: String = _echo(which).get("habit", "")
	var id: String = history[which].id if which >= 0 else at
	if habit == "" or not is_made(id) or (habit == Habits.SOONER and _effect(which).has("late")):  # Sooner and later would cancel out: then the opening counts.
		return ""
	var with := Setup.read(_file(node(id)))
	for i in maxi(with.get("sets", []).size(), 1):
		if not Habits.adapt(Setup.fill(with, i), habit):
			return ""
	return habit


func _echo_words(which: int) -> Array[String]:
	var list: Array[String] = []
	for text: String in [_effect(which).get("text", ""), Habits.words(_habit(which))] + _helps(which).map(func(kind: String) -> String: return Finds.all[kind].text):
		if text != "":
			list.append(text)
	return list


## Without one, resting would cost nothing.
static func _has_alarm(file: String) -> bool:
	var with := Setup.read(file)
	return with.has("alarm") or with.get("sets", []).any(func(d: Dictionary) -> bool: return d.has("alarm"))


func _named(name: String, among: Array[Soldier]) -> Soldier:
	for s in among:
		if s.name == name:
			return s
	return null


func _may_learn(s: Soldier) -> bool:
	return mission == null and s.skill == "" and s.missions >= int(data.veteran)


## A mission can have a file with another name than its id.
static func _file(it: Dictionary) -> String:
	return it.get("file", it.id)


## No more can come than there are places to start.
func _most(it: Dictionary) -> int:
	var most := int(it.most)
	if is_made(it.id):
		var with := Setup.read(_file(it))
		for start: Dictionary in with.get("starts", []):
			most = mini(most, start.hexes.size())
		if with.get("starts", []).is_empty():
			most = mini(most, with.soldiers.size())
	return most


## A good team to begin with: who is fit first, and one of each type before a second.
func _proposed(it: Dictionary, among: Array[Soldier]) -> PackedStringArray:
	if it.has("types"):  # A lesson for one of each, whoever they are.
		var first := PackedStringArray()
		for type: String in it.types:
			for s in among:
				if s.type == type:
					first.append(s.name)
					break
		return first
	var most := _most(it)
	var chosen: Array[Soldier] = []
	for round in 4:  # Fit and new, fit, wounded and new, wounded.
		for s in among:
			var is_new := chosen.all(func(o: Soldier) -> bool: return o.type != s.type)
			if chosen.size() < most and s not in chosen and s.is_wounded == (round >= 2) and (is_new or (round % 2 == 1 and s.type != "scout")) and (round < 2 or chosen.size() < int(data.least)):
				chosen.append(s)
	return PackedStringArray(among.filter(func(s: Soldier) -> bool: return s in chosen).map(func(s: Soldier) -> String: return s.name))
