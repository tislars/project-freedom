extends TestSuite
## Guns that are left behind (design, section 4): who leaves one, who can man it, and what each side knows of it.

const CREW := UnitType.CREW
const MG := UnitType.MG
const ANTI_TANK := UnitType.ANTI_TANK


## Far away, so that nobody has lost.
func _spare(b: Battle) -> void:
	put(b, 0, "rifles", 0, 11, 3)
	put(b, 1, "rifles", 15, 11, 0)


## An empty gun that has just been left here, seen by both sides.
func _gun(b: Battle, type: String, c: int, r: int) -> int:
	var u := put(b, 1, type, c, r)
	b._leave_gun(u)
	b.units.erase(u)
	b.gun_seen[0] = b.gun_seen[1].duplicate()
	return u.hex


func _man(b: Battle, side: int, c: int, r: int, type: String = "rifles") -> Unit:
	var u := put(b, side, type, c, r)
	u.name = "2nd " + u.type.name
	return u


func test_a_crew_that_breaks_leaves_its_gun() -> void:
	var b := field()
	_spare(b)
	var foe := put(b, 1, "mg", 8, 5)
	foe.suppression = 11
	var mortar := put(b, 0, "mortar", 4, 5)
	b.resolve({mortar.id: Order.shell(foe.hex, 1)})
	same([foe.kind, foe.type.id, foe.name, foe.broken], [CREW, "crew", "Machine gun", true], "it goes on as a crew")
	same([foe.type.speed, foe.type.range_max, foe.type.soft, foe.type.hard], [3, 1, 1, 0], "without much to fight with")
	var at := b.map.at(8, 5)
	same(b.guns.keys(), [at], "the gun stays, also under the shells that broke its crew")
	same([b.guns[at].kind, b.guns[at].facing], [MG, 3], "as it stood")
	yes(foe.hex != at, "the crew falls back")


func test_a_stormed_crew_leaves_its_gun() -> void:
	var b := field()
	_spare(b)
	var foe := put(b, 1, "atgun", 6, 5)
	foe.suppression = 8
	var mine := put(b, 0, "rifles", 5, 5)
	b.resolve({mine.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT)})
	same([foe.kind, foe.alive, b.guns.has(b.map.at(6, 5)), mine.hex, mine.kind], [CREW, true, true, b.map.at(6, 5), UnitType.RIFLES], "gun and crew apart")


func test_a_destroyed_crew_leaves_its_gun() -> void:
	var b := field()
	_spare(b)
	var foe := put(b, 1, "mortar", 6, 5)
	foe.strength = 1
	put(b, 0, "rifles", 4, 5)
	b.resolve({})
	same([foe.alive, foe.kind, b.guns.has(foe.hex)], [false, UnitType.MORTAR, true], "the unit is lost, the gun is not")


func test_other_units_leave_nothing() -> void:
	var b := field()
	_spare(b)
	for type: String in ["rifles", "scouts", "tank", "engineers", "crew"]:
		var u := put(b, 1, type, 6, 5)
		b._leave_gun(u)
		same([b.guns.size(), u.type.id], [0, type], type)


func test_a_gun_is_junk_after_three_turns() -> void:
	var b := field()
	_spare(b)
	var at := _gun(b, "mg", 7, 5)
	var there: Array = []
	for t in 4:
		b.resolve({})
		there.append(b.guns.has(at))
	same(there, [true, true, true, false], "left on turn 1, of use up to turn 4")
	same([b.gun_seen[0], b.gun_seen[1]], [{}, {}], "both sides know")


func test_manning_takes_a_full_turn() -> void:
	for type: String in ["rifles", "engineers", "crew"]:
		var b := field()
		_spare(b)
		var at := _gun(b, "atgun", 7, 5)
		var mine := _man(b, 0, 7, 5, type)
		mine.strength = 7
		var foe := put(b, 1, "rifles", 9, 5, 0)
		b.resolve({mine.id: Order.man(1)})
		same([mine.kind, mine.type.id, mine.name, mine.strength, mine.facing], [ANTI_TANK, "atgun", "2nd " + UnitType.all[UnitType.index(type)].name, 7, 1], type + " is that gun now, with its own name and strength")
		same([b.guns.has(at), mine.order.type, mine.dug_in], [false, Order.HOLD, false], "it holds from then on")
		same([foe.strength, mine.fired], [10, false], "without firing meanwhile")


