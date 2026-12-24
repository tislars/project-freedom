extends TestSuite
## Labels on the map stay clear of the units.


func test_the_place_name_finds_a_free_spot() -> void:
	var b := field({Vector2i(8, 6): "v"})
	var board := Board.new()
	board.map = b.map
	board.places = [PackedInt32Array([b.map.at(8, 6)])]
	board.names = ["Halden"]
	var crowd := []
	for turn in 3:
		board._find_name_spots(crowd)
		yes(board._names_free[0] == 1, "free with %d units" % crowd.size())
		for h: int in crowd:
			yes(board._names_at[0].distance_to(board.at(h)) > 34, "clear of the unit on %d" % h)
		# Next time a unit stands right there.
		crowd = crowd + [Ground.hex_at(board._names_at[0], b.map)]
	board._find_name_spots(range(b.map.count))
	yes(board._names_free[0] == 0, "no room at all")
	board.free()


func test_the_view_of_the_action_never_shows_where_a_hidden_enemy_is() -> void:
	var b := field()
	var board := Board.new()
	board.map = b.map
	var mine := {"side": 0, "hex": b.map.at(2, 5), "strength": 10, "suppression": 0, "seen": true}
	var foe := {"side": 1, "hex": b.map.at(14, 9), "strength": 10, "suppression": 0, "seen": true}
	board.frames = [{0: mine}, {0: mine.merged({"suppression": 3}, true)}] as Array[Dictionary]
	board.story = [{"t": "fire", "beat": 1, "unit": 1, "target": 0, "from": foe.hex, "to": mine.hex}, {"t": "move", "beat": 1, "unit": 1, "from": foe.hex, "to": b.map.at(13, 9)}] as Array[Dictionary]
	yes(board.action().has_point(board.at(mine.hex)) and not board.action().has_point(board.at(foe.hex)), "only who was hit")
	board.frames[1][1] = foe
	yes(board.action().has_point(board.at(foe.hex)), "an enemy in sight belongs to it")
	board.free()
