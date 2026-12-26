extends TestSuite
## Counting late frames (ADR-021): the time is made up here, so a delay can be too.

const FRAME := 33333


func test_a_steady_turn() -> void:
	var it := Steadiness.new()
	it.begin(1000)
	for i in 10:
		it.frame(1000 + FRAME * (i + 1))
	it.stop()
	same([it.frames, it.late, roundi(it.slowest)], [10, 0, 33], "no frame is late")


func test_a_delay_is_seen() -> void:
	var it := Steadiness.new()
	it.begin(0)
	it.frame(FRAME)
	it.frame(FRAME + 49000)
	same(it.late, 0, "49 ms is not late yet")
	it.frame(FRAME + 49000 + 120000)
	same([it.late, roundi(it.slowest)], [1, 120], "120 ms is")


func test_thinking_counts() -> void:
	var it := Steadiness.new()
	it.begin(5000)
	it.thought(85000)
	it.frame(105000)
	it.stop()
	same([roundi(it.thinking), roundi(it.slowest), it.late], [80, 100, 1], "the wait while the enemy thinks is in the first frame")


func test_only_while_it_runs() -> void:
	var it := Steadiness.new()
	it.frame(900000)
	same([it.frames, it.words()], [0, ""], "nothing to tell before the first turn")
	it.begin(0)
	it.frame(200000)
	it.stop()
	it.frame(99000000)
	same([it.frames, it.late], [1, 1], "your own turn isn't measured")


## With Ahead several turns follow each other: the worst of all of them is told.
func test_more_turns() -> void:
	var it := Steadiness.new()
	for took: int in [40000, 90000, 35000]:
		it.begin(0)
		it.thought(took / 2)
		it.frame(took)
		it.stop()
	it.tap(12000)
	same([it.frames, it.late, roundi(it.slowest), roundi(it.thinking)], [3, 1, 90, 45], "all three")
	same(it.words(), "Last enemy turn: 1 of 3 frames late, slowest 90 ms, thinking 45 ms. Slowest tap: 12 ms.", "in words")
	it.clear()
	same([it.frames, it.words()], [0, "Slowest tap: 12 ms."], "the tap stays")
