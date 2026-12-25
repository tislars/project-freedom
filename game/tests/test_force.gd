extends TestSuite
## Battles for which both sides choose their units.

const MAPS: Array[String] = ["halden", "ostrel"]
const MINE := ["tank", "mortar", "mg", "atgun", "rifles", "rifles", "scouts"]


func _battle(id: String, seed_value: int, types: Array = MINE) -> Battle:
	var d := Battle.load_data(id)
	return Force.battle(d, seed_value, Force.placed(d, 0, types))


func _types(b: Battle, side: int) -> Array:
	var all := b.units.filter(func(u: Unit) -> bool: return u.side == side).map(func(u: Unit) -> String: return u.type.id)
	all.sort()
	return all


func _sorted(types: Array) -> Array:
	var all := types.duplicate()
	all.sort()
	return all


func _state(b: Battle) -> String:
	return str(b.units.map(func(u: Unit) -> Array: return [u.id, u.name, u.side, u.kind, u.hex, u.facing, u.strength, u.suppression, u.alive]))


func test_prices_and_limits() -> void:
	same(["scouts", "rifles", "mg", "engineers", "tank", "mortar", "atgun"].map(Force.price), [8, 10, 12, 12, 22, 22, 14], "prices")
	same(UnitType.all[UnitType.ANTI_TANK].cost, 0, "the anti-tank gun stays out of supply battles")
	same(Force.problem(["tank", "tank", "tank", "mg", "rifles", "rifles"]), "", "98 supplies")
	same(Force.problem(["tank", "tank", "tank", "atgun", "rifles", "rifles"]), "", "exactly 100 supplies")
	same(Force.problem(["tank", "tank", "tank", "atgun", "mg", "rifles"]), "Not enough supplies", "102 supplies")
	same(Force.problem(["crew", "rifles", "rifles", "rifles", "rifles", "rifles"]), "Not for sale", "a crew without a gun")
	same(Force.problem(["rifles", "rifles", "rifles", "rifles", "rifles"]), "Choose at least 6 units", "five units")
	var nine := []
	nine.resize(9)
	nine.fill("rifles")
	same(Force.problem(nine), "", "nine units")
	nine.fill("scouts")
	same(Force.problem(nine + ["scouts"]), "At most 9 units", "ten units")


func test_every_commander_has_three_lists_within_the_same_limits() -> void:
	for leader: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json")):
		var lists: Array = Force.rules.lists[leader.name]
		same(lists.size(), 3, leader.name)
		for list: Array in lists:
			same(Force.problem(list), "", "%s: %s" % [leader.name, Force.text(list)])


func test_everyone_starts_on_a_good_place_of_their_own() -> void:
	for id in MAPS:
		var d := Battle.load_data(id)
		for list: Array in Force.rules.lists.values().reduce(func(all: Array, l: Array) -> Array: return all + l, []):
			for side in 2:
				for skip in 6:
					var force := Force.placed(d, side, list, skip)
					var m := BattleMap.new(d.rows)
					var used := []
					for e: Array in force:
						var h := m.at(int(e[1]), int(e[2]))
						yes(not h in used, "%s: two units on column %d, row %d" % [id, e[1], e[2]])
						used.append(h)
						yes(m.step_cost(h, h, UnitType.all[UnitType.index(e[0])].foot) > 0, "%s: %s stands in the river" % [id, e[0]])
						yes(side == 1 or [e[1], e[2]] in Force.area(d), "%s: column %d, row %d is in the starting area" % [id, e[1], e[2]])
						yes([float(e[1]), float(e[2])] in d.force.posts[side][e[0]], "%s: there are enough good places for %s" % [id, e[0]])
		for p: Array in Force.area(d):
			var m := BattleMap.new(d.rows)
			yes(m.step_cost(m.at(p[0], p[1]), m.at(p[0], p[1]), false) > 0, "%s: vehicles can start on column %d, row %d" % [id, p[0], p[1]])


func test_any_force_finds_room() -> void:
	for id in MAPS:
		for type: String in Force.choices():
			var types := []
			types.resize(9)
			types.fill(type)
			var b := _battle(id, 0, types)
			var hexes := {}
			for u in b.units:
				hexes[u.hex] = true
			same(hexes.size(), b.units.size(), "%s: nine times %s" % [id, type])


func test_the_player_starts_as_placed() -> void:
	var d := Battle.load_data("halden")
	var force := [["rifles", 5, 4], ["tank", 9, 11], ["mg", 7, 7], ["mg", 7, 8], ["scouts", 6, 6], ["mortar", 5, 9]]
	var b := Force.battle(d, 4, force)
	var mine := b.units.filter(func(u: Unit) -> bool: return u.side == 0)
	same(mine.map(func(u: Unit) -> Array: return [u.type.id, u.hex % b.map.width, u.hex / b.map.width]), force, "the player's units")


