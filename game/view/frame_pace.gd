class_name FramePace
extends RefCounted
## How steady a turn played. An average hides a short stutter during a barrage, so this counts late frames.

const BUDGET := 1.0 / 30

var frames: int = 0
var late: int = 0
var slowest: float = 0.0


func add(delta: float) -> void:
	frames += 1
	slowest = maxf(slowest, delta)
	if delta > BUDGET * 1.5:
		late += 1


func text() -> String:
	if frames == 0:
		return "Frames: play a turn to measure them."
	return "Frames in the last turn: slowest %d ms, %d of %d late." % [roundi(slowest * 1000), late, frames]
