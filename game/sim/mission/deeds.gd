class_name Deeds
extends RefCounted
## What happens when a soldier moves or acts, yours or theirs. It changes the mission and tells of it as events. Whether he may is decided in Plans.


static func do(m: Mission, s: Squad, action: String, target: int, plan: Dictionary) -> void:
	s.acted = true
	if not (action in Plans.FELLS and m.soldiers[target].is_cold()):  # He was taken already.
		m._did(s, action)
	if Coat.ends(action):
		Coat.drop(m, s)
	match action:
		"shoot":
			_shoot(m, s, m.soldiers[target], plan)
		"suppress":
			_attack(m, s)
			m._aim(s, m.soldiers[target].hex)
			m._say({"kind": "suppress", "id": s.id, "target": target, "from": s.hex, "at": m.soldiers[target].hex, "facing": s.facing})
			for other in Plans.burst(m, s, m.soldiers[target].hex):
				m._pin(other)
				m._attacked(other, s)
		"storm":
			var other := m.soldiers[target]
			var way := PackedInt32Array([s.hex, other.hex])
			_attack(m, s)
			m._aim(s, other.hex)
			m._say({"kind": "storm", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing})
			m._hurt(other, SquadType.number("storm", "damage"))
			m._attacked(other, s)
			if other.is_out():
				s.hex = other.hex
				s.gave_away = s.hex  # He stands where they heard it.
				say_move(m, s, way)
				Geese.step(m, s, "walk")
		"grenades":
			_attack(m, s)
			s.uses.grenades -= 1
			m._aim(s, target)
			m._say({"kind": "grenade", "id": s.id, "from": s.hex, "at": target, "facing": s.facing, "left": s.uses.grenades})
			for other in Plans.grenade_hits(m, target, s.hex):
				m._hurt(other, SquadType.number("grenades", "damage"))
				if other.side != s.side:
					m._attacked(other, s)
			if Works.breaks_telephone(m, target):
				Works.break_telephone(m)
		"takedown":
			var other := m.soldiers[target]
			m._aim(s, other.hex)
			m._say({"kind": "takedown", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing})
			m._hurt(other, SquadType.number("takedown", "damage"))
			m._attacked(other, s)
		"knock_out":
			var other := m.soldiers[target]
			m._aim(s, other.hex)
			m._say({"kind": "knock_out", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing, "ends": 1 if other.is_cold() else 0})
			if other.is_cold():
				m._hurt(other, SquadType.number("knock_out", "damage"))
			else:
				other.cold = m.turn + SquadType.number("knock_out", "turns")
				m._pin(other)
				m._say({"kind": "cold", "id": other.id, "at": other.hex})
				Notice.miss(m, other)
				Alarm.lose(m, other)
		"rescue":
			var other := m.soldiers[target]
			m._aim(s, other.hex)
			other.strength = SquadType.number("rescue", "strength")
			other.down_till = 0
			other.spared = true
			other.moved = true
			other.acted = true
			m._say({"kind": "rescued", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing, "strength": other.strength})
			Bond.note(m, s, other, "rescued")
			for enemy in m._enemies():
				Notice.perceive(m, enemy, other)
		"observe":
			var other := m.soldiers[target]
			other.group.observed = true
			if m.alarm:
				m.alarm.reports_known = true
			m._aim(s, other.hex)
			m._say({"kind": "observe", "id": s.id, "target": target, "from": s.hex, "at": other.hex, "facing": s.facing})
			if Talk.is_heard(m, other, s.hex):
				Talk.hear(m, other)
		"knife", "pull", "climb", "trap", "smoke", "cut_down", "go", "fuse", "patch":
			Skills.do(m, s, action, target)
		"charge":
			Works.place_charge(m, s, target)
		"open":
			Works.start_opening(m, s, target)
		"set_off":
			Works.set_off(m, s, target)
		"work":
			m.job.do_work(m, s)
		"leave":
			Job.leave(m, s, "edge")
		"hold":
			Hold.do(m, s)
		"coat":
			Coat.put_on(m, s, target)
		"use":
			Use.do(m, s, target)
		"distract":
			m._aim(s, target)
			m._say({"kind": "stone", "id": s.id, "from": s.hex, "at": target, "facing": s.facing, "knock": 1 if Plans.is_knock(m, action, target, s.hex) else 0})
		"lane":
			s.lane = Plans.lane_hexes(m, target)
			m._aim(s, s.lane[0])
			m._say({"kind": "lane", "id": s.id, "hexes": s.lane, "facing": s.facing})


## Always two numbers, so that what comes later doesn't depend on whether this one hit.
static func _shoot(m: Mission, s: Squad, target: Squad, plan: Dictionary) -> void:
	var hit := m._draw(100) < int(plan.chance)
	var damage := s.type.damage_min + m._draw(s.type.damage_max - s.type.damage_min + 1)
	damage = mini(damage, target.strength) if hit else 0
	_attack(m, s)
	var watched := 1 if s.watching else 0
	s.watching = false
	m._aim(s, target.hex)
	m._say({"kind": "shot", "id": s.id, "target": target.id, "from": s.hex, "at": target.hex, "facing": s.facing, "watch": watched,
			"chance": plan.chance, "why": plan.why, "hit": 1 if hit else 0, "damage": damage, "strength": target.strength - damage})
	target.strength -= damage
	if target.is_out():
		m._fall(target)
		return
	if plan.get("pins", false):
		m._pin(target)
	m._attacked(target, s)
	m._aim(target, s.hex, true)


