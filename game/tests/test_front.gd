extends TestSuite
## The campaign of the long front (issue 109): marching, battles, supply, prisoners, prizes, the end and what each side knows.

const KESTREL := 0
const CORVANE := 1
const SORREL := 2
const BRANNOCK := 3
const OSTREL := 4
const HALDEN := 5


## A campaign with these columns: [side, region, types]. The ids are 0, 1, ... for side 0 and 100, 101, ... for side 1.
func _front(list: Array, seed_number: int = 0) -> Front:
	var data := Front.load_data()
	data.columns = [[], []]
	var n := 0
	for c: Array in list:
		var units: Array = []
		for type: String in c[2]:
			n += 1
			units.append([type, "%d %s" % [n, type]])
		data.columns[c[0]].append({"at": c[1], "units": units})
	return Front.create(data, seed_number)


func _go(list: Array) -> PackedInt32Array:
	return PackedInt32Array(list)


func _foot(n: int) -> Array:
	var units: Array = []
	units.resize(n)
	units.fill("rifles")
	return units


## Ends the battle in this region. lost: names of units that are destroyed.
func _end(f: Front, r: int, won: int, lost: Array = [], strength: int = 10) -> void:
	var left: Array[Dictionary] = [{}, {}]
	for c in f.columns:
		for u: Array in c.units:
			if not u[1] in lost:
				left[c.side][u[1]] = strength
	f.settle(r, won, left)


func _at(f: Front, id: int) -> int:
	return f.column(id).get("at", -1)


func test_the_setup_is_sound() -> void:
	var f := Front.create(Front.load_data(), 0)
	var names := {}
	for c in f.columns + f.away:
		yes((c.units as Array).size() in [2, 3, 4], "columns of 2 to 4")
		same(f.holders[c.at], c.side, "it starts in a region of its own")
		yes(c in f.columns or c.at == f.railhead(c.side), "reserves come to the railhead")
		for u: Array in c.units:
			names[[c.side, u[1]]] = true
	same(names.size(), 20, "ten named units each")
	for u: Array in f.data.recruits:
		for side in 2:
			yes(not names.has([side, u[0 + 1]]), u[1] + " is a new name")
	for r in f.holders.size():
		for to in f.links(r):
			yes(r in f.links(to), "links go both ways")
		var place: Dictionary = f.data.regions[r]
		var map := BattleMap.new(Battle.load_data(place.id).rows)
		var goals: Array = []
		for p: Dictionary in place.get("places", Battle.load_data(place.id).places):
			goals.append_array(p.hexes)
		same((place.roads as Array).size(), f.links(r).size(), place.name + " has an entry for every road")
		for list: Array in place.starts + [place.inside] + place.roads:
			yes(list.size() >= 7, place.name + ": enough room")
			var used := {}
			for h: Array in list:
				var hex := map.at(int(h[0]), int(h[1]))
				yes(not used.has(hex), "%s %s is used once" % [place.name, h])
				used[hex] = true
				for foot: bool in [true, false]:
					var cost: PackedInt32Array = map.flood(hex, foot)[0]
					yes(goals.all(func(g: Array) -> bool: return cost[map.at(int(g[0]), int(g[1]))] < BattleMap.FAR), "%s %s leads to the objective" % [place.name, h])
		for side in 2:
			yes((place.exits[side] as Array).all(func(h: Array) -> bool: return map.edge(side, map.at(int(h[0]), int(h[1])))), place.name + ": exits at the edge")
			var clash: Array = (place.inside as Array).filter(func(h: Array) -> bool: return h in place.starts[side])
			same(clash, [], place.name + ": both sides start apart")


