extends SceneTree
## Plays a route and prints its story. Arguments: the file in tests/routes/ without .txt, then "maps" for a map of each turn, "seed=7" for another seed, "day=fog" for another day, or "seeds=20" for a line for each of so many seeds.
## "known" tells only what your side knows. A path that ends in .txt is played from there.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var file := args[0] if args[0].ends_with(".txt") else "res://tests/routes/%s.txt" % args[0]
	var number := -1
	var many := 0
	var day := ""
	for arg in args:
		if arg.begins_with("seed="):
			number = arg.substr(5).to_int()
		elif arg.begins_with("seeds="):
			many = arg.substr(6).to_int()
		elif arg.begins_with("day="):
			day = arg.substr(4)
	if many > 0:
		for i in range(1, many + 1):
			var route := Route.play(file, i, false, false, day)
			print("seed %d: %s, problems %d" % [i, route.summary(), route.problems.size()])
	else:
		print(Route.play(file, number, "maps" in args, "known" in args, day).report())
	quit()
