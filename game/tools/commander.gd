class_name Commander
extends RefCounted
## Plays your side by itself, for trials and tests. Simple on purpose: one soldier after the other, looking one action ahead, with only what your side knows.
## It doesn't plan for two, so a person may do better.

static var fetches: bool = false  ## Whether he also goes for what lies off his way (Finds). The others go on with the job.

const LIES := 3  ## How far who lies still goes from his place, in hexes.
const GRENADE := 3.0  ## What smoke must be worth before he spends a grenade on it, about the harm that one does.


## Moves one soldier and has him act: a rescue, the job, or the fight. Returns the events.
static func play(m: Mission, s: Squad) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for again in 2:  # Again when someone unknown stopped him.
		if m.over == "" and not s.is_out() and not s.acted and not (again == 1 and s.moved):
			if not (_rescue(m, s, events) or _do_job(m, s, events)):
				fight(m, s, false, _goal(m, s), events)
	return events


## The order in which they go: who can pin others first, so that the rest shoot at who is pinned.
static func order(m: Mission) -> Array[Squad]:
	var mine := m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS)
	return mine.filter(func(s: Squad) -> bool: return s.can("suppress")) + mine.filter(func(s: Squad) -> bool: return not s.can("suppress"))


## Stays where he is, and only takes an enemy whom no other known enemy would miss at once, in silence.
static func wait(m: Mission, s: Squad) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for action: String in ["takedown", "knock_out", "storm"]:
		if not s.can(action) or s.acted:
			continue
		for other in m.foes(s):
			if not is_loner(m, other):
				continue
			for hex: int in [s.hex] + Array(m.reach(s.id).hexes):
				if m.level.distance(hex, other.hex) <= 1 and m.preview(s.id, action, other.id, hex).problem == "":
					_go_and_act(m, s, hex, action, other.id, events)
					return events
	return events


static func is_loner(m: Mission, enemy: Squad) -> bool:
	return not m.foes(m.soldiers[0]).any(func(o: Squad) -> bool:
		return o != enemy and m.level.distance(o.hex, enemy.hex) <= int(Senses.numbers.light) and m.sees(o.hex, enemy.hex, false))


## The hexes that a shot, a job or a rescue is worth going to, the best by a sum of what it does and what it risks. `goal` is where he should end up, or -1.
static func fight(m: Mission, s: Squad, only_shoot: bool, goal: int, events: Array[Dictionary], home: int = -1) -> void:
	var foes := m.foes(s)
	var best := -1e9
	var choice: Array = [s.hex, "", 0]
	var way := PackedInt32Array()
	var bases := {}  # Hex -> how good it is to stand there.
	if goal >= 0:
		var nobody := PackedByteArray()
		nobody.resize(m.level.count)
		way = Reach.find(m.level, goal, m.level.count, 0, nobody).steps
	for hex: int in [s.hex] + Array(m.reach(s.id).hexes):
		if home >= 0 and m.level.distance(hex, home) > LIES:
			continue
		var near := 99
		for other in foes:
			if not other.type.is_tank:
				near = mini(near, m.level.distance(hex, other.hex))
		for old in m.remembered():
			near = mini(near, m.level.distance(hex, old.hex))
		if hex != s.hex and near > 1 and (hex * 7 + m.turn) % 3 > 0 and hex != goal:
			continue  # A third of the hexes is enough to look at.
		var fear := 0.0
		for threat in Plans.threats(m, s, hex, false):
			fear += threat.chance / 100.0 * 4
		var base := -0.6 * fear - 0.1 * near
		if goal >= 0:
			base -= 0.3 * (way[hex] if way[hex] >= 0 else 99)
		if not m.is_open and Plans._hides(m, s, hex, true):
			base += 1.5
		bases[hex] = base
		if base > best:
			best = base
			choice = [hex, "", 0]
		for other in foes:
			for action in s.actions():
				if action not in ["shoot", "suppress", "storm", "takedown", "grenades"] or (only_shoot and action != "shoot"):
					continue
				if action in ["storm", "takedown"] and m.level.distance(hex, other.hex) > 1:
					continue
				var target := other.hex if action == "grenades" else other.id
				var plan := Plans.of(m, s, action, target, hex)
				if plan.problem != "":
					continue
				var worth := 0.0
				for hit: Dictionary in plan.hits:
					var harm: float = (hit.min + hit.max) / 2.0 + (4.0 if hit.min >= m.soldiers[hit.id].strength else 0.0)
					if hit.pins == 1 and m.soldiers[hit.id].pinned == Squad.FREE:
						harm += 3.0
					worth += harm * (plan.chance / 100.0) * (-1.5 if m.soldiers[hit.id].side == s.side else 1.0)
				if base + worth > best:
					best = base + worth
					choice = [hex, action, target]
	if s.can("smoke") and not only_shoot:
		for hex: int in [choice[0], s.hex]:
			var cloud := _best_smoke(m, s, hex)
			var worth: float = bases[hex] + cloud[1] - GRENADE
			if worth > best:
				best = worth
				choice = [hex, "smoke", cloud[0]]
	_go_and_act(m, s, choice[0], choice[1], choice[2], events)