func test_a_column_marches_one_link_and_engines_two() -> void:
	var f := _front([[0, BRANNOCK, _foot(3)], [0, KESTREL, ["tank", "scouts"]], [0, KESTREL, ["tank", "rifles"]], [1, HALDEN, _foot(3)]])
	same([f.problem(f.column(0), _go([OSTREL, CORVANE])), f.problem(f.column(0), _go([HALDEN])), f.problem(f.column(1), _go([CORVANE, OSTREL])), f.problem(f.column(2), _go([CORVANE, OSTREL]))],
		["Too far for one week", "There is no road", "", "Too far for one week"], "problems")
	f.march({0: _go([OSTREL]), 1: _go([CORVANE, OSTREL]), 2: _go([HALDEN])})
	same([_at(f, 0), _at(f, 1), _at(f, 2)], [OSTREL, OSTREL, KESTREL], "places")
	same([f.week, f.holders[OSTREL], f.holders[CORVANE]], [2, 0, -1], "it takes where it ends, not where it passes")


func test_whoever_meets_the_enemy_halfway_stops_there() -> void:
	var f := _front([[0, BRANNOCK, ["tank", "tank"]], [1, HALDEN, _foot(2)], [1, HALDEN, _foot(2)]])
	f.march({0: _go([OSTREL, CORVANE]), 100: _go([OSTREL])})
	same([_at(f, 0), Array(f.fights)], [OSTREL, [OSTREL]], "they fight halfway")


func test_columns_that_leave_by_another_road_do_not_fight() -> void:
	var f := _front([[0, BRANNOCK, _foot(2)], [0, OSTREL, _foot(3)], [1, HALDEN, _foot(3)], [1, HALDEN, _foot(2)]])
	f.holders[OSTREL] = 0
	f.march({1: _go([CORVANE]), 100: _go([OSTREL])})
	same([Array(f.fights), f.holders[OSTREL], f.holders[CORVANE]], [[], 1, 0], "the enemy walks into what it left")


func test_on_the_same_road_the_smaller_side_is_stopped() -> void:
	var f := _front([[0, BRANNOCK, _foot(2)], [0, KESTREL, _foot(2)], [1, CORVANE, _foot(3)], [1, HALDEN, _foot(2)]])
	f.holders[CORVANE] = 1
	f.march({1: _go([CORVANE]), 100: _go([KESTREL])})
	same([_at(f, 1), _at(f, 100), Array(f.fights)], [KESTREL, KESTREL, [KESTREL]], "they fight where the smaller one stands")
	same([f.attacker(KESTREL), f.groups(KESTREL, 0)[0][0]], [1, Front.STOOD], "which defends")
	f = _front([[0, BRANNOCK, _foot(2)], [0, KESTREL, _foot(4)], [1, CORVANE, _foot(3)], [1, HALDEN, _foot(2)]])
	f.holders[CORVANE] = 1
	f.march({1: _go([CORVANE]), 100: _go([KESTREL])})
	same([_at(f, 1), _at(f, 100)], [CORVANE, CORVANE], "the other way round")


func test_exactly_the_units_that_got_there_fight() -> void:
	var f := _front([[0, BRANNOCK, ["rifles", "mg"]], [0, KESTREL, ["tank", "rifles", "mortar"]], [1, HALDEN, _foot(4)]])
	f.columns[0].units[0][2] = 4
	f.march({0: _go([OSTREL]), 1: _go([CORVANE]), 100: _go([OSTREL])})
	same(Array(f.fights), [OSTREL], "one battle")
	same([f.task(OSTREL), f.attacker(OSTREL)], ["take", 1], "nobody holds it, so the larger side has to take it")
	var b := Battle.create(f.scenario(OSTREL), f.battle_seed(OSTREL))
	same(b.units.map(func(u: Unit) -> Array: return [u.side, u.name, u.strength]),
		[[0, "1 rifles", 4], [0, "2 mg", 10], [1, "6 rifles", 10], [1, "7 rifles", 10], [1, "8 rifles", 10], [1, "9 rifles", 10]], "names and strengths")
	yes(not b.units.any(func(u: Unit) -> bool: return u.hex in b.zone), "both march in")
	same([b.conditions.id, b.coming.size(), b.pool[0]], [f.weather(), 0, -1], "weather, nobody late, no supplies")


