extends SceneTree
## Plays campaigns of the long front, computer against computer. -- --from=0 --games=10 --real=1
## Without --real battles are settled by the odds in data/front.json. --time=50: starts no new campaign after that many seconds.
## Prints a line per battle and per campaign, for campaigns.sh.


func _init() -> void:
	var opt := {"from": "0", "games": "10", "real": "0", "time": "0", "show": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var data := Front.load_data()
	var commanders: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
	for g in range(int(opt.from), int(opt.from) + int(opt.games)):
		if int(opt.time) > 0 and Time.get_ticks_msec() > int(opt.time) * 1000:
			break
		var f := Front.create(data, g)
		var rng := RandomNumberGenerator.new()
		rng.seed = g
		var leads := PackedStringArray()
		var slowest := 0
		while f.winner < 0:
			var week := f.week
			# Whoever holds the radio post plans last, because it hears where a column goes.
			var orders := {}
			var last := 1 if f.holders[f._prize("radio")] == 1 else 0
			for side: int in [1 - last, last]:
				var t := Time.get_ticks_msec()
				orders.merge(FrontAI.new().plan(f.view(side), side, g, f.radio(side, orders), commanders[posmod(g / 3, commanders.size())] if side == 1 else {}))
				slowest = maxi(slowest, Time.get_ticks_msec() - t)
			if opt.show != "0":
				print("  week %d %s %s" % [week, _map(f), orders])
			f.march(orders)
			while not f.fights.is_empty():
				var r := f.fights[0]
				_fight(f, r, g, -1 if opt.real != "0" else rng.randi_range(0, 99))
			leads.append(str(f.ahead()))
			if opt.show != "0":
				print("    -> %s" % [f.events.filter(func(e: Dictionary) -> bool: return e.t != "march")])
		print("campaign %d winner=%d week=%d reason=%s leads=%s regions=%d-%d units=%d-%d slowest=%dms" % [g, f.winner, f.week, _reason(f), ",".join(leads),
			Array(f.holders).count(0), Array(f.holders).count(1), f.sizes[0], f.sizes[1], slowest])
	quit()


## roll: settles the battle by the odds instead of fighting it, -1 to fight.
func _fight(f: Front, r: int, g: int, roll: int) -> void:
	var n := [f.units_in(r, 0), f.units_in(r, 1)]
	var power := [0, 0]
	var had := [0, 0]
	for c in f.columns_in(r, 0) + f.columns_in(r, 1):
		for u: Array in c.units:
			power[c.side] += UnitType.all[UnitType.index(u[0])].worth * int(u[2])
			had[c.side] += int(u[2])
	var about := f.task(r)
	var comes := f.attacker(r)
	var late := f.groups(r, 0).size() + f.groups(r, 1).size() - 2
	var turns := 0
	var end: Dictionary
	if roll >= 0:
		end = FrontAI.guess(f, r, roll)
	else:
		var b := Battle.create(f.scenario(r), f.battle_seed(r))
		var last := ["", ""]
		while b.winner < 0:
			var orders := {}
			for side in 2:
				var ai := AI.new()
				orders.merge(ai.plan(b.view(side), side, g * 7 + side, last[side], b.commander if side == 1 else {}))
				last[side] = ai.name
			var foreseen := range(2).map(func(side: int) -> Dictionary: return Stopwatch.foresee(b, side, orders))
			b.begin(orders)
			b.play(Battle.STOP)
			var again := Stopwatch.answer(b, 0, foreseen[0])
			again.merge(Stopwatch.answer(b, 1, foreseen[1], b.commander))
			b.redirect(again)
			b.play(Battle.BEATS)
		turns = b.turn - 1
		end = {"won": b.winner, "left": Front.survivors(b)}
	var kept := [0, 0]
	for side in 2:
		for unit_name: String in end.left[side]:
			kept[side] += end.left[side][unit_name]
	print("battle %d week=%d %s %s task=%s attacker=%d held=%d late=%d units=%d-%d power=%d-%d strength=%d-%d won=%d turns=%d kept=%d-%d left=%d-%d" % [
		g, f.week, f.data.regions[r].id, f.weather(), about.replace(" ", "_"), comes, f.holders[r], late, n[0], n[1], power[0], power[1],
		had[0], had[1], end.won, turns, kept[0], kept[1], end.left[0].size(), end.left[1].size()])
	f.settle(r, end.won, end.left)


func _reason(f: Front) -> String:
	if f.holders[f.railhead(1 - f.winner)] == f.winner:
		return "railhead"
	return "count" if f.week == int(f.data.weeks) else "hopeless"


func _map(f: Front) -> String:
	var text := ""
	for r in f.holders.size():
		text += "%s:%s[%s|%s] " % [f.region_name(r).left(2), "-01"[f.holders[r] + 1], ",".join(f.columns_in(r, 0).map(func(c: Dictionary) -> String: return "%d*%d" % [c.id, c.units.size()])),
			",".join(f.columns_in(r, 1).map(func(c: Dictionary) -> String: return "%d*%d" % [c.id, c.units.size()]))]
	return text
