extends TestSuite
## Looking into a house before you go in (design, section 4).

const HOUSE := {"id": "house", "x": 1640, "y": 567, "w": 640, "d": 417, "doors": [{"side": "e", "at": 208}], "windows": [{"side": "w", "at": 208}]}


static func fresh(house: Dictionary = {}) -> Mission:
	var data := HOUSE.duplicate(true)
	data.merge(house, true)
	return Mission.on(Level.from_data({"name": "Test", "cols": 24, "rows": 14, "houses": [data]}), 1)


static func ours(m: Mission, c: int, r: int) -> Squad:
	return m.add(Squad.OURS, "scout", m.level.at(c, r))


func test_from_a_window_you_see_a_part() -> void:
	var m := fresh()
	var s := ours(m, 9, 5)
	var rooms := m.rooms()
	same(rooms.size(), 1, "he looks in")
	var unseen: PackedInt32Array = rooms[0].unseen
	yes(m.level.at(11, 5) not in unseen, "right in front of the window")
	yes(m.level.at(10, 4) in unseen or m.level.at(10, 6) in unseen, "but not the corners beside it")
	for hex in unseen:
		yes(m.level.house[hex] == 0 and not m.level.clear(s.hex, hex), "only what he can't see in the house")


func test_not_through_a_wall_or_from_afar() -> void:
	var m := fresh()
	var s := ours(m, 11, 2)
	same(m.rooms(), [] as Array[Dictionary], "no window on that side")
	same(m.rooms(s.id, m.level.at(9, 5)).size(), 1, "as if he stood at the window")
	same(s.hex, m.level.at(11, 2), "and he hasn't moved")
	same(m.rooms(s.id, m.level.at(5, 5)), [] as Array[Dictionary], "too far to look in")


func test_two_see_more_than_one() -> void:
	var m := fresh()
	ours(m, 9, 5)
	var alone: int = m.rooms()[0].unseen.size()
	ours(m, 14, 5)
	yes(m.rooms()[0].unseen.size() < alone, "one at the window, one at the door")


func test_inside_you_see_all_of_one_room() -> void:
	var m := fresh()
	ours(m, 12, 5)
	same(m.rooms(), [{"house": 0, "unseen": PackedInt32Array()}] as Array[Dictionary], "nothing is hidden")


func test_it_does_not_tell_who_is_inside() -> void:
	var m := fresh()
	ours(m, 9, 5)
	var before := m.rooms()
	m.add(Squad.THEIRS, "enemy_rifleman", before[0].unseen[0], 0)
	same(m.rooms(), before, "someone you don't see changes nothing")


## The promise of the design: nobody has to go in blind.
func test_every_room_can_be_seen_from_outside() -> void:
	for id: String in Array(Campaign.story.missions).map(func(one: Dictionary) -> String: return one.id):
		var level := Mission.start(id, 1).level
		var outside := range(level.count).filter(func(h: int) -> bool: return level.house[h] < 0 and level.can_stand(h))
		for hex in level.count:
			if level.house[hex] >= 0 and level.can_stand(hex):
				yes(outside.any(func(h: int) -> bool: return level.distance(h, hex) <= 12 and level.clear(h, hex)), "%s: %d, %d in %s" % [id, level.column(hex), level.row(hex), level.houses[level.house[hex]]])
