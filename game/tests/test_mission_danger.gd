extends TestSuite
## What a place means before anyone goes there (design, section 7): who you know of sees, hears, smells or can shoot at him there.


static func fresh(parts: Dictionary = {}, day: String = "") -> Mission:
	var data := {"name": "Test", "cols": 40, "rows": 14}
	data.merge(parts)
	var m := Mission.on(Level.from_data(data), 1)
	m.day = Day.named(day)
	return m


static func ours(m: Mission, c: int, r: int, type: String = "scout") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, "Corin")


static func guard(m: Mission, c: int, r: int, facing: int = 3, type: String = "enemy_rifleman") -> Squad:
	var s := m.add(Squad.THEIRS, type, m.level.at(c, r), facing)
	m.look_round()
	return s


## [who sees, who notices, who hears] on a hex in the row of the guard.
static func senses(m: Mission, c: int, soldier: int = -1) -> Array:
	var it := m.danger(m.level.at(c, 5), soldier)
	return [it.eyes.filter(func(eye: Dictionary) -> bool: return eye.sees == 1).size(), it.eyes.filter(func(eye: Dictionary) -> bool: return eye.sees == 0).size(), it.hears.size()]


func test_who_sees_notices_and_hears() -> void:
	var m := fresh()
	ours(m, 2, 12)
	guard(m, 20, 5)
	same(senses(m, 17), [1, 0, 1], "3 away: sees and hears")
	same(senses(m, 14), [0, 1, 0], "6 away: notices")
	same(senses(m, 11), [0, 0, 0], "9 away: nothing")
	same(senses(m, 23), [0, 0, 1], "behind his back he only hears")
	same(senses(m, 26), [0, 0, 0], "and further on not even that")


func test_it_says_the_same_as_the_red_and_a_preview() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[2000, 0], [2000, 700]]}, {"kind": "hedge", "points": [[1500, 700], [1500, 1900]]}]})
	var s := ours(m, 11, 7)
	var him := guard(m, 17, 5)
	guard(m, 14, 11, 4, "enemy_gunner")
	var walks := 0
	for hex in m.level.count:
		var it := m.danger(hex, s.id)
		if it.problem != "" or hex == s.hex:
			continue
		if it.eyes.any(func(eye: Dictionary) -> bool: return eye.id == him.id):
			yes(hex in m.red(him.id).dark or hex in m.red(him.id).light, "red on hex %d" % hex)
		var plan := m.preview(s.id, "move", hex)
		if plan.problem == "" and plan.pace == "walk":
			walks += 1
			same(it.eyes, plan.eyes.filter(func(eye: Dictionary) -> bool: return eye.at == hex).map(func(eye: Dictionary) -> Dictionary: return {"id": eye.id, "sees": eye.sees}), "eyes on hex %d" % hex)
			same([Array(it.hears), Array(it.smelled_by)], [plan.hears, Array(plan.smelled_by)], "ears on hex %d" % hex)
			same(it.threats, plan.threats.map(func(one: Dictionary) -> Dictionary:
				var bare := one.duplicate()
				bare.erase("knows")
				return bare), "shots at hex %d" % hex)
	yes(walks > 10, "asked of %d hexes" % walks)


func test_who_can_shoot_there() -> void:
	var m := fresh()
	var s := ours(m, 0, 13)
	var him := guard(m, 20, 5)
	same(m.preview(s.id, "move", m.level.at(14, 5)).problem, "Too far", "he can't get there")
	var one: Dictionary = m.danger(m.level.at(14, 5), s.id).threats[0]
	same([one.id, one.chance], [him.id, Plans.shot(m, him, him.hex, s, m.level.at(14, 5), false, false).chance], "but it can be asked")
	same(m.danger(m.level.at(20 - him.type.reach - 1, 5)).threats, [], "out of range")


