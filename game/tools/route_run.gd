extends SceneTree
## Plays a route and prints its story. Arguments: the file in tests/routes/ without .txt, then "maps" for a map of each turn, "seed=7" for another seed, or "seeds=20" for a line for each of so many seeds.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var file := "res://tests/routes/%s.txt" % args[0]
	var number := -1
	var many := 0
	for arg in args:
		if arg.begins_with("seed="):
			number = arg.substr(5).to_int()
		elif arg.begins_with("seeds="):
			many = arg.substr(6).to_int()
	if many > 0:
		for i in range(1, many + 1):
			var route := Route.play(file, i)
			print("seed %d: %s, problems %d" % [i, route.summary(), route.problems.size()])
	else:
		print(Route.play(file, number, "maps" in args).report())
	quit()
