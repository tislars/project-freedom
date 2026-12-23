extends SceneTree
## Plays battles between two AIs and prints one line per battle. -- --map=halden --from=0 --games=6


func _init() -> void:
	var opt := {"map": "halden", "from": "0", "games": "6", "show": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var data := Battle.load_data(opt.map)
	for g in range(int(opt.from), int(opt.from) + int(opt.games)):
		var b := Battle.create(data, g)
		var last := ["", ""]
		var plans := ["", ""]
		var worst := 0
		var turns := 0
		var time := 0
		while b.winner < 0:
			var orders := {}
			for side in 2:
				var ai := AI.new()
				var t := Time.get_ticks_msec()
				orders.merge(ai.plan(b.view(side), side, g * 7 + side, last[side]))
				worst = maxi(worst, Time.get_ticks_msec() - t)
				time += Time.get_ticks_msec() - t
				turns += ai.thought
				last[side] = ai.name
				plans[side] += ai.name + "; "
			b.resolve(orders)
		var left := [0, 0]
		var strength := [0, 0]
		for u in b.units:
			if u.alive:
				left[u.side] += 1
				strength[u.side] += u.strength
		print("%s %d winner=%d turns=%d units=%d-%d strength=%d-%d slowest_plan=%dms per_turn=%.1fms" % [
			opt.map, g, b.winner, b.turn - 1, left[0], left[1], strength[0], strength[1], worst, float(time) / turns])
		if opt.show != "":
			print("  0: %s\n  1: %s" % plans)
	quit()
