extends TestSuite
## Survivors of a unit that is lost (design, section 4): who picks them up, what that gives, and what each side knows.


## Far away, so that nobody has lost.
func _spare(b: Battle) -> void:
	put(b, 0, "rifles", 0, 11, 3)
	put(b, 1, "rifles", 15, 11, 0)


## A unit that has just been destroyed here.
func _lose(b: Battle, side: int, c: int, r: int, cut: int = 0, seen: bool = true) -> Unit:
	var u := put(b, side, "rifles", c, r)
	u.name = "3rd Rifles"
	u.cut = cut
	b._on = PackedInt32Array()
	b._on.resize(b.map.count)
	b._hurt(u, 10, b.units.find(u), seen)
	return u


func _to(b: Battle, c: int, r: int) -> Order:
	return Order.along(way(b, [Vector2i(c, r)]))


func test_survivors_lie_for_two_turns() -> void:
	var b := field()
	_spare(b)
	var foe := put(b, 1, "rifles", 7, 5)
	foe.strength = 1
	put(b, 0, "tank", 5, 5)
	b.resolve({})
	same([foe.alive, b.wounded.keys(), b.wounded[foe.id].hex], [false, [foe.id], foe.hex], "they lie where it stood")
	var there: Array = []
	for t in 2:
		b.resolve({})
		there.append(b.wounded.size())
	same(there, [1, 0], "two turns after the one in which it was lost")


func test_who_left_the_map_has_no_survivors() -> void:
	var b := field()
	_spare(b)
	var mine := put(b, 0, "rifles", 0, 5)
	mine.broken = true
	mine.suppression = 16
	b.resolve({})
	same([mine.alive, b.wounded], [false, {}], "it fled")


func test_your_own_make_a_unit_stronger() -> void:
	for strength: int in [5, 9, 10]:
		var b := field()
		_spare(b)
		var lost := _lose(b, 0, 6, 5)
		var mine := put(b, 0, "tank", 5, 5)
		mine.strength = strength
		b.resolve({mine.id: _to(b, 6, 5)})
		same([mine.strength, lost.saved, b.wounded, b.wounded_seen[0]], [mini(10, strength + 2), true, {}, {}], "from %d" % strength)


func test_passing_by_is_not_enough() -> void:
	var b := field()
	_spare(b)
	_lose(b, 0, 6, 5)
	var mine := put(b, 0, "tank", 5, 5)
	b.resolve({mine.id: Order.along(way(b, [Vector2i(6, 5), Vector2i(7, 5)]))})
	same(b.wounded.size(), 1, "it has to end its turn there")


func test_broken_and_pinned_units_pick_up_nobody() -> void:
	for state: String in ["pinned", "broken"]:
		var b := field()
		_spare(b)
		_lose(b, 0, 6, 5)
		var mine := put(b, 0, "rifles", 6, 5)
		mine.suppression = 7
		if state == "broken":
			b.map = BattleMap.new(range(12).map(func(r: int) -> String: return "......v........." if r == 5 else "~~~~~~~~~~~~~~~~"), b.conditions)
			mine.hex = b.map.at(6, 5)
			mine.suppression = 16
			mine.broken = true
		b.resolve({})
		same(b.wounded.size(), 1, state)
	var b := field()
	_spare(b)
	_lose(b, 0, 6, 5)
	var mine := put(b, 0, "rifles", 6, 5)
	mine.suppression = 6
	b.resolve({})
	b.resolve({})
	same([b.wounded.size(), mine.strength], [0, 10], "a turn later they can")


func test_prisoners_tell_where_the_two_nearest_unknown_enemies_are() -> void:
	var b := field({}, {}, "night")
	var mine := put(b, 0, "rifles", 5, 5)
	_lose(b, 1, 6, 5)
	var seen := put(b, 1, "rifles", 9, 5)
	var near := put(b, 1, "mg", 12, 5)
	var next := put(b, 1, "rifles", 14, 5)
	var far := put(b, 1, "tank", 15, 10)
	b.look()
	same(b.known[0].keys(), [seen.id], "only one enemy is in sight")
	b.resolve({mine.id: _to(b, 6, 5)})
	var ids: Array = b.known[0].keys()
	ids.sort()
	same(ids, [seen.id, near.id, next.id], "and then two more, not %d" % far.id)
	var s: Sighting = b.known[0][near.id]
	same([s.hex, s.kind, s.told and s.prisoners, s.seen, s.strength, s.name], [near.hex, -1, true, false, 10, ""], "where, and nothing else")
	var v := b.view(0).unit(near.id)
	same([v.kind, v.name], [UnitType.RIFLES, "Unknown unit"], "a guess in the view")
	near.type = UnitType.all[UnitType.TANK]
	near.strength = 2
	var w := b.view(0).unit(near.id)
	same([w.kind, w.strength], [v.kind, v.strength], "that does not follow from the truth")
	same(mine.strength, 10, "they don't make you stronger")


