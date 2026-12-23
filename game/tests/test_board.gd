extends TestSuite
## Labels on the map stay clear of the units.


func test_the_place_name_finds_a_free_spot() -> void:
	var b := field({Vector2i(8, 6): "v"})
	var board := Board.new()
	board.map = b.map
	board.zone = PackedInt32Array([b.map.at(8, 6)])
	board.place = "Halden"
	var crowd := []
	for turn in 3:
		board._find_name_spot(crowd)
		yes(board._name_free, "free with %d units" % crowd.size())
		for h: int in crowd:
			yes(board._name_at.distance_to(board.at(h)) > 34, "clear of the unit on %d" % h)
		# Next time a unit stands right there.
		crowd = crowd + [Ground.hex_at(board._name_at, b.map)]
	board._find_name_spot(range(b.map.count))
	yes(not board._name_free, "no room at all")
	board.free()
