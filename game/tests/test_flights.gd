extends TestSuite
## Section 4 of the design, "Planes": a strike along a straight line, a turn after it was asked for (ADR-048).


static func _said(b: Battle, what: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.t == what)


## Asks for a plane of this side, and plays the turn before it comes.
static func _call(b: Battle, side: int, c: int, r: int, dir: int) -> void:
	b.look()
	b.resolve({Battle.flyer(side): Order.flight(b.map.at(c, r), dir)})


func test_the_line_sets_the_edge_and_the_beat() -> void:
	var b := field()
	var way := Flight.way(b.map, b.map.at(9, 5), 0)
	same([way.size(), way[0], way[-1]], [16, b.map.at(0, 5), b.map.at(15, 5)], "from edge to edge")
	same(Flight.beat(b.map, b.map.at(3, 5), 0), 1, "four hexes on the first beat")
	same(Flight.beat(b.map, b.map.at(4, 5), 0), 2, "the fifth on the second")
	same(Flight.beat(b.map, b.map.at(4, 5), 3), 3, "later from the other side")
	same(range(6).map(func(d: int) -> String: return Flight.edge(b.map, b.map.at(8, 5), d)), ["west", "south", "south", "east", "north", "north"], "edges")
	same(Flight.struck(b.map, b.map.at(14, 5), 0).size(), 2, "the map ends")


func test_every_line_on_every_map_strikes_within_the_turn() -> void:
	for id: String in Battle.all():
		var map := BattleMap.new(Battle.load_data(id).rows)
		var beats := Flight._beats(map)
		yes(Array(beats).all(func(n: int) -> bool: return n >= 1 and n <= Battle.BEATS), id)
		same(beats[map.at(20, 3) * 6 + 1], Flight.beat(map, map.at(20, 3), 1), "the table agrees on " + id)
	same(Flight.speed(BattleMap.new(Battle.load_data("veldon").rows)), 6, "faster on a large map")


func test_it_comes_next_turn_and_strikes_three_hexes() -> void:
	var b := field({Vector2i(9, 5): "v"})
	var open := put(b, 1, "rifles", 8, 5)
	var village := put(b, 1, "rifles", 9, 5)
	var tank := put(b, 1, "tank", 10, 5)
	var beside := put(b, 1, "rifles", 11, 5)
	var friend := put(b, 0, "rifles", 8, 6)
	friend.facing = 3
	for u: Unit in [open, village, tank, beside]:
		u.facing = 0
	_call(b, 0, 8, 5, 0)
	same(_said(b, "strike"), [], "not this turn")
	same(b.air, PackedInt32Array([1, 2]), "one flight used")
	for u in b.units:
		u.dug_in = false
		u.strength = 10
		u.suppression = 0
	friend.hex = b.map.at(1, 1)
	var seen := []
	b.after_beat = func() -> void:
		if b.beat == 3:
			seen.assign([open, village, tank, beside].map(func(u: Unit) -> Array: return [10 - u.strength, u.suppression]))
	b.resolve({})
	same(_said(b, "strike").map(func(e: Dictionary) -> int: return e.beat), [3], "the ninth hex on beat 3")
	same(seen, [[3, 4], [1, 4], [2, 4], [0, 0]], "attack 3 and 4, minus cover or armour")
	yes(not open.pinned(), "a strike alone doesn't pin")
	same(_said(b, "flight").size(), 4, "it leaves the map after 16 hexes")
	same(b.flights, [{}, {}] as Array[Dictionary], "and is gone")


func test_it_hits_friends_and_empty_guns_and_breaks_crews() -> void:
	var b := field()
	var friend := put(b, 0, "rifles", 5, 5)
	var crew := put(b, 0, "mg", 6, 5)
	_call(b, 0, 5, 5, 0)
	crew.suppression = 11
	b.guns[b.map.at(7, 5)] = {"kind": UnitType.MG, "facing": 0, "side": 1, "until": 8}
	b.resolve({})
	same(friend.strength, 8, "friends too: 3 minus the digging in")
	yes(_said(b, "gun_left").size() == 1 and crew.kind == UnitType.CREW, "a crew that breaks leaves its gun")
	yes(not b.guns.has(b.map.at(7, 5)), "an empty gun is destroyed")