func test_a_told_contact_ages_like_any_other() -> void:
	var b := field({}, {"turns": 14}, "night")
	var mine := put(b, 0, "rifles", 5, 5)
	var foe := put(b, 1, "rifles", 14, 5)
	_lose(b, 1, 6, 5)
	b.resolve({mine.id: _to(b, 6, 5)})
	var turns := 0
	while b.known[0].has(foe.id) and turns < 9:
		b.resolve({})
		turns += 1
	same(turns, Battle.MEMORY + 1, "turns on the map")


func test_who_was_cut_off_falls_into_enemy_hands_at_once() -> void:
	for cut: int in [0, 1]:
		var b := field({}, {}, "night")
		_spare(b)
		var foe := put(b, 1, "rifles", 7, 5)
		foe.strength = 1
		foe.cut = cut
		put(b, 0, "tank", 5, 5)
		var hidden := put(b, 1, "rifles", 14, 5)
		b.resolve({})
		same([foe.alive, b.wounded.size(), b.known[0].has(hidden.id)], [false, 1 - cut, cut == 1], "cut off: %d" % cut)
	for watched: bool in [true, false]:
		var b := field({}, {}, "night")
		b.turn = 3
		_spare(b)
		if watched:
			put(b, 0, "rifles", 6, 5)
		var gone := put(b, 1, "rifles", 7, 5)
		b._prisoners = []
		gone.cut = 1
		gone.broken = true
		gone.suppression = 16
		var none := PackedByteArray()
		none.resize(b.map.count)
		var all := none.duplicate()
		all.fill(1)
		b._check_ways_home([none, all] as Array[PackedByteArray])
		same([gone.alive, b._prisoners, b.wounded], [false, [[0, gone.hex]] if watched else [], {}], "a unit that surrenders too, seen: %s" % watched)


func test_nobody_takes_prisoners_from_a_loss_that_nobody_saw() -> void:
	for seen: bool in [true, false]:
		var b := field()
		_lose(b, 1, 14, 5, 1, seen)
		var screen := BattleScreen.new()
		screen.battle = b
		var told := b.events.filter(screen._witnessed)
		same([b._prisoners.size(), b.wounded.size(), told.size()], [1, 0, 2] if seen else [0, 0, 0], "seen: %s" % seen)
		screen.free()


func test_a_gun_and_survivors_on_one_hex() -> void:
	var b := field()
	_spare(b)
	var foe := put(b, 1, "mg", 6, 5)
	foe.strength = 1
	b._on = PackedInt32Array()
	b._on.resize(b.map.count)
	b._hurt(foe, 5, 2, true)
	same([b.guns.keys(), b.wounded.keys()], [[foe.hex], [foe.id]], "both lie there")
	var hidden := put(b, 1, "rifles", 15, 1)
	var mine := put(b, 0, "rifles", 6, 5)
	mine.strength = 5
	_lose(b, 0, 6, 5)
	b.known = [{}, {}]
	b.resolve({mine.id: Order.man()})
	same([mine.kind, b.guns.size(), b.wounded.size(), mine.strength], [UnitType.MG, 0, 0, 7], "whoever mans the gun picks up everybody in the same turn")
	yes(b.known[0].has(hidden.id), "of both sides")


func test_you_know_your_own_and_see_the_enemys() -> void:
	var b := field({Vector2i(8, 5): "f"})
	var scout := put(b, 0, "rifles", 6, 5)
	put(b, 1, "rifles", 15, 11, 0)
	var foe := _lose(b, 1, 8, 5)
	var mine := _lose(b, 0, 8, 5)
	b.look()
	same([b.view(0).wounded.keys(), b.view(1).wounded.keys()], [[mine.id, foe.id], [foe.id]], "nearby you see both, and the enemy knows only its own")
	scout.hex = b.map.at(0, 5)
	b.look()
	same(b.view(0).wounded.keys(), [mine.id], "out of sight only your own")
	b.wounded.erase(mine.id)
	b.look()
	same(b.view(0).wounded.keys(), [mine.id], "you don't notice that the enemy took them")
	scout.hex = b.map.at(6, 5)
	b.look()
	same(b.view(0).wounded.keys(), [foe.id], "until you see the hex")


