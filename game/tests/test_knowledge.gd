extends TestSuite
## Section 5 of the design, and ADR-006: nothing leaks.


func test_cover_hides() -> void:
	var b := field({Vector2i(9, 5): "f"})
	put(b, 0, "rifles", 4, 5)
	put(b, 1, "rifles", 9, 5)
	put(b, 1, "rifles", 9, 8)
	b.look()
	same(b.known[0].keys(), [2], "only the one in the open")


func test_firing_gives_you_away() -> void:
	var b := field({Vector2i(9, 5): "f"})
	var far := put(b, 0, "rifles", 2, 5)
	put(b, 0, "rifles", 7, 5)
	var gun := put(b, 1, "mg", 9, 5)
	yes(not b.can_see(far, gun), "hidden")
	b.resolve({})
	yes(b.can_see(far, gun), "seen by its fire")


func test_engines_are_heard() -> void:
	var b := field({Vector2i(9, 5): "f", Vector2i(10, 5): "f"})
	put(b, 0, "rifles", 3, 5)
	var t := put(b, 1, "tank", 10, 5)
	b.look()
	same(b.known[0].size(), 0, "silent while it stands")
	b.resolve({t.id: Order.along(way(b, [Vector2i(9, 5)]))})
	var s: Sighting = b.known[0].get(t.id)
	yes(s != null and s.kind == -1 and not s.seen, "a contact of unknown type")


func test_view_does_not_leak() -> void:
	# The same battle with a hidden unit somewhere else must look the same.
	var views: Array[String] = []
	for c in [9, 12]:
		var b := field({Vector2i(9, 5): "f", Vector2i(12, 5): "f"})
		put(b, 0, "rifles", 4, 5)
		var foe := put(b, 1, "tank", c, 5)
		foe.strength = c
		put(b, 1, "rifles", 7, 8)
		b.look()
		var text := ""
		for u in b.view(0).units:
			text += str([u.id, u.kind, u.hex, u.strength, u.facing, u.order.type])
		views.append(text)
	same(views[0], views[1], "views")


func test_scouts_read_orders() -> void:
	var b := field()
	put(b, 0, "scouts", 2, 5)
	var foe := put(b, 1, "rifles", 9, 5)
	b.look()
	same(b.read(0, {foe.id: Order.along(way(b, [Vector2i(8, 5), Vector2i(7, 5)]))}), {foe.id: {"type": Order.MOVE, "dir": 3}}, "type and direction")
	b.units[0].kind = UnitType.RIFLES
	same(b.read(0, {}), {}, "others can't")


func test_sight_is_mutual_over_hills() -> void:
	var b := field({Vector2i(6, 5): "f", Vector2i(9, 5): "h"})
	yes(b.map.clear(b.map.at(3, 5), b.map.at(9, 5)), "to the hill")
	yes(b.map.clear(b.map.at(9, 5), b.map.at(3, 5)), "from the hill")
	yes(not b.map.clear(b.map.at(3, 5), b.map.at(8, 5)), "not through the wood")