func test_the_enemy_takes_each_of_its_lists_and_the_seed_decides() -> void:
	var taken := {}
	for s in 99:
		var b := _battle("halden", s)
		var lists: Array = Force.rules.lists[b.commander.name]
		var at := lists.map(_sorted).find(_types(b, 1))
		yes(at >= 0, "%s takes one of the three lists on seed %d" % [b.commander.name, s])
		taken["%s %d" % [b.commander.name, at]] = true
		same(_state(b), _state(_battle("halden", s)), "the same seed gives the same battle")
		same(_types(_battle("halden", s, ["tank", "tank", "tank", "rifles", "rifles", "rifles"]), 1), _types(b, 1), "the enemy doesn't look at what the player brings")
	same(taken.size(), 9, "every list is used")


func test_nobody_knows_what_the_other_brought() -> void:
	var seen := {}
	for s in 99:
		var b := _battle("ostrel", s)
		for side in 2:
			seen.get_or_add("%d %s" % [side, b.commander.name], {})[JSON.stringify(b.view(side).data)] = true
	for who: String in seen:
		same(seen[who].size(), 1, "the data of a view is the same whichever list it is: " + who)
	var small := _battle("ostrel", 0, ["tank", "tank", "tank", "rifles", "rifles", "rifles"])
	same(JSON.stringify(small.view(1).data), JSON.stringify(_battle("ostrel", 0).view(1).data), "the enemy's data doesn't tell the player's force")
	same((small.view(1).data.player[0] as Array).size(), 9, "only how many units it can be at most")
	same([small.most_enemies(0), small.view(0).most_enemies(0), small.view(1).most_enemies(1)], [8, 8, 9], "the most units that each side can meet")
	same((small.view(0).data.enemy as Array).map(func(l: Array) -> int: return l.size()).max(), 8, "the player knows the largest of the lists")


func test_numbers_of_units_tell_nothing() -> void:
	var highest := 0
	for s in 9:
		for u in _battle("halden", s).units:
			highest = maxi(highest, u.id % 1000)
			yes(u.id >= 1000 * (u.side + 1), "%s has an id from the shuffled ones" % u.name)
	yes(highest > 50, "numbers are not in order: up to %d" % highest)


func test_a_battle_replays_from_its_force_and_orders() -> void:
	var d := Battle.load_data("halden")
	var force := Force.placed(d, 0, MINE)
	var saved: Array = JSON.parse_string(JSON.stringify(force))
	var a := Force.battle(d, 205, force)
	var b := Force.battle(d, 205, saved)
	for t in 3:
		var orders := AI.new().plan(a.view(1), 1, 205, "", a.commander)
		orders.merge(AI.new().plan(a.view(0), 0, 205))
		var again := {}
		for id: int in orders:
			again[id] = Order.from_dict(JSON.parse_string(JSON.stringify((orders[id] as Order).to_dict())))
		a.resolve(orders)
		b.resolve(again)
	same(_state(b), _state(a), "after three turns")


func test_an_ordinary_battle_is_as_before() -> void:
	var b := Battle.create(Battle.load_data("halden"), 0)
	same(b.units.map(func(u: Unit) -> int: return u.id), range(14), "ids in order")
	same(b.units[0].name, "1st Rifles", "the first name")


func test_favourites_are_kept() -> void:
	var path := "user://test_forces.json"
	DirAccess.remove_absolute(path)
	var f := Favourites.new(path)
	f.keep("Rain", MINE)
	f.keep("Iron", ["tank", "tank"])
	f.keep("Iron", ["tank"])
	f.remove("nothing")
	f = Favourites.new(path)
	same(f.names(), ["Rain", "Iron"], "names")
	same(f.of("Rain"), MINE, "a force")
	same(f.of("Iron"), ["tank"], "the same name again replaces it")
	f.remove("Rain")
	same(Favourites.new(path).names(), ["Iron"], "removed")
	FileAccess.open(path, FileAccess.WRITE).store_string("{\"Good\": [\"mg\"], \"Bad\": [\"zeppelin\"], \"Worse\": 3}")
	same(Favourites.new(path).names(), ["Good"], "what can't be read is left out")
	same(Favourites.new(path).of("Good"), ["mg"], "and the rest is kept")
	var broken := Array(DirAccess.get_files_at("user://")).filter(func(n: String) -> bool: return n.begins_with("test_forces.json.broken"))
	yes(not broken.is_empty(), "the unreadable file is put aside")
	for n: String in broken:
		DirAccess.remove_absolute("user://" + n)
	DirAccess.remove_absolute(path)
