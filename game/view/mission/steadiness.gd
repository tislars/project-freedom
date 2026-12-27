class_name Steadiness
extends RefCounted
## How steady the enemy's turn plays, and how long a tap takes (ADR-021). It is told the time, in microseconds, so a test can make a slow frame.
## The clock starts before the enemy thinks. Otherwise the longest wait of all would not be in it.

const LATE := 1.5  ## A frame that takes more than this many times its share is late.
const SHARE := 1000000.0 / 30.0  ## The game never draws more than 30 frames a second.

var frames: int = 0
var late: int = 0
var slowest: float = 0.0  ## Milliseconds.
var thinking: float = 0.0  ## Of that, the most that the rules took for a turn.
var slowest_tap: float = 0.0  ## Milliseconds of work for one of your own taps, since the mission was opened.

var _last: int = -1  ## When the last frame was, or -1 while the clock stands still.


## Forgets the turns before. The slowest tap stays.
func clear() -> void:
	frames = 0
	late = 0
	slowest = 0.0
	thinking = 0.0


func begin(now: int) -> void:
	_last = now


## The rules are done with the turn.
func thought(now: int) -> void:
	thinking = maxf(thinking, (now - _last) / 1000.0)


func frame(now: int) -> void:
	if _last < 0:
		return
	frames += 1
	if is_late(now - _last):
		late += 1
	slowest = maxf(slowest, (now - _last) / 1000.0)
	_last = now


func stop() -> void:
	_last = -1


func runs() -> bool:
	return _last >= 0


func tap(took: int) -> void:
	slowest_tap = maxf(slowest_tap, took / 1000.0)


static func is_late(took: float) -> bool:
	return took > SHARE * LATE


## One line for the menu. Empty when there is nothing to tell yet.
func words() -> String:
	var parts: PackedStringArray = []
	if frames > 0:
		parts.append("Last enemy turn: %d of %d frames late, slowest %d ms, thinking %d ms." % [late, frames, roundi(slowest), roundi(thinking)])
	if slowest_tap > 0.0:
		parts.append("Slowest tap: %d ms." % roundi(slowest_tap))
	return " ".join(parts)
