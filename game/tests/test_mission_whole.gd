extends TestSuite
## Everything at once: missions played at random with all actions, an alarm and a job. What must hold whatever happens.


const TEAM := {"Corin": "scout", "Harker": "rifleman", "Brandt": "gunner", "Marek": "engineer"}


## The yard or the village, with someone of everything somewhere.
static func some_mission(i: int) -> Mission:
	var level_id: String = ["test_yard", "village"][i % 2]
	var level := Level.named(level_id)
	var free: Array = range(level.count).filter(level.can_stand)
	var n := [0]
	var spot := func() -> Array:
		n[0] += 1
		var hex: int = free.pop_at(Odds.draw(i, 1000 + n[0]) % free.size())
		return [level.column(hex), level.row(hex)]
	var facing := func() -> int:
		n[0] += 1
		return Odds.draw(i, 1000 + n[0]) % 6
	var place: String = level.places.keys()[0]
	var data := {"name": "Test", "level": level_id, "soldiers": [], "enemies": [],
			"alarm": {"wave": [{"type": "enemy_rifleman", "hex": spot.call(), "facing": 3, "goal": spot.call()}, {"type": "enemy_gunner", "hex": spot.call(), "facing": 3, "goal": spot.call()}]},
			"win": [{"kind": "blow_up", "place": place}, {"kind": "take", "place": place, "get_out": true}, {"kind": "free", "place": place, "soldiers": [{"name": "Lena", "type": "rifleman", "hex": spot.call()}]},
					{"kind": "break_out", "edge": level.edges.keys()[0], "count": 2}, {"kind": "all_out"}][i % 5]}
	for name: String in TEAM:
		data.soldiers.append({"name": name, "type": TEAM[name], "hex": spot.call(), "facing": 0, "skill": Skills.of_type(TEAM[name])[i / 2 % 2].id})
	for e in 6:
		var it := {"type": "enemy_gunner" if e == 0 else "enemy_rifleman", "hex": spot.call(), "facing": facing.call()}
		if e in [1, 2]:
			it.role = "reserve"
		if e in [3, 4]:
			it.route = [it.hex, spot.call(), spot.call() + [2]]
			it.alarm_post = spot.call() + [facing.call()]
		data.enemies.append(it)
	return Mission.from_data(data, i)