func test_the_one_who_stood_there_defends_and_a_second_road_comes_late() -> void:
	var f := _front([[0, BRANNOCK, _foot(4)], [0, OSTREL, _foot(3)], [1, CORVANE, _foot(2)], [1, HALDEN, ["tank", "mg", "mortar"]], [1, SORREL, _foot(2)]])
	f.holders[OSTREL] = 0
	f.holders[CORVANE] = 1
	f.march({0: _go([OSTREL]), 100: _go([OSTREL]), 101: _go([OSTREL])})
	same([f.task(OSTREL), f.attacker(OSTREL)], ["take", 1], "the holder defends")
	var b := Battle.create(f.scenario(OSTREL), f.battle_seed(OSTREL))
	yes(b.units.filter(func(u: Unit) -> bool: return u.side == 0).all(func(u: Unit) -> bool: return b.map.gap(u.hex, b.zone[0]) <= 1 or b.map.gap(u.hex, b.zone[1]) <= 1 or u.hex in b.zone), "inside")
	same(b.units.size(), 6, "three and three at the start")
	same(b.coming.map(func(g: Dictionary) -> Array: return [g.side, g.turn, g.from, g.units.size()]), [[0, 4, "Brannock", 4], [1, 4, "Corvane", 2]], "the others on turn 4")
	yes(Array(b.coming[0].area).all(func(h: int) -> bool: return h % b.map.width <= 2), "on the side of their road")
	yes(Array(b.coming[1].area).all(func(h: int) -> bool: return h / b.map.width <= 1), "and from the north")


func test_far_fewer_units_delay_or_break_out() -> void:
	var f := _front([[0, BRANNOCK, _foot(2)], [0, KESTREL, _foot(1)], [1, CORVANE, _foot(3)], [1, HALDEN, _foot(1)]])
	f.holders[CORVANE] = 1
	f.march({100: _go([KESTREL])})
	same([f.task(KESTREL), f.attacker(KESTREL)], ["delay", 1], "a way back over Brannock")
	var b := Battle.create(f.scenario(KESTREL), 0)
	same([b.need(), b.map.edge(0, b.exits[0]), b.places.size()], [2, true, 0], "half of the three have to get past, over the edge of side 0")
	f = _front([[0, BRANNOCK, _foot(2)], [0, CORVANE, _foot(1)], [1, SORREL, _foot(3)], [1, HALDEN, _foot(1)]])
	f.holders[CORVANE] = 0
	f.holders[KESTREL] = -1
	f.march({100: _go([CORVANE])})
	same([f.task(CORVANE), f.attacker(CORVANE)], ["break out", 0], "no way back")
	b = Battle.create(f.scenario(CORVANE), 0)
	same([b.need(), b.map.edge(1, b.exits[0])], [1, true], "over the far edge")
	f = _front([[0, BRANNOCK, _foot(1)], [1, OSTREL, _foot(3)], [1, HALDEN, _foot(1)]])
	f.holders[OSTREL] = 1
	f.march({0: _go([OSTREL])})
	same(f.task(OSTREL), "break out", "too few to attack")


func test_every_task_can_be_played_on_every_region() -> void:
	for r in 6:
		for n: Array in [[4, 4], [2, 5], [5, 2]]:
			for holder in 2:
				var f := _front([[0, r, _foot(n[0])], [1, r, _foot(n[1])]])
				f.holders[r] = holder
				f.columns[1 - holder].road = f.links(r)[0]
				var b := Battle.create(f.scenario(r), 0)
				var used := {}
				for u in b.units:
					used[u.hex] = true
				same([b.units.size(), used.size()], [n[0] + n[1], n[0] + n[1]], "%s %s: a hex each" % [f.region_name(r), n])
				b.resolve({})
				same(b.winner, -1, "%s %s: not over at once" % [f.region_name(r), n])