## The example of issue 100: the machine gun holds the column where the plane comes.
func test_a_machine_gun_keeps_the_column_there() -> void:
	var lost := []
	for pinned: bool in [false, true]:
		var b := field()
		var column := put(b, 1, "rifles", 12, 5, 3)
		_call(b, 0, 12, 5, 0)
		column.suppression = 6 if pinned else 0
		b.resolve({column.id: Order.along(way(b, [Vector2i(11, 5), Vector2i(10, 5), Vector2i(9, 5)]))})
		lost.append(Unit.MAX_STRENGTH - column.strength)
	same(lost, [0, 2], "on beat 4 only a pinned column is still there")


func test_two_flights_and_not_in_bad_weather() -> void:
	var b := field()
	put(b, 0, "rifles", 1, 1)
	put(b, 1, "rifles", 14, 10)
	for i in 3:
		_call(b, 0, 8, 5, 0)
	same(b.air[0], 0, "two per battle")
	same(b.flights[0], {}, "no third")
	same(b.grounded(0), "You have no flights left in this battle", "and it says so")
	for weather: String in ["rain", "fog", "night"]:
		b = field({}, {}, weather)
		put(b, 0, "rifles", 1, 1)
		put(b, 1, "rifles", 14, 10)
		_call(b, 0, 8, 5, 0)
		same([b.air[0], b.flights[0]], [2, {}], "none in " + weather)
		b.turn = 3
		same(b.grounded(0) == "", weather == "fog", "on turn 4 the fog has lifted: " + weather)
	same(field({}, {}, "winter").grounded(0), "", "winter is fine")
	b = field({}, {"turns": 1})
	same(b.grounded(0), "It would come after the last turn", "not after the end")
	b = field()
	b.resolve({Battle.flyer(0): Order.flight(-1, 0)})
	same(b.air[0], 2, "nowhere is no flight")


func test_a_view_knows_only_the_edge() -> void:
	var b := field()
	put(b, 0, "rifles", 1, 1)
	put(b, 1, "rifles", 14, 10)
	_call(b, 0, 8, 5, 1)
	same(b.view(1).flights[0], {"edge": "south"}, "the other side hears engines")
	same(b.view(0).flights[0], {"edge": "south", "mark": b.map.at(8, 5), "dir": 1}, "its own side knows the line")
	same(b.view(1).air, PackedInt32Array([1, 2]), "how many are left is no secret")
	var f := Forecast.make(b, 1, {}, {}, {})
	yes(f.unsure and f.lines[0].contains("from the south"), "the forecast warns: %s" % f.lines)
	yes(not f.after.events.any(func(e: Dictionary) -> bool: return e.t in ["flight", "strike"]), "without telling where")


## Two lines from the same edge, with the same battle on the map: the other side can't tell them apart.
func test_the_enemy_plans_the_same_whatever_the_line() -> void:
	var plans := []
	for mark: int in [3, 8]:
		var b := field({Vector2i(12, 5): "f"})
		put(b, 0, "rifles", 1, 1)
		for c in 3:
			put(b, 1, "rifles", 11, 4 + c)
		_call(b, 0, mark, 5, 0)
		var orders := AI.new().plan(b.view(1), 1, 5, "", {"worst": 2, "likes": {"Scatter": 10}})
		var text := {}
		for id: int in orders:
			text[id] = (orders[id] as Order).to_dict()
		plans.append(text)
	same(plans[0], plans[1], "orders")