func test_who_cannot_man_a_gun() -> void:
	var b := field()
	_spare(b)
	_gun(b, "mg", 7, 5)
	for type: String in ["scouts", "tank", "mg"]:
		var u := put(b, 0, type, 7, 5)
		yes(b.problem(u, Order.man()) != "", type)
		b.units.erase(u)
	yes(b.problem(put(b, 0, "rifles", 6, 5), Order.man()) != "", "not from the next hex")
	same(b.problem(put(b, 0, "rifles", 7, 5), Order.man()), "", "rifles on its hex")


func test_pinned_men_need_a_turn_longer() -> void:
	var b := field()
	_spare(b)
	_gun(b, "mg", 7, 5)
	var mine := _man(b, 0, 7, 5)
	mine.suppression = 6
	b.resolve({mine.id: Order.man()})
	same([mine.kind, mine.order.type], [UnitType.RIFLES, Order.MAN], "still at it")
	b.resolve({})
	same(mine.kind, MG, "a turn later")


func test_a_storm_that_mans_the_gun() -> void:
	for mans: bool in [true, false]:
		var b := field()
		_spare(b)
		var foe := put(b, 1, "atgun", 6, 5)
		foe.suppression = 8
		var mine := _man(b, 0, 5, 5)
		b.resolve({mine.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT).manning(mans)})
		same([mine.kind, b.guns.size()], [ANTI_TANK, 0] if mans else [UnitType.RIFLES, 1], "chosen: %s" % mans)
		same(mine.fired, true, "it stormed")


func test_a_storm_can_man_the_gun_of_a_crew_that_just_fled() -> void:
	# The choice is only for a gun that was left this turn. Any other takes the full turn.
	for fresh: bool in [true, false]:
		var b := field()
		_spare(b)
		var at := _gun(b, "mg", 6, 5)
		if not fresh:
			b.resolve({})
		var mine := _man(b, 0, 5, 5)
		b.resolve({mine.id: Order.along(PackedInt32Array([at]), Order.ASSAULT).manning(true)})
		same(mine.kind, MG if fresh else UnitType.RIFLES, "left this turn: %s" % fresh)


func test_a_barrage_destroys_an_empty_gun() -> void:
	var b := field()
	_spare(b)
	var at := _gun(b, "mg", 7, 5)
	var mine := _man(b, 1, 7, 5)
	var mortar := put(b, 0, "mortar", 3, 5)
	b.resolve({mortar.id: Order.shell(at, 1, Order.SMOKE)})
	yes(b.guns.has(at), "smoke does not")
	b.resolve({mortar.id: Order.shell(b.map.at(6, 5), 1), mine.id: Order.man()})
	same([b.guns.size(), mine.kind, mine.order.type], [0, UnitType.RIFLES, Order.HOLD], "also next to it, and also while someone is at it")


func test_a_gun_blocks_nothing() -> void:
	var b := field()
	_spare(b)
	_gun(b, "mg", 6, 5)
	var mine := put(b, 0, "tank", 5, 5)
	b.resolve({mine.id: Order.along(way(b, [Vector2i(6, 5), Vector2i(7, 5)]))})
	same([mine.hex, b.guns.size()], [b.map.at(7, 5), 1], "a tank drives past it")


func test_a_crew_holds_a_place_but_takes_none() -> void:
	var b := field({}, {"attacker": 1})
	_spare(b)
	var crew := put(b, 1, "crew", 15, 0)
	b.resolve({})
	same([b.owners[0], b.held, b.alone_in(0)], [0, 0, -1], "it takes nothing")
	b.owners[0] = 1
	b.resolve({})
	same([b.owners[0], b.alone_in(0)], [1, 1], "it keeps what its side has")
	b.owners[0] = 0
	crew.hex = b.map.at(14, 0)
	var mg := put(b, 1, "mg", 15, 0)
	b.resolve({})
	same(b.owners[0], 1, "%s does take it" % mg.name)


