extends TestSuite
## Section 7 of the design: what the enemy commander writes down about you, and how he uses it (issue 112).


func _seen_moving(type: String, turns: int = 1, blind: bool = false) -> Dictionary:
	var b := field({Vector2i(7, 5): "f"} if blind else {})
	b.data.turns = 12
	var u := put(b, 0, type, 5, 5)
	put(b, 1, "rifles", 9, 5, 0 if blind else 3)
	var h := Habits.new()
	b.after_beat = func() -> void: h.see(b)
	for t in turns:
		b.resolve({u.id: Order.along(way(b, [Vector2i(6, 5), Vector2i(7, 5)]))} if t == turns - 1 else {})
	return h.marks


func test_who_comes_first_and_when() -> void:
	same(_seen_moving("rifles"), {"pace": "early", "lead": "infantry"}, "infantry on turn 1")
	same(_seen_moving("tank", 2), {"pace": "early", "lead": "tanks"}, "tanks on turn 2")
	same(_seen_moving("rifles", 3).pace, "late", "on turn 3")
	same(_seen_moving("scouts"), {}, "scouts don't count")


func test_men_on_a_tank_are_not_in_front() -> void:
	var b := field()
	var men := put(b, 0, "rifles", 6, 5)
	var tank := put(b, 0, "tank", 6, 5)
	put(b, 1, "rifles", 9, 5)
	men.on = tank.id
	men.moved = true
	tank.moved = true
	b.look()
	var h := Habits.new()
	h.see(b)
	same(h.marks, {"pace": "early", "lead": "tanks"}, "the tank is")


func test_only_what_his_troops_saw_at_that_moment_goes_in() -> void:
	same(_seen_moving("rifles", 1, true), {}, "nobody looked that way")
	var b := field()
	var far := put(b, 0, "rifles", 1, 5)
	put(b, 1, "rifles", 14, 5)
	var h := Habits.new()
	b.after_beat = func() -> void: h.see(b)
	b.resolve({far.id: Order.along(way(b, [Vector2i(2, 5)]))})
	same(h.marks, {}, "too far to see")
	b.known[1][far.id] = Sighting.new()
	b.known[1][far.id].hex = far.hex
	h.see(b)
	same(h.marks, {}, "an old contact tells nothing")


func test_groups() -> void:
	for c: Array in [[6, "one"], [2, "two"]]:
		var b := field()
		put(b, 0, "rifles", 6, 9)
		put(b, 0, "rifles", 6, c[0])
		put(b, 0, "rifles", 6, 7)
		put(b, 1, "rifles", 9, 5)
		var h := Habits.new()
		b.look()
		h.see(b)
		same(h.marks.get("groups"), c[1], "at row %d" % c[0])


func _file(marks: Array, line: String = "lead") -> HisFile:
	var f := HisFile.from_dict({})
	for m: String in marks:
		f.add({line: m})
	return f


func test_four_of_five_is_a_conviction() -> void:
	same(_file(["tanks", "tanks", "tanks"]).conviction("lead"), "", "three")
	same(_file(["tanks", "tanks", "tanks", "tanks"]).convictions(), {"lead": "tanks"}, "four")
	same(_file(["infantry", "tanks", "tanks", "tanks", "tanks"]).conviction("lead"), "tanks", "four of five")
	same(_file(["infantry", "tanks", "infantry", "tanks", "tanks", "tanks"]).pages.lead.size(), 5, "he keeps five")


func test_wrong_twice_in_a_row_tears_out_the_page() -> void:
	var f := _file(["tanks", "tanks", "tanks", "tanks", "infantry"])
	same(f.conviction("lead"), "tanks", "wrong once")
	f.add({"pace": "early"})
	same(f.conviction("lead"), "tanks", "a battle without that line says nothing")
	f.add({"lead": "infantry"})
	same([f.pages.lead, f.pages.pace], [[], ["early"]], "wrong twice, and only that page")
	f = _file(["tanks", "tanks", "tanks", "tanks", "infantry", "tanks", "infantry"])
	same(f.pages.lead.size(), 5, "not in a row")


func test_a_damaged_file_does_no_harm() -> void:
	same(HisFile.from_dict({"lead": ["tanks", 3.0, "x"], "pace": "early"}).pages, {"pace": [], "groups": [], "lead": ["tanks"]}, "only what he can have written")


