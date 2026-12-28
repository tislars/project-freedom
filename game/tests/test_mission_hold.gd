extends TestSuite
## One stays behind so that the others get home at once (design, section 8), and what the campaign makes of him (section 9).

const Way := preload("res://tests/test_campaign.gd")
const Missing := preload("res://tests/test_campaign_missing.gd")
const THREE := ["Corin", "Vale", "Marek"]


## A field with the job done, in the alarm, with one enemy they know of.
static func field(win: Dictionary = {"kind": "blow_up", "place": "spot"}, more: Dictionary = {}) -> Mission:
	var level := Level.from_data({"name": "Test", "cols": 30, "rows": 12, "places": [{"id": "spot", "hexes": [[20, 5]]}], "edges": [{"id": "west", "hexes": [[0, 4], [0, 5], [0, 6]]}]})
	var m := Mission.from_data({"name": "The field", "win": win, "alarm": {},
			"soldiers": [{"name": "Corin", "type": "scout", "hex": [5, 5], "facing": 3}, {"name": "Marek", "type": "engineer", "hex": [5, 6], "facing": 0}, {"name": "Vale", "type": "rifleman", "hex": [5, 7], "facing": 0}],
			"enemies": [{"name": "Near", "type": "enemy_rifleman", "hex": [12, 5], "facing": 3}, {"name": "Far", "type": "enemy_rifleman", "hex": [28, 11], "facing": 0}]}.merged(more), 5, level)
	done(m)
	return m


static func done(m: Mission) -> void:
	m.job.state = "done"
	m.alarm.state = Alarm.ALARM
	m.alarm.heard = m.turn


static func has(m: Mission, id: int) -> bool:
	return m.actions(id).any(func(one: Dictionary) -> bool: return one.action == "hold")


static func fates(m: Mission) -> Array:
	return m.fates().map(func(one: Dictionary) -> String: return one.fate)


static func hold(m: Mission, id: int) -> Array[Dictionary]:
	return m.act(id, "hold", m.soldiers[id].hex)


func test_the_others_get_home_at_once() -> void:
	var m := field()
	var shown := m.preview(0, "hold", m.soldiers[0].hex)
	same([shown.problem, shown.homes, shown.noise], ["", PackedInt32Array([1, 2]), []], "the preview names who gets home")
	var events := hold(m, 0)
	same(events.map(func(e: Dictionary) -> String: return e.kind), ["hold", "home", "home", "end"], "what is told, and nobody fell")
	same([events[0].id, events[0].facing, events[1].how], [0, 0, "held"], "he turns to the nearest they know of")
	same([m.over, fates(m), m.left, m.holder], ["won", ["lost", "home", "home"], PackedInt32Array([0]), 0], "won, and he is the one who was left")
	same(hold(m, 1), [], "and that was it")


func test_also_who_is_down() -> void:
	for how_many in [1, 2]:
		var m := field()
		for id in range(1, 1 + how_many):
			m._hurt(m.soldiers[id], 20)
		yes(has(m, 0) and not has(m, 1), "who stands can, who is down can't")
		hold(m, 0)
		same([m.over, fates(m), m.left], ["won", ["lost", "wounded", "wounded" if how_many == 2 else "home"], PackedInt32Array([0])], "%d down: home, wounded, also when he was the last on his feet" % how_many)


func test_only_when_there_is_a_reason() -> void:
	var m := field()
	yes(has(m, 0), "in the alarm, with the job done")
	m.soldiers[0].pinned = Squad.PINNED
	yes(has(m, 0), "also when he is pinned")
	m.soldiers[0].acted = true
	yes(not has(m, 0) and hold(m, 0).is_empty(), "not when he has acted")
	for change: Callable in [func(it: Mission) -> void: it.job.state = "", func(it: Mission) -> void: it.job.state = "failed", func(it: Mission) -> void: it.alarm.state = Alarm.SUSPICIOUS,
			func(it: Mission) -> void: it.alarm = null, func(it: Mission) -> void: it.win.get_out = false]:
		m = field()
		change.call(m)
		yes(not has(m, 0) and m.preview(0, "hold", m.soldiers[0].hex).problem != "" and hold(m, 0).is_empty(), "not before the job, without an alarm, or when nobody has to get out")
	m = field()
	Job.leave(m, m.soldiers[1], "edge")
	m._lose(m.soldiers[2])
	yes(not has(m, 0), "not alone: there is nobody to do it for")
	yes(m.actions(3).is_empty() or not has(m, 3), "and never one of theirs")


