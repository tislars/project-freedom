extends TestSuite
## Light on a night mission (design, section 7).


## A guard at (12,5) who looks west, and a lamp at (6,5) when it is asked for.
static func night(parts: Dictionary = {}, time: String = "night") -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 14, "time": time}
	data.merge(parts)
	var m := Mission.on(Level.from_data(data), 1)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 5), 3)
	return m


static func lamp(c: int, r: int) -> Dictionary:
	return {"things": [{"kind": "lamp", "x": 80 + 160 * c + 80 * (r % 2), "y": 80 + 139 * r}]}


static func eyes(m: Mission) -> Array:
	return range(1, 10).map(func(far: int) -> int: return Senses.perceives(m, m.soldiers[0], m.level.at(12 - far, 5), false, false))


func test_in_the_dark_they_see_half_as_far() -> void:
	same(eyes(night()), [2, 2, 1, 1, 0, 0, 0, 0, 0], "1-2 and 3-4")
	same(eyes(night({}, "day")), [2, 2, 2, 2, 1, 1, 1, 1, 0], "by day 1-4 and 5-8")
	var m := night()
	m.soldiers[0].group.mark = "!"
	same(eyes(m), [2, 2, 2, 2, 0, 0, 0, 0, 0], "and who knows sees you as far as he noticed you")


func test_in_the_light_you_are_seen_as_by_day() -> void:
	var m := night(lamp(5, 5))
	same(eyes(m), [2, 2, 1, 2, 1, 1, 1, 1, 0], "from the lamp to 3 hexes away")
	same([m.level.is_dark(m.level.at(8, 5)), m.level.is_dark(m.level.at(9, 5))], [false, true], "it shines 5.2 metres")
	same(m.level.lit.size(), 37, "a circle of 3 hexes")
	same(night(lamp(5, 5), "day").level.lit.size(), 0, "by day there is no light to stand in")


func test_red_shows_it() -> void:
	var m := night(lamp(5, 5))
	m.add(Squad.OURS, "scout", m.level.at(20, 5))
	m.look_round()
	var red := m.red(0)
	for hex in m.level.count:
		var what := Senses.perceives(m, m.soldiers[0], hex, false, false) if hex != m.soldiers[0].hex else 0
		same([hex in red.dark, hex in red.light], [what == Senses.SEEN, what == Senses.NOTICED], "hex %d" % hex)


func test_light_stops_at_walls_until_they_break() -> void:
	var more := lamp(5, 5)
	more.lines = [{"kind": "wall", "points": [[1160, 0], [1160, 1967]]}]
	var m := night(more)
	var level := m.level
	same([level.is_dark(level.at(6, 5)), level.is_dark(level.at(7, 5))], [false, true], "dark behind the wall")
	var broken := level.changed({"kind": "blast", "x": 1160, "y": 775})
	same([broken.is_dark(level.at(7, 5)), level.is_dark(level.at(7, 5))], [false, true], "light falls through the hole, and the level itself is as it was")
	more.lines[0].kind = "hedge"
	yes(not night(more).level.is_dark(level.at(7, 5)), "a hedge is too low for that")


func test_a_lit_window() -> void:
	for lit in 2:
		var house := {"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}], "windows": [{"side": "w", "at": 208, "lit": lit == 1}]}
		var level := night({"houses": [house]}).level
		same([level.is_dark(level.at(11, 5)), level.is_dark(level.at(9, 5)), level.is_dark(level.at(8, 5))], [lit == 0, lit == 0, lit == 0], "inside, and before the window, lit %d" % lit)
		yes(level.is_dark(level.at(7, 5)) and level.is_dark(level.at(10, 2)) and level.is_dark(level.at(15, 5)), "not further, and not on the other sides")


func test_a_shot_and_a_noise_are_the_same_in_the_dark() -> void:
	var plans: Array = []
	for time: String in ["day", "night"]:
		var m := night({}, time)
		var s := m.add(Squad.OURS, "rifleman", m.level.at(3, 5))
		m.look_round()
		s.exposed = true
		plans.append([m.preview(s.id, "shoot", 0).chance, Senses.hears(m, m.soldiers[0], 2, m.level.at(3, 5)), m.soldiers[0].spotted])
	same(plans[0], plans[1], "light only counts for being seen")


func test_a_body_in_the_dark_is_found_from_near() -> void:
	for time: String in ["day", "night"]:
		var m := night({}, time)
		m.alarm = Alarm.new()
		m.add(Squad.OURS, "scout", m.level.at(23, 13))
		m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(6, 5)).strength = 0
		Notice.sense(m, m.soldiers[0])
		same(m.soldiers[0].group.mark, "?" if time == "day" else "", time)
