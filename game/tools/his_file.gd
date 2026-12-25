extends SceneTree
## Plays battles of the campaign in which side 0 attacks and keeps to one habit, against an enemy with or without a file
## on that. -- --habit=tanks --file=right --from=0 --games=10. habit: a mark of HisFile, or "" for the AI as it is. file: none,
## right (four times that habit), wrong (four times the opposite) or own: what he saw in the campaigns before, one after another.
## Prints a line per battle, and one per campaign with file=own.


func _init() -> void:
	var opt := {"from": "0", "games": "10", "habit": "", "file": "none", "style": "-1"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var data := Front.load_data()
	var leaders: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
	var style: Dictionary = leaders[int(opt.style)] if int(opt.style) >= 0 else {}
	var files := leaders.map(func(_l: Dictionary) -> HisFile: return HisFile.from_dict({}))
	for g in range(int(opt.from), int(opt.from) + int(opt.games)):
		var f := Front.create(data, g)
		var rng := RandomNumberGenerator.new()
		rng.seed = g
		var file: HisFile = files[posmod(g / 3, leaders.size())]
		if opt.file in ["right", "wrong"]:
			file = _sure_of(opt.habit, opt.file == "right")
		var led := 0
		while f.winner < 0:
			var orders := {}
			var last := 1 if f.holders[f.prize("radio")] == 1 else 0
			for side: int in [1 - last, last]:
				orders.merge(FrontAI.new().plan(f.view(side), side, g, f.radio(side, orders), leaders[posmod(g / 3, leaders.size())] if side == 1 else {}))
			f.march(orders)
			# The player leads the battle with most of their units.
			var mine := Array(f.fights)
			mine.sort_custom(func(a: int, b: int) -> bool: return f.units_in(a, 0) * 10 - a > f.units_in(b, 0) * 10 - b)
			var real := false
			while not f.fights.is_empty():
				var r := f.fights[0]
				var end := FrontAI.guess(f, r, rng.randi_range(0, 99))
				if r == mine[0] and (f.attacker(r) == 0 or opt.file == "own"):
					var b := _fight(f, r, g, file if opt.file != "none" else null, opt.habit, style)
					led += 1
					real = true
					if opt.file == "own":
						file.add(b[1])
						end = {"won": b[0].winner, "left": Front.survivors(b[0])}
				f.settle(r, end.won, end.left)
			if real and opt.file == "own":
				print("  %s sure of %s, pages %s" % [leaders[posmod(g / 3, leaders.size())].name, file.convictions(), JSON.stringify(file.pages)])
		if opt.file == "own":
			print("campaign %d winner=%d led=%d sure=%s" % [g, f.winner, led, JSON.stringify(file.convictions())])
	quit()


func _sure_of(habit: String, right: bool) -> HisFile:
	var d := {}
	for line: String in HisFile.LINES:
		if habit in HisFile.LINES[line]:
			var mark: String = habit if right else HisFile.LINES[line][1 - HisFile.LINES[line].find(habit)]
			d[line] = [mark, mark, mark, mark]
	return HisFile.from_dict(d)


func _fight(f: Front, r: int, g: int, file: HisFile, habit: String, style: Dictionary) -> Array:
	var d := f.scenario(r)
	if file != null:
		file.prepare(d, "He")
	var b := Battle.create(d, f.battle_seed(r))
	var habits := Habits.new()
	b.after_beat = func() -> void: habits.see(b)
	var last := ["", ""]
	var time := 0
	var thought := 0
	while b.winner < 0:
		var orders := {}
		for side in 2:
			var ai := AI.new()
			var t := Time.get_ticks_usec()
			var plan := ai.plan(b.view(side), side, g * 7 + side, last[side], b.commander if side == 1 else style)
			if side == 1:
				time += Time.get_ticks_usec() - t
				thought += ai.thought
			orders.merge(_by_habit(b, plan, habit) if side == 0 else plan)
			last[side] = ai.name
		Stopwatch.play(b, orders)
	print("battle %d week=%d %s attacker=%d him=%d habit=%s post=%s won=%d turns=%d marks=%s ms=%d thought=%d" % [g, f.week, f.data.regions[r].id, d.attacker, posmod(g / 3, 3), habit,
		(d.get("post", {"name": "-"}).name as String).replace(" ", "_"), b.winner, b.turn - 1, JSON.stringify(habits.marks), time / 1000 / (b.turn - 1), thought / (b.turn - 1)])
	return [b, habits.marks]


## The plan of the AI, bent to this habit.
func _by_habit(b: Battle, plan: Dictionary, habit: String) -> Dictionary:
	for u in b.units:
		if u.side != 0 or not u.alive or u.broken:
			continue
		var o: Order = plan.get(u.id, u.order)
		var waits := false
		match habit:
			"late":
				waits = b.turn <= Habits.EARLY
			"tanks":
				waits = b.turn <= 1 and u.type.foot and b.units.any(func(x: Unit) -> bool: return x.side == 0 and x.alive and not x.type.foot)
			"infantry":
				waits = b.turn <= 2 and not u.type.foot
		if waits and o.moves():
			plan[u.id] = Order.hold()
	if habit == "two" and b.turn <= 3:
		_send_around(b, plan)
	return plan


## One foot unit takes the other way in.
func _send_around(b: Battle, plan: Dictionary) -> void:
	var own := b.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.alive and not u.broken and u.kind == UnitType.RIFLES)
	if own.is_empty():
		return
	var u: Unit = own[-1]
	var to := b.zone[0]
	var extra := PackedInt32Array()
	extra.resize(b.map.count)
	for h in BattleMap.route(b.map.flood(u.hex, true)[1], to):
		for x in b.map.count:
			if b.map.gap(x, h) <= 1 and b.map.gap(x, to) > 1:
				extra[x] = HisFile.ASIDE
	var way := BattleMap.route(b.map.flood(u.hex, true, extra)[1], to)
	if way.size() > 1:
		plan[u.id] = Order.along(way.slice(0, -1))
