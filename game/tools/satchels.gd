extends SceneTree
## Twins: the same battle with and without papers about each place that the enemy found on the turn before `at`.
## seen=1: the player saw the unit that went, at least three hexes from where it was without them.
func _plan(b: Battle, g: int, last: Array) -> Dictionary:
	var orders := {}
	for side in 2:
		var ai := AI.new()
		orders.merge(ai.plan(b.view(side), side, g * 7 + side, last[side], b.commander if side == 1 else {}))
		last[side] = ai.name
	return orders
func near(b: Battle, p: int, far: int) -> Array:
	return b.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.alive and Satchel._gap(b, u.hex, p) <= far).map(func(u: Unit) -> int: return u.id)
func _init() -> void:
	var opt := {"map": "veldon", "from": "0", "games": "9", "weather": "summer"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1]
	var data := Battle.load_data(opt.map)
	var weather := Battle.choices(data).find(opt.weather) * 100
	for g in range(int(opt.from), int(opt.from) + int(opt.games)):
		for at: int in [2, 4]:
			for p in Battle.create(data, weather + g).places.size():
				var a := Battle.create(data, weather + g)
				var last_a := ["", ""]
				while a.turn < at and a.winner < 0:
					a.resolve(_plan(a, g, last_a))
				if a.winner >= 0:
					continue
				var s := Satchel.new()
				s.place = p
				s.found = at - 1
				s.there = PackedInt32Array(near(a, p, Satchel.CLOSE))
				var b := a.copy()
				b.commander = a.commander
				b.satchels[0] = s
				b.trust[1] = 3
				var last_b := last_a.duplicate()
				var sent := -1
				var seen := [false]
				var left := [0]
				var moved := 0
				var arrived := false
				var twin_too := false
				var caught := -1
				var o := {}
				for t in 3:
					if b.winner >= 0:
						break
					var orders := _plan(b, g, last_b)
					# The same question to the same view: which unit goes because of the papers?
					var ai := AI.new()
					ai.plan(b.view(1), 1, g * 7 + 1, "", b.commander)
					var picked: Array = ai._reserve().keys()
					var r: int = picked[0] if not picked.is_empty() and (orders[picked[0]] as Order).moves() else -1
					if r >= 0 and sent < 0:
						sent = r
						left[0] = b.unit(r).hex
					var there := []  # Where that unit is on each beat without the papers.
					a.after_beat = func() -> void: there.append(a.unit(sent).hex if sent >= 0 else -1)
					if a.winner < 0:
						a.resolve(_plan(a, g, last_a))
					var beat := [0]
					# Seen by the player, three hexes or more from where it would have been.
					b.after_beat = func() -> void:
						if sent >= 0 and beat[0] < there.size() and b.known[0].has(sent) and b.known[0][sent].seen and b.map.gap(b.unit(sent).hex, there[beat[0]]) >= 3:
							seen[0] = true
						beat[0] += 1
					b.resolve(orders)
					if sent >= 0:
						if near(b, p, 3).has(sent): arrived = true
						if near(a, p, 3).has(sent): twin_too = true
						if a.unit(sent) != null: moved = maxi(moved, a.map.gap(a.unit(sent).hex, b.unit(sent).hex))
					if b.satchels[0].caught and caught < 0: caught = b.turn - 1
				a.after_beat = Callable()
				b.after_beat = Callable()
				while a.winner < 0: a.resolve(_plan(a, g, last_a))
				while b.winner < 0: b.resolve(_plan(b, g, last_b))
				print("TRY %s %s g=%d at=%d place=%d sent=%s arrived=%d twin=%d apart=%d seen=%d caught=%d winA=%d winB=%d" % [opt.map, opt.weather, g, at, p, b.unit(sent).type.id if sent >= 0 else "none", int(arrived), int(twin_too), moved, int(seen[0]), caught, a.winner, b.winner])
	quit()
