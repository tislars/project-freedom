extends SceneTree
## How often two of yours could strike as one (ADR-107), if they had a bond: at the start of each of the first eight turns of the written ways (tests/routes/), for every two who are along. And after each soldier's orders in those turns, with a friend who comes once more.
##   godot --headless --path game -s res://tools/bonds.gd -- [part of a name ...]

const TURNS := 8

var ways: int = 0
var ways_with: int = 0  ## In how many ways any two could, in some turn.
var turns: int = 0
var turns_with: int = 0
var twos: int = 0  ## Two soldiers in one way.
var twos_with: int = 0
var in_place: int = 0  ## Turns in which some two could strike together without a step.
var later: int = 0  ## Turns in which, after somebody had his orders, a friend who had moved could come once more.
var later_twos: int = 0
var later_ways: int = 0
var maps: Dictionary = {}  ## Mission -> [ways, ways with].


func _initialize() -> void:
	var names := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at("res://tests/routes"):
		if file.ends_with(".txt") and (names.is_empty() or Array(names).any(func(one: String) -> bool: return one in file)):
			_play(FileAccess.get_file_as_string("res://tests/routes/" + file))
	print("Once more: %d ways, %d turns, %d twos." % [later_ways, later, later_twos])
	print("%d of %d ways, %d of %d turns, %d of %d twos. In place already: %d turns." % [ways_with, ways, turns_with, turns, twos_with, twos, in_place])
	for id: String in maps:
		print("  %s: %d of %d" % [id, maps[id][1], maps[id][0]])
	quit()


func _play(text: String) -> void:
	var it := Route.new()
	it.m = Route.begin(text)
	it._note([])
	var could := {}
	var more := {}
	var last := 0
	var ours := it.m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS).size()
	for line in text.split("\n"):
		var plain := (" " + line.strip_edges()).replace("\t", " ").get_slice(" # ", 0).strip_edges()
		it._read(plain)
		if not plain.begins_with("turn "):
			if it.m.over == "" and it.m.turn <= TURNS and it.m.side == Squad.OURS and plain != "" and turns > 0:
				var found := _twos(it.m, true)
				more.merge(found)
				if not found.is_empty() and last != it.m.turn:
					last = it.m.turn
					later += 1
			continue
		if it.m.over != "" or it.m.turn > TURNS:
			break
		turns += 1
		var now := _twos(it.m)
		could.merge(now)
		turns_with += int(not now.is_empty())
		in_place += int(it.m.soldiers.any(func(s: Squad) -> bool: return s.side == Squad.OURS and Together.SILENT.any(func(how: String) -> bool: return s.can(how) and it.m.foes(s).any(func(foe: Squad) -> bool: return not it.m.pairs(s.id, how, foe.id).is_empty()))))
	ways += 1
	ways_with += int(not could.is_empty())
	twos += ours * (ours - 1) / 2
	twos_with += could.size()
	later_twos += more.size()
	later_ways += int(not more.is_empty())
	var sum: Array = maps.get_or_add(it.m.id, [0, 0])
	sum[0] += 1
	sum[1] += int(not could.is_empty())


## Which two could, from where each gets by himself.
func _twos(m: Mission, again: bool = false) -> Dictionary:
	var found := {}
	var yours := m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out())
	for s: Squad in yours:
		for other: Squad in yours:
			if other == s or (again and not other.moved) or found.has(Vector2i(mini(s.id, other.id), maxi(s.id, other.id))):
				continue
			s.bond = other.name
			other.bond = s.name
			if _can(m, s, again):
				found[Vector2i(mini(s.id, other.id), maxi(s.id, other.id))] = true
			s.bond = ""
			other.bond = ""
	return found


func _can(m: Mission, s: Squad, again: bool) -> bool:
	for how: String in Together.SILENT:
		if not s.can(how):
			continue
		var near := m.within_reach(s.id, how) if how in Plans.CLOSE else {}
		for foe in m.foes(s):
			var all := m.pairs_as_one(s.id, how, foe.id)
			if near.has(foe.id):
				all.append_array(m.pairs_as_one(s.id, how, foe.id, near[foe.id]))
			if all.any(func(one: Dictionary) -> bool: return one.again or not again):
				return true
	return false