## One soldier does something: moves, and then a random action of his bar that can be done.
static func do_something(m: Mission, s: Squad, luck: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var hexes := m.reach(s.id).hexes
	# A rescue and the job need some help to happen: whoever can, does it.
	var goals := m.down().map(func(d: Dictionary) -> Array: return ["rescue", d.id, d.hex])
	if m.objective().kind == "blow_up":
		goals.append_array(Array(m.objective().hexes).map(func(hex: int) -> Array: return ["work", 0, hex]))
	if s.skill == "patch":
		goals.append_array(m.soldiers.filter(func(o: Squad) -> bool: return o.side == Squad.OURS and not o.is_out() and o.strength < o.type.strength).map(func(o: Squad) -> Array: return ["patch", o.id, o.hex]))
	for goal: Array in goals:
		for hex: int in [s.hex] + Array(hexes):
			if m.level.distance(hex, goal[2]) <= 1 and m.preview(s.id, goal[0], goal[1], hex).problem == "":
				if hex != s.hex:
					events += m.move(s.id, hex)
				return events + m.act(s.id, goal[0], goal[1])
	if not hexes.is_empty() and Odds.draw(luck, 1) % 4 > 0:
		events += m.move(s.id, hexes[Odds.draw(luck, 2) % hexes.size()])
	if Odds.draw(luck, 6) % 5 == 0:
		return events  # He keeps his action, so that a friend can cover him.
	var able := m.actions(s.id).filter(func(a: Dictionary) -> bool: return a.problem == "" and not (a.action == "leave" and Odds.draw(luck, 4) % 3 > 0))
	if able.is_empty() or m.over != "":
		return events
	var action: String = able[Odds.draw(luck, 3) % able.size()].action
	var targets: Array = Array(m.places(s.id, action)) if action in Plans.ON_GROUND else m.targets(s.id, -1, action).filter(func(t: Dictionary) -> bool: return t.problem == "").map(func(t: Dictionary) -> int: return t.id)
	return events + m.act(s.id, action, targets[Odds.draw(luck, 5) % targets.size()])


func test_random_missions_never_tell_too_much_and_can_be_saved_anywhere() -> void:
	var told := {}
	var ends := {}
	for i in 80:
		var m := some_mission(i)
		var known := {}
		if i % 4 == 3:
			m.soldiers[-1].strength = 0  # Someone will miss him.
			m.alarm.wave = m.alarm.wave.slice(0, i % 8 - 3)
		for s in m.soldiers:
			known[s.id] = s.side == Squad.OURS or s.spotted
		for t in 10:
			var events: Array[Dictionary] = []
			for s: Squad in m.soldiers.duplicate():
				if s.side == Squad.OURS and not s.is_out() and m.over == "":
					events += do_something(m, s, i * 10000 + t * 100 + s.id)
			var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
			same(JSON.stringify(back.to_dict()) == JSON.stringify(m.to_dict()), true, "%d, turn %d: the same state" % [i, t])
			same(questions(back) == questions(m), true, "%d, turn %d: and the same answers" % [i, t])
			var turn := m.end_turn()
			same(JSON.stringify(back.end_turn()) == JSON.stringify(turn), true, "%d, turn %d: and the same turn" % [i, t])
			events += turn
			for e in events:
				told[e.kind] = true
				if e.kind == "spotted":
					known[e.id] = true
				elif e.kind == "freed":
					known[e.id] = true
				for key: String in ["id", "target"]:
					if e.has(key) and int(e[key]) >= 0:
						yes(known.get(e[key], false), "%d: %s of %s" % [i, e.kind, e[key]])
				if e.kind == "lost":
					known[e.id] = false
				for hit: Dictionary in e.get("soldiers", []):
					yes(m.soldiers[hit.id].side == Squad.OURS, "the end only tells of yours")
			for hexed in m.soldiers:
				yes(not hexed.is_there() or m.soldiers.all(func(o: Squad) -> bool: return o == hexed or not o.is_there() or o.hex != hexed.hex), "%d, turn %d: one on a hex: %s" % [i, t, hexed.name])
			if m.over != "":
				break
		ends[m.over] = true
	for kind: String in ["call", "report", "sign", "alarm", "wave", "observe", "charge", "blast", "opened", "work", "ready", "job", "home", "down", "rescued", "out", "end", "climb", "trap", "cut_down", "go", "fuse", "patch"]:
		yes(told.has(kind), "came up: " + kind)
	same(ends.size(), 3, "won, lost and still going: %s" % [ends.keys()])


## Everything the screen may ask.
static func questions(m: Mission) -> String:
	var all: Array = [m.remembered(), m.ghosts(), m.lamp(), m.objective(), m.down(), m.ahead(), m.charges, m.too_near()]
	for s in m.soldiers:
		if s.side == Squad.THEIRS:
			all.append(m.orders(s.id) if s.spotted else {})
			continue
		if s.is_out():
			continue
		var reach := m.reach(s.id)
		all.append_array([Array(reach.hexes), m.is_hidden(s.id), m.way_home(s.id), m.actions(s.id)])
		for i in range(0, reach.hexes.size(), 25):
			all.append(m.preview(s.id, "move", reach.hexes[i]))
			for one in m.actions(s.id, reach.hexes[i]):
				all.append(one)
				if one.action in ["grenades", "distract", "lane"]:
					continue
				for target: int in m.places(s.id, one.action, reach.hexes[i]) if one.action in Plans.ON_GROUND else PackedInt32Array(m.targets(s.id, reach.hexes[i], one.action).map(func(t: Dictionary) -> int: return t.id)):
					all.append(m.preview(s.id, one.action, target, reach.hexes[i]))
	return JSON.stringify(all)


func test_an_unknown_enemy_changes_no_answer() -> void:
	var compared := 0
	for i in 40:
		var m := some_mission(i)
		for t in 1 + i % 3:
			for s: Squad in m.soldiers.duplicate():
				if s.side == Squad.OURS and not s.is_out() and m.over == "":
					do_something(m, s, i * 10000 + t * 100 + s.id)
			m.end_turn()
		if i % 4 < 2 and m.over == "":  # On the way out.
			m.win.get_out = true
			m.job.state = "done"
			if m.alarm:
				m.alarm.state = Alarm.ALARM
		var unknown := m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS and not s.is_out() and not s.spotted)
		if m.over != "" or unknown.is_empty():
			continue
		var there: Array = range(m.level.count).filter(func(hex: int) -> bool:
			return m.level.can_stand(hex) and m.soldiers.all(func(s: Squad) -> bool: return s.hex != hex and (s.side == Squad.THEIRS or not m.level.clear(s.hex, hex))))
		if there.is_empty():
			continue
		var before := questions(m)
		for s: Squad in unknown:
			s.hex = there[Odds.draw(i, 30 + s.id) % there.size()]
			s.facing = Odds.draw(i, 31 + s.id) % 6
			s.group.mark = ["", "?", "!"][s.id % 3]
			s.errand = "back"
			s.watching = true
		same(questions(m) == before, true, "%d: all answers are the same" % i)
		compared += 1
	yes(compared > 15, "enough compared: %d" % compared)