func test_survivors_of_a_battle() -> void:
	var b := field({}, {})
	for i in 3:
		put(b, 0, "rifles", 2, i).name = "%d" % i
	put(b, 1, "rifles", 9, 9).name = "4"
	b.units[0].strength = 0
	b.units[0].alive = false
	b.units[1].strength = 3
	b.units[1].alive = false
	b.coming = [{"side": 1, "turn": 9, "units": [Battle._make(9, 1, UnitType.TANK)]}]
	same(Front.survivors(b), [{"1": 3, "2": 10}, {"4": 10, "Tanks": 10}] as Array[Dictionary], "who left the map or came too late lives")


func test_the_beaten_go_back_and_the_winner_holds() -> void:
	var f := _front([[0, KESTREL, _foot(3)], [0, BRANNOCK, _foot(2)], [1, SORREL, _foot(3)], [1, HALDEN, _foot(2)]])
	f.march({0: _go([CORVANE]), 100: _go([CORVANE])})
	_end(f, CORVANE, 0, ["1 rifles", "6 rifles"], 5)
	same([_at(f, 0), _at(f, 100), f.holders[CORVANE], f.week], [CORVANE, SORREL, 0, 2], "after the battle")
	same([f.column(0).units.size(), f.sizes[1]], [2, 4], "without who was destroyed")
	same(f.column(0).units[0][2], 8, "and 3 stronger in supply")


func test_cut_off_units_recover_nothing() -> void:
	var f := _front([[0, BRANNOCK, _foot(3)], [1, HALDEN, _foot(3)], [1, CORVANE, _foot(2)]])
	f.holders = PackedInt32Array([0, 1, 0, 0, 0, 1])
	for c in f.columns:
		for u: Array in c.units:
			u[2] = 5
	same([Array(f.supplied(0)), Array(f.supplied(1))], [[BRANNOCK, KESTREL, OSTREL], [HALDEN]], "what is linked to the railhead")
	f.march({})
	same([f.column(0).units[0][2], f.column(100).units[0][2], f.column(101).units[0][2]], [8, 8, 5], "strength")


func test_beaten_without_a_way_back_is_captured_and_returns_once() -> void:
	var f := _front([[0, KESTREL, _foot(4)], [0, BRANNOCK, _foot(4)], [1, CORVANE, _foot(4)], [1, HALDEN, _foot(4)]])
	f.holders = PackedInt32Array([0, 1, 0, 0, 0, 1])
	f.march({0: _go([CORVANE])})
	_end(f, CORVANE, 0, ["9 rifles"])
	same([f.column(100), f.away.size(), f.sizes[1], f.week], [{}, 1, 4, 2], "captured in week 1")
	f.march({})
	same(_at(f, 100), -1, "still away in week 2")
	f.march({})
	same([f.week, _at(f, 100), f.column(100).units.map(func(u: Array) -> int: return u[2])], [4, HALDEN, [5, 5, 5]], "back for week 4, at half strength")
	f.column(100).at = CORVANE
	f.holders[CORVANE] = 1
	f.march({0: _go([KESTREL])})
	f.week = 4
	f.winner = -1
	f.column(100).at = CORVANE
	f.holders = PackedInt32Array([0, 1, 0, 0, 0, 1])
	f.march({0: _go([CORVANE])})
	_end(f, CORVANE, 0)
	same([f.column(100), f.away.size()], [{}, 0], "the second time for good")


func test_who_breaks_out_is_not_captured() -> void:
	var f := _front([[0, CORVANE, _foot(2)], [0, BRANNOCK, _foot(3)], [1, SORREL, _foot(5)], [1, HALDEN, _foot(1)]])
	f.holders = PackedInt32Array([1, 0, 1, 0, 1, 1])
	f.march({100: _go([CORVANE])})
	same(f.task(CORVANE), "break out", "cut off")
	_end(f, CORVANE, 0)
	same([_at(f, 0), f.holders[CORVANE]], [BRANNOCK, 1], "it reaches its own side, and the region is lost")