func test_each_side_remembers_a_gun_as_it_last_saw_it() -> void:
	var b := field({Vector2i(8, 5): "f"})
	var far := put(b, 0, "rifles", 0, 5, 3)
	var foe := put(b, 1, "mg", 8, 5)
	foe.alive = false
	b._leave_gun(foe)
	b.look()
	var at := foe.hex
	same([b.view(0).guns, b.view(1).guns.keys()], [{}, [at]], "in a forest, only its owner knows of it")
	far.hex = b.map.at(6, 5)
	b.look()
	same([b.view(0).guns.keys(), b.view(0).guns[at].seen], [[at], 1], "seen from nearby")
	far.hex = b.map.at(0, 5)
	b.turn = 2
	b.guns.clear()
	b.look()
	same([b.view(0).guns.keys(), b.view(0).guns[at].seen], [[at], 1], "it stays on the map as last seen")
	far.hex = b.map.at(6, 5)
	b.look()
	same(b.view(0).guns, {}, "until its hex is in sight")


func test_a_captured_gun_can_be_left_again() -> void:
	var b := field()
	_spare(b)
	_gun(b, "mg", 7, 5)
	var mine := _man(b, 0, 7, 5)
	b.resolve({mine.id: Order.man()})
	b._leave_gun(mine)
	same([mine.kind, b.guns[mine.hex].kind, b.guns[mine.hex].side], [CREW, MG, 0], "a crew now, not rifles")


func test_the_order_survives_a_save_and_a_long_way() -> void:
	var o := Order.along(PackedInt32Array([1, 2]), Order.ASSAULT, 3).manning(true)
	yes(Order.from_dict(JSON.parse_string(JSON.stringify(o.to_dict()))).mans, "in the save")
	yes(o.on_signal(1, Order.PINNED, 2).mans and o.aimed_at(3).mans, "with a signal and a target")
	var b := field()
	_spare(b)
	var mine := put(b, 0, "rifles", 1, 5)
	b.resolve({mine.id: Order.along(way(b, [Vector2i(2, 5), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5)]), Order.ASSAULT).manning(true)})
	yes(mine.walking() and mine.order.mans, "on the next turn")


func test_the_forecast_tells_it() -> void:
	var b := field()
	_spare(b)
	_gun(b, "mg", 7, 5)
	var mine := _man(b, 0, 7, 5)
	var f := Forecast.make(b, 0, {mine.id: Order.man()}, {}, {})
	same(f.outcomes[mine.id], "Mans the gun", "who mans it")
	var gun := put(b, 0, "mg", 3, 3, 3)
	gun.suppression = 11
	put(b, 1, "rifles", 5, 3)
	b.look()
	f = Forecast.make(b, 0, {}, {}, {})
	yes(f.reasons[gun.id].ends_with("Its gun stays behind."), "who leaves one: " + f.reasons[gun.id])


func test_the_ai_sends_someone_to_an_empty_gun() -> void:
	var b := field({}, {"attacker": 0, "turns": 14, "places": [{"name": "Halden", "hexes": [[10, 3]]}]})
	put(b, 0, "tank", 0, 5)
	put(b, 1, "rifles", 10, 3)
	var near := put(b, 1, "rifles", 9, 7)
	_gun(b, "atgun", 9, 6)
	b.look()
	for t in 2:
		b.resolve(AI.new().plan(b.view(1), 1, t))
	same(near.kind, ANTI_TANK, "there, and then at the gun")


func test_the_ai_knows_only_the_guns_it_saw() -> void:
	var stories: Array[String] = []
	for there: bool in [false, true]:
		var b := field({Vector2i(8, 8): "f"})
		put(b, 0, "rifles", 0, 0)
		put(b, 1, "rifles", 13, 8)
		if there:
			_gun(b, "mg", 8, 8)
			b.gun_seen = [{}, {}]
		b.look()
		var orders := AI.new().plan(b.view(1), 1, 0)
		stories.append(str(orders.keys().map(func(id: int) -> Dictionary: return orders[id].to_dict())))
	same(stories[1], stories[0], "the same plan")
