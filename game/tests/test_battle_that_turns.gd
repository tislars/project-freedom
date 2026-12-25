extends TestSuite
## Section 4 of the design: the telegram with side objectives, and breaking off (ADR-051).

const DEPOT := 0
const FRIEND := 1
const RADIO := 2


## A field with a depot at (8, 2), a friend at (8, 9) and a radio post at (10, 5). real: which one the telegram names.
func _field(real: int, turn: int = 4, weather: String = "summer") -> Battle:
	var b := field({}, {"telegram": {"turn": 4, "prizes": [
		{"kind": "depot", "name": "depot", "hex": [8, 2], "unit": "rifles"},
		{"kind": "friend", "name": "stranded tank", "hex": [8, 9], "unit": "rifles", "strength": 5},
		{"kind": "radio", "name": "radio post", "hex": [10, 5], "turns": 2}],
		"entries": [{"from": "the west", "area": [[1, 5], [1, 6]]}, {"from": "the east", "area": [[14, 5], [14, 6]]}]}}, weather)
	b._sealed = real
	b.turn = turn
	if turn >= 4:
		b.prize = real
	return b


func _of(b: Battle, side: int) -> Array:
	return b.units.filter(func(u: Unit) -> bool: return u.side == side and u.alive)


# --- The telegram ---


func test_the_telegram_comes_at_the_start_of_turn_4() -> void:
	var b := _field(FRIEND, 1)
	put(b, 0, "rifles", 8, 9)
	put(b, 1, "rifles", 15, 11)
	for t in 3:
		same([b.prize, b.prize_open()], [-1, -1], "turn %d" % b.turn)
		b.resolve({})
	same([b.turn, b.prize, b.prize_open(), b.prize_side], [4, FRIEND, b.map.at(8, 9), -1], "turn 4, and nobody has it yet")
	b.resolve({})
	same([b.prize_side, b.prize_open()], [0, -1], "standing there on turn 4 is enough")


func test_the_seed_decides_which_one_is_real() -> void:
	for id: String in ["halden", "ostrel"]:
		var d := Battle.load_data(id)
		var seen := {}
		for s in 99:
			var b := Battle.create(d, s)
			same(Battle.create(d, s)._sealed, b._sealed, "the same battle again")
			# By starting positions and commander, which the player may know before turn 4.
			var known := "%d %s" % [s % 3, b.commander.name]
			seen.get_or_add(known, {})[b._sealed] = true
		yes(seen.values().all(func(real: Dictionary) -> bool: return real.size() == 3), id + ": the start gives nothing away")
	same(Battle.create(Battle.load_data("kestrel"), 0)._sealed, -1, "other battles have no telegram")


func test_nobody_knows_it_before_turn_4() -> void:
	var told: Array[String] = []
	for real in 3:
		var b := Battle.create(Battle.load_data("halden"), 0)
		b._sealed = real
		var text := ""
		for t in 3:
			var orders := {}
			for side in 2:
				var v := b.view(side)
				same([v._sealed, v.prize, v.copy()._sealed], [-1, -1, -1], "a view on turn %d" % b.turn)
				var ai := AI.new()
				orders.merge(ai.plan(v, side, t, "", b.commander))
				text += ai.name
			for id: int in orders:
				text += str(id, orders[id].to_dict())
			var f := Forecast.make(b, 0, orders.duplicate(), {}, {})
			same(f.after.prize, -1, "the forecast of turn %d" % b.turn)
			text += str(f.lines, f.outcomes, f.reasons)
			text += str(BattleScreen._marks(b))
			b.resolve(orders)
			text += str(b.events)
		told.append(text)
		same(b.view(0).prize, real, "on turn 4 both sides know")
		same(b.view(1).prize, real, "on turn 4 both sides know")
	same(told[1], told[0], "plans, forecasts, events and the map are the same")
	same(told[2], told[0], "plans, forecasts, events and the map are the same")


func test_a_depot_sends_rifles_to_your_edge() -> void:
	for side in 2:
		var b := _field(DEPOT)
		put(b, side, "scouts", 8, 2)
		put(b, 1 - side, "rifles", 8, 11)
		b.resolve({})
		var new: Unit = _of(b, side)[1]
		same([new.hex, new.type.id, new.strength], [b.map.at(1 if side == 0 else 14, 5), "rifles", 10], "side %d" % side)
		for t in 2:
			b.resolve({})
		same(_of(b, side).size(), 2, "once")


func test_a_stranded_unit_joins_on_that_spot() -> void:
	var b := _field(FRIEND)
	var tank := put(b, 0, "tank", 6, 9)
	put(b, 1, "rifles", 15, 11)
	b.resolve({tank.id: Order.along(way(b, [Vector2i(7, 9), Vector2i(8, 9)]))})
	var new: Unit = _of(b, 0)[1]
	same([new.strength, b.map.gap(new.hex, tank.hex), new.name], [5, 1, "1st Rifles"], "next to who found it")
	b.resolve({new.id: Order.along(way(b, [Vector2i(9, 8)]))})
	yes(new.heading >= 0 or new.hex != b.map.at(8, 9), "it takes orders")


