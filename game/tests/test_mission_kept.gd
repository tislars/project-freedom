extends TestSuite
## Answers that are kept between two taps (#227): never another answer than the rules would give now.


## Every question a screen asks, with the answer.
func _all(m: Mission, only: int = -1) -> Array:
	var said: Array = [m.ghosts(), m.too_near(), m.lamp(), m.rooms()]
	for who in m.soldiers:
		if who.side != Squad.OURS or who.is_out() or only >= 0 and who.id != only:
			continue
		var reach := m.reach(who.id)
		said.append([reach.steps, m.risks(who.id), m.way_home(who.id)])
		for foe in m.soldiers:
			said.append(m.red(foe.id, -1, who.id))
		for action in Plans.CLOSE:
			said.append(m.within_reach(who.id, action))
		for hex: int in [-1] + ([reach.hexes[0], reach.hexes[reach.hexes.size() / 2], reach.hexes[-1]] if not reach.hexes.is_empty() else []):
			said.append([m.actions(who.id, hex), m.preview(who.id, "move", hex) if hex >= 0 else {}])
			for action: String in who.actions() + Plans.ANYONE:
				if action in Plans.ON_GROUND:
					var places := m.places(who.id, action, hex)
					said.append([places, m.preview(who.id, action, places[0], hex) if not places.is_empty() else {}])
				else:
					said.append(m.targets(who.id, hex, action))
	return said


func _village(open: bool = false) -> Mission:
	var m := Mission.on(Level.named("village"), 1)
	m.is_open = open
	for one: Array in [["rifleman", 12, 17, "Harker"], ["scout", 12, 18, "Corin"], ["gunner", 11, 17, "Brandt"]]:
		m.add(Squad.OURS, one[0], m.level.at(one[1], one[2]), 0, one[3])
	for one: Array in [["enemy_rifleman", 17, 17, 3], ["enemy_gunner", 18, 19, 3]]:
		m.add(Squad.THEIRS, one[0], m.level.at(one[1], one[2]), one[3])
	m.look_round()
	return m


## The heart of it: along whole missions, after each thing that happens, what was kept is what a mission says that was read from its save just now. The second time it all comes from what was kept.
func test_the_same_as_afresh() -> void:
	for file: String in ["halden_quiet", "corvane_coat", "ostrel_b_rain", "brannock_b_ambush"]:
		var text := FileAccess.get_file_as_string("res://tests/routes/%s.txt" % file)
		var it := Route.new()
		it.m = Route.begin(text)
		it._note([])
		var before := 0
		var wrong := PackedStringArray()
		var number := 0
		for line in text.split("\n"):
			number += 1
			it._read((" " + line.strip_edges()).get_slice(" # ", 0).strip_edges())
			var now := hash(it.m.to_dict())
			if now == before or it.m.over != "":
				continue
			before = now
			var mine: Array = it.m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out())
			var who: int = mine[number % mine.size()].id  # One of them each time, or it takes minutes.
			var fresh := Mission.from_dict(JSON.parse_string(JSON.stringify(it.m.to_dict())))
			var want := _all(fresh, who)
			if it.m.kept(_all.bind(it.m, who)) != want or it.m.kept(_all.bind(it.m, who)) != want:
				wrong.append("line %d" % number)
			if hash(it.m.to_dict()) != now:
				wrong.append("line %d: asking changed something" % number)
		same(wrong, PackedStringArray(), file)


func test_it_is_really_kept() -> void:
	var m := _village()
	var first: Reach = m.kept(m.reach.bind(0))
	yes(m.kept(m.reach.bind(0)) == first, "the same reach for the next tap")
	yes(m.reach(0) != first, "who asks outside kept() gets a new one")
	m.move(1, m.reach(1).hexes[0])
	yes(m.kept(m.reach.bind(0)) != first, "another one after somebody moved")


## Also when a test or a tour puts someone elsewhere without telling.
func test_whatever_changes() -> void:
	var m := _village()
	var changes: Array[Callable] = [
		func() -> void: m.soldiers[3].hex = m.level.at(15, 17),
		func() -> void: m.soldiers[3].facing = 0,
		func() -> void: m.soldiers[1].coat = true,
		func() -> void: m.soldiers[3].group.mark = "!",
		func() -> void: m.soldiers[3].cold = 5,
		func() -> void: Smoke.put(m, m.level.at(14, 17)),
		func() -> void: m.day = Day.named("fog"),
		func() -> void: m.change({"kind": "blast", "x": m.level.centre(m.level.at(20, 12)).x, "y": m.level.centre(m.level.at(20, 12)).y}),
		func() -> void: m.is_open = true,
		func() -> void: m.soldiers[0].acted = true,
	]
	for i in changes.size():
		m.kept(_all.bind(m))
		changes[i].call()
		same(m.kept(_all.bind(m)), _all(m), "after change %d" % i)


## Whose red it is counts: in their coat he is safe from afar (ADR-101).
func test_the_red_of_who_is_chosen() -> void:
	var m := _village()
	m.soldiers[1].coat = true
	var plain := Senses.red(m, m.soldiers[3], false)
	var coat := Senses.red(m, m.soldiers[3], true)
	yes(plain != coat, "the coat makes a difference")
	for again in 2:
		same([m.kept(m.red.bind(3, -1, 0)), m.kept(m.red.bind(3, -1, 1)), m.kept(m.red.bind(3))], [plain, coat, plain], "each his own")


