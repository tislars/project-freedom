extends TestSuite
## Missing, not lost: who was left behind alive can sometimes be freed (design, section 9).

const Way := preload("res://tests/test_campaign.gd")
const THREE := ["Corin", "Vale", "Marek"]


## In the mission that is going on he lies down, as if he had been hit now.
static func fell(c: Campaign, name: String) -> void:
	for s in c.mission.soldiers:
		if s.name == name:
			c.mission._hurt(s, 20)


## Begins with these, some go down, and it is broken off.
static func leave(c: Campaign, who: Array, down: Array) -> Dictionary:
	c.begin(who)
	for name: String in down:
		fell(c, name)
	c.mission.give_up()
	return c.close()


## Vale was left behind at Halden.
static func without_vale() -> Campaign:
	var c := Way.fresh()
	c.at = "halden"
	leave(c, THREE, ["Vale"])
	return c


## One of the others stands next to him.
static func find(c: Campaign) -> Squad:
	var m := c.mission
	m.soldiers[0].hex = m.level.at(8, 3)
	m._events = []
	m._check_end()
	return m.soldiers[-1]


func back(c: Campaign) -> Campaign:
	var it := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)
	same(JSON.stringify(it.to_dict()), JSON.stringify(c.to_dict()), "the same after saving")
	return it


func test_who_was_left_behind_alive_is_missing() -> void:
	var c := without_vale()
	same(c.history[-1].soldiers, [{"name": "Corin", "fate": "home"}, {"name": "Vale", "fate": "missing"}, {"name": "Marek", "fate": "home"}], "what to show")
	same([c.missing.name, c.missing.mission, "Vale" in Way.names(c), c.lost.size()], ["Vale", "halden", false, 0], "not in the team, and not on the roll of the lost")
	same(c.briefing().held, {"name": "Vale", "type": "rifleman", "where": "in the mill"}, "and the briefing tells where")
	same(Way.names(back(c)), Way.names(c), "it is saved")


func test_too_late_is_lost_as_ever() -> void:
	var c := Way.fresh()
	c.at = "halden"
	c.begin(THREE)
	for s in c.mission._enemies():
		s.strength = 0  # Nobody comes by.
	c.mission.win = {"kind": "break_out", "edge": "none", "count": 1}
	fell(c, "Vale")
	for i in 3:
		c.mission.end_turn()
	same(c.mission.soldiers[1].fate, "lost", "his two turns are over")
	c.mission.give_up()
	same([c.close().soldiers[1].fate, c.missing, c.lost.size()], ["lost", {}, 1], "gone for good")


func test_nobody_left_to_tell_of_him() -> void:
	var c := Way.fresh()
	c.at = "halden"
	c.begin(THREE)
	for name: String in THREE:
		fell(c, name)
	c.mission._check_end()
	same([c.mission.over, c.close().soldiers.map(func(d: Dictionary) -> String: return d.fate), c.missing], ["lost", ["lost", "lost", "lost"], {}], "when all are down, all are lost")


func test_one_at_a_time_and_once() -> void:
	var c := Way.fresh()
	c.at = "halden"
	c.begin(["Corin", "Harker", "Vale", "Marek"])
	fell(c, "Harker")
	c.mission.end_turn()
	fell(c, "Marek")
	fell(c, "Vale")
	c.mission.give_up()
	same(c.close().soldiers.map(func(d: Dictionary) -> String: return d.fate), ["home", "lost", "missing", "lost"], "the last who went down, the first of those in the order of the team")
	c.begin(["Corin", "Brandt", "Ansel"])
	find(c)
	Way.end(c, true)
	same(c.missing, {}, "he is back")
	same(leave(c, ["Corin", "Brandt", "Ansel"], ["Brandt"]).soldiers[1].fate, "lost", "a second time in one campaign lost is lost")


## Nothing of a mission changes as long as nobody is missing.
func test_a_mission_without_him_is_as_it_was() -> void:
	for id: String in Campaign.story.missions.map(func(d: Dictionary) -> String: return d.id):
		for i in Setup.sets(id):
			var with := Setup.read(id)
			var plain := with.duplicate(true)
			plain.erase("held")
			for one: Dictionary in plain.sets:
				one.erase("guard")
			same(JSON.stringify(Mission.from_data(Setup.fill(with, 3, {"set": i}), 3).to_dict()), JSON.stringify(Mission.from_data(Setup.fill(plain, 3, {"set": i}), 3).to_dict()), "%s, set %d" % [id, i])


