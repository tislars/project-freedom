extends TestSuite
## The patrol workshop (ADR-097): sets of routes that are proposed, and the commander that looks for a quiet way through them.

const Routes := preload("res://tests/test_mission_routes.gd")


static func sneaks(m: Mission) -> Sneaker:
	var it := Sneaker.new()
	it.m = m
	it.play_on()
	return it


func test_the_file_of_each_set() -> void:
	same([0, 1, 2, 3].map(func(i: int) -> String: return Route.file_of("halden", i, "quiet").get_file()), ["halden_quiet.txt", "halden_b_quiet.txt", "halden_c_quiet.txt", "halden_d_quiet.txt"], "a letter for each but the first")


func test_the_same_number_gives_the_same_set() -> void:
	var one := Patrols.of("halden", 5).propose()
	same(JSON.stringify(one), JSON.stringify(Patrols.of("halden", 5).propose()), "twice the same")
	yes(JSON.stringify(one) != JSON.stringify(Patrols.of("halden", 7).propose()), "another number is another set")
	same(Patrols.of("halden", 0).problems(one).size(), 0, "it keeps to the rules for a map")


func test_the_sets_of_halden_keep_to_the_rules() -> void:
	for one: Dictionary in Setup.read("halden").sets:
		same(Array(Patrols.of("halden", 0).problems(one)), [], "nothing is wrong")


func test_what_breaks_the_rules_is_found() -> void:
	var with := func(change: Callable) -> Array:
		var one: Dictionary = Setup.read("halden").sets[0].duplicate(true)
		change.call(one.enemies)
		return Array(Patrols.of("halden", 0).problems(one))
	var leave := func(all: Array) -> void:  # The patrol on the bank sees it too, for half of his round.
		all[0].hex = [36, 24]
		all[1].route = [[27, 23, 3]]
		all[1].hex = [27, 23]
	yes("nobody guards the job" in with.call(leave), "the bridge without its guard")
	yes("the reserve stands together" in with.call(func(all: Array) -> void: all[7].hex = [13, 14]), "the reserve")
	yes("Street can't walk his round" in with.call(func(all: Array) -> void: all[3].route = [[20, 14], [4, 16]]), "too far for one turn")
	yes("Gun has no free hex" in with.call(func(all: Array) -> void: all[5].hex = all[4].hex), "two on one hex")


func test_careful_stops_for_someone_new_and_may_go_on() -> void:
	var m := Routes.meadow({"kind": "all_out"})
	var route := Route.on(m, "turn 1\n  Corin careful 12,5\nexpect Corin 12,5")
	same(route.problems.size(), 0, route.report())


func test_the_commander_finds_a_quiet_way() -> void:
	var it := sneaks(Routes.meadow())
	yes(it.is_quiet() and it.marks.is_empty(), "%s: %s" % [it.why, it.report()])
	var again := Route.on(Routes.meadow(), "\n".join(it.lines))
	same([again.problems.size(), again.won(), again.marks.size()], [0, true, 0], "what it wrote down is that way: " + again.report())


## It doesn't cheat (ADR-006): somebody your side doesn't know of changes nothing in what it does first.
func test_the_commander_knows_no_more_than_you() -> void:
	var first := []
	for at: Array in [[], [28, 2], [28, 10]]:
		var m := Routes.meadow({"kind": "take", "place": "spot"}, [] if at.is_empty() else [{"name": "Friend", "type": "enemy_rifleman", "hex": at, "facing": 0}])
		m.soldiers.filter(func(s: Squad) -> bool: return s.name == "Friend").map(func(s: Squad) -> void: s.spotted = false)
		same(m.known(Squad.OURS).any(func(s: Squad) -> bool: return s.name == "Friend"), false, "nobody knows of him")
		var it := Sneaker.new()
		it.m = m
		it._note([])
		it._play_turn()
		first.append("\n".join(it.lines))
	same(first, [first[0], first[0], first[0]], "the same orders")
	yes(first[0] != "", "and there are some")