func test_the_forecast_tells() -> void:
	var b := field()
	_spare(b)
	_lose(b, 0, 6, 5)
	_lose(b, 1, 6, 7)
	var one := put(b, 0, "rifles", 5, 5)
	one.strength = 6
	var two := put(b, 0, "rifles", 5, 7)
	b.look()
	var f := Forecast.make(b, 0, {one.id: _to(b, 6, 5), two.id: _to(b, 6, 7)}, {}, {})
	same([f.outcomes.get(one.id), f.outcomes.get(two.id)], ["Picks up survivors", "Takes prisoners"], "in a word")
	same(f.reasons.get(one.id), "Forecast: picks up the survivors of 3rd Rifles at the end of this turn, and gets 2 strength.", "your own")
	same(f.reasons.get(two.id), "Forecast: takes the survivors prisoner. They tell where up to 2 more enemies are.", "the enemy's, without their number")
	put(b, 1, "rifles", 8, 5, 3).suppression = 6
	b.look()
	f = Forecast.make(b, 0, {one.id: _to(b, 6, 5)}, {}, {})
	same([f.outcomes.get(one.id), f.after.unit(one.id).strength], ["-3, picks up survivors", 5], "with losses")


func test_the_forecast_does_not_know_that_they_are_gone() -> void:
	var said: Array = []
	for there: bool in [true, false]:
		var b := field({Vector2i(9, 5): "f"})
		_spare(b)
		var lost := _lose(b, 0, 9, 5)
		var mine := put(b, 0, "tank", 5, 5)
		b.look()
		b.known = [{}, {}]
		if not there:
			b.wounded.erase(lost.id)
		var f := Forecast.make(b, 0, {mine.id: Order.along(way(b, [Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5), Vector2i(9, 5)]))}, {}, {})
		said.append([f.outcomes, f.reasons, Array(f.lines)])
	same(said[1], said[0], "the same forecast")


## What a screen that isn't shown keeps of a turn in which the enemy may take your survivors.
func _screen_of(watched: bool, takes: bool) -> Array:
	var b := field()
	put(b, 0, "scouts", 9, 7) if watched else put(b, 0, "scouts", 0, 0, 2)
	var foe := put(b, 1, "rifles", 14, 5)
	var lost := _lose(b, 0, 13, 5)
	b.look()
	var screen := BattleScreen.new()
	screen.battle = b
	screen.board = Board.new()
	screen.board.map = b.map
	screen._traces = Traces.new()
	screen._run({foe.id: _to(b, 13, 5) if takes else _to(b, 15, 5)})
	screen.board.play(screen._frames, screen._story)
	var kept := [screen._story.any(func(e: Dictionary) -> bool: return e.t == "picked_up"), screen._tell([]), screen.board.litters, screen.board.length(), b.wounded_seen[0].has(lost.id)]
	screen.board.free()
	screen._traces.free()
	screen.free()
	return kept


func test_the_playback_does_not_tell_who_took_them_out_of_sight() -> void:
	same(_screen_of(false, true), _screen_of(false, false), "report, survivors and length are the same")
	var seen := _screen_of(true, true)
	same([seen[0], seen[1], seen[4]], [true, "Last turn: the enemy captured survivors of 3rd Rifles", false], "in sight you do see it")


func test_each_commander_has_his_own_way() -> void:
	var b := field({}, {"attacker": 0, "turns": 14, "places": [{"name": "Halden", "hexes": [[13, 1]]}]})
	put(b, 0, "tank", 0, 9)
	put(b, 1, "rifles", 13, 1)
	var near := put(b, 1, "rifles", 9, 7)
	_lose(b, 1, 9, 5)
	b.look()
	var leaders: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
	var goes := {}
	for leader: Dictionary in leaders:
		var ai := AI.new()
		ai.plan(b.view(1), 1, 0, "", leader)
		var o: Order = ai._go_to_survivors({}).get(near.id)
		goes[(leader.name as String).get_slice(" ", 1)] = -1 if o == null else b.map.gap(o.path[-1], b.map.at(9, 5))
	same(goes, {"Varrick": -1, "Oslin": 0, "Threll": 1}, "how far from them the nearest unit goes")
	near.hex = b.map.at(9, 6)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0, "", leaders[2])
	same((ai._go_to_survivors({}).get(near.id) as Order).type, Order.AMBUSH, "Threll waits there")


func test_the_ai_knows_only_the_survivors_it_sees() -> void:
	var stories: Array[String] = []
	for there: bool in [false, true]:
		var b := field({Vector2i(8, 8): "f"})
		put(b, 0, "rifles", 0, 0)
		put(b, 1, "rifles", 13, 8)
		if there:
			b.units.erase(_lose(b, 0, 8, 8))
		b.look()
		var orders := AI.new().plan(b.view(1), 1, 0)
		stories.append(str(orders.keys().map(func(id: int) -> Dictionary: return orders[id].to_dict())))
	same(stories[1], stories[0], "the same plan")


