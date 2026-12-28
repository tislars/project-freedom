extends SceneTree
## How many men *Hold them* would save (ADR-106): plays the loud ways of the missions and lets the simple commander finish them, who never holds. At the first of your turns in which somebody could hold, it writes down who is still in it, and at the end who of them was lost.
## `godot --headless --path game -s res://tools/hold.gd -- 10 1` plays 10 seeds from 1. A line for each set of routes, and then all together: how often that turn came, how many were lost after it, and in how many games that was nobody, one or more. Holding costs one man each time.

const MISSIONS: Array[String] = ["halden", "ostrel", "sorrel", "orrin", "corvane", "keldrow", "wendrel", "kestrane", "brannock"]


class Watched extends Tally:
	var there: PackedInt32Array = []  ## Who was in it at that turn.
	var lay: int = 0  ## How many of those were down.

	func _end_turn() -> void:
		super()
		if there.is_empty() and m.over == "":
			for s in m.soldiers:
				if Hold.is_time(m, s):
					there = Hold.others(m, s)
					there.append(s.id)
					lay = m.down().size()
					return

	func gone() -> int:
		return Array(there).filter(func(id: int) -> bool: return m.soldiers[id].fate == "lost" or m.over != "won" and m.soldiers[id].fate != "home").size()


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var all := {}
	for id in MISSIONS:
		for i in Setup.sets(id):
			for way: String in ["ambush", "open"]:
				var file := Route.file_of(id, i, way)
				if not FileAccess.file_exists(file):
					continue
				var text := FileAccess.get_file_as_string(file)
				var here := {}
				for seed_number in range(args[1].to_int(), args[1].to_int() + args[0].to_int()):
					var one := _play(text, seed_number)
					for key: String in [way, "all"] + ([] if one.there.is_empty() else [way + ", nobody down" if one.lay == 0 else way + ", somebody down"]):
						_count(all, key, one)
					_count(here, "%s %d %s" % [id, i + 1, way], one)
				_tell(here)
	_tell(all)
	quit()


func _play(text: String, seed_number: int) -> Watched:
	var it := Watched.new()
	it.m = Route.begin(text, seed_number)
	it._note([])
	it._head()
	for line in text.split("\n"):
		it._line += 1
		line = (" " + line.strip_edges()).replace("\t", " ").get_slice(" # ", 0).strip_edges()
		if it.m.over == "" and not line.begins_with("expect"):
			it._read(line)
	it._read("fight %d" % maxi(Tally.TURNS - it.m.turn, 0))
	return it


func _count(into: Dictionary, key: String, one: Watched) -> void:
	var sum: Dictionary = into.get_or_add(key, {"games": 0, "could": 0, "men": 0, "lost": 0, "none": 0, "one": 0, "more": 0})
	sum.games += 1
	if one.there.is_empty():
		return
	var gone := one.gone()
	sum.could += 1
	sum.men += one.there.size()
	sum.lost += gone
	sum[["none", "one", "more"][mini(gone, 2)]] += 1


func _tell(sums: Dictionary) -> void:
	for key: String in sums:
		var sum: Dictionary = sums[key]
		var could := maxf(sum.could, 1.0)
		print("%-24s could in %3d of %3d games, %.1f men still in it, %.2f lost after that; nobody %d, one %d, more %d" % [key, sum.could, sum.games, sum.men / could, sum.lost / could, sum.none, sum.one, sum.more])