func test_it_tells_nothing_about_who_you_dont_know() -> void:
	var house := {"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}]}
	var m := fresh({"houses": [house]})
	ours(m, 2, 5)
	var empty := range(m.level.count).map(func(hex: int) -> Dictionary: return m.danger(hex))
	var him := guard(m, 12, 5)
	yes(not him.spotted, "in the house")
	same(range(m.level.count).map(func(hex: int) -> Dictionary: return m.danger(hex)), empty, "no hex is different, also not his own")


func test_night_fog_and_rain() -> void:
	var m := fresh({"time": "night", "things": [{"kind": "lamp", "x": 1040, "y": 775}]})
	ours(m, 2, 12)
	guard(m, 12, 5)
	same([senses(m, 10), senses(m, 9), senses(m, 8)], [[1, 0, 1], [0, 1, 1], [1, 0, 1]], "by night: near, in the dark, and under the lamp")
	m = fresh({}, "fog")
	ours(m, 20, 11)
	guard(m, 20, 5)
	same([senses(m, 14), senses(m, 13)], [[0, 1, 0], [0, 0, 0]], "in the fog no further than 6")
	same(m.danger(m.level.at(13, 5)).threats, [], "and nobody shoots further")
	m = fresh({}, "rain")
	ours(m, 2, 12)
	guard(m, 20, 5)
	same(senses(m, 17), [1, 0, 0], "in the rain nobody hears who walks")


func test_cover_and_smoke() -> void:
	var m := fresh({"lines": [{"kind": "hedge", "points": [[2960, 700], [2960, 850]]}]})
	ours(m, 2, 12)
	guard(m, 20, 5)
	same([senses(m, 17), senses(m, 14)], [[0, 1, 1], [0, 1, 0]], "behind the hedge he is only noticed")
	Smoke.put(m, m.level.at(17, 5))
	same([senses(m, 17), senses(m, 14)], [[0, 0, 1], [0, 0, 0]], "in smoke and behind it not at all")
	same(m.danger(m.level.at(14, 5)).threats, [], "nor shot at")


func test_a_dog_smells_him() -> void:
	var m := fresh()
	ours(m, 2, 12)
	var him := guard(m, 20, 5, 0, "enemy_handler")
	same(Array(m.danger(m.level.at(17, 5)).smelled_by), [him.id], "within 3 hexes, behind its back")
	same(Array(m.danger(m.level.at(16, 5)).smelled_by), [], "and no further")


func test_it_is_about_who_is_chosen() -> void:
	var m := fresh()
	var s := ours(m, 2, 12)
	guard(m, 20, 5)
	s.coat = true
	same([senses(m, 14, s.id), senses(m, 14)], [[0, 0, 0], [0, 1, 0]], "in their coat he is one of them from afar, another isn't")
	same([m.danger(m.level.at(14, 5), s.id).id, m.danger(m.level.at(14, 5)).id, m.danger(s.hex).id], [s.id, -1, s.id], "it says about whom, also when he is there and nobody is chosen")


func test_where_he_is_he_is_as_he_is_now() -> void:
	var m := fresh({"lines": [{"kind": "hedge", "points": [[2960, 700], [2960, 850]]}]})
	var s := ours(m, 17, 5)
	guard(m, 20, 5)
	same(senses(m, 17, s.id), [0, 0, 0], "still behind the hedge, as is_hidden says")
	yes(m.is_hidden(s.id), "hidden")
	s.pace = "walk"
	same(senses(m, 17, s.id), [0, 1, 0], "after a walk he is noticed")
	yes(not m.is_hidden(s.id), "not hidden")


func test_places_where_nobody_can_be() -> void:
	var m := fresh({"houses": [{"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417}]})
	ours(m, 2, 5)
	var him := guard(m, 8, 5)
	var solid := range(m.level.count).filter(func(hex: int) -> bool: return not m.level.can_stand(hex))
	for hex: int in solid + [-1, m.level.count]:
		same([m.danger(hex).problem, m.danger(hex).threats], ["No place", []], "hex %d" % hex)
	var it := m.danger(him.hex)
	same([it.problem, it.by, it.eyes], ["Taken", him.id, []], "an enemy stands there")


func test_everyone_knows_everyone() -> void:
	var m := fresh()
	ours(m, 2, 5)
	guard(m, 20, 5)
	m.is_open = true
	same(senses(m, 17), [0, 0, 0], "nobody has to notice him")
	same(m.danger(m.level.at(17, 5)).threats.size(), 1, "only shoot")


func test_who_is_out_cold_does_nothing() -> void:
	var m := fresh()
	ours(m, 2, 5)
	guard(m, 20, 5).cold = 3
	same([senses(m, 17), m.danger(m.level.at(17, 5)).threats], [[0, 0, 0], []], "he sleeps")


func test_it_changes_nothing_and_draws_no_number() -> void:
	var m := Mission.start("bridge_guard", 3)
	var before := JSON.stringify(m.to_dict())
	for hex in m.level.count:
		m.danger(hex)
		m.danger(hex, 0)
	same(JSON.stringify(m.to_dict()), before, "the mission is as it was")
	same(m.kept(m.danger.bind(5, 0)), m.danger(5, 0), "and a kept answer is the same")