static func _fire_lane(m: Mission, gunner: Squad, s: Squad) -> void:
	_attack(m, gunner)
	m._did(gunner, "lane_fires")
	m._say({"kind": "lane_fires", "id": gunner.id, "target": s.id, "from": gunner.hex, "at": s.hex})
	m._attacked(s, gunner)
	m._pin(s)
	Notice.noise(m, SquadType.number("lane", "noise_fired"), gunner.hex, gunner)


## Whoever attacks gives itself away.
static func _attack(m: Mission, s: Squad) -> void:
	s.attacked = true
	if s.side == Squad.THEIRS:
		Notice.look_at(m, s)
		for g: Group in m.groups.values():
			if g != s.group:
				Notice.know(m, g, s.hex, null, false)
	else:
		s.gave_away = s.hex
	Notice.expose(m, s)


## Goes along a path step by step. A fire lane, a bullet or an enemy you didn't know can end it before the end.
static func walk(m: Mission, s: Squad, path: PackedInt32Array, pace: String) -> void:
	s.pace = pace
	s.moved = true
	var told := 0
	for i in range(1, path.size()):
		var there := Tank.in_the_way(m, s, path[i])
		if there:
			say_move(m, s, path.slice(told, i))  # Someone it didn't know of stands there.
			Tank.stop(m, s, there)
			return
		var was_seen := s.spotted
		s.hex = path[i]
		s.steps += 1
		Nose.leave(m, s)
		Tracks.leave(m, s, path[i - 1])
		if not s.pinned:
			s.facing = m.level.direction(path[i - 1], path[i])
		if s.side == Squad.THEIRS and not m.is_open:
			if not Notice._is_in_view(m, s):
				if was_seen:
					say_move(m, s, path.slice(told, i))
				told = i
			elif not was_seen:
				told = i
			Notice.follow(m, s)
			var knew := [s.group.mark, s.group.knows.size()]
			Notice.sense(m, s, false)
			if knew != [s.group.mark, s.group.knows.size()] or (s.group.mark != "?" and m._noticed.has(s.group)):
				say_move(m, s, path.slice(told, i + 1))  # It stops at what it finds.
				Geese.step(m, s, pace)
				Skills.spring(m, s)
				return
		var news := s.side == Squad.OURS and not m.is_open and _come_upon(m, s, path.slice(told, i + 1))
		if news:
			told = i
		if not Geese.on_way(m, path.slice(i - 1, i + 1), pace).is_empty():
			say_move(m, s, path.slice(told, i + 1))
			told = i
			Geese.step(m, s, pace)
		var lanes := _lanes_at(m, s)
		var watchers := Plans.watchers_at(m, s, s.hex, s.is_low(), _watchers_of(m, s))
		var trapped := s.side == Squad.THEIRS and m.traps.any(func(t: Dictionary) -> bool: return m.level.distance(t.hex, s.hex) <= Tank.wide(s))
		if trapped or not lanes.is_empty() or not watchers.is_empty():
			say_move(m, s, path.slice(told, i + 1))
			told = i
		if trapped:
			Skills.spring(m, s)
		for gunner in lanes:
			if not s.is_out():
				_fire_lane(m, gunner, s)
		for w: Dictionary in watchers:
			if not s.is_out():
				_shoot(m, m.soldiers[w.id], s, w)
		if s.is_out() or trapped or not lanes.is_empty():
			return
		if news and m._stops:
			s.moved = i == path.size() - 1
			return
	say_move(m, s, path.slice(told))


## One of yours takes a step: who comes into view, and who sees him. True when something of it was told, after the path so far.
static func _come_upon(m: Mission, s: Squad, path: PackedInt32Array) -> bool:
	m._stops = false
	var before := m._events
	m._events = []
	for other in m.soldiers:
		if other.side == Squad.THEIRS and not other.is_out():
			if Notice.look_at(m, other):
				m._stops = true
	for other in m.soldiers:
		if other.side == Squad.THEIRS and not other.is_out():
			Notice.perceive(m, other, s)
	var news := m._events
	m._events = before
	if news.is_empty():
		return false
	say_move(m, s, path)
	m._events.append_array(news)
	return true


static func say_move(m: Mission, s: Squad, path: PackedInt32Array) -> void:
	if path.size() < 2:
		return
	m._say({"kind": "move", "id": s.id, "path": path, "pace": s.pace if s.pace != "" else "walk", "facing": s.facing})


## The gunners whose fire lane someone is in, and who aren't blinded by smoke.
static func _lanes_at(m: Mission, s: Squad) -> Array[Squad]:
	return m.soldiers.filter(func(gunner: Squad) -> bool: return gunner.side != s.side and s.hex in gunner.lane and not s.type.is_tank and not Smoke.blocks(m, gunner.hex, s.hex))


## Who waits for someone like this, and knows him.
static func _watchers_of(m: Mission, s: Squad) -> Array[Squad]:
	return m.soldiers.filter(func(other: Squad) -> bool: return other.watching and other.side != s.side and m.knows(other, s))