func test_he_is_freed_and_gets_home() -> void:
	var c := without_vale()
	c.missing.skill = "climb"
	c.missing.missions = 3
	c.begin(["Corin", "Harker", "Marek"])
	c = back(c)
	var m := c.mission
	same(m.objective().stray, [{"name": "Vale", "type": "rifleman", "hex": m.level.at(9, 3), "facing": 0, "held": 1}], "he is held there")
	same([m.soldiers[-1].name, m.soldiers[-1].side, m.soldiers[-1].hex], ["Guard", Squad.THEIRS, m.level.at(11, 3) if m.setup.set == 0 else m.level.at(11, 4)], "with a guard of his own")
	var vale := find(c)
	same([vale.name, vale.strength, vale.skill, vale.fallen, vale.left("grenades")], ["Vale", 5, "climb", true, 0], "at half strength, with what he learnt, and nothing that runs out")
	yes(m.reach(vale.id).hexes.size() > 0 and vale.can("shoot"), "he can go at once, and shoot")
	c = back(c)
	var page := Way.end(c, true, {"Vale": "wounded"})
	same([page.found, page.joined, c.missing, c.lost.size()], [{"name": "Vale", "fate": "wounded"}, "", {}, 0], "home")
	same([c.team[-1].name, c.team[-1].skill, c.team[-1].missions, c.team[-1].is_wounded, c.scars("Vale")], ["Vale", "climb", 3, true, ["halden"]], "with his name, his skill and his history")
	back(c)


func test_down_again_he_is_lost() -> void:
	var c := without_vale()
	c.begin(["Corin", "Harker", "Marek"])
	find(c)
	fell(c, "Vale")
	c.mission.give_up()
	same([c.close().found, c.missing], [{"name": "Vale", "fate": "lost"}, {}], "the second time is the last")
	same(c.lost, [{"name": "Vale", "type": "rifleman", "mission": "sorrel"}] as Array[Dictionary], "and the roll says where")


func test_not_freed_is_lost_for_good() -> void:
	for won in 2:
		var c := without_vale()
		c.begin(["Corin", "Harker", "Marek"])
		same(Way.end(c, won == 1).found, {"name": "Vale", "fate": "held"}, "nobody came for him")
		same([c.missing, c.lost, Way.names(c).size()], [{}, [{"name": "Vale", "type": "rifleman", "mission": "sorrel"}] as Array[Dictionary], 5], "one chance, no more")


func test_he_waits_for_a_mission_with_a_place() -> void:
	var c := without_vale()
	c.node("sorrel").file = "millbrook"
	same(c.briefing().held, {}, "not here")
	c.begin(["Corin", "Harker", "Marek"])
	yes(not c.mission.objective().has("stray"), "so he isn't there")
	Way.end(c, false)
	same([c.missing.name, c.history[-1].found, c.at, c.briefing().held.name], ["Vale", {}, "orrin", "Vale"], "but in the next")


func test_every_road_has_a_place_for_him() -> void:
	for d: Dictionary in Campaign.story.missions:
		var held: Dictionary = Setup.read(d.id).get("held", {})
		same(not held.is_empty(), d.id not in ["millbrook", "orrin", "keldrow"], d.id)
		if held.is_empty():
			continue
		var level := Level.named(Setup.read(d.id).level)
		yes(held.where != "" and level.can_stand(level.at(held.hex[0], held.hex[1])), d.id + ": where he sits")
		for from: Dictionary in Setup.starts(d.id) + [{}]:
			var m := Mission.start(d.id, 1, {} if from.is_empty() else {"start": from.id})
			var nobody := PackedByteArray()
			nobody.resize(level.count)
			for s in m.soldiers.filter(func(one: Squad) -> bool: return one.side == Squad.OURS):
				var way := Reach.find(level, s.hex, s.type.sneak(), 0, nobody)
				yes(not Array(way.hexes).any(func(hex: int) -> bool: return level.can_touch(hex, level.at(held.hex[0], held.hex[1]))), d.id + ": nobody sneaks to him in one turn")
		for i in Setup.sets(d.id):
			var data := Setup.fill(Setup.read(d.id), 1, {"set": i})
			same(data.held, held, d.id + ": the same place in each set, or the briefing would tell which it is")
			var at := level.at(data.guard.hex[0], data.guard.hex[1])
			yes(level.can_stand(at) and at != level.at(held.hex[0], held.hex[1]) and level.distance(at, level.at(held.hex[0], held.hex[1])) <= 4, "%s: his guard is near him" % d.id)
			yes(data.enemies.all(func(e: Dictionary) -> bool: return e.hex != data.guard.hex and not e.get("route", []).any(func(stop: Array) -> bool: return stop.slice(0, 2) == data.guard.hex)), "%s: in nobody's way" % d.id)