## Where smoke helps most when he throws it from a hex: [target, worth]. It takes shots from them, for two turns, and from yours. Only between them and who of yours they know of.
static func _best_smoke(m: Mission, s: Squad, from: int) -> Array:
	var risks := func() -> float:
		var sum := 0.0
		for o in m.soldiers:
			if o.side == s.side and not o.is_out() and (m.is_open or o.exposed):
				for threat in Plans.threats(m, o, from if o == s else o.hex, false):
					sum += threat.chance / 100.0 * 4
		return sum
	var chances := func() -> float:
		var sum := 0.0
		for o in m.soldiers:
			if o.side == s.side and not o.is_out():
				var most := 0
				for other in m.foes(o):
					most = maxi(most, 0 if other.type.is_tank else Plans.shot(m, o, from if o == s else o.hex, other, other.hex, other.is_low(), other.pinned != Squad.FREE).chance)
				sum += most / 100.0 * 4 * (0.5 if o == s or o.acted else 1.5)
		return sum
	var found := [-1, -1e9]
	var before := [risks.call(), chances.call()]
	var tried := {}
	for o in m.soldiers:
		if o.side != s.side or o.is_out() or not (m.is_open or o.exposed):
			continue
		var at := from if o == s else o.hex
		for threat in Plans.threats(m, o, at, false):
			var way := Vector2(m.level.centre(m.soldiers[threat.id].hex) - m.level.centre(at)).normalized()
			for far: int in [0, 2, 4]:
				var hex := m.level.hex_at(m.level.centre(at) + Vector2i((way * far * Level.WIDE).round()))
				if hex < 0 or tried.has(hex) or Plans.of(m, s, "smoke", hex, from).problem != "":
					continue
				tried[hex] = true
				var worth: float = 0.9 * (before[0] - float(Smoke.with_one(m, hex, risks))) - (before[1] - float(Smoke.with_one(m, hex, chances)))
				if worth > found[1]:
					found = [hex, worth]
	return found


static func _go_and_act(m: Mission, s: Squad, hex: int, action: String, target: int, events: Array[Dictionary]) -> void:
	if hex != s.hex:
		events.append_array(m.move(s.id, hex))
	if s.hex == hex and action != "" and not s.is_out():
		events.append_array(m.act(s.id, action, target))


static func _rescue(m: Mission, s: Squad, events: Array[Dictionary]) -> bool:
	for one in m.down():
		for hex: int in [s.hex] + Array(m.reach(s.id).hexes):
			if m.level.distance(hex, one.hex) <= 1 and m.preview(s.id, "rescue", one.id, hex).problem == "":
				_go_and_act(m, s, hex, "rescue", one.id, events)
				return true
	return false


## Where he should go for the job: the nearest hex of the place, or a way out. -1 when there is nothing to go to.
static func _goal(m: Mission, s: Squad) -> int:
	var job := m.objective()
	if _fetches(m, s):
		return Finds.hex(m)
	var hexes: PackedInt32Array = job.hexes
	if job.state == "failed" or (job.state == "done" and job.get_out == 1) or job.get("ready", 0) == 1:
		hexes = job.exits
	elif job.state == "done":
		return -1
	if job.kind == "all_out" and job.state == "":
		return -1 if not m.foes(s).is_empty() else _search(m, s)
	var goal := -1
	for hex in hexes:
		if m.level.can_stand(hex) and (goal < 0 or m.level.distance(s.hex, hex) < m.level.distance(s.hex, goal)):
			goal = hex
	return goal