## A battle in which you attack Halden, or another region.
func _scenario(region: int = 5) -> Dictionary:
	var f := Front.create(Front.load_data(), 0)
	f.columns.clear()
	f._add(0, 4, [["rifles", "1st Rifles", 10], ["mg", "1st Machine gun", 10], ["tank", "1st Tanks", 10]])
	f._add(1, 5 if region == 5 else 2, [["rifles", "1st Rifles", 10], ["mg", "1st Machine gun", 10], ["tank", "1st Tanks", 10]])
	f.march({0: PackedInt32Array([region]), 100: PackedInt32Array([region] if region != 5 else [])})
	return f.scenario(region)


func test_he_prepares_with_a_unit_that_he_has() -> void:
	var without := _scenario()
	for line: String in HisFile.LINES:
		for mark: String in HisFile.LINES[line]:
			var d := _scenario()
			_file([mark, mark, mark, mark], line).prepare(d, "Col. Varrick")
			same(d.expects, {line: mark}, "he counts on it")
			same([d.enemy[0].size(), d.player], [without.enemy[0].size(), without.player], mark + ": nobody extra, and nothing of yours changes")
			var moved := range(d.enemy[0].size()).filter(func(i: int) -> bool: return d.enemy[0][i] != without.enemy[0][i])
			same(moved.size(), 0 if mark == "late" else 1, mark + ": one unit stands somewhere else")
			yes((d.brief as String).contains(HisFile.PLAIN[mark]) and (d.brief as String).contains(d.post.name), "the briefing says so: " + d.brief)
			var b := Battle.create(d, 7)
			var hexes := {}
			for u in b.units:
				yes(not hexes.has(u.hex) and b.map.foot_cost[u.hex] > 0, mark + ": a hex of its own")
				hexes[u.hex] = true


func test_nobody_is_ready_in_a_region_that_he_does_not_hold() -> void:
	var d := _scenario(1)
	d.attacker = 0
	var before := d.duplicate(true)
	_file(["tanks", "tanks", "tanks", "tanks"]).prepare(d, "Col. Varrick")
	same([d.enemy, d.has("post"), d.expects], [before.enemy, false, {"lead": "tanks"}], "he only counts on it")
	yes((d.brief as String).ends_with("Col. Varrick expects tanks in front."), "the briefing: " + d.brief)


func test_the_longest_briefing_fits_on_the_screen() -> void:
	for tanks: String in HisFile.LINES.lead:
		var d := _scenario()
		HisFile.from_dict({"pace": ["early", "early", "early", "early"], "groups": ["two", "two", "two", "two", "two"], "lead": [tanks, tanks, tanks, tanks]}).prepare(d, "Capt. Threll")
		yes(Look.plain.get_string_size(d.brief, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x < 1230, "it fits in the bar: " + d.brief)


func test_without_a_conviction_nothing_changes() -> void:
	var d := _scenario()
	_file(["tanks", "tanks", "tanks"]).prepare(d, "Col. Varrick")
	same(d, _scenario(), "three times is no conviction")
	d.attacker = 1
	var before := d.duplicate(true)
	_file(["tanks", "tanks", "tanks", "tanks"]).prepare(d, "Col. Varrick")
	same(d, before, "nor where he attacks")
	d.attacker = 0
	d.places = []
	_file(["tanks", "tanks", "tanks", "tanks"]).prepare(d, "Col. Varrick")
	yes(not d.has("expects"), "nor where you break out")


func test_the_unit_stays_ready_and_the_player_learns_nothing_else() -> void:
	var d := _scenario()
	_file(["tanks", "tanks", "tanks", "tanks"]).prepare(d, "Col. Varrick")
	var b := Battle.create(d, 7)
	var post := b.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.name == d.post.name)[0] as Unit
	var at := post.hex
	b.resolve(AI.new().plan(b.view(1), 1, 3, "", b.commander))
	same(post.hex, at, "it stays where it is ready")
	var plain := Battle.create(d, 7)
	var other := d.duplicate(true)
	other.erase("expects")
	other.erase("post")
	var c := Battle.create(other, 7)
	var orders := [plain, c].map(func(x: Battle) -> Array:
		var plan := AI.new().plan(x.view(0), 0, 3)
		return plan.keys().map(func(id: int) -> Array: return [id, (plan[id] as Order).to_dict()]))
	same(orders[0], orders[1], "an AI on your side doesn't use his file")


func test_every_commander_has_something_to_say() -> void:
	for leader: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json")):
		for mark: String in [""] + HisFile.PLAIN.keys():
			yes(leader.file.get(mark, "") != "", "%s: %s" % [leader.name, mark])
	same(_file(["two", "two", "two", "two"], "groups").surest(), ["two"], "one line")
	var f := HisFile.from_dict({"pace": ["early", "early", "early", "early"], "lead": ["tanks", "tanks", "tanks", "tanks", "tanks"]})
	same(f.surest(), ["tanks", "early"], "the surest first")
