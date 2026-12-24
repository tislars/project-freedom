extends SceneTree
## Plays battles between two AIs and prints one line per battle. -- --map=halden --weather=rain --from=0 --games=6


func _init() -> void:
	var opt := {"map": "halden", "from": "0", "games": "6", "show": "", "weather": "summer"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var data := Battle.load_data(opt.map)
	var weather := maxi(0, Battle.choices(data).find(opt.weather)) * 100
	for g in range(int(opt.from), int(opt.from) + int(opt.games)):
		var b := Battle.create(data, weather + g)
		var last := ["", ""]
		var plans := ["", ""]
		var worst := 0
		var turns := 0
		var time := 0
		var storms := 0
		var shots := PackedInt32Array()  # Volleys and barrages, turn by turn.
		while b.winner < 0:
			var orders := {}
			for side in 2:
				var ai := AI.new()
				var t := Time.get_ticks_msec()
				orders.merge(ai.plan(b.view(side), side, g * 7 + side, last[side], b.commander if side == 1 else {}))
				worst = maxi(worst, Time.get_ticks_msec() - t)
				time += Time.get_ticks_msec() - t
				turns += ai.thought
				last[side] = ai.name
				plans[side] += ai.name + "; "
			b.resolve(orders)
			storms += b.events.filter(func(e: Dictionary) -> bool: return e.t == "stormed").size()
			shots.append(b.events.filter(func(e: Dictionary) -> bool: return e.t in ["fire", "barrage"]).size())
		var left := [0, 0]
		var strength := [0, 0]
		for u in b.units:
			if u.alive:
				left[u.side] += 1
				strength[u.side] += u.strength
		print("%s %s %d %s winner=%d turns=%d out=%d units=%d-%d strength=%d-%d slowest_plan=%dms per_turn=%.1fms storms=%d bridges=%d shots=%s" % [
			opt.map, b.conditions.id, g, (b.commander.name as String).split(" ")[1], b.winner, b.turn - 1, b.out, left[0], left[1], strength[0], strength[1], worst, float(time) / turns, storms, b.bridges.size(), ",".join(Array(shots).map(str))])
		if opt.show != "":
			print("  0: %s\n  1: %s" % plans)
	quit()