## The nearest of yours goes for it, and only he.
static func _fetches(m: Mission, s: Squad) -> bool:
	if not fetches or Finds.state(m) != Finds.THERE:
		return false
	var at := Finds.hex(m)
	return m.soldiers.all(func(o: Squad) -> bool: return o.side != Squad.OURS or o.is_out() or o == s or [m.level.distance(o.hex, at), o.id] > [m.level.distance(s.hex, at), s.id])


## Where to look for who is left: where one was seen last, or else somewhere else every four turns.
static func _search(m: Mission, s: Squad) -> int:
	var goal := -1
	for old in m.remembered():
		var is_empty := m.known(Squad.OURS).any(func(o: Squad) -> bool: return o.side == Squad.OURS and m.level.distance(o.hex, old.hex) < 12 and m.level.clear(o.hex, old.hex))
		if not is_empty and (goal < 0 or m.level.distance(s.hex, old.hex) < m.level.distance(s.hex, goal)):
			goal = old.hex
	@warning_ignore("integer_division")
	var place := m.turn / 4 * 1000 + s.id * 100
	while not m.level.can_stand(goal):
		place += 1
		goal = Odds.draw(m.seed_number, place) % m.level.count
	return goal


## Goes where he is hidden and nobody he knows is too near to slip away, the nearest to a way out.
static func _get_clear(m: Mission, s: Squad, events: Array[Dictionary]) -> bool:
	var goal := _goal(m, s)
	if goal < 0 or Plans.why_no_move(m, s) != "":
		return false
	var nobody := PackedByteArray()
	nobody.resize(m.level.count)
	var way := Reach.find(m.level, goal, m.level.count, 0, nobody).steps
	var near := Job.near_known(m)
	var best := -1
	for hex in m.reach(s.id).hexes:
		if hex not in near and way[hex] >= 0 and (best < 0 or way[hex] < way[best]) and Plans._hides(m, s, hex, true):
			best = hex
	if best >= 0:
		events.append_array(m.move(s.id, best))
	return best >= 0


## Does what the job asks when he can do it now.
static func _do_job(m: Mission, s: Squad, events: Array[Dictionary]) -> bool:
	if _fetches(m, s) and m.reach(s.id).has(Finds.hex(m)):
		events.append_array(m.move(s.id, Finds.hex(m)))
		return s.hex == Finds.hex(m)
	var job := m.objective()
	var home := m.way_home(s.id)
	if home == "slip" or (home == "friend" and m.is_hidden(s.id)):
		return true
	if m.job.work.has(s.id) and m.job.work[s.id][0] == s.hex:
		if m.job.work[s.id][1] > 0:
			events.append_array(m.act(s.id, "work", s.hex))
		return true
	var tries: Array = []  # Action, target, hexes.
	var reach: Array = [s.hex] + Array(m.reach(s.id).hexes)
	if job.kind == "blow_up" and job.state == "":
		if job.ready == 1:
			for charge in m.charges:
				var shown := m.preview(s.id, "set_off", charge.hex)
				if charge.job == 1 and shown.problem == "" and not shown.hits.any(func(hit: Dictionary) -> bool: return m.soldiers[hit.id].side == Squad.OURS):
					events.append_array(m.act(s.id, "set_off", charge.hex))
					return true
		elif m.job.work.is_empty():
			tries = [["work", reach.filter(func(hex: int) -> bool: return Array(job.hexes).any(func(h: int) -> bool: return m.level.distance(h, hex) <= 1))]]
	if (job.kind == "break_out" and job.state == "") or job.state == "failed" or (job.state == "done" and job.get_out == 1):
		tries = [["leave", reach.filter(func(hex: int) -> bool: return hex in (job.hexes if job.kind == "break_out" and job.state == "" else job.exits))]]
	for one: Array in tries:
		for hex: int in one[1]:
			if m.preview(s.id, one[0], hex, hex).problem == "":
				_go_and_act(m, s, hex, one[0], hex, events)
				return true
	if home in ["near", "again", "seen"]:
		return _get_clear(m, s, events)
	if job.kind in ["take", "free"] and job.state == "":
		for hex: int in reach:
			if hex in job.hexes:  # From there he shoots at the best he can.
				if hex != s.hex:
					events.append_array(m.move(s.id, hex))
				var tags := m.targets(s.id).filter(func(t: Dictionary) -> bool: return t.problem == "")
				tags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chance > b.chance)
				if not tags.is_empty() and s.hex == hex and not s.is_out():
					events.append_array(m.act(s.id, "shoot", tags[0].id))
				return true
	return false
