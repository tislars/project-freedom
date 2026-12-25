extends SceneTree
## Plays battles between two AIs and prints one line per battle. -- --map=halden --weather=rain --from=0 --games=6
## --prize0=never, safe or always changes how side 0 weighs the prize of the telegram, --break0=5 lets it break off on turn 5.
## --fuse=2.4 sets the charge for turn 2, beat 4, whatever the AI wants, and --fuse=never leaves it. --bridge=0 is the first.
## --helpers=pell+tarn gives side 0 Old Pell and side 1 Ines Tarn. --helpers=no+no leaves everyone at home.
## --satchel=1 lets side 0 write papers as Capt. Threll does.
## --vets=1 or 2 gives two rifles units, a machine gun, scouts and tanks of each side that many skills. The enemy's follow from its
## commander, and those of side 0 from each commander in turn. How often they were used is printed.
## In a supply battle --buy0=... and --buy1=... let a side call in units in a fixed way instead of by the AI's choice.
## --force=0 plays with chosen forces: the enemy takes a list of its commander, and the player one of all nine lists in
## turn. Another number shifts who meets whom.

const MIX: Array[String] = ["tank", "rifles", "mg", "rifles"]


func _init() -> void:
	var opt := {"map": "halden", "from": "0", "games": "6", "show": "", "weather": "summer", "prize0": "", "break0": "0", "buy0": "", "buy1": "", "fuse": "", "bridge": "", "helpers": "", "force": "", "satchel": "", "vets": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var data := Battle.load_data(opt.map)
	if opt.helpers != "":
		data.specialists = Array(opt.helpers.split("+")).map(func(id: String) -> Array: return [] if id == "no" else [id])
	var weather := maxi(0, Battle.choices(data).find(opt.weather)) * 100
	for g in range(int(opt.from), int(opt.from) + int(opt.games)):
		var b := Battle.create(data, weather + g) if opt.force == "" else _with_force(data, weather + g, g + g / 9 + weather / 100 + int(opt.force))
		var forces := [_list(b, 0), _list(b, 1)] if opt.force != "" else []
		if opt.vets != "0":
			_train(b, g, int(opt.vets))
		var used := {}  # Per side and skill, how often.
		var last := ["", ""]
		var bought := [0, 0]
		var first := [0, 0]  # Units called in on turn 1.
		var took := [0, 0]
		var plans := ["", ""]
		var worst := 0
		var halfway := 0  # The longest thinking in a stopped turn, in ms.
		var turns := 0
		var time := 0
		var storms := 0
		var surprises := [0, 0]
		var special := [0, 0, 0]  # Plans that creep, have a rear guard, or send a scout to look.
		var lanes := 0  # Beats on which a gun fired along its lane.
		var gave_up := [0, 0]
		var cut := 0  # Units that were cut off, counted once each time.
		var bags := 0
		var signals := [0, 0]
		var stops := [0, 0]
		var written := [0, 0]
		var paid := [0, 0]  # The turn on which a side first paid a command point.
		var surprised := [0, 0]  # Stops that were possible: something unexpected happened, and there was a point left.
		var rides := [0, 0]
		var charge := ""
		var acts := ""
		var guns := [0, 0, 0]  # Left behind, manned, and manned by the other side.
		var planes := [0, 0]
		var struck := [0, 0]  # Enemies that a plane hit and that are still there, by the side of the plane.
		var friends := [0, 0]
		var men := [0, 0, 0, 0]  # Units with survivors of side 0 and 1 that side 0 picked up, then side 1.
		var taken := [0, 0]  # Units of each side that fell into enemy hands at once, not counting who surrendered.
		var shots := PackedInt32Array()  # Volleys and barrages, turn by turn.
		while b.winner < 0:
			var orders := {}
			for side in 2:
				var ai := AI.new()
				var view := b.view(side)
				var leader: Dictionary = b.commander if side == 1 else {"prize": opt.prize0}
				if side == 0 and opt.prize0 == "never":
					view.prize = -1
				var t := Time.get_ticks_msec()
				orders.merge(ai.plan(view, side, g * 7 + side, last[side], leader))
				worst = maxi(worst, Time.get_ticks_msec() - t)
				time += Time.get_ticks_msec() - t
				turns += ai.thought
				last[side] = ai.name
				if side == 0 and opt.satchel != "":
					var papers := Satchel.draft(b.view(0), 0, g)
					if papers != null:
						orders[Battle.satcheler(0)] = papers
				for i in 3:
					special[i] += int(ai.name.contains(["Creep", AI.GUARD, AI.SCOUT][i]))
				if opt["buy%d" % side] != "":
					orders[Battle.buyer(side)] = Order.buy(_fixed(opt["buy%d" % side], b, side, bought[side]))
				if orders.has(Battle.buyer(side)):
					bought[side] += (orders[Battle.buyer(side)] as Order).path.size()
					if b.turn == 1:
						first[side] = bought[side]
				if side == 0 and int(opt.break0) > 0 and b.turn >= int(opt.break0):
					orders.merge(_homeward(b), true)
				if b.charge != null and side != b.attacker() and opt.fuse != "":
					var at: int = (orders[Battle.fuser(side)] as Order).target if opt.bridge == "" else b.charge.bridges[int(opt.bridge)]
					orders[Battle.fuser(side)] = Order.fuse(at, int(opt.fuse.get_slice(".", 1)) if b.turn == int(opt.fuse.get_slice(".", 0)) else 0)
				plans[side] += ai.name + "; "
			var start := Time.get_ticks_msec()
			var foreseen := range(2).map(func(side: int) -> Dictionary: return Stopwatch.foresee(b, side, orders))
			time += Time.get_ticks_msec() - start
			b.after_beat = func() -> void:
				for e in b.events:
					if e.t == "strike" and e.beat == b.beat:
						for u in b.units:
							if u.alive and u.hex in e.hexes:
								(struck if u.side != e.side else friends)[e.side] += 1
			for side in 2:
				written[side] += int(orders.has(Battle.satcheler(side)))
			var backs := b.units.filter(func(u: Unit) -> bool: return (orders.get(u.id, u.order) as Order).type == Order.FALL_BACK).map(func(u: Unit) -> int: return u.id)
			b.begin(orders)
			b.play(Battle.STOP)
			var again := {}
			for side in 2:
				var t := Time.get_ticks_msec()
				again.merge(Stopwatch.answer(b, side, foreseen[side], b.commander if side == 1 else {}))
				halfway = maxi(halfway, Time.get_ticks_msec() - t)
				time += Time.get_ticks_msec() - t
				surprised[side] += int(Stopwatch.ready(b, side) and not Stopwatch.surprises(b, side, foreseen[side]).is_empty())
			b.redirect(again)
			b.play(Battle.BEATS)
			b.after_beat = Callable()
			for e in b.events:
				if e.t == "cache":
					took[b.unit(e.unit).side] += 1
				elif e.t in ["found", "pulled", "blast"]:
					var there := b.units.filter(func(u: Unit) -> bool: return u.alive and u.side == b.attacker() and b.map.gap(u.hex, e.hex) <= 1)
					charge += " %s:%d.%d" % [e.t, b.turn - 1, e.beat] + ("(%d near after the turn)" % there.size() if e.t == "blast" else "")
				elif e.t == "officer":
					acts += " officer%d:%d" % [e.side, b.turn - 1]
				elif e.t == "ford":
					var crossed := {}
					for m in b.events:
						if m.t == "move" and m.to == e.hex:
							crossed[m.unit] = true
					acts += " ford:%d(%d crossed, %s)" % [b.turn - 1, crossed.size(), "seen" if b.specialists[e.side].noticed else "unseen"]
				elif e.t == "signal":
					signals[e.side] += 1
				elif e.t == "radio":
					stops[e.side] += 1
				elif e.t == "off":
					rides[b.unit(e.unit).side] += 1
				elif e.t == "strike":
					planes[e.side] += 1
				elif e.t == "gun_left":
					guns[0] += 1
				elif e.t == "manned":
					guns[1] += 1
					guns[2] += int(e.from != b.unit(e.unit).side)
				elif e.t == "picked_up":
					men[b.unit(e.unit).side * 2 + e.from] += 1
				elif e.t == "captured":
					taken[b.unit(e.unit).side] += 1
				elif e.t == "surrender":
					gave_up[b.unit(e.unit).side] += 1
			for side in 2:
				if paid[side] == 0 and b.command[side] < Command.start(b.last_turn()):
					paid[side] = b.turn - 1
			if opt.vets != "0":
				_count_skills(b, orders.merged(again, true), backs, used)
			for u in b.units:
				cut += int(u.alive and u.cut == 1)
			bags += last.count(AI.BAG)
			storms += b.events.filter(func(e: Dictionary) -> bool: return e.t == "stormed").size()
			for e in b.events:
				if e.t == "stormed" and e.surprise:
					surprises[b.unit(e.unit).side] += 1
			lanes += b.events.filter(func(e: Dictionary) -> bool: return e.t == "lane").size()
			shots.append(b.events.filter(func(e: Dictionary) -> bool: return e.t in ["fire", "barrage"]).size())
		var left := [0, 0]
		var strength := [0, 0]
		for u in b.units:
			if u.alive:
				left[u.side] += 1
				strength[u.side] += u.strength
		print("%s %s %d %s winner=%d turns=%d out=%d units=%d-%d strength=%d-%d slowest_plan=%dms plan=%dms per_turn=%.1fms surrenders=%d-%d cut=%d bags=%d storms=%d surprises=%d-%d creeps=%d guards=%d looks=%d bridges=%d signals=%d-%d stops=%d-%d papers=%d-%d points=%d-%d paid=%d-%d surprised=%d-%d slowest_stop=%dms guns=%d/%d/%d lanes=%d rides=%d-%d planes=%d-%d struck=%d-%d own=%d-%d men=%d-%d/%d-%d taken=%d-%d shots=%s" % [
			opt.map, b.conditions.id, g, (b.commander.name as String).split(" ")[1], b.winner, b.turn - 1, b.out, left[0], left[1], strength[0], strength[1], worst, time / 2 / (b.turn - 1), float(time) / turns, gave_up[0], gave_up[1], cut, bags, storms, surprises[0], surprises[1], special[0], special[1], special[2], b.bridges.size(), signals[0], signals[1], stops[0], stops[1], written[0], written[1], b.command[0], b.command[1], paid[0], paid[1], surprised[0], surprised[1], halfway, guns[0], guns[1], guns[2], lanes, rides[0], rides[1], planes[0], planes[1], struck[0], struck[1], friends[0], friends[1], men[0], men[1], men[2], men[3], taken[0], taken[1], ",".join(Array(shots).map(str))])
		if opt.vets != "0":
			print("  skills %s" % used)
		for side in 2:
			var s: Satchel = b.finds[1 - side]
			if s != null:
				print("  papers of %d: place=%d found=%d caught=%s" % [side, s.place, s.found, s.caught])
		if data.has("telegram"):
			print("  prize=%s side=%d withdrawn=%s" % [data.telegram.prizes[b._sealed].kind, b.prize_side, b.withdrawn])
		if data.has("specialists"):
			print("  specialists:" + acts)
		if data.has("charge"):
			print("  charge: %s,%s" % [["north", "south"][b.charge.bridges.find(b.charge.hex)], charge])
		if not forces.is_empty():
			print("  force %s %s won=%d" % (forces + [b.winner]))
		if data.has("supplies"):
			print("  buy=%s/%s bought=%d-%d first=%d-%d caches=%d-%d left=%d-%d" % ([opt.buy0, opt.buy1] + bought + first + took + Array(b.pool)))
		if opt.show != "":
			print("  0: %s\n  1: %s" % plans)
	quit()


func _train(b: Battle, g: int, many: int) -> void:
	var leaders: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
	for side in 2:
		var paths: Dictionary = (b.commander if side == 1 else leaders[g % leaders.size()]).paths
		var left := {"rifles": 2, "mg": 1, "scouts": 1, "tank": 1}
		for u in b.units:
			if u.side == side and left.get(u.type.id, 0) > 0:
				left[u.type.id] -= 1
				u.skills = Skill.learned(many * 2, paths[u.type.id])
	b.look()


func _count_skills(b: Battle, orders: Dictionary, backs: Array, used: Dictionary) -> void:
	var add := func(side: int, what: String) -> void: used["%d %s" % [side, what]] = used.get("%d %s" % [side, what], 0) + 1
	for id: int in orders:
		if (orders[id] as Order).type == Order.SWING:
			add.call(b.unit(id).side, Skill.SWING)
		elif (orders[id] as Order).type == Order.RELIEVE:
			add.call(b.unit(id).side, Skill.RELIEVE)
		elif (orders[id] as Order).type == Order.NOISE:
			add.call(b.unit(id).side, Skill.NOISE)
		elif (orders[id] as Order).steel:
			add.call(b.unit(id).side, Skill.WAIT_FOR_STEEL)
	var stormed := {}
	var ran := {}
	for e in b.events:
		var u := b.unit(e.get("unit", -1))
		if e.t == "stormed":
			stormed[e.unit] = 0
			if b.talkers[u.side].get(e.target, -1) == b.turn - 1:
				add.call(u.side, Skill.PRISONERS)
		elif e.t == "move" and stormed.has(e.unit):
			stormed[e.unit] += 1
			if stormed[e.unit] == 2 and (u.can(Skill.FOLLOW) or u.can(Skill.ROLL_ON)):
				add.call(u.side, Skill.FOLLOW if u.can(Skill.FOLLOW) else Skill.ROLL_ON)
		elif e.t == "smoke" and e.from == e.to:
			add.call(u.side, Skill.SMOKE_POTS)
		elif e.t == "fire" and u.can(Skill.ON_THE_MOVE) and b.events.any(func(m: Dictionary) -> bool: return m.t == "move" and m.unit == e.unit and m.beat == e.beat):
			add.call(u.side, Skill.ON_THE_MOVE)
		elif e.t == "move" and e.from != e.to and u.can(Skill.SLIP_AWAY) and not ran.has(e.unit) and not (orders.get(e.unit, Order.hold()) as Order).moves():
			ran[e.unit] = true
			add.call(u.side, Skill.SLIP_AWAY)
		elif e.t == "fire" and e.beat == Battle.BEATS and e.unit in backs and u.can(Skill.LAST_OUT):
			add.call(u.side, Skill.LAST_OUT)
		elif e.t == "off" and u.can(Skill.RIDE_ALONG):
			add.call(u.side, Skill.RIDE_ALONG)
		elif e.t == "lane" and e.path.size() > FireLane.LENGTH:
			add.call(u.side, Skill.LONG_LANE)
	for u in b.units:
		if u.alive and u.dug_in and u.heading >= 0 and b.trenches.has(u.hex):
			add.call(u.side, Skill.TRENCH)
		if u.alive and b._lies_low(u) and not b.known[1 - u.side].get(u.id, Sighting.new()).seen and b.units.any(func(e: Unit) -> bool: return e.side != u.side and e.alive and b.can_see_hex(e, u.hex, true)):
			add.call(u.side, Skill.LIE_LOW)


## The nine lists of all commanders: name to types.
func _lists() -> Dictionary:
	var all := {}
	for who: String in Force.rules.lists:
		for i in 3:
			all["%s-%d" % [who.split(" ")[1], i + 1]] = Force.rules.lists[who][i]
	return all


func _with_force(data: Dictionary, seed_value: int, n: int) -> Battle:
	return Force.battle(data, seed_value, Force.placed(data, 0, _lists().values()[n % 9]))


## The name of the list that this side brought.
func _list(b: Battle, side: int) -> String:
	var kinds := b.units.filter(func(u: Unit) -> bool: return u.side == side).map(func(u: Unit) -> int: return u.kind)
	kinds.sort()
	var lists := _lists()
	for name: String in lists:
		var these: Array = lists[name].map(UnitType.index)
		these.sort()
		if these == kinds:
			return name
	return "unknown"


## Side 0 breaks off, and everyone hurries to the nearest hex on its edge.
func _homeward(b: Battle) -> Dictionary:
	var orders := {Battle.quitter(0): Order.break_off()}
	for u in b.units:
		if u.side != 0 or not u.alive or u.broken:
			continue
		var flood := b.map.flood(u.hex, u.type.foot)
		var to := 0
		for h in b.map.count:
			if b.map.edge(0, h) and b.unit_at(h) == null and flood[0][h] < flood[0][to]:
				to = h
		orders[u.id] = Order.along(BattleMap.route(flood[1], to), Order.RUSH)
	return orders


## The units a fixed way of buying calls in this turn: the kinds before the @ in turn, or mix. After the @: the turn from
## which it spends everything at once, "room" for as many as fit on the map, "each" for one a turn, or "loss" to replace.
static func _fixed(rule: String, b: Battle, side: int, bought: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	var kinds: Array = MIX if rule.begins_with("mix") else Array(rule.get_slice("@", 0).split("+"))
	var when := rule.get_slice("@", 1)
	var have := b.units.filter(func(u: Unit) -> bool: return u.side == side and u.alive).size()
	for g in b.expected(side):
		have += (g.units as Array).size() if g.side == side else 0
	var most: int = {"room": Battle.MOST_UNITS, "each": have + 1, "loss": ((b.data.player if side == 0 else b.data.enemy)[0] as Array).size()}.get(when, 99 if b.turn >= int(when) else 0)
	while rule != "none" and have + list.size() < most:
		var next := list + PackedInt32Array([UnitType.index(kinds[(bought + list.size()) % kinds.size()])])
		if b.buy_problem(side, next) != "" and kinds.size() > 1:
			next = list + PackedInt32Array([UnitType.RIFLES])
		if b.buy_problem(side, next) != "":
			break
		list = next
	return list
