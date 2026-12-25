extends TestSuite
## Specialists: someone with one trick goes along with a foot unit, and can use it once per battle.

const FORD := Vector2i(6, 4)
const WEST := Vector2i(5, 4)
const EAST := Vector2i(7, 4)


## A river from top to bottom without a bridge. Old Pell can come along on side 0.
func _river(weather: String = "summer") -> Battle:
	var ground := {}
	for r in 12:
		ground[Vector2i(6, r)] = "~"
	return field(ground, {"specialists": [["pell"], []]}, weather)


func _with(b: Battle, id: String, u: Unit) -> void:
	b.specialists[u.side] = Specialist.new()
	b.specialists[u.side].who = Specialist.index(id)
	b.specialists[u.side].unit = u.id


func _ford(b: Battle, u: Unit, at: Vector2i = FORD) -> Dictionary:
	return {Battle.helper(u.side): Order.specialist(b.specialists[u.side].who, u.id, b.map.at(at.x, at.y))}


func _kinds(b: Battle, event: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return e.t == event)


func test_foot_units_wade_at_half_speed() -> void:
	var b := _river()
	var guide := put(b, 0, "rifles", 5, 5)
	var first := put(b, 0, "rifles", 5, 4)
	_with(b, "pell", guide)
	var way_over := way(b, [FORD, EAST])
	yes(b.problem(first, Order.along(way_over)) != "", "no way through without him")
	same(b.problem(first, Order.along(way_over), _ford(b, guide)), "", "with him there is")
	b.after_beat = func() -> void:
		if b.beat == 3:
			same(first.hex, b.map.at(5, 4), "not yet on beat 3")
		elif b.beat == 4:
			same(first.hex, b.map.at(6, 4), "in the river on beat 4")
	b.resolve(_ford(b, guide).merged({first.id: Order.along(way_over)}))
	same(first.hex, b.map.at(7, 4), "across on beat 6")
	same(b.fords, PackedInt32Array([-1, -1]), "the ford is gone after the turn")
	yes(b.specialists[0].used, "and he has done his act")


func test_two_rifles_units_rush_through() -> void:
	var b := _river()
	var guide := put(b, 0, "rifles", 5, 5)
	var first := put(b, 0, "rifles", 5, 4)
	var second := put(b, 0, "rifles", 4, 4)
	_with(b, "pell", guide)
	b.resolve(_ford(b, guide).merged({
		first.id: Order.along(way(b, [FORD, EAST, Vector2i(8, 4)]), Order.RUSH),
		second.id: Order.along(way(b, [WEST, FORD, EAST]), Order.RUSH)}))
	same(first.hex, b.map.at(8, 4), "the first is well across")
	same(second.hex, b.map.at(6, 4), "the second is in the river")
	yes(not second.dug_in, "where nobody digs in")
	b.resolve({guide.id: Order.along(way(b, [FORD]))})
	same(second.hex, b.map.at(7, 4), "it gets out next turn")
	same(guide.hex, b.map.at(5, 5), "but nobody gets in any more")


func test_once_and_only_beside_the_river() -> void:
	var b := _river()
	var guide := put(b, 0, "rifles", 5, 5)
	var tank := put(b, 0, "tank", 5, 4)
	_with(b, "pell", guide)
	yes(b.problem(tank, Order.along(way(b, [FORD])), _ford(b, guide)) != "", "vehicles can't")
	same(b.ford(0, _ford(b, guide, Vector2i(6, 9))), -1, "not a river far away")
	same(b.ford(0, _ford(b, guide, Vector2i(4, 5))), -1, "not on land")
	guide.broken = true
	same(b.ford(0, _ford(b, guide)), -1, "not with a broken unit")
	guide.broken = false
	guide.alive = false
	same(b.ford(0, _ford(b, guide)), -1, "gone with his unit")
	guide.alive = true
	b.resolve(_ford(b, guide))
	same(b.ford(0, _ford(b, guide)), -1, "once per battle")


func test_the_enemy_cannot_use_it() -> void:
	var b := _river()
	var guide := put(b, 0, "rifles", 5, 5)
	var enemy := put(b, 1, "rifles", 7, 4)
	_with(b, "pell", guide)
	guide.type = UnitType.all[UnitType.MORTAR]
	b.resolve(_ford(b, guide).merged({enemy.id: Order.along(way(b, [FORD]))}))
	same(enemy.hex, b.map.at(7, 4), "it stays on its own bank")