func test_a_copy_and_a_save_keep_the_flight() -> void:
	var b := field()
	var foe := put(b, 1, "rifles", 9, 5)
	put(b, 0, "rifles", 1, 1)
	_call(b, 0, 9, 5, 0)
	var c := b.copy()
	b.resolve({})
	same(c.flights[0].mark, b.map.at(9, 5), "a copy goes on by itself")
	c.resolve({})
	same(c.unit(foe.id).strength, foe.strength, "and ends the same")
	var o := Order.from_dict(JSON.parse_string(JSON.stringify(Order.flight(77, 4).to_dict())))
	same([o.type, o.target, o.facing], [Order.FLIGHT, 77, 4], "through the save")


func test_the_forecast_names_the_plane() -> void:
	var b := field()
	put(b, 0, "rifles", 1, 1)
	put(b, 0, "scouts", 6, 5)
	var foe := put(b, 1, "rifles", 9, 5, 0)
	_call(b, 0, 9, 5, 0)
	foe.suppression = 0
	foe.strength = 10
	b.unit(1).facing = 3
	b.look()
	var f := Forecast.make(b, 0, {}, {foe.id: Order.hold()}, {})
	yes((f.reasons.get(foe.id, "") as String).contains("to your plane"), "reason: %s" % f.reasons)


func test_the_enemy_strikes_a_column_on_the_road() -> void:
	var road := {}
	for c in 16:
		road[Vector2i(c, 5)] = "="
	var b := field(road)
	for c in 3:
		put(b, 0, "rifles", 4 + c, 5)
	put(b, 1, "scouts", 12, 5)
	b.look()
	var ai := AI.new()
	var o: Order = ai.plan(b.view(1), 1, 3).get(Battle.flyer(1))
	yes(o != null, "it asks for a plane")
	if o != null:
		b.resolve({Battle.flyer(1): o})
		b.resolve({})
		yes(b.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.strength < 10).size() >= 2, "and hits the column")


func test_a_careful_commander_scatters() -> void:
	var wood := {}
	for c in 16:
		wood[Vector2i(c, 5)] = "="
		wood[Vector2i(c, 4)] = "f"
	var names := []
	for leader: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json")).slice(0, 2):
		var b := field(wood)
		put(b, 0, "rifles", 1, 10)
		for c in 3:
			put(b, 1, "rifles", 10 + c, 5)
		_call(b, 0, 10, 5, 0)
		for u in b.units:
			u.dug_in = false
		var ai := AI.new()
		ai.plan(b.view(1), 1, 3, "", leader)
		names.append([leader.name, ai.name == AI.SCATTER])
	same(names, [["Col. Varrick", false], ["Maj. Oslin", true]], "one goes on, the other leaves the road")


## Rifles that see 8 hexes, and an enemy plane along the row: only the ground in sight shows it.
func test_the_screen_shows_an_enemy_plane_only_over_ground_in_sight() -> void:
	var b := field()
	put(b, 0, "rifles", 1, 5)
	put(b, 1, "rifles", 14, 10)
	_call(b, 1, 8, 5, 0)
	var sight := b.in_sight(0)
	b.resolve({})
	var shown := b.events.filter(func(e: Dictionary) -> bool: return e.t in ["flight", "strike"] and BattleScreen.part_in_sight(e, sight, sight))
	same(shown.filter(func(e: Dictionary) -> bool: return e.t == "flight").map(func(e: Dictionary) -> int: return e.beat), [1, 2, 3], "it goes out of sight after beat 3")
	var strike: Dictionary = shown.filter(func(e: Dictionary) -> bool: return e.t == "strike")[0]
	same(strike.hexes, PackedInt32Array([b.map.at(8, 5), b.map.at(9, 5), -1]), "and so does the end of the strike")


func test_a_plane_over_your_troops_makes_the_beat_no_longer_than_a_walk() -> void:
	var b := field()
	put(b, 0, "rifles", 1, 5)
	_call(b, 0, 8, 5, 0)
	var frames: Array[Dictionary] = []
	for i in 7:
		frames.append({})
	b.resolve({})
	var board := Board.new()
	board.map = b.map
	board.play(frames, b.events)
	yes(board.length() < 6.0, "a turn with only a plane takes %.1f seconds" % board.length())
	board.free()
