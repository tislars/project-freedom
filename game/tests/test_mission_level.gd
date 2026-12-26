extends TestSuite
## The table of things of the design, and the geometry of docs/LEVELS.md.


## An open level of 12 x 9 with some parts. (4,4) is at 720,636 and (5,4) at 880,636.
static func open(parts: Dictionary = {}) -> Level:
	var data := {"name": "Test", "cols": 12, "rows": 9}
	data.merge(parts)
	return Level.from_data(data)


static func line(kind: String, gaps: Array = []) -> Level:
	return open({"lines": [{"kind": kind, "points": [[800, 0], [800, 1272]], "gaps": gaps}]})


static func house(more: Dictionary = {}) -> Level:
	var data := {"id": "house", "x": 800, "y": 428, "w": 480, "d": 417}
	data.merge(more)
	return open({"houses": [data]})


## What the drawing and the design say about a kind: [cover, can you step, can you see].
func check(level: Level, want: Array, what: String) -> void:
	var a := level.at(4, 4)
	var b := level.at(5, 4)
	same([level.cover(a, b).cover, level.next[a * 6] == b, level.clear(a, b)], want, what)
	same([level.cover(b, a).cover, level.next[b * 6 + 3] == a, level.clear(b, a)], want, what + ", from the other side")


func test_measures() -> void:
	var level := open()
	same(level.centre(level.at(0, 0)), Vector2i(80, 80), "the first hex")
	same(level.centre(level.at(3, 5)), Vector2i(640, 775), "an odd row is shifted to the east")
	for hex in level.count:
		same(level.hex_at(level.centre(hex) + Vector2i(60, -30)), hex, "the hex under a point")
		for d in 6:
			var to := level.next[hex * 6 + d]
			if to >= 0:
				same(level.centre(to) - level.centre(hex), Level.DIRECTIONS[d], "a step")
				same([level.distance(hex, to), level.direction(hex, to), level.next[to * 6 + (d + 3) % 6]], [1, d, hex], "a step and back")
	same(level.hex_at(Vector2i(-300, 0)), -1, "a point outside")


func test_distance_is_the_number_of_steps() -> void:
	var level := open()
	var nobody := PackedByteArray()
	nobody.resize(level.count)
	for start in [level.at(0, 0), level.at(5, 4), level.at(11, 7)]:
		var reach := Reach.find(level, start, 99, 1, nobody)
		for hex in level.count:
			same(reach.steps[hex], level.distance(start, hex), "from %d to %d" % [start, hex])


func test_ground() -> void:
	for kind: String in ["grass", "road", "path", "yard", "field", "bridge", "ford"]:
		var level := open({"ground": [{"kind": kind, "points": [[600, 500], [1000, 500], [1000, 700], [600, 700]]}]})
		check(level, ["", true, true], kind)
		yes(not level.hides(level.at(4, 4)), kind + " hides nobody")
	for kind: String in ["crops", "bushes"]:
		var level := open({"ground": [{"kind": kind, "points": [[600, 500], [1000, 500], [1000, 700], [600, 700]]}]})
		check(level, ["light", true, true], kind)
		yes(level.hides(level.at(4, 4)), kind + " hide who keeps low")


func test_water_only_at_bridges_and_fords() -> void:
	var water := {"kind": "water", "points": [[700, 0], [900, 0], [900, 1272], [700, 1272]]}
	var level := open({"ground": [water]})
	yes(not level.can_stand(level.at(4, 4)), "nobody stands in water")
	yes(level.clear(level.at(3, 4), level.at(6, 4)), "you see over water")
	for kind: String in ["bridge", "ford"]:
		level = open({"ground": [water, {"kind": kind, "points": [[600, 600], [1000, 600], [1000, 700], [600, 700]]}]})
		yes(level.can_stand(level.at(4, 4)) and not level.can_stand(level.at(4, 2)), "only on the " + kind)


func test_lines() -> void:
	check(line("low_wall"), ["heavy", false, true], "low wall")
	check(line("sandbags"), ["heavy", false, true], "sandbags")
	check(line("hedge"), ["light", false, true], "hedge")
	check(line("fence"), ["light", false, true], "fence")
	check(line("wire"), ["", false, true], "wire")
	check(line("wall"), ["", false, false], "a tall wall is as a house wall")


