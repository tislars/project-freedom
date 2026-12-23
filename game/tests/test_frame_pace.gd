extends TestSuite


func test_one_stutter_is_not_hidden_by_the_average() -> void:
	var p := FramePace.new()
	for i in 299:
		p.add(1.0 / 30)
	same(p.late, 0, "a steady turn has no late frames")
	p.add(0.12)
	same(p.text(), "Frames in the last turn: slowest 120 ms, 1 of 300 late.", "text")


func test_the_game_is_limited_to_the_budget() -> void:
	same(int(ProjectSettings.get_setting("application/run/max_fps")), roundi(1 / FramePace.BUDGET), "frames per second")