func test_after_a_break_out() -> void:
	var m := field({"kind": "break_out", "edge": "west", "count": 1})
	m.job.state = ""
	yes(not has(m, 0), "not while they still have to break out")
	m.job.state = "done"
	Job.leave(m, m.soldiers[2], "edge")
	hold(m, 0)
	same([m.over, fates(m)], ["won", ["lost", "home", "home"]], "but for who is left once enough are out")


func test_who_was_freed_must_get_home() -> void:
	var m := field({"kind": "free", "place": "spot", "soldiers": [{"name": "Tess", "type": "gunner", "hex": [6, 5], "facing": 0}, {"name": "Merrick", "type": "rifleman", "hex": [6, 6], "facing": 0}]})
	m.job._free(m)
	var tess: int = m.job.freed[0]
	var merrick: int = m.job.freed[1]
	yes(has(m, tess) and has(m, 0), "with two of them, one can")
	m._lose(m.soldiers[merrick])
	yes(not has(m, tess) and has(m, 0), "the last one can't, or it was for nothing")
	hold(m, 0)
	same(m.over, "won", "another can")


func test_what_was_found() -> void:
	for id in 2:
		var m := field()
		m.find = {"kind": "chest", "hex": [5, 5], "where": "", "by": 0}
		hold(m, id)
		same(m.loose_end().state, "lost" if id == 0 else "home", "what he carries is lost, what the others carry isn't")


func test_saved_before_and_after() -> void:
	var m := field()
	var level := m.level
	var before: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	var old := before.duplicate(true)
	old.erase("holder")
	hold(m, 0)
	for d: Dictionary in [before, old, JSON.parse_string(JSON.stringify(m.to_dict()))]:
		var it := Mission.from_dict(d, level)
		if it.over == "":
			hold(it, 0)
		same(JSON.stringify(it.to_dict()), JSON.stringify(m.to_dict()), "the same, also from an older save")


# In the campaign.


## A campaign in a mission of which the job is done, in the alarm. He who holds is `name`.
static func begun(id: String, who: Array = THREE) -> Campaign:
	var c := Way.fresh()
	c.at = id
	c.begin(who)
	ready(c)
	return c


static func ready(c: Campaign) -> void:
	c.mission.win.get_out = true
	done(c.mission)


static func number(c: Campaign, name: String) -> int:
	return c.mission.soldiers.filter(func(s: Squad) -> bool: return s.name == name)[0].id


## What was foretold for him, and the page after it.
func play(c: Campaign, name: String) -> Array:
	var before := JSON.stringify(c.to_dict())
	var said := c.if_he_holds(number(c, name))
	same(JSON.stringify(c.to_dict()), before, "asking changes nothing")
	hold(c.mission, number(c, name))
	c = Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)  # Killed before the last page.
	return [said, c.close(), c]


func test_he_is_missing() -> void:
	var c := begun("halden")
	Missing.fell(c, "Vale")
	var it := play(c, "Corin")
	var page: Dictionary = it[1]
	c = it[2]
	same([it[0], page.won, page.stayed, page.soldiers], ["missing", true, "Corin", [{"name": "Corin", "fate": "missing"}, {"name": "Vale", "fate": "wounded"}, {"name": "Marek", "fate": "home"}]], "as it was foretold")
	same([c.missing.name, c.missing.stayed, c.missing.missions, c.taken, c.lost.size()], ["Corin", 1, 0, 1, 0], "he came home from no mission")
	same(c.team.filter(func(s: Soldier) -> bool: return s.name in THREE).map(func(s: Soldier) -> Array: return [s.name, s.missions, s.is_wounded]), [["Vale", 1, true], ["Marek", 1, false]], "the others did")
	same([c.diary()[0].marks.filter(func(d: Dictionary) -> bool: return d.what == "missing").map(func(d: Dictionary) -> String: return d.name), c.scars("Corin")], [["Corin"], ["halden"]], "a mark where he stood")
	yes(c.diary()[0].text.size() <= 4 and "Corin" in c.diary()[0].text[0], "and the diary begins with him: %s" % [c.diary()[0].text])
	c.begin(["Harker", "Vale", "Marek"])
	var corin := Missing.find(c)
	same([corin.name, corin.strength, corin.fallen], ["Corin", 4, true], "in the next mission he is freed, at half strength")
	same([Way.end(c, true, {"Corin": "wounded"}).found, "Corin" in Way.names(c)], [{"name": "Corin", "fate": "wounded"}, true], "and gets home")