func test_at_corvane_the_guard_watches_the_way_in_behind_him() -> void:
	for i in Setup.sets("corvane"):
		var m := Mission.start("corvane", 7, {"start": "south", "set": i}, {"name": "Ansel", "type": "engineer", "strength": 5})
		var route := Route.on(m, "turn 1\n  Corin move 32,24\nturn 2\n  Corin sneak 33,20\nturn 3")
		var guard: Squad = m.soldiers.filter(func(s: Squad) -> bool: return s.stays)[-1]
		yes(guard.group.mark != "" or m.soldiers[0].hex != m.level.at(33, 20), "set %d: he isn't free on turn 2 for nothing: %s" % [i, route.summary()])


func test_someone_green_can_come_for_him() -> void:
	var c := without_vale()
	same(c.call_in("rifleman"), "Tully", "his place is not kept")
	c.begin(["Corin", "Harker", "Marek"])
	find(c)
	Way.end(c, true)
	same([c.team.size(), Way.names(c).has("Vale"), c.can_call().size()], [7, true, 0], "and then there is one more")


func test_a_full_team() -> void:
	var c := without_vale()
	for name: String in ["Lena", "Ivo", "Edda"]:
		c.team.append(Soldier.make(name, "rifleman"))
	c.begin(["Corin", "Harker", "Marek"])
	find(c)
	Way.end(c, true)
	same([c.team.size(), Way.names(c).count("Vale")], [int(c.data.most), 1], "nine, with him")


func test_rest_while_he_is_missing() -> void:
	var c := without_vale()
	c.team[0].is_wounded = true
	yes(c.rest(true), "the others can rest")
	c.begin(["Corin", "Harker", "Marek"])
	same([c.mission.soldiers[0].strength, c.mission.objective().stray[0].name, find(c).strength], [8, "Vale", 5], "he doesn't")


func test_it_ends_while_he_is_missing() -> void:
	var c := Way.fresh()
	c.at = "halden"
	c.replacements = 0
	c.team = c.team.filter(func(s: Soldier) -> bool: return s.name in THREE)
	var page := leave(c, THREE, ["Vale"])
	same([page.over, page.soldiers[1].fate, c.missing], ["lost", "lost", {}], "two left: it ends, and he isn't counted")
	same([c.lost, c.history[-1].soldiers[1].fate], [[{"name": "Vale", "type": "rifleman", "mission": "halden"}] as Array[Dictionary], "lost"], "on the roll, where he stayed")
	c = Way.fresh()
	c.at = "brannock"
	c.begin(THREE)
	fell(c, "Vale")
	c.mission.over = "won"
	c.mission._finish()
	same([c.close().over, c.lost.size(), c.missing], ["won", 1, {}], "after the last mission nobody goes back for him")


func test_the_last_mission_again() -> void:
	var c := Way.fresh()
	c.at = "brannock"
	leave(c, THREE, ["Vale"])
	same([c.at, c.briefing().held.name], ["brannock", "Vale"], "played again, he is held there")
	c.begin(["Corin", "Harker", "Marek"])
	find(c)
	Way.end(c, false)
	yes("Vale" in Way.names(c) and c.at == "brannock", "freed, although it failed again")


func test_another_way_as_it_was_then() -> void:
	var c := without_vale()
	c.begin(["Corin", "Harker", "Marek"])
	find(c)
	Way.end(c, true)
	var before := c.to_dict()
	var which := c.history.size() - 1
	same([c.briefing(which).held.name, Way.names(c).count("Vale")], ["Vale", 1], "he was held there then")
	c.begin(["Corin", "Harker", "Marek"], "", which)
	same(c.mission.objective().stray[0].name, "Vale", "so he is again")
	fell(c, "Marek")
	c.mission.give_up()
	var page := c.close()
	same([page.found.fate, page.soldiers[2].fate], ["held", "lost"], "what came of it")
	var after := c.to_dict()
	after.replays = 0
	same(after, before, "and nothing has changed")


func test_older_saves() -> void:
	var c := Way.fresh()
	c.at = "halden"
	c.begin(THREE)
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	d.erase("missing")
	d.erase("taken")
	d.mission.erase("left")
	yes(Campaign.fits(d, c.data), "it fits")
	var old := Campaign.from_dict(d, c.data)
	yes(old.mission != null, "in the middle of a mission")
	fell(old, "Vale")
	old.mission.give_up()
	old = back(old)
	same([old.close().soldiers[1].fate, old.missing.name], ["missing", "Vale"], "and the new rule holds, also when it was closed before the last page")