func test_who_comes_along_with_whom() -> void:
	var data := Battle.load_data("orrin")
	var b := Battle.create(data, 0)
	same(b.specialists[0].name(), "Old Pell", "Old Pell is there from the start")
	yes(b.unit(b.specialists[0].unit).type.foot, "with a foot unit")
	var tank: Unit = b.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.kind == UnitType.TANK)[0]
	var mg: Unit = b.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.kind == UnitType.MG)[0]
	var was := b.specialists[0].unit
	b.resolve({Battle.helper(0): Order.specialist(0, tank.id)})
	same(b.specialists[0].unit, was, "not with a vehicle")
	b = Battle.create(data, 0)
	b.resolve({Battle.helper(0): Order.specialist(0, mg.id)})
	same(b.specialists[0].unit, mg.id, "the choice of turn 1 counts")
	b.resolve({Battle.helper(0): Order.specialist(0, was)})
	same(b.specialists[0].unit, mg.id, "after that he stays there")
	same(Battle.create(data, 400).specialists[0].name(), "Corporal Roke", "nobody needs him when the river is frozen")
	data.specialists = [["pell"], []]
	same(Battle.create(data, 400).specialists[0], null, "and then there may be nobody")


func test_nothing_tells_with_which_unit_the_enemy_has_someone() -> void:
	var told: Array[String] = []
	for i in 2:
		var b := Battle.create(Battle.load_data("orrin"), 0)
		var foot := b.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.type.foot)
		var text := ""
		for t in 2:
			var view := b.view(0)
			var s := view.specialists[1]
			text += str([s.who, s.unit, s.used, view.fords, view.noises])
			var f := Forecast.make(b, 0, {}, {}, {})
			text += str([f.lines, f.outcomes, f.reasons, f.unsure])
			b.resolve({Battle.helper(1): Order.specialist(Specialist.index("roke"), foot[i].id)})
			text += str(b.events)
		same(b.specialists[1].unit, foot[i].id, "it is with another unit")
		told.append(text)
	same(told[0], told[1], "view, forecast and events")


func test_a_broken_unit_in_the_river_gets_out() -> void:
	var b := _river()
	var wet := put(b, 0, "rifles", 6, 4)
	put(b, 1, "rifles", 9, 5)
	wet.suppression = 16
	wet.broken = true
	b.resolve({})
	yes(wet.hex % 16 < 6, "to its own side")
	same(wet.cut, 0, "and isn't cut off")


func test_the_same_orders_give_the_same_battle() -> void:
	var data := Battle.load_data("orrin")
	var ends: Array[String] = []
	for again in 2:
		var b := Battle.create(data, 1)
		for t in 4:
			var orders := {}
			for side in 2:
				orders.merge(AI.new().plan(b.view(side), side, 1))
			var saved := {}
			for id: int in orders:
				saved[id] = Order.from_dict(JSON.parse_string(JSON.stringify((orders[id] as Order).to_dict())))
			b.resolve(saved)
		ends.append(str(b.units.map(func(u: Unit) -> Array: return [u.hex, u.strength, u.suppression])))
	same(ends[0], ends[1], "also through the save")


func test_what_the_enemy_knows() -> void:
	for watched: bool in [false, true]:
		var b := _river()
		var guide := put(b, 0, "rifles", 5, 5)
		put(b, 1, "rifles", 8 if watched else 15, 5 if watched else 11)
		_with(b, "pell", guide)
		b.look()
		var before := b.view(1).specialists[0]
		same([before.name(), before.unit, before.used], ["Old Pell", -1, false], "who, but not with which unit")
		b.resolve(_ford(b, guide))
		var after := b.view(1).specialists[0]
		same([after.used, after.unit], [watched, guide.id if watched else -1], "watched: %s" % watched)
		same(b.view(1).fords, PackedInt32Array([-1, -1]), "and no trace of the ford itself")


func _noise(b: Battle, u: Unit, e: Unit) -> Dictionary:
	return {Battle.helper(u.side): Order.specialist(b.specialists[u.side].who, u.id, e.hex)}


## Side 0 has Corporal Roke below an enemy that looks west.
func _quiet_field() -> Array:
	var b := field({}, {"specialists": [["roke"], []]})
	var e := put(b, 1, "rifles", 9, 4)
	var roke := put(b, 0, "rifles", 9, 8)
	_with(b, "roke", roke)
	return [b, roke, e]


