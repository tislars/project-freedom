extends TestSuite
## What the game explains must follow from the real rules.


func test_match_ups_follow_the_rules() -> void:
	var b := field({Vector2i(8, 5): "v"})
	var guns := put(b, 0, "mg", 5, 5)
	var rifles := put(b, 0, "rifles", 5, 6)
	var tank := put(b, 0, "tank", 5, 7)
	var scouts := put(b, 0, "scouts", 5, 8)
	var mortar := put(b, 0, "mortar", 3, 5)
	var foe := put(b, 1, "rifles", 8, 5)
	var foe_tank := put(b, 1, "tank", 10, 7)
	same(b.match_up(guns, foe), "Pins", "machine gun against a village")
	foe.dug_in = true
	same(b.match_up(guns, foe), "Pins", "machine gun against a dug-in village")
	same(b.match_up(rifles, foe), "Pins", "rifles against a dug-in village")
	same(b.match_up(scouts, foe), "Weak", "scouts against rifles")
	same(b.match_up(mortar, foe), "Softens", "mortar against a dug-in village")
	same(b.match_up(guns, foe_tank), "Weak", "machine gun against tanks")
	same(b.match_up(tank, foe_tank), "Hurts", "tanks against tanks")
	same(b.match_up(scouts, foe_tank), "No use", "scouts against tanks")


func test_pins_means_pinned_in_one_turn() -> void:
	for type: String in ["mg", "rifles"]:
		var b := field({Vector2i(7, 5): "v"})
		put(b, 0, type, 5, 5)
		var foe := put(b, 1, "rifles", 7, 5)
		foe.dug_in = true
		same(b.match_up(b.units[0], foe), "Pins", type)
		b.watching = true
		b.resolve({})
		yes(b.events.any(func(e: Dictionary) -> bool: return e.t == "state" and e.unit == foe.id and e.state == "Pinned"), type + " pins it")


func test_forecast_gives_the_reason() -> void:
	var b := field({Vector2i(7, 5): "v"})
	put(b, 0, "mg", 5, 5)
	var foe := put(b, 1, "rifles", 7, 5)
	foe.dug_in = true
	b.look()
	var f := Forecast.make(b, 0, {}, {foe.id: Order.hold()}, {})
	same(f.reasons.get(foe.id), "Forecast: pinned on beat 4 by your machine gun. Then it can't move, and you can storm it.", "enemy")
	b = field()
	var mine := put(b, 0, "rifles", 5, 5)
	foe = put(b, 1, "mg", 8, 5)
	b.look()
	f = Forecast.make(b, 0, {}, {foe.id: Order.hold()}, {})
	yes((f.reasons.get(mine.id, "") as String).contains("the enemy machine gun"), "names the shooter: %s" % f.reasons)


func test_failed_assault_is_explained() -> void:
	var b := field()
	var mine := put(b, 0, "rifles", 5, 5)
	var foe := put(b, 1, "mortar", 6, 5)
	b.look()
	var f := Forecast.make(b, 0, {mine.id: Order.along(way(b, [Vector2i(6, 5)]), Order.ASSAULT)}, {foe.id: Order.hold()}, {})
	yes((f.reasons.get(mine.id, "") as String).contains("isn't pinned"), "reason: %s" % f.reasons)


func test_forecast_warns_about_a_blocked_way() -> void:
	var b := field()
	var tank := put(b, 0, "tank", 4, 5)
	var wall := put(b, 0, "rifles", 6, 5)
	b.look()
	var path := way(b, [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)])
	var f := Forecast.make(b, 0, {tank.id: Order.along(path)}, {}, {})
	yes((f.reasons.get(tank.id, "") as String).contains("blocked by " + wall.name), "reason: %s" % f.reasons)
	f = Forecast.make(b, 0, {tank.id: Order.along(path), wall.id: Order.along(way(b, [Vector2i(6, 4)]))}, {}, {})
	yes(not f.reasons.has(tank.id), "a friend who leaves is no problem")