func test_the_railway_brings_a_unit_while_there_is_room() -> void:
	var f := _front([[0, CORVANE, _foot(2)], [0, BRANNOCK, _foot(3)], [1, HALDEN, _foot(4)]])
	f.holders[CORVANE] = 0
	f.march({})
	same([f.sizes[0], f.column(1).units[-1][1]], [6, f.data.recruits[0][1]], "a new unit at the railhead, in a column with room")
	f.march({})
	same([f.sizes[0], f.columns_in(BRANNOCK, 0).size()], [7, 2], "or in a new column")
	f.holders[KESTREL] = 1
	f.march({})
	same(f.sizes[0], 7, "not while the railway is cut off")
	f = _front([[0, CORVANE, _foot(4)], [0, BRANNOCK, _foot(6)], [1, HALDEN, _foot(4)]])
	f.holders[CORVANE] = 0
	f.march({})
	same(f.sizes[0], 10, "never more than ten")


func test_the_radio_post_tells_where_one_column_goes() -> void:
	var f := _front([[0, OSTREL, _foot(2)], [0, BRANNOCK, _foot(2)], [1, HALDEN, _foot(3)]])
	same(f.radio(0, {100: _go([SORREL])}), {}, "not without the post")
	f.holders[OSTREL] = 0
	same(f.radio(0, {100: _go([SORREL])}), {"column": 100, "at": HALDEN, "path": _go([SORREL])}, "with it")
	same([f.radio(0, {}).path, f.radio(1, {})], [_go([]), {}], "it stays, and the other side hears nothing")


func test_a_lone_unit_joins_another_column() -> void:
	var f := _front([[0, KESTREL, _foot(1)], [0, KESTREL, _foot(4)], [0, KESTREL, _foot(3)], [0, BRANNOCK, _foot(1)], [1, HALDEN, _foot(4)]])
	f.march({})
	same([f.column(0), f.column(1).units.size(), f.column(2).units.size(), f.column(3).units.size()], [{}, 4, 4, 1], "where there is room")


func test_holding_the_railhead_for_two_weeks_wins() -> void:
	var f := _front([[0, BRANNOCK, ["tank", "tank"]], [0, BRANNOCK, _foot(2)], [1, SORREL, _foot(3)]])
	f.march({0: _go([OSTREL, HALDEN])})
	same([f.winner, f.week], [-1, 2], "one week is not enough")
	f.march({0: _go([OSTREL]), 100: _go([HALDEN])})
	same([f.winner, f.fallen[1]], [-1, 0], "it was taken back")
	f = _front([[0, KESTREL, _foot(3)], [1, HALDEN, _foot(2)], [1, OSTREL, _foot(2)]])
	f.march({101: _go([BRANNOCK])})
	f.march({})
	same(f.winner, 1, "Brannock")
	f = _front([[0, KESTREL, _foot(3)], [1, HALDEN, _foot(2)], [1, OSTREL, _foot(2)]])
	f.holders = PackedInt32Array([0, 0, 0, 0, 0, 1])
	f.week = 5
	f.march({101: _go([BRANNOCK])})
	same(f.winner, 1, "in the last week at once, whoever holds more")


func test_reserves_arrive_at_the_railhead() -> void:
	var data := Front.load_data()
	data.columns = [[{"at": BRANNOCK, "units": [["rifles", "1st Rifles"]]}, {"at": BRANNOCK, "week": 3, "units": [["tank", "1st Tanks"], ["tank", "2nd Tanks"]]}], [{"at": HALDEN, "units": [["rifles", "1st Rifles"], ["rifles", "2nd Rifles"], ["mg", "1st Machine gun"], ["mg", "2nd Machine gun"]]}]]
	var f := Front.create(data, 0)
	f.march({})
	same([f.week, f.winner, f.sizes[0]], [2, -1, 1], "one against four isn't lost while more units come")
	f.march({})
	same([f.week, _at(f, 1), f.column(1).units[0][2]], [3, BRANNOCK, 10], "there to march in week 3, at full strength")


