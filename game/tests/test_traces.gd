extends TestSuite
## The view may only show traces of what the player saw.


func test_unseen_enemies_leave_no_traces() -> void:
	for seen: bool in [true, false]:
		var b := field()
		var tank := put(b, 1, "tank", 9, 5)
		var ground := Ground.new()
		ground.map = b.map
		var traces := Traces.new()
		traces.ground = ground
		var frames: Array[Dictionary] = []
		for i in 7:
			frames.append({tank.id: {"seen": seen}})
		traces.add(b, 1, frames, [{"t": "move", "beat": 1, "unit": tank.id, "from": tank.hex, "to": tank.hex - 1}, {"t": "destroyed", "beat": 2, "unit": tank.id, "hex": tank.hex}] as Array[Dictionary])
		same(traces.marks.map(func(m: Dictionary) -> String: return m.kind), ["track", "wreck"] if seen else [], "seen: %s" % seen)
		traces.free()
		ground.free()