func test_a_gap_is_open() -> void:
	check(line("hedge", [{"at": 636, "width": 140}]), ["", true, true], "through the gap")
	check(line("hedge", [{"at": 300, "width": 140}]), ["light", false, true], "beside the gap")
	var bent := open({"lines": [{"kind": "wall", "points": [[640, 0], [800, 0], [800, 1272]], "gaps": [{"at": 160 + 636, "width": 140}]}]})
	check(bent, ["", true, true], "a gap counts along the whole line")


func test_things() -> void:
	for kind: String in ["crates", "well", "rock", "tree", "cart", "barrel", "table"]:
		var level := open({"things": [{"kind": kind, "x": 880, "y": 636}]})
		var cover := "heavy" if kind in ["crates", "well", "rock"] else "light"
		yes(not level.can_stand(level.at(5, 4)), "nobody stands on it: " + kind)
		same(level.cover(level.at(4, 4), level.at(8, 4)).cover, cover, "behind " + kind)
		same(level.cover(level.at(4, 4), level.at(1, 4)).cover, "", "in front of " + kind)
		same(level.cover(level.at(3, 4), level.at(8, 4)).cover, "", "not right behind " + kind)
		yes(level.clear(level.at(4, 4), level.at(8, 4)), "you see past " + kind)
	for kind: String in ["lamp", "sign", "bench"]:
		check(open({"things": [{"kind": kind, "x": 880, "y": 636}]}), ["", true, true], kind + " is only to look at")


func test_house_walls_doors_and_windows() -> void:
	check(house(), ["", false, false], "house wall")
	check(house({"doors": [{"side": "w", "at": 208}]}), ["heavy", true, true], "door")
	check(house({"windows": [{"side": "w", "at": 208}]}), ["heavy", false, true], "window")
	check(house({"doors": [{"side": "w", "at": 208, "locked": true}]}), ["", false, false], "a locked door is shut")
	var level := house({"doors": [{"side": "w", "at": 208}]})
	same(level.cover(level.at(6, 4), level.at(2, 4)).cover, "", "deep in the room a door is no cover")
	same([level.house[level.at(5, 4)], level.house[level.at(4, 4)], level.ground[level.at(5, 4)]], [0, -1, "floor"], "inside and outside")


func test_inner_walls_count_from_the_west_or_north() -> void:
	# Row 3 (y 497) is 69 below the north wall, and the wall runs between two hexes.
	for ends: Array in [[[1040, 428], [1040, 845]], [[1040, 845], [1040, 428]]]:
		var level := house({"inner": [{"from": ends[0], "to": ends[1], "doors": [69]}]})
		same(level.next[level.at(5, 3) * 6], level.at(6, 3), "the door is in the north")
		same(level.next[level.at(5, 5) * 6], -1, "and not in the south")


func test_only_touching_counts_as_crossing() -> void:
	var level := open({"lines": [{"kind": "wall", "points": [[800, 300], [800, 636]]}]})
	yes(not level.clear(level.at(4, 4), level.at(5, 4)), "the line touches the end of the wall")
	level = open({"lines": [{"kind": "wall", "points": [[800, 300], [800, 635]]}]})
	yes(level.clear(level.at(4, 4), level.at(5, 4)), "the wall ends a centimetre before")


func test_a_low_wall_protects_only_against_a_shot_over_it() -> void:
	var level := open({"lines": [{"kind": "low_wall", "points": [[800, 500], [800, 780]]}]})
	var target := level.at(4, 4)
	same(level.cover(target, level.at(9, 4)).cover, "heavy", "over the wall")
	same(level.cover(target, level.at(4, 0)).cover, "", "from its side")
	same(level.cover(target, level.at(1, 4)).cover, "", "from behind")
	same(level.cover(level.at(3, 4), level.at(9, 4)).cover, "", "not right behind the wall")


func test_the_best_cover_counts() -> void:
	var level := open({"ground": [{"kind": "crops", "points": [[600, 500], [780, 500], [780, 700], [600, 700]]}],
			"lines": [{"kind": "low_wall", "points": [[800, 500], [800, 780]]}, {"kind": "hedge", "points": [[840, 500], [840, 780]]}]})
	same(level.cover(level.at(4, 4), level.at(9, 4)), {"cover": "heavy", "words": "behind a low wall"}, "wall, hedge and crops")
	same(level.cover(level.at(4, 4), level.at(1, 4)).cover, "light", "only the crops")


