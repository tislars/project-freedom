extends TestSuite
## What an enemy lets slip to who observes him from near by (design, section 7).


## Corin at (5,5), and at (14,5) one who may know of Sleeper, who is in a house at (24,5) where nobody sees him.
static func fresh(slips: String = "Sleeper", parts: Dictionary = {}) -> Mission:
	var sleeper := {"name": "Sleeper", "type": "enemy_gunner", "hex": [24, 5], "facing": 1}
	sleeper.merge(parts, true)
	return Mission.from_data({"name": "Test", "alarm": {}, "soldiers": [{"name": "Corin", "type": "scout", "hex": [5, 5], "facing": 0}],
			"enemies": [{"name": "Talker", "type": "enemy_rifleman", "hex": [14, 5], "facing": 0, "slips": slips}, sleeper, {"name": "Other", "type": "enemy_rifleman", "hex": [24, 12], "facing": 1}]}, 1,
			Level.from_data({"name": "Test", "cols": 32, "rows": 14, "houses": [{"id": "house", "x": 3560, "y": 567, "w": 960, "d": 417, "doors": [{"side": "e", "at": 208}]}]}))


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


func test_only_who_is_near_hears_it() -> void:
	var m := fresh()
	same([m.knows_something(1), m.knows_something(2), m.knows_something(3)], [true, false, false], "you see that he knows something")
	same(m.preview(0, "observe", 1).hears_it, 0, "too far to hear it")
	same(kinds(m.act(0, "observe", 1)), ["observe"], "then you learn his own orders")
	same([m.orders(1).is_empty(), m.knows_something(1), m.told()], [false, true, [] as Array[Dictionary]], "and he still knows something")
	m.soldiers[0].start_turn()
	same(m.preview(0, "observe", 1).problem, "Too far", "again only from nearer")
	m.soldiers[0].hex = m.level.at(8, 5)
	same([m.preview(0, "observe", 1).problem, m.preview(0, "observe", 1).hears_it], ["", 1], "6 hexes")
	var events := m.act(0, "observe", 1)
	same(kinds(events), ["observe", "slipped"], "now he hears it")
	same([events[1].id, events[1].about, events[1].hexes], [1, [2], PackedInt32Array([m.level.at(24, 5)])], "about whom, and where")
	same([m.knows_something(1), m.told()], [false, [{"id": 2, "hex": m.level.at(24, 5), "inside": 0}] as Array[Dictionary]], "he is in the house")
	same([m.remembered().map(func(one: Dictionary) -> int: return one.id), m.orders(2).is_empty(), m.orders(3).is_empty()], [[2], false, true], "shown as one you saw before, with his orders")
	yes(m.known(Squad.OURS).all(func(s: Squad) -> bool: return s.id != 2), "but you don't see him, and can't shoot at him")
	m.soldiers[0].start_turn()
	same(m.preview(0, "observe", 1).problem, "Known already", "that was all")
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same([JSON.stringify(back.to_dict()), back.told()], [JSON.stringify(m.to_dict()), m.told()], "the same after JSON")


## Nothing you can ask differs before you hear it, but for the sign itself. Also not who he knows about.
func test_nothing_leaks_before() -> void:
	var seen: Array[String] = []
	for slips: String in ["", "Sleeper", "Other"]:
		var m := fresh(slips)
		var all := []
		for t in 3:
			all.append([m.lamp(), m.ghosts(), m.remembered(), m.told(), m.orders(1), m.orders(2), m.orders(3), m.red(1), m.actions(0), m.risks(0), m.ahead(), m.known(Squad.OURS).map(func(s: Squad) -> int: return s.id)])
			for hex in m.level.count:
				all.append(m.preview(0, "move", hex))
			for id in [1, 2, 3]:
				for action: String in ["shoot", "observe", "takedown"]:
					var plan := m.preview(0, action, id)
					plan.erase("hears_it")
					all.append(plan)
			all.append(m.end_turn())
		seen.append(JSON.stringify(all))
	same([seen[1] == seen[0], seen[2] == seen[0]], [true, true], "the same as when he knows nothing")


func test_once_you_see_him_it_is_no_hearsay() -> void:
	var m := fresh()
	m.soldiers[0].hex = m.level.at(9, 5)
	m.act(0, "observe", 1)
	m.soldiers[0].hex = m.level.at(30, 5)
	m.look_round()
	same([m.soldiers[2].spotted, m.told()], [true, [] as Array[Dictionary]], "Corin sees him now")


func test_the_reserve_only_until_it_goes_looking() -> void:
	var m := fresh("Sleeper", {"role": "reserve"})
	m.soldiers[0].hex = m.level.at(9, 5)
	m.act(0, "observe", 1)
	same(m.told().size(), 1, "where they wait")
	m.alarm.state = Alarm.SUSPICIOUS
	same(m.told().size(), 0, "not there any more")


## Who is gone can't be anywhere.
func test_nothing_new() -> void:
	var m := fresh()
	m.soldiers[2].strength = 0
	m.soldiers[0].hex = m.level.at(9, 5)
	var events := m.act(0, "observe", 1)
	same([kinds(events), events[1].about, m.told().size()], [["observe", "slipped"], [], 0], "he knows of nobody who still stands")


## In each set of a mission that has them: one or two men, who know of somebody else, and nobody hears it in his first turn.
func test_who_talks_in_the_missions() -> void:
	var count := 0
	for d: Dictionary in Campaign.story.missions:
		var data := Setup.read(d.id)
		var talks: Array = data.get("sets", []).map(func(one: Dictionary) -> Array: return one.enemies.filter(func(e: Dictionary) -> bool: return e.has("slips")))
		if talks.all(func(list: Array) -> bool: return list.is_empty()):
			continue
		count += 1
		yes(not data.win.has("among"), d.id + ": one runner is enough")
		var names := {}
		for list: Array in talks:
			names[list[0].name] = true
		yes(names.size() == talks.size(), d.id + ": somebody else in each set")
		for i in talks.size():
			same(talks[i].size(), 1, "%s, set %d: one man" % [d.id, i])
			var news := false
			for start: Dictionary in Setup.starts(d.id):
				var m := Mission.start(d.id, 1, {"set": i, "start": start.id})
				var where := "%s, set %d, %s: " % [d.id, i, start.id]
				var man: Squad = m.soldiers.filter(func(s: Squad) -> bool: return s.group != null and s.group.slips != "")[0]
				var about := m.soldiers.filter(func(s: Squad) -> bool: return s.name == man.group.slips and s.group != man.group)
				yes(not about.is_empty(), where + "he knows of someone who is there")
				news = news or about.any(func(s: Squad) -> bool: return not s.spotted)
				var scout: Squad = m.soldiers.filter(func(s: Squad) -> bool: return s.can("observe"))[0]
				var way := m.reach(scout.id)
				yes(not Array(way.hexes).any(func(hex: int) -> bool: return way.pace(hex) == "sneak" and Talk.is_near(m, man, hex) and m.sees(hex, man.hex, false)), where + "he can't sneak near enough in one turn")
			yes(news, "%s, set %d: from somewhere you don't see at the start whom he knows of" % [d.id, i])
	yes(count >= 4 and count <= 6, "in about half of the missions: %d" % count)