func test_who_gets_no_prize() -> void:
	var b := _field(FRIEND)
	var u := put(b, 0, "rifles", 8, 9)
	put(b, 1, "rifles", 15, 11)
	u.broken = true
	u.suppression = 16
	b.resolve({})
	same(b.prize_side, -1, "a broken unit")
	b = _field(FRIEND)
	var tank := put(b, 0, "tank", 7, 9)
	put(b, 1, "rifles", 15, 11)
	b.resolve({tank.id: Order.along(way(b, [Vector2i(8, 9), Vector2i(9, 9)]))})
	same(b.prize_side, -1, "a unit that only passes through")
	b = _field(FRIEND)
	put(b, 0, "rifles", 8, 2)
	put(b, 1, "rifles", 15, 11)
	b.resolve({})
	same(b.prize_side, -1, "a unit at one of the other two")


func test_a_prize_waits_for_room() -> void:
	var b := _field(FRIEND)
	put(b, 0, "rifles", 8, 9)
	for c in 9:
		put(b, 0, "rifles", c, 0)
	put(b, 1, "rifles", 15, 11)
	b.resolve({})
	same([_of(b, 0).size(), b.expected(0).size(), b.expected(1).size()], [10, 1, 0], "ten on the map at most")
	b.units[1].alive = false
	b.resolve({})
	same(_of(b, 0).filter(func(u: Unit) -> bool: return u.strength == 5).size(), 1, "then it comes")


func test_the_radio_post_reports_who_moves() -> void:
	var b := _field(RADIO, 4, "fog")
	b.conditions = Conditions.named("night")
	put(b, 0, "rifles", 10, 5)
	var foe := put(b, 1, "rifles", 0, 11)
	var quiet := put(b, 1, "mg", 15, 11)
	b.resolve({})
	same([b.reports[0], b.known[0].size()], [6, 0], "from the next turn")
	for t in 2:
		var to := b.map.at(1 + t, 11)
		b.resolve({foe.id: Order.along(PackedInt32Array([to]))})
		yes(b.known[0].has(foe.id) and not b.known[0].has(quiet.id), "turn %d: only who moves" % (b.turn - 1))
		var s: Sighting = b.known[0][foe.id]
		same([s.hex, s.kind, s.seen, s.told], [to, -1, false, true], "where, but not what")
	var v := b.view(0).unit(foe.id)
	same([v.name, v.type.id], ["Unknown unit", "rifles"], "it is not taken for a tank")
	b.resolve({foe.id: Order.along(way(b, [Vector2i(3, 11)]))})
	same((b.known[0][foe.id] as Sighting).hex, b.map.at(2, 11), "not on a third turn")
	same(b.known[1].size(), 0, "and the enemy hears nothing")


func test_a_tank_on_the_radio_is_not_named() -> void:
	var b := _field(RADIO)
	b.conditions = Conditions.named("night")
	b.reports[0] = 6
	put(b, 0, "rifles", 0, 0)
	var tank := put(b, 1, "tank", 15, 10)
	b.resolve({tank.id: Order.along(way(b, [Vector2i(15, 11)]))})
	same([b.view(0).unit(tank.id).type.id, (b.known[0][tank.id] as Sighting).told], ["rifles", true], "too far away to hear its engine")


func test_the_enemy_weighs_the_prize() -> void:
	# Its only free unit is two hexes from the prize. guarded: a machine gun of ours has that place under fire.
	for guarded: bool in [false, true]:
		for how: String in ["always", "safe", ""]:
			var b := _field(FRIEND)
			var u := put(b, 1, "rifles", 10, 9)
			if guarded:
				put(b, 0, "mg", 5, 9)
			else:
				put(b, 0, "mg", 0, 0)
			b.look()
			var ai := AI.new()
			ai._v = b.view(1)
			ai._side = 1
			ai._leader = {"prize": how}
			for x in ai._v.units:
				(ai._friends if x.side == 1 else ai._foes).append(x)
			ai._danger = ai._threat(ai._foes)
			for x in ai._friends:
				ai._floods[x.id] = ai._v.map.flood(x.hex, x.type.foot, ai._danger)
			var goes := ai._fetch().has(u.id)
			same(goes, not guarded or how != "safe", "%s, guarded: %s" % [how, guarded])


func test_the_side_objectives_can_be_reached() -> void:
	for id: String in Battle.all():
		var d := Battle.load_data(id)
		if not d.has("telegram"):
			continue
		for s in 3:
			var b := Battle.create(d, s)
			var used := b.units.map(func(u: Unit) -> int: return u.hex)
			for i in 3:
				var h := b.prize_hex(i)
				yes(not h in b.zone and not h in used, "%s: prize %d is apart from places and units" % [id, i])
				yes(b.units.all(func(u: Unit) -> bool: return b.map.flood(u.hex, u.type.foot)[0][h] < BattleMap.FAR), "%s: everyone can get to prize %d" % [id, i])
			for side in 2:
				for h: int in b.entry(side).area:
					yes(not h in used and b.map.foot_cost[h] > 0, "%s: column %d, row %d is free" % [id, h % b.map.width, h / b.map.width])


