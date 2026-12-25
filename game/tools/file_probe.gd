extends SceneTree
func _init() -> void:
	var opt := {"from": "0", "games": "10", "style": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1]
	var data := Front.load_data()
	var commanders: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
	var style: Dictionary = commanders[int(opt.style)] if int(opt.style) >= 0 else {}
	for g in range(int(opt.from), int(opt.from) + int(opt.games)):
		var f := Front.create(data, g)
		var rng := RandomNumberGenerator.new()
		rng.seed = g
		while f.winner < 0:
			var week := f.week
			var orders := {}
			var last := 1 if f.holders[f.prize("radio")] == 1 else 0
			for side: int in [1 - last, last]:
				orders.merge(FrontAI.new().plan(f.view(side), side, g, f.radio(side, orders), commanders[posmod(g / 3, 3)] if side == 1 else {}))
			f.march(orders)
			if f.fights.is_empty():
				print("quiet %d week=%d" % [g, week])
				continue
			var led := f.fights[0]
			for r in f.fights:
				if f.units_in(r, 0) > f.units_in(led, 0):
					led = r
			var n := [f.units_in(led, 0), f.units_in(led, 1)]
			var tanks := f.columns_in(led, 0).any(func(c: Dictionary) -> bool: return c.units.any(func(u: Array) -> bool: return u[0] == "tank"))
			var about := [f.task(led), f.attacker(led), f.data.regions[led].id]
			var auto := AutoBattle.new(f, led)
			auto.leader = style
			auto.habits = Habits.new()
			auto.play()
			print("led %d style=%s week=%d him=%d units=%s tanks=%s about=%s won=%d turns=%d %s" % [g, opt.style, week, posmod(g / 3, 3), n, tanks, about, auto.won, auto.turn - 1, JSON.stringify(auto.habits.raw)])
			f.settle(led, auto.won, auto.left)
			while not f.fights.is_empty():
				var r := f.fights[0]
				var end := FrontAI.guess(f, r, rng.randi_range(0, 99))
				f.settle(r, end.won, end.left)
	quit()