func test_a_copy_plays_the_same() -> void:
	var b := field()
	_spare(b)
	_lose(b, 0, 6, 5)
	var mine := put(b, 0, "tank", 5, 5)
	mine.strength = 5
	var c := b.copy()
	for x: Battle in [b, c]:
		x.resolve({mine.id: _to(b, 6, 5)})
	same([c.unit(mine.id).strength, c.wounded, c.unit(2).saved], [7, {}, true], "also with survivors")


func _campaign() -> Front:
	var data := Front.load_data()
	data.columns = [[{"at": 0, "units": [["rifles", "1st Rifles"], ["rifles", "2nd Rifles"], ["rifles", "3rd Rifles"]]}, {"at": 3, "units": [["mg", "1st Machine gun"], ["mg", "2nd Machine gun"]]}],
		[{"at": 2, "units": [["rifles", "1st Rifles"], ["rifles", "2nd Rifles"], ["rifles", "3rd Rifles"]]}, {"at": 5, "units": [["mg", "1st Machine gun"], ["mg", "2nd Machine gun"]]}]]
	return Front.create(data, 0)


func _fight(f: Front, saved: Array) -> void:
	f.march({0: PackedInt32Array([1]), 100: PackedInt32Array([1])})
	var left: Array[Dictionary] = [{"1st Rifles": 8, "2nd Rifles": 8}, {"1st Rifles": 8}]
	for side: int in saved:
		left[side]["3rd Rifles"] = 0
	f.settle(1, 0, left)


func test_in_a_campaign_they_live_on() -> void:
	var b := field()
	_spare(b)
	var lost := _lose(b, 0, 6, 5)
	var mine := put(b, 0, "tank", 5, 5)
	b.resolve({mine.id: _to(b, 6, 5)})
	same(Front.survivors(b)[0].get(lost.name), 0, "the battle passes them on")
	var f := _campaign()
	_fight(f, [0])
	same([f.week, f.column(0).units.size(), f.away.map(func(c: Dictionary) -> Array: return c.units)], [2, 2, [[["rifles", "3rd Rifles", 3, 1, ""]]]], "away in week 2")
	var saved := Front.from_dict(f.data, JSON.parse_string(JSON.stringify(f.to_dict())))
	same(saved.to_dict(), f.to_dict(), "the save has it")
	f.march({})
	same([f.week, f.away.size(), f.columns_in(3, 0).reduce(func(all: Array, c: Dictionary) -> Array: return all + c.units, []).filter(func(u: Array) -> bool: return u[1] == "3rd Rifles")], [3, 0, [["rifles", "3rd Rifles", 3, 1, ""]]], "back at the railhead for week 3, at strength 3")


func test_they_count_for_the_limit_on_units() -> void:
	for saved: Array in [[], [0]]:
		var f := _campaign()
		f.data.most = 5
		_fight(f, saved)
		same(f.recruited[0], 1 - saved.size(), "a new unit comes by railway only when there is room")


func test_a_captured_column_stays_captured_once() -> void:
	var f := _campaign()
	f.column(0).caught = 1
	_fight(f, [0])
	f.march({})
	var back := f.columns_in(3, 0).filter(func(c: Dictionary) -> bool: return c.units.any(func(u: Array) -> bool: return u[1] == "3rd Rifles"))
	same([back[0].units.filter(func(u: Array) -> bool: return u[1] == "3rd Rifles")[0][2]], [3], "strength 3, not that of prisoners who return")


func test_the_report_does_not_tell_whom_the_enemy_picked_up() -> void:
	var news: Array = []
	var views: Array = []
	for saved: Array in [[], [1]]:
		var f := _campaign()
		_fight(f, saved)
		news.append(f.news(0))
		views.append(f.view(0).to_dict())
	same(news[1], news[0], "the news")
	same(views[1], views[0], "the view")
	var f := _campaign()
	_fight(f, [0, 1])
	same(f.news(0).filter(func(e: Dictionary) -> bool: return e.t == "picked_up").map(func(e: Dictionary) -> Array: return [e.side, e.names, e.back]), [[0, ["3rd Rifles"], 2]], "only your own")
	same(f.news(0).filter(func(e: Dictionary) -> bool: return e.t == "battle")[0].lost, [["3rd Rifles"], ["2nd Rifles", "3rd Rifles"]], "lost in that battle all the same")


func test_prisoners_of_a_stopped_turn_still_talk_in_a_copy() -> void:
	var b := field({}, {}, "night")
	_spare(b)
	var foe := put(b, 1, "rifles", 7, 5)
	foe.strength = 1
	foe.cut = 1
	put(b, 0, "tank", 5, 5)
	var hidden := put(b, 1, "rifles", 14, 5)
	b.begin({})
	b.play(Battle.STOP)
	same(foe.alive, false, "lost before the stop")
	var c := b.copy()
	c.play(Battle.BEATS)
	same(c.known[0].has(hidden.id), true, "they tell where the other one is")
