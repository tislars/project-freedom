extends SceneTree
## The patrol workshop: proposes other sets of routes for a mission, throws away what breaks the rules for a map, plays the rest, and says which are worth playing. Run it with workshop.sh.
## Arguments: a mission, the first number and how many. The same number always gives the same set. With "sets" in the place of the first number it judges the sets that the mission has, to see what it makes of those.
## For each it prints a line of JSON, and for a good one also the set and its ways, ready for data/missions/ and tests/routes/.

const GAMES := 10
const TRIES := 12  ## From each start, for the quiet way.
const TURNS := 25

var _id: String
var _starts: Array


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	_id = args[0]
	_starts = Setup.starts(_id).map(func(d: Dictionary) -> String: return d.id)
	if args[1] == "sets":
		var sets: Array = Setup.read(_id).sets
		for i in sets.size():
			_judge("set %d" % i, sets[i], i, "stories" in args)
	else:
		for i in args[2].to_int():
			var number := args[1].to_int() + i
			var patrols := Patrols.of(_id, number)
			var one := patrols.propose()
			print("THROWN ", number, " ", patrols.thrown)
			_judge(str(number), one, -1, "stories" in args)
	quit()


## Plays one set, and stops at the first thing that is wrong with it. `own` is which one of the mission it is, or -1.
func _judge(called: String, one: Dictionary, own: int, stories: bool) -> void:
	var began := Time.get_ticks_msec()
	var said := {"set": called, "why": ""}
	var ways := {}
	var wrong := Patrols.of(_id, 0).problems(one)
	if not wrong.is_empty():
		said.why = "rules: " + ", ".join(wrong)
	for step: Callable in [_is_new.bind(one, own, said), _is_a_fight.bind(one, said, ways), _has_a_quiet_way.bind(one, said, ways, stories), _has_an_ambush.bind(one, said, ways), _is_worse_to_wait.bind(one, said, ways)]:
		if said.why == "" or own >= 0:
			step.call()
	said.good = 1 if said.why == "" else 0
	said.seconds = (Time.get_ticks_msec() - began) / 1000
	print("WORKSHOP ", JSON.stringify(said))
	if said.why == "" or own >= 0:
		print("SET ", JSON.stringify(one))
		for way: String in ways:
			print("WAY ", way, "\n", ways[way], "\nEND")


func _data(one: Dictionary, start: String) -> Dictionary:
	var it := Setup.fill(Setup.read(_id), 1, {"set": 0, "start": start})
	it.erase("learned")
	it.merge(one.duplicate(true), true)
	return it


func _play(one: Dictionary, start: String, number: int, text: String) -> Route:
	var m := Mission.from_data(_data(one, start), number)
	m.id = _id
	return Tally.of(m, text, false)


## The quiet ways of the sets that are there already don't work here.
func _is_new(one: Dictionary, own: int, said: Dictionary) -> void:
	for i in Setup.sets(_id):
		var text := FileAccess.get_file_as_string(Route.file_of(_id, i, "quiet"))
		var start := _starts[0] as String if "\nstart " not in text else text.get_slice("\nstart ", 1).get_slice("\n", 0)
		var m := Mission.from_data(_data(one, start), 1)
		var route := Route.on(m, text)
		if i != own and route.won() and route.losses() == 0 and route.problems.is_empty():
			said.why += "the quiet way of set %d works here too. " % i


## Who only fights can win it, at a price.
func _is_a_fight(one: Dictionary, said: Dictionary, ways: Dictionary) -> void:
	var best := 999.0
	said.fight = {}
	for start: String in _starts:
		var won := 0
		var lost := 0
		var cost := 0
		var good := -1
		for number in range(1, GAMES + 1):
			var route := _play(one, start, number, "")
			cost += route.cost()
			won += 1 if route.won() else 0
			lost += route.losses()
			if good < 0 and route.won() and route.losses() <= 1 and route.m.turn <= 12:
				good = number
		said.fight[start] = [won, lost]
		if won >= GAMES * 9 / 10 and lost >= GAMES / 5 and lost <= GAMES * 2 and good > 0 and lost < best:
			best = lost
			said.open_cost = cost / GAMES
			ways.open = "mission %s\nseed %d\nset SET\nstart %s\nfight 16\nexpect won" % [_id, good, start]
	if not ways.has("open"):
		said.why += "only fighting: %s. " % said.fight


func _has_a_quiet_way(one: Dictionary, said: Dictionary, ways: Dictionary, stories: bool) -> void:
	var told := []
	var it := Sneaker.find(func(start: String) -> Dictionary: return _data(one, start), _starts, 1, TRIES, told, stories)
	said.tries = told.size()
	if stories:
		print("\n".join(told))
	if not it.is_quiet():
		said.why += "no quiet way found. "
		said.last = told.slice(-2) if not stories else []
		return
	said.quiet = {"turns": it.m.turn, "taken": it.strikes, "idle": Array(it.idle)}
	ways.quiet = "mission %s\nseed 1\nset SET\n%s" % [_id, "\n".join(it.lines)]
	if it.longest_idle() > 1 or (1 in it.idle and 2 in it.idle):
		said.why += "nothing to do on the quiet way: %s. " % [Array(it.idle)]


## The first blow of the quiet way, and then a fight.
func _has_an_ambush(one: Dictionary, said: Dictionary, ways: Dictionary) -> void:
	if not ways.has("quiet"):
		return
	var text := ""
	var start := ""
	var struck := false
	for line: String in ways.quiet.split("\n"):
		if line.begins_with("start "):
			start = line.get_slice(" ", 1)
		if line.begins_with("expect") or (struck and line.begins_with("turn")):
			break
		if line.begins_with("turn") or line.begins_with("  "):
			text += line + "\n"
		struck = struck or " takedown " in line or " knock_out " in line or line == "turn 4"
	var won := 0
	var lost := 0
	var cost := 0
	var good := -1
	for number in range(1, GAMES + 1):
		var route := _play(one, start, number, text)
		cost += route.cost()
		won += 1 if route.won() else 0
		lost += route.losses()
		if good < 0 and route.won() and route.losses() <= 1 and route.problems.is_empty():
			good = number
	said.ambush = [won, lost]
	said.ambush_cost = cost / GAMES
	if won < GAMES * 9 / 10 or good < 0:
		said.why += "the ambush: %s. " % [said.ambush]
		return
	ways.ambush = "mission %s\nseed %d\nset SET\nstart %s\n%sfight 16\nexpect won" % [_id, good, start, text]


## Who only waits does worse than who fights or lies in ambush, on average.
func _is_worse_to_wait(one: Dictionary, said: Dictionary, ways: Dictionary) -> void:
	var cost := 0
	var worst := -1
	var number_of_worst := 1
	for number in range(1, GAMES + 1):
		var this := _play(one, _starts[0], number, "wait 9").cost()
		cost += this
		if this > worst:
			worst = this
			number_of_worst = number
	said.wait_cost = cost / GAMES
	if said.wait_cost <= maxi(said.get("open_cost", 0), said.get("ambush_cost", 0)):
		said.why += "waiting pays more. "
	ways.wait = "mission %s\nseed %d\nset SET\nstart %s\nwait 9\nfight 14" % [_id, number_of_worst, _starts[0]]