func test_only_once_in_a_campaign() -> void:
	var c := begun("halden")
	c.taken = 1
	var it := play(c, "Corin")
	same([it[0], it[1].stayed, it[1].soldiers[0].fate, it[2].missing, it[2].lost], ["lost", "Corin", "lost", {}, [{"name": "Corin", "type": "scout", "mission": "halden"}] as Array[Dictionary]], "the second is lost for good")
	yes("Corin" in it[2].diary()[0].text[0] and it[2].diary()[0].marks[-1].what == "lost", "the diary says so: %s" % [it[2].diary()[0].text])


func test_nobody_comes_for_him_any_more() -> void:
	var it := play(begun("brannock"), "Corin")
	same([it[0], it[1].over, it[1].soldiers[0].fate, it[2].lost.size()], ["lost", "won", "lost", 1], "in the last mission")
	var c := begun("halden")
	c.replacements = 0
	c.team = c.team.filter(func(s: Soldier) -> bool: return s.name in THREE)
	it = play(c, "Corin")
	same([it[0], it[1].over, it[1].soldiers[0].fate], ["lost", "lost", "lost"], "and when too few are left to go on")
	c = Way.fresh()
	for d: Dictionary in c.data.missions:
		if d.id != "halden":
			d.file = "millbrook"  # That one has no place for him.
	c.at = "halden"
	c.begin(THREE)
	ready(c)
	it = play(c, "Corin")
	same([it[0], it[1].soldiers[0].fate, it[2].missing], ["lost", "lost", {}], "and when no road goes where they could hold him")


func test_who_was_freed_in_it() -> void:
	var c := Missing.without_vale()
	c.begin(["Corin", "Harker", "Marek"])
	Missing.find(c)
	ready(c)
	var it := play(c, "Vale")
	same([it[0], it[1].found.fate, it[1].stayed, it[2].missing, it[2].lost.size()], ["lost", "lost", "Vale", {}, 1], "who was missing before is lost")


func test_another_way_changes_nothing() -> void:
	var c := begun("halden")
	Way.end(c, true)
	c.begin(THREE, "", 0)
	ready(c)
	var before := [c.team.size(), c.lost.size(), c.taken]
	var it := play(c, "Corin")
	same([it[0], it[1].again, it[1].stayed, [it[2].team.size(), it[2].lost.size(), it[2].taken], it[2].missing], ["", true, "Corin", before, {}], "played another way nothing carries over")


func test_when_he_cant_there_is_nothing_to_say() -> void:
	var c := begun("halden")
	c.mission.alarm.state = Alarm.QUIET
	same(c.if_he_holds(0), "", "no alarm")


func test_the_sixth_place_in_the_bar() -> void:
	for type: String in ["scout", "rifleman", "gunner", "engineer"]:
		var m := field({"kind": "blow_up", "place": "spot"}, {"soldiers": [{"name": "Corin", "type": type, "skill": Skills.of_type(type)[0].id, "hex": [5, 5], "facing": 3}, {"name": "Vale", "type": "rifleman", "hex": [5, 6], "facing": 0}]})
		m._hurt(m.soldiers[1], 20)
		m.soldiers[2].hex = m.level.at(6, 5)  # Next to him, so he could knock him out if he were unseen.
		var bar := MissionBar.new()
		for on_edge in 2:
			if on_edge == 1:
				m.soldiers[0].hex = m.level.at(0, 5)
			var list: Array[Dictionary] = []
			for one in m.actions(0):
				list.append({"action": one.action, "heading": one.name, "below": "", "pale": one.problem != ""})
			bar.show_actions(list)
			yes(bar.actions.size() <= 6, "%s: six at most" % type)
			same([bar._names[5], bar._names[2]], ["leave" if on_edge == 1 else "hold", Skills.of_type(type)[0].id if "rescue" in bar.on_map else "rescue"], "%s, edge %d: his place" % [type, on_edge])
			same("hold" in bar.on_map, on_edge == 1, "%s: on the map beside Leave" % type)
		bar.free()