## So nobody has to turn a soldier.
func test_where_yours_look_changes_nothing() -> void:
	for i in 16:
		var m := some_mission(i)
		for t in 4:
			var other := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
			for s in other.soldiers:
				if s.side == Squad.OURS:
					s.facing = (s.facing + 1 + Odds.draw(i, t * 10 + s.id) % 5) % 6
			same(questions(other) == questions(m), true, "%d, turn %d: the same answers" % [i, t])
			var told: Array[String] = []
			for one: Mission in [m, other]:
				var events: Array[Dictionary] = []
				for s: Squad in one.soldiers.duplicate():
					if s.side == Squad.OURS and not s.is_out() and one.over == "":
						events += do_something(one, s, i * 10000 + t * 100 + s.id)
				events += one.end_turn()
				var ours := func(e: Dictionary) -> bool: return int(e.get("id", -1)) >= 0 and one.soldiers[e.id].side == Squad.OURS
				events = events.filter(func(e: Dictionary) -> bool: return e.kind != "turn" or not ours.call(e))  # That is only for the eye.
				for e in events:
					if ours.call(e):
						e.erase("facing")
				told.append(JSON.stringify(events))
			same(told[0] == told[1], true, "%d, turn %d: and the same turn" % [i, t])
			if m.over != "":
				break


func test_what_a_blast_shows_is_what_it_does() -> void:
	var seen := 0
	for i in 200:
		var m := some_mission(i)
		for s in m.soldiers:
			s.spotted = s.side == Squad.THEIRS
			s.last_hex = s.hex
		var marek := m.soldiers[3]
		var at := m.soldiers[Odds.draw(i, 1) % m.soldiers.size()].hex
		m.charges.append({"hex": at, "turn": 0, "job": 0})
		var hits: Array = m.preview(marek.id, "set_off", at).hits
		var before := m.soldiers.map(func(s: Squad) -> int: return s.strength)
		m.act(marek.id, "set_off", at)
		for s in m.soldiers:
			var shown := 0
			for hit: Dictionary in hits:
				shown = hit.max if hit.id == s.id else shown
			same(before[s.id] - s.strength, shown, "%d: soldier %d" % [i, s.id])
			seen += 1 if shown > 0 else 0
	yes(seen > 200, "enough: %d" % seen)


func test_ahead_only_when_nothing_can_happen() -> void:
	var data := {"name": "Test", "cols": 40, "rows": 14}
	var m := Mission.on(Level.from_data(data), 1)
	m.add(Squad.OURS, "scout", m.level.at(2, 5))
	var guard := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(20, 5), 0)
	guard.looks = PackedInt32Array([0, 0, 3])
	m.look_round()
	same(m.ahead(), "", "it is quiet")
	var events := m.end_turn()
	same(m.ahead(events), "", "and goes on")
	m.soldiers[0].hex = m.level.at(13, 5)
	same(m.ahead(), "Someone comes near", "he will look this way")
	guard.group.mark = "?"
	m.soldiers[0].hex = m.level.at(2, 5)
	same(m.ahead(), "They are looking", "a group that noticed something")
	guard.group.mark = ""
	m._hurt(m.soldiers[0], 20)
	same(m.ahead(), "Scout needs you", "someone is down")
