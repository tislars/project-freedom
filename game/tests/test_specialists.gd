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
	same(first.hex, b.map.at(7, 4), "the first is across")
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
	same(Battle.create(data, 400).specialists[0], null, "nobody needs him when the river is frozen")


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