# --- Breaking off ---


func _call_off(side: int = 0) -> Dictionary:
	return {Battle.quitter(side): Order.break_off()}


## Turn 5 of 8, with four units of ours at these columns, and an enemy far away.
func _retreat(columns: Array, turn: int = 5) -> Battle:
	var b := field()
	b.turn = turn
	for i in columns.size():
		put(b, 0, "rifles", columns[i], i * 2)
	put(b, 1, "rifles", 15, 11)
	return b


func test_breaking_off_starts_halfway() -> void:
	var b := _retreat([5, 5, 5, 5], 4)
	same(b.halfway(), 5, "of 8 turns")
	b.resolve(_call_off())
	same(b.leaver, -1, "not on turn 4")
	b.resolve(_call_off())
	same([b.leaver, b.to_save, b.winner, b.view(1).leaver], [0, 2, -1, 0], "on turn 5, and both sides know")
	b.resolve(_call_off(1))
	same(b.leaver, 0, "the other side can't any more")


func test_half_of_the_units_over_your_own_edge() -> void:
	var b := _retreat([0, 1, 9, 9, 9])
	b.resolve(_call_off())
	same([b.to_save, b.units[0].out, b.winner], [2, true, -1], "one of three is out at once")
	b.resolve({b.units[1].id: Order.along(way(b, [Vector2i(0, 2)]))})
	same([b.to_save, b.winner], [1, -1], "two")
	b.units[2].hex = b.map.at(0, 4)
	b.resolve({})
	same([b.winner, b.withdrawn], [1, true], "withdrawn in good order, but the enemy won")


func test_broken_units_do_not_count() -> void:
	var b := _retreat([0, 9])
	b.units[0].broken = true
	b.units[0].suppression = 16
	b.resolve(_call_off())
	same([b.to_save, b.withdrawn], [1, false], "it leaves, but not in good order")


func test_too_few_get_out() -> void:
	var b := _retreat([9, 9, 9, 9])
	b.resolve(_call_off())
	for i in 3:
		b.units[i].alive = false
	b.resolve({})
	same([b.winner, b.withdrawn], [1, false], "one left, and two had to get out")
	b = _retreat([9, 9], 8)
	b.resolve(_call_off())
	same([b.winner, b.withdrawn], [1, false], "after the last turn")


func test_who_broke_off_wins_nothing() -> void:
	var b := _retreat([9, 9])
	b.units[0].hex = b.zone[0]
	b.resolve(_call_off())
	same([b.owners[0], b.winner], [0, -1], "not by holding the place")
	b.units[2].alive = false
	b.resolve({})
	same(b.winner, -1, "not by beating everyone")
	b.units[0].hex = b.map.at(0, 0)
	b.resolve({})
	same([b.winner, b.withdrawn], [1, true], "it can only get out")


func test_the_forecast_of_a_retreat() -> void:
	var b := _retreat([0, 9, 9, 9])
	b.look()
	var f := Forecast.make(b, 0, _call_off(), {}, {})
	same([f.lines[0], f.outcomes.get(0)], ["1 more of your units must get out over your edge", "Gets out"], "what it takes")
	b.units[1].hex = b.map.at(0, 2)
	same(Forecast.make(b, 0, _call_off(), {}, {}).lines[0], "You withdraw in good order", "and the end")


func test_the_enemy_comes_after_you() -> void:
	var b := _retreat([9, 9])
	b.leaver = 0
	b.to_save = 1
	put(b, 1, "tank", 12, 1)
	b.look()
	var ai := AI.new()
	ai.plan(b.view(1), 1, 0, "Hold", {"likes": {"Hold": 1000}})
	yes(ai.name != "Hold", "it doesn't wait: " + ai.name)


func test_a_saved_battle_goes_the_same_way() -> void:
	var ends: Array = []
	for saved: bool in [false, true]:
		var b := _field(DEPOT, 5)
		put(b, 0, "rifles", 8, 2)
		put(b, 0, "rifles", 0, 5)
		put(b, 1, "rifles", 15, 11)
		var orders := _call_off()
		if saved:
			orders = BattleScreen._orders_from(JSON.parse_string(JSON.stringify({str(Battle.quitter(0)): orders[Battle.quitter(0)].to_dict()})))
		b.resolve(orders)
		ends.append([b.winner, b.withdrawn, b.to_save, b.prize_side, b.units.map(func(u: Unit) -> Array: return [u.id, u.name, u.hex, u.out])])
	same(ends[1], ends[0], "from a save")
	same([ends[0][0], ends[0][1]], [1, true], "one of two is out")
