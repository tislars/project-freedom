extends TestSuite
## What a preview can't promise, but does tell (design, section 5): enemies you lost sight of, and rounds that come by.


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 30, "rows": 14}
	data.merge(parts)
	return Mission.on(Level.from_data(data), 1)


static func ours(m: Mission, c: int, r: int, called: String = "Corin") -> Squad:
	return m.add(Squad.OURS, "scout", m.level.at(c, r), 0, called)


static func guard(m: Mission, c: int, r: int, facing: int = 0) -> Squad:
	var s := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(c, r), facing)
	m.look_round()
	return s


func test_a_round_that_comes_by_is_told() -> void:
	var m := fresh()
	var s := ours(m, 8, 5)
	var him := guard(m, 12, 5)
	him.route = [Vector2i(m.level.at(12, 5), 0), Vector2i(m.level.at(12, 8), 3)] as Array[Vector2i]
	same(m.is_hidden(s.id), true, "hidden, for now")
	same(Array(m.risks(s.id).later), [him.id], "but his next look finds him")
	var plan := m.preview(s.id, "move", m.level.at(7, 5))
	same([plan.hidden, Array(m.risks(s.id, plan).later)], [1, [him.id]], "and a hex further on as well")


func test_a_guard_who_stays_put_is_no_risk() -> void:
	var m := fresh()
	var s := ours(m, 8, 5)
	guard(m, 12, 5)
	same(m.risks(s.id), {"lost": PackedInt32Array(), "near": PackedInt32Array(), "later": PackedInt32Array(), "smells": PackedInt32Array(), "trail": PackedInt32Array(), "tracked": PackedInt32Array()}, "he looks the other way and stays")


func test_one_you_lost_is_told() -> void:
	var m := fresh({"houses": [{"id": "house", "x": 1640, "y": 200, "w": 640, "d": 700}]})
	var s := ours(m, 6, 5)
	var him := guard(m, 24, 5, 3)
	him.last_hex = m.level.at(9, 9)
	him.last_facing = 3
	yes(not him.spotted, "out of view")
	var plan := m.preview(s.id, "move", m.level.at(6, 8))
	same(plan.hidden, 1, "nobody he knows of sees that")
	same(Array(m.risks(s.id, plan).lost), [him.id], "but someone was looking there")
	same(Array(m.risks(s.id).lost), [], "not while he keeps still")


## He looked the other way when you saw him last. But he may have turned, so next to him is no safe place.
func test_the_place_where_you_lost_one_is_told() -> void:
	var m := fresh({"houses": [{"id": "house", "x": 1640, "y": 200, "w": 640, "d": 700}]})
	var s := ours(m, 6, 5)
	var him := guard(m, 24, 5, 3)
	him.last_hex = m.level.at(9, 9)
	him.last_facing = 0
	for row: int in [8, 3]:  # 4 hexes away, and far.
		var plan := m.preview(s.id, "move", m.level.at(6, row))
		var close := m.level.distance(him.last_hex, m.level.at(6, row)) <= 4
		same(close, row == 8, "the places are as meant")
		same([plan.hidden, Array(m.risks(s.id, plan).lost), Array(m.risks(s.id, plan).near)], [1, [], [him.id] if close else []], "row %d" % row)
		same("One you lost sight of was close by" in MissionWords.place(m, s, plan), close, MissionWords.place(m, s, plan))
	same(Array(m.risks(s.id).near), [], "not while he keeps still")


func test_goes_round_what_they_see() -> void:
	var m := fresh()
	var s := ours(m, 8, 5)
	guard(m, 17, 8, 3)
	var to := m.level.at(9, 10)
	var straight := m.reach(s.id).path(to)
	var plan := m.preview(s.id, "move", to)
	yes(not Plans._eyes(m, s, straight, plan.pace).is_empty(), "straight on he would be noticed")
	same([plan.eyes, plan.hidden, plan.pace], [[], 1, m.reach(s.id).pace(to)], "so he goes round, as fast")
	same([plan.path[0], plan.path[-1]], [s.hex, to], "to the same place")
	m.move(s.id, to)
	same(m.is_hidden(s.id), true, "and does as he said")


## Who is seen already can still walk into the sight of one you lost, and nobody else warns him.
func test_one_you_lost_is_told_to_who_is_exposed() -> void:
	var m := fresh({"houses": [{"id": "house", "x": 1640, "y": 200, "w": 640, "d": 700}]})
	var s := ours(m, 6, 5)
	var him := guard(m, 24, 5, 3)
	him.last_hex = m.level.at(9, 9)
	him.last_facing = 3
	s.exposed = true
	var plan := m.preview(s.id, "move", m.level.at(6, 8))
	same(Array(m.risks(s.id, plan).lost), [him.id], "someone was looking there")
	yes("you lost sight of was looking there" in MissionWords.place(m, s, plan), "and the line says so: " + MissionWords.place(m, s, plan))
	plan.threats = [{"id": him.id, "knows": 1}]
	yes("One can shoot at him, and one you lost sight of was looking there" in MissionWords.place(m, s, plan), "also when another can shoot: " + MissionWords.place(m, s, plan))
	same(m.risks(s.id), {"lost": PackedInt32Array(), "near": PackedInt32Array(), "later": PackedInt32Array(), "smells": PackedInt32Array(), "trail": PackedInt32Array(), "tracked": PackedInt32Array()}, "not while he keeps still")
	him.hex = m.level.at(28, 12)
	same(Array(m.risks(s.id, plan).lost), [him.id], "it goes by where he was, not by where he is")