func test_after_the_last_week_it_counts_who_holds_more() -> void:
	for extra: Array in [[OSTREL, 0], [-1, 1]]:
		var f := _front([[0, BRANNOCK, _foot(3)], [1, HALDEN, _foot(3)]])
		if extra[0] >= 0:
			f.holders[extra[0]] = 0
		for week in 5:
			same(f.winner, -1, "week %d" % week)
			f.march({})
		same([f.winner, f.week], [extra[1], 5], "all equal is not enough for side 0")
	var g := _front([[0, BRANNOCK, _foot(4)], [1, HALDEN, _foot(3)]])
	g.week = 5
	g.march({})
	same(g.winner, 0, "with as many regions, more units")


func test_it_ends_when_a_side_can_no_longer_win() -> void:
	var f := _front([[0, KESTREL, _foot(4)], [0, BRANNOCK, _foot(3)], [1, SORREL, _foot(4)], [1, HALDEN, _foot(2)]])
	f.march({0: _go([CORVANE]), 100: _go([CORVANE])})
	_end(f, CORVANE, 0, ["8 rifles", "9 rifles", "10 rifles", "11 rifles"])
	same(f.winner, 0, "two against seven")
	f = _front([[0, KESTREL, _foot(4)], [0, BRANNOCK, _foot(3)], [1, CORVANE, _foot(4)], [1, HALDEN, _foot(2)]])
	f.holders = PackedInt32Array([0, 1, 0, 0, 0, 1])
	f.march({0: _go([CORVANE])})
	_end(f, CORVANE, 0)
	same(f.winner, -1, "not while the prisoners still come back")


func test_a_side_sees_only_neighbouring_regions() -> void:
	var f := _front([[0, BRANNOCK, _foot(2)], [1, OSTREL, _foot(2)], [1, SORREL, _foot(3)], [1, HALDEN, _foot(2)]], 77)
	f.away.append({"id": 109, "side": 1, "units": [], "back": 9, "caught": 1})
	same(Array(f.in_sight(0)), [KESTREL, CORVANE, BRANNOCK, OSTREL], "next to what it holds")
	var v := f.view(0)
	same(v.columns.map(func(c: Dictionary) -> int: return c.id), [0, 100], "only the column in sight")
	same([v.seed_value, v.away.size(), v.viewer, v.sizes[1]], [0, 0, 0, 7], "no seed, nothing about columns that are away, but how many units there are")
	var g := f.copy()
	g.columns[2].at = HALDEN
	same(g.view(0).to_dict(), v.to_dict(), "what it can't see changes nothing")
	same(FrontAI.new().plan(g.view(0), 0, 5), FrontAI.new().plan(v, 0, 5), "also not in the plan of the computer")


func test_save_and_load_in_the_middle_of_a_week() -> void:
	var f := Front.create(Front.load_data(), 12)
	f.march({0: _go([OSTREL]), 1: _go([CORVANE]), 100: _go([OSTREL]), 101: _go([CORVANE])})
	same(f.fights.size(), 2, "two battles to fight")
	var g := Front.from_dict(f.data, JSON.parse_string(JSON.stringify(f.to_dict())))
	same(g.to_dict(), f.to_dict(), "the same after JSON")
	for x: Front in [f, g]:
		while not x.fights.is_empty():
			var end := FrontAI.guess(x, x.fights[0], 30)
			x.settle(x.fights[0], end.won, end.left)
	same([g.to_dict(), g.sizes], [f.to_dict(), f.sizes], "and it goes on in the same way")
	same(f.copy().to_dict(), f.to_dict(), "a copy too")