func test_sight_is_the_same_both_ways() -> void:
	var level := Level.named("test_yard")
	var fresh := Level.from_data(JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/test_yard.json")))
	var clear := 0
	for a in range(0, level.count, 7):
		for b in range(0, level.count, 3):
			if level.clear(a, b):
				clear += 1
			if level.clear(a, b) != fresh.clear(b, a):
				failures.append("%d and %d" % [a, b])
	yes(clear > 100, "some see each other")


func test_all_levels() -> void:
	for file in DirAccess.get_files_at("res://data/levels"):
		if file.ends_with(".json"):
			same(Level.named(file.get_basename()).problems(), PackedStringArray(), file)


func test_all_missions_start_on_free_hexes() -> void:
	for file in DirAccess.get_files_at("res://data/missions"):
		if not file.ends_with(".json"):
			continue
		var id := file.get_basename()
		var choices: Array[Dictionary] = []
		for i in Setup.sets(id):
			choices.append({"set": i})
		for start in Setup.starts(id):
			choices.append({"start": start.id})
		for choice in choices:
			var m := Mission.start(file.get_basename(), 1, choice)
			var used := {}
			for s in m.soldiers:
				yes(m.level.can_stand(s.hex) and not used.has(s.hex), "%s: %s stands on a free hex" % [file, s.name])
				used[s.hex] = true
				if s.route.is_empty():
					continue
				same(s.route[0].x, s.hex, "%s: a patrol starts at its first stop" % file)
				for i in s.route.size():
					var to := s.route[(i + 1) % s.route.size()].x
					var nobody := PackedByteArray()
					nobody.resize(m.level.count)
					yes(to == s.route[i].x or Reach.find(m.level, s.route[i].x, s.type.speed, 0, nobody).has(to), "%s: stop %d is one turn further" % [file, i + 1])


func test_the_yard_has_one_of_everything() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/test_yard.json"))
	var found := {"house_wall": true, "floor": true}
	for d: Dictionary in data.ground + data.lines + data.things:
		found[d.kind] = true
	for h: Dictionary in data.houses:
		for d: Dictionary in h.doors:
			found["locked_door" if d.get("locked", false) else "door"] = true
		for d: Dictionary in h.get("things", []):
			found[d.kind] = true
		if not h.windows.is_empty():
			found.window = true
	for group: String in Level.kinds:
		for kind: String in Level.kinds[group]:
			yes(found.has(kind), "the yard has " + kind)


func test_mistakes_in_a_level_are_found() -> void:
	var wrong := {
		"within 25": {"lines": [{"kind": "hedge", "points": [[730, 500], [730, 700]]}]},
		"has no door": {"houses": [{"id": "house", "x": 800, "y": 428, "w": 480, "d": 417}]},
		"can't be reached": {"lines": [{"kind": "wire", "points": [[800, 0], [800, 1272]]}], "places": [{"id": "far", "hexes": [[1, 1], [9, 1]]}]},
		"nobody fits": {"lines": [{"kind": "wire", "points": [[800, 0], [800, 1272]], "gaps": [{"at": 560, "width": 30}]}]},
		"over water": {"ground": [{"kind": "water", "points": [[780, 0], [820, 0], [820, 1272], [780, 1272]]}]},
		"stands on no hex": {"things": [{"kind": "tree", "x": 800, "y": 682}]},
		"unknown thing": {"things": [{"kind": "piano", "x": 800, "y": 636}]},
	}
	for text: String in wrong:
		yes(text in "; ".join(open(wrong[text]).problems()), "finds: " + text)
	same(open().problems(), PackedStringArray(), "an open field is fine")


func test_a_gun_can_be_a_place() -> void:
	var gun := {"things": [{"kind": "gun", "x": 880, "y": 636}], "places": [{"id": "gun", "hexes": [[5, 4]]}]}
	same(open(gun).problems(), PackedStringArray(), "nobody stands on it, but you can get next to it")
	gun.lines = [{"kind": "wire", "points": [[680, 428], [1080, 428], [1080, 845], [680, 845], [680, 428]]}]
	yes("gun can't be reached" in "; ".join(open(gun).problems()), "not behind wire all round")