## A preview asks what it would be with smoke. That may not stay for the question without.
func test_smoke_that_isnt_there() -> void:
	var m := _village()
	var smoke := m.level.at(15, 17)
	same(m.kept(func() -> Array: return [m.red(3), m.red(3, smoke), m.red(3)]), [m.red(3), m.red(3, smoke), m.red(3)], "with, without, with")
	yes(m.red(3) != m.red(3, smoke), "the smoke makes a difference")


## Who gets an answer may do with it what he likes.
func test_an_answer_is_a_copy() -> void:
	var m := _village()
	var want := m.preview(0, "move", m.reach(0).hexes[3])
	m.kept(func() -> void:
		var got := m.preview(0, "move", m.reach(0).hexes[3])
		got.eyes.append({"mine": 1})
		got.clear())
	same(m.kept(m.preview.bind(0, "move", m.reach(0).hexes[3])), want, "it isn't spoilt")


## An answer is kept as long as the saved mission is the same. So whatever the rules look at must be in it, also what is added later.
func test_everything_is_in_the_save() -> void:
	var m := Mission.start("brannock", 1)
	for one: Array in [[m.soldiers[0], ["id", "type", "group", "ears"]], [m.soldiers[-1], ["id", "type", "group", "ears"]], [m.soldiers[-1].group, []], [m.job, []], [m.alarm, []]]:
		var it: Object = one[0]
		var missing := PackedStringArray()
		for field: Dictionary in it.get_property_list():
			if not field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or field.name in one[1]:
				continue
			var was: Variant = it.get(field.name)
			var before := hash(m.to_dict())
			match typeof(was):
				TYPE_BOOL: it.set(field.name, not was)
				TYPE_INT: it.set(field.name, was + 1)
				TYPE_STRING: it.set(field.name, was + "x")
				TYPE_VECTOR2I: it.set(field.name, was + Vector2i.ONE)
				TYPE_PACKED_INT32_ARRAY: it.set(field.name, PackedInt32Array([91]))
				_: continue
			if hash(m.to_dict()) == before:
				missing.append(field.name)
			it.set(field.name, was)
		same(missing, PackedStringArray(), it.get_script().get_global_name())


## What is seen from where, after something was blown up: the short way gives the same as looking at every wall.
func test_sight_after_a_blast() -> void:
	var whole := Level.named("halden")
	var levels: Array[Level] = [whole]
	for house in 2:
		var hex := whole.house.find(house)
		levels.append(levels[-1].changed({"kind": "blast", "x": whole.centre(hex).x - 200, "y": whole.centre(hex).y}))
	levels.append(levels[-1].changed({"kind": "telephone"}))  # Touches no wall, but comes after one that did.
	var opened := 0
	for level in levels:
		var wrong := 0
		for a in range(0, level.count, 37):
			for b in range(a % 5, level.count, 5):
				if level.distance(a, b) > 14:
					continue
				var want := level._solid.all(func(wall: Barrier) -> bool: return not Geometry.crosses(level.centre(a), level.centre(b), wall.a, wall.b))
				wrong += int(level.clear(a, b) != want)
				opened += int(want and not whole.clear(a, b))
		same(wrong, 0, "level %d" % levels.find(level))
	yes(opened > 10, "the blasts opened something: %d" % opened)


## The same for the mission itself, by name: a new field must be saved, or be named here because it follows from the rest.
func test_the_mission_is_in_the_save() -> void:
	var m := Mission.start("corvane", 1)
	var saved := m.to_dict()
	var other := {"level_id": "level", "is_open": "open", "seed_number": "seed", "flocks": "geese"}
	var missing := PackedStringArray()
	for field: Dictionary in m.get_property_list():
		if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not field.name.begins_with("_") and field.name not in ["level", "tanks", "round_key", "round_way"] and not saved.has(other.get(field.name, field.name)):
			missing.append(field.name)
	same(missing, PackedStringArray(), "every field")


## A quick look at the hex itself comes before the way there. It may only say no where the whole way would too. Also with a coat, and what the enemy really sees.
func test_caught_whichever_way() -> void:
	for file: String in ["brannock_quiet", "corvane_coat", "halden_b_ambush"]:
		var text := FileAccess.get_file_as_string("res://tests/routes/%s.txt" % file)
		var it := Route.new()
		it.m = Route.begin(text)
		it._note([])
		var wrong := 0
		var caught := 0
		var number := 0
		for line in text.split("\n"):
			number += 1
			it._read((" " + line.strip_edges()).get_slice(" # ", 0).strip_edges())
			if it.m.over != "" or number % 4 > 0:
				continue
			for s in it.m.soldiers:
				if s.side != Squad.OURS or s.is_out():
					continue
				var way := it.m.reach(s.id)
				for i in range(number % 7, way.hexes.size(), 7):
					var hex := way.hexes[i]
					var pace := way.pace(hex)
					var low := pace == "sneak" and not s.attacked
					for bare: bool in [false, true]:
						if hex == s.hex or not Plans._is_caught_there(it.m, s, hex, pace, low, bare):
							continue
						caught += 1
						var eyes := Plans._eyes(it.m, s, Plans._path(it.m, s, way, hex), pace)
						var seen := eyes.any(func(eye: Dictionary) -> bool: return eye.sees == 1)
						for known: bool in [true, false]:
							wrong += int(not seen and Senses.is_hidden(it.m, s, hex, false, low, known, Plans._turned(it.m, s, hex, pace, eyes), bare))
		same(wrong, 0, file)
		yes(caught > 50, "%s: %d times caught" % [file, caught])
