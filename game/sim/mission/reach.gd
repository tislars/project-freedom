class_name Reach
extends RefCounted
## Where a soldier can go in one move, and how.

var level: Level
var start: int
var speed: int  ## How many steps it can take.
var sneaks: int  ## Up to this many steps it sneaks, beyond that it walks.
var steps: PackedInt32Array = []  ## For each hex how many steps away it is, or -1.
var hexes: PackedInt32Array = []  ## All it can move to, nearest first.


## `taken` has a 1 for each hex where nobody can pass.
static func find(level_: Level, start_: int, speed_: int, sneaks_: int, taken: PackedByteArray) -> Reach:
	var it := Reach.new()
	it.level = level_
	it.start = start_
	it.speed = speed_
	it.sneaks = sneaks_
	it.steps.resize(level_.count)
	it.steps.fill(-1)
	it.steps[start_] = 0
	var queue := PackedInt32Array([start_])
	var i := 0
	while i < queue.size():
		var hex := queue[i]
		i += 1
		var far := it.steps[hex] + 1
		if far > speed_:
			break
		for to in level_.next.slice(hex * 6, hex * 6 + 6):
			if to >= 0 and it.steps[to] < 0 and taken[to] == 0:
				it.steps[to] = far
				queue.append(to)
	it.hexes = queue.slice(1)
	return it


func has(hex: int) -> bool:
	return hex >= 0 and hex < steps.size() and steps[hex] > 0


func pace(hex: int) -> String:
	return "sneak" if steps[hex] <= sneaks else "walk"


## The way there, with the start and the end. Of all shortest ways the one that stays nearest to the straight line. Empty when it can't get there.
func path(hex: int) -> PackedInt32Array:
	if not has(hex):
		return PackedInt32Array()
	var way := PackedInt32Array([hex])
	var line := level.centre(hex) - level.centre(start)
	while way[-1] != start:
		var best := -1
		var least := 0
		for d in 6:
			var from := level.next[way[-1] * 6 + d]
			if from >= 0 and steps[from] == steps[way[-1]] - 1:
				var off := absi(Geometry.cross(line, level.centre(from) - level.centre(start)))
				if best < 0 or off < least:
					best = from
					least = off
		way.append(best)
	way.reverse()
	return way