func test_a_noise_turns_an_enemy_until_it_is_hit() -> void:
	var f := _quiet_field()
	var b: Battle = f[0]
	var e: Unit = f[2]
	b.resolve(_noise(b, f[1], e))
	same([e.facing, e.fooled], [4, 3], "one side towards him")
	same(_kinds(b, "noise").size(), 1, "and that is an event")
	b.resolve({})
	same(e.facing, 4, "it stays that way")
	var gun := put(b, 0, "mg", 8, 2)
	var before := e.suppression
	b.after_beat = func() -> void:
		if b.beat == 2:
			same(e.suppression, before + 2 * 3, "the first volley comes from the side")
			same([e.facing, e.fooled], [3, -1], "then it turns back")
	yes(not b.map.in_front(e.hex, 4, gun.hex), "the gun stands beside its front")
	b.resolve({})


func test_who_takes_no_notice_of_a_noise() -> void:
	for how: String in ["pinned", "target", "far", "vehicle", "moves", "towards him"]:
		var f := _quiet_field()
		var b: Battle = f[0]
		var e: Unit = f[2]
		var orders := _noise(b, f[1], e)
		match how:
			"pinned": e.suppression = 11
			"target": put(b, 0, "mortar", 8, 4)
			"far": f[1].hex = b.map.at(9, 9)
			"vehicle": e.type = UnitType.all[UnitType.TANK]
			"moves": orders[e.id] = Order.along(way(b, [Vector2i(10, 4)]))
			"towards him": e.facing = b.map.toward(e.hex, f[1].hex)
		b.resolve(orders)
		same(_kinds(b, "noise").size(), 0, how)
		same(b.specialists[0].used, how != "far", "he has done it all the same, unless it is too far: " + how)


func test_a_new_order_ends_the_noise() -> void:
	var f := _quiet_field()
	var b: Battle = f[0]
	b.resolve(_noise(b, f[1], f[2]))
	b.resolve({f[2].id: Order.hold(3)})
	same([f[2].facing, f[2].fooled], [3, -1], "its commander turns it back")


func test_the_enemy_knows_of_a_noise_but_not_from_whom() -> void:
	for near: bool in [false, true]:
		var f := _quiet_field()
		var b: Battle = f[0]
		if not near:
			b.map = field({Vector2i(9, 8): "f", Vector2i(9, 7): "f", Vector2i(8, 7): "f", Vector2i(10, 7): "f", Vector2i(8, 8): "f", Vector2i(10, 8): "f"}).map
		b.look()
		b.resolve(_noise(b, f[1], f[2]))
		var known := b.view(1).specialists[0]
		same([known.used, known.unit], [true, f[1].id if near else -1], "in sight: %s" % near)


## Side 0 has Ines Tarn, two hexes behind an enemy that looks west.
func _behind() -> Array:
	var b := field({}, {"specialists": [["tarn"], []]})
	var e := put(b, 1, "mortar", 9, 4)
	var u := put(b, 0, "rifles", 11, 4)
	u.facing = 3
	_with(b, "tarn", u)
	return [b, u, e]


func _officer(f: Array) -> Dictionary:
	return _noise(f[0], f[1], f[2]).merged({f[1].id: Order.along(way(f[0], [Vector2i(10, 4)]))})


func test_without_its_officer_a_unit_gets_no_order() -> void:
	var f := _behind()
	var b: Battle = f[0]
	var e: Unit = f[2]
	f[1].type = UnitType.all[UnitType.MORTAR]  # So nobody fires.
	b.resolve(_officer(f))
	same(_kinds(b, "officer").size(), 1, "she takes the officer")
	same([b.specialists[0].used, b.leaderless(e)], [true, true], "once")
	yes(b.problem(e, Order.hold(0)) != "", "the enemy can't give an order")
	yes(b.view(1).leaderless(b.view(1).unit(e.id)), "and knows it")
	same(b.view(1).specialists[0].unit, f[1].id, "it sees who did it")
	b.resolve({e.id: Order.hold(0)})
	same(e.facing, 3, "it stays as it was")
	b.resolve({e.id: Order.hold(0)})
	same(e.facing, 0, "a turn later it listens again")


func test_when_she_cannot_take_the_officer() -> void:
	for how: String in ["front", "seen", "vehicle", "too far", "gone"]:
		var f := _behind()
		var b: Battle = f[0]
		var orders := _officer(f)
		match how:
			"front": f[2].facing = 0
			"seen": put(b, 1, "mortar", 14, 4)
			"vehicle": f[2].type = UnitType.all[UnitType.TANK]
			"too far": orders.erase(f[1].id)
			"gone": orders[f[2].id] = Order.along(way(b, [Vector2i(8, 4)]))
		b.resolve(orders)
		same([_kinds(b, "officer").size(), b.specialists[0].used], [0, false], "not when: " + how)