func test_the_same_seed_is_the_same_campaign() -> void:
	var ends: Array[Dictionary] = []
	for i in 2:
		var f := Front.create(Front.load_data(), 3)
		while f.winner < 0 and f.week < 3:
			var orders := FrontAI.new().plan(f.view(0), 0, 3)
			orders.merge(FrontAI.new().plan(f.view(1), 1, 3))
			for c in f.columns:
				same(f.problem(c, orders.get(c.id, _go([]))), "", "an order that can be carried out")
			f.march(orders)
			while not f.fights.is_empty():
				var end := FrontAI.guess(f, f.fights[0], 60)
				f.settle(f.fights[0], end.won, end.left)
		ends.append(f.to_dict())
	same(ends[0], ends[1], "ends")


func test_the_computer_guards_its_railhead_and_takes_an_open_one() -> void:
	var f := _front([[0, BRANNOCK, _foot(2)], [1, OSTREL, _foot(4)], [1, HALDEN, _foot(1)]])
	f.holders[OSTREL] = 1
	for s in 5:
		same(FrontAI.new().plan(f.view(0), 0, s).get(0, _go([])), _go([]), "the enemy is next door")
	f = _front([[0, BRANNOCK, _foot(3)], [0, OSTREL, _foot(3)], [1, SORREL, _foot(3)]])
	f.holders[OSTREL] = 0
	same(FrontAI.new().plan(f.view(0), 0, 1)[1], _go([HALDEN]), "Halden is empty")


func test_the_battles_of_a_week_do_not_change_each_other() -> void:
	var f := _front([[0, KESTREL, _foot(1)], [0, BRANNOCK, _foot(3)], [1, CORVANE, _foot(3)], [1, OSTREL, _foot(3)]])
	f.holders[CORVANE] = 1
	f.march({100: _go([KESTREL]), 101: _go([BRANNOCK])})
	same([f.task(KESTREL), f.attacker(KESTREL)], ["break out", 0], "surrounded")
	var before := f.scenario(KESTREL)
	_end(f, BRANNOCK, 0, ["8 rifles", "9 rifles", "10 rifles"])
	same([f.task(KESTREL), f.attacker(KESTREL), f.scenario(KESTREL)], ["break out", 0, before], "also when the way back opens during the battle")
	var g := Front.from_dict(f.data, JSON.parse_string(JSON.stringify(f.to_dict())))
	same(g.scenario(KESTREL), before, "and in a save")


func test_splitting_and_joining_columns() -> void:
	var f := _front([[0, BRANNOCK, _foot(4)], [0, BRANNOCK, _foot(3)], [0, KESTREL, _foot(2)], [1, HALDEN, _foot(4)]])
	same([f.regroup_problem(0, ["1 rifles"], -1), f.regroup_problem(1, ["5 rifles", "6 rifles"], -1), f.regroup_problem(1, ["5 rifles", "6 rifles", "7 rifles"], -1)],
		["A column has at least 2 units", "A column has at least 2 units", "Some units have to stay behind"], "too small")
	same([f.regroup_problem(1, ["5 rifles"], 0), f.regroup_problem(1, ["5 rifles", "6 rifles", "7 rifles"], 2), f.regroup_problem(0, ["1 rifles"], 1), f.regroup_problem(0, ["1 rifles", "2 rifles"], -1)],
		["A column has at most 4 units", "They have to be in the same region", "", ""], "others")
	f.column(0).caught = 1
	f.regroup(0, ["1 rifles", "2 rifles"], -1)
	same(f.columns_in(BRANNOCK, 0).map(func(c: Dictionary) -> Array: return [c.id, c.units.size(), c.caught]), [[0, 2, 1], [1, 3, 0], [3, 2, 1]], "split")
	f.regroup(0, ["3 rifles", "4 rifles"], 3)
	same([f.column(0), f.column(3).units.map(func(u: Array) -> String: return u[1])], [{}, ["1 rifles", "2 rifles", "3 rifles", "4 rifles"]], "and joined")
	f.regroup(3, ["1 rifles"], 1)
	same([f.column(1).units.size(), f.column(1).caught], [4, 1], "one unit to another column")
	f.regroup(1, ["5 rifles"], 3)
	same([f.column(3).units.size(), f.sizes[0]], [4, 9], "nobody is lost")


