extends TestSuite
## Every unit has a picture for every pose and direction, and it stands on its base.


func test_every_picture_is_there() -> void:
	yes(Miniatures.atlas.get_width() <= 4096 and Miniatures.atlas.get_height() <= 4096, "the atlas fits on a tablet")
	for kind in UnitType.all.size():
		for side in 2:
			for pose: String in ["stand", "move", "fire", "pinned"]:
				for facing in 6:
					var r := Miniatures.place(kind, side, pose, facing)
					var what := "%s %d %s %d" % [UnitType.all[kind].id, side, pose, facing]
					yes(Rect2(Vector2.ZERO, Miniatures.atlas.get_size()).encloses(r[0]), what + " is in the atlas")
					yes(r[1].has_point(Vector2.ZERO), what + " stands on its base")