func test_the_news_of_a_week_tells_no_secrets() -> void:
	var f := _front([[0, KESTREL, _foot(3)], [0, BRANNOCK, _foot(2)], [1, SORREL, _foot(3)], [1, HALDEN, _foot(2)]])
	f.march({0: _go([CORVANE]), 100: _go([CORVANE])})
	_end(f, CORVANE, 0, ["1 rifles", "6 rifles"])
	var kinds := func(side: int) -> Array: return f.news(side).map(func(e: Dictionary) -> String: return e.t)
	same(kinds.call(0), ["march", "battle", "taken", "retreat", "recruit"], "the enemy's retreat to Sorrel is in sight of Corvane")
	same(f.news(0)[1].lost, [["1 rifles"], ["6 rifles"]], "who was lost")
	same(kinds.call(1), ["march", "battle", "taken", "retreat"], "the other side hears of no new unit")
	f.holders = PackedInt32Array([0, 1, 1, 0, 1, 1])
	f.columns = [f.column(1), f.column(100), f.column(101)]
	f.events = [{"t": "retreat", "column": 100, "from": CORVANE, "to": SORREL}, {"t": "arrived", "column": 101, "side": 1, "region": HALDEN}, {"t": "march", "column": 101, "from": HALDEN, "to": SORREL}, {"t": "captured", "column": 1, "side": 0, "region": OSTREL, "units": 2}]
	same(kinds.call(0), ["captured"], "nothing about the enemy out of sight")


func test_it_says_why_it_is_over() -> void:
	var f := _front([[0, KESTREL, _foot(3)], [1, HALDEN, _foot(2)], [1, OSTREL, _foot(2)]])
	f.march({101: _go([BRANNOCK])})
	f.march({})
	same([f.winner, f.reason()], [1, "railhead"], "Brannock")
	f = _front([[0, BRANNOCK, _foot(4)], [1, HALDEN, _foot(1)]])
	f.march({})
	same([f.winner, f.reason()], [0, "hopeless"], "one against four")
	f = _front([[0, BRANNOCK, _foot(4)], [1, HALDEN, _foot(3)]])
	f.week = 5
	f.march({})
	same([f.winner, f.reason()], [0, "count"], "more units")


func test_the_computer_fights_a_battle_by_the_real_rules() -> void:
	var f := _front([[0, KESTREL, _foot(2)], [1, SORREL, _foot(2)]], 4)
	f.march({0: _go([CORVANE]), 100: _go([CORVANE])})
	var ends: Array = []
	for i in 2:
		var auto := AutoBattle.new(f, CORVANE)
		auto.play()
		ends.append([auto.won, auto.left, auto.turn])
	yes(ends[0][0] in [0, 1] and ends[0][2] > 1, "somebody wins: %s" % [ends[0]])
	same(ends[1], ends[0], "the same again, so it can start over after leaving the game")
	f.settle(CORVANE, ends[0][0], ends[0][1])
	same([f.fights.size(), f.week], [0, 1 if f.winner >= 0 else 2], "and the week goes on, unless that decided the campaign")
	var auto := AutoBattle.new(_front([[0, KESTREL, _foot(2)], [1, KESTREL, _foot(2)]]), KESTREL)
	auto.stop = true
	auto.play()
	same(auto.won, -1, "it can be stopped")
