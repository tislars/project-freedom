class_name Guards
extends RefCounted
## What an enemy soldier does in its own turn: the first of the fixed orders of the design (section 7) that fits.


const LEASH := 15  ## How far a guard goes from its post, in hexes.


## Everyone who has a turn, the reserve first.
static func order(m: Mission) -> Array[Squad]:
	var all := m._enemies()
	var first := all.filter(func(s: Squad) -> bool: return s.group.role == "reserve")
	return first + all.filter(func(s: Squad) -> bool: return s.group.role != "reserve")


static func act(m: Mission, s: Squad) -> void:
	if s.is_cold():
		return
	if s.type.is_tank:
		Tank.act(m, s)
	elif not m.is_open and s.group.mark != "!":
		_live(m, s)
	elif not m.is_open and s.group.found == m.turn and not _is_alarm(m):
		m.look_at(s, s.group.place)  # It has only just found you.
	elif not (_crawl_to_cover(m, s) or _get_out(m, s) or _shoot(m, s) or _move_on(m, s)):
		_watch(m, s)
	s.attacked_by = PackedInt32Array()


static func _is_alarm(m: Mission) -> bool:
	return m.alarm != null and m.alarm.is_on()


## Who was knocked out is up again, looks round, and knows. As for anyone who has only just found you, his call comes a turn later.
static func wake(m: Mission) -> void:
	for s in m._enemies():
		if s.is_cold() and m.turn >= s.cold:
			s.cold = 0
			s.pinned = Squad.FREE
			m._say({"kind": "woke", "id": s.id, "at": s.hex})
			m.hearsay.because(m, s.group, "knocked", s.hex)
			Notice.know(m, s.group, s.hex)
			m.look_about(s)


# Before it knows that you are there.


## What it does next if nothing disturbs it: {"path", "facing", "step", "errand"}, and "about" 1 when it searches. It goes round friends that stand in the way now. With `known_only` just round those you know, so that a ghost gives nobody away. `gone` is where friends will be who go first: id -> hex.
static func next_step(m: Mission, s: Squad, known_only: bool = false, gone: Dictionary = {}) -> Dictionary:
	var friends := {}
	for other in m.soldiers:
		if other.is_down() or (other.side == s.side and other != s and (not other.is_out() or other.type.is_tank) and (other.spotted or not known_only)):
			for hex in Tank.hexes(m.level, other, gone.get(other.id, other.hex)):
				friends[hex] = other.group and other.group.role == "reserve"
	var stay := {"path": PackedInt32Array([s.hex]), "facing": s.facing, "step": s.step, "errand": s.errand}
	if Use.to_light(m, s) >= 0:
		return stay
	var way := Sweep.path(m, s, known_only, gone) if Sweep.is_on(m, s) else PackedInt32Array()
	if not way.is_empty():
		var looks := s.facing if way.size() == 1 else m.level.direction(way[-2], way[-1])
		return stay.merged({"path": way, "facing": looks if not _is_alarm(m) or s.group.place in [-1, way[-1]] else m.level.direction(way[-1], s.group.place)}, true)
	if m.is_open or s.pinned or (s.group.mark == "!" and not (_is_alarm(m) and s.errand == "back" and not Alarm.sends(m, s))):
		return stay
	if s.errand == "go":
		return _way(m, s, friends, s.group.place, -1, s.step, "go")
	if s.errand == "search":
		way = Search.path(m, s, friends, gone)
		if not way.is_empty():
			return stay.merged({"path": way, "facing": m.level.direction(way[-2], way[-1]), "errand": "search" if s.search > 1 else "back", "about": 1}, true)
	var step := s.step
	if s.errand == "" and not (s.route.is_empty() and s.looks.is_empty()):
		step = (s.step + 1) % maxi(s.route.size(), s.looks.size())
	if not s.route.is_empty():
		return _way(m, s, friends, s.route[step].x, s.route[step].y, step, "back")
	return _way(m, s, friends, s.post, s.looks[step] if not s.looks.is_empty() else s.post_facing, step, "back")


## One turn on the way to a hex, or to the nearest it can get.
static func _way(m: Mission, s: Squad, friends: Dictionary, goal: int, facing: int, step: int, errand: String) -> Dictionary:
	var path := _path(m, s, {}, goal, errand)
	if s.type.is_tank:
		path = Tank.until(m, path, friends)
	elif Array(path).any(func(hex: int) -> bool: return friends.has(hex)):
		path = _path(m, s, friends, goal, errand)
	var arrives := path.size() - 1 <= s.type.speed and (path[-1] == goal or not s.type.is_tank)
	path = path.slice(0, s.type.speed + 1)
	if s.group.role == "reserve":
		while path.size() > 1 and friends.keys().any(func(hex: int) -> bool: return friends[hex] and m.level.distance(hex, path[-1]) < int(Alarm.numbers.apart)):
			path.remove_at(path.size() - 1)  # One burst must not pin both.
			arrives = false
	var looks := s.facing if path.size() == 1 else m.level.direction(path[-2], path[-1])
	if arrives and facing >= 0:
		looks = facing
	return {"path": path, "facing": looks, "step": step, "errand": ("" if errand == "back" else "back") if arrives else errand}


static func _path(m: Mission, s: Squad, friends: Dictionary, goal: int, errand: String) -> PackedInt32Array:
	if s.hex == goal:
		return PackedInt32Array([s.hex])
	var taken := PackedByteArray()
	taken.resize(m.level.count)
	if s.type.is_tank:
		taken = Tank.no_room(m)
	for hex: int in friends:
		taken[hex] = 1
	var reach := Reach.find(m.level, s.hex, m.level.count, 0, taken)
	var near := s.hex
	for hex in reach.hexes:
		if errand == "go" and s.route.is_empty() and s.group.role != "reserve" and m.level.distance(hex, s.post) > LEASH:
			continue
		if m.level.distance(hex, goal) < m.level.distance(near, goal):
			near = hex
	return reach.path(near) if near != s.hex else PackedInt32Array([s.hex])


## Its round, or a look at what it noticed. Who saw it searches there for a while.
static func _live(m: Mission, s: Squad) -> void:
	var lamp := Use.to_light(m, s)
	if lamp >= 0:
		Use.light(m, s, lamp)
		return
	if Sweep.go(m, s) or Search.go(m, s):
		return
	if s.errand != "go" and not Search.is_on(m, s.group, true):
		m.calm(s.group)
	var searches := s.errand == "go"
	var plan := next_step(m, s)
	var before := [s.group.mark, s.group.noticed, s.group.place]
	s.step = plan.step
	s.errand = plan.errand
	if plan.path.size() > 1:
		m.walk_now(s, plan.path)
		if s.is_out() or s.pinned or before != [s.group.mark, s.group.noticed, s.group.place]:
			return  # Something came up.
		if s.hex != plan.path[-1]:
			s.errand = "go" if searches else "back"
			if searches and m.level.distance(s.hex, s.group.place) <= 1:
				s.errand = "back"  # Someone stands there.
			else:
				return
	if searches and s.errand == "back":
		Search.begin(m, s)
		m.look_about(s)
	elif not searches:
		m.face_now(s, plan.facing)


# Once it knows.


## 1. Pinned in the open: crawl to cover.
static func _crawl_to_cover(m: Mission, s: Squad) -> bool:
	return s.pinned and _is_open(m, s, s.hex) and _go_safer(m, s, SquadType.crawl())


## 2. Under fire it can't answer: get out of it.
static func _get_out(m: Mission, s: Squad) -> bool:
	if s.attacked_by.is_empty():
		return false
	for other in m.foes(s):
		if Plans.of(m, s, "shoot", other.id, s.hex).problem == "":
			return false
	return _go_safer(m, s, s.type.speed)


## 3. A shot of 45% or more: the best one, at the weakest. A machine gun pins instead when that is worth more.
static func _shoot(m: Mission, s: Squad) -> bool:
	var best: Squad = null
	var most := int(Odds.numbers.enemy_shoots_from)
	var pin: Squad = null
	var pins := 0
	for other in m.foes(s):
		var chance: int = Plans.of(m, s, "shoot", other.id, s.hex).chance
		if chance > most or (chance == most and (best == null or other.strength < best.strength)):
			best = other
			most = chance
		if not s.pinned and Plans.of(m, s, "suppress", other.id, s.hex).problem == "":
			var count := Plans.burst(m, s, other.hex).filter(func(one: Squad) -> bool: return one.pinned == Squad.FREE).size()
			if count > pins:
				pin = other
				pins = count
	if pins >= 2 or (pins == 1 and most <= int(Odds.numbers.enemy_shoots_from)):
		m.act_now(s, "suppress", pin.id)
		return true
	if best:
		m.act_now(s, "shoot", best.id)
	return best != null


## 4. In the alarm the reserve attacks, and patrols and reinforcements go to their posts. So does the reserve that nobody sends any more. Who comes to a shot that way takes it.
static func _move_on(m: Mission, s: Squad) -> bool:
	if not _is_alarm(m) or s.pinned:
		return false
	if Sweep.go(m, s):
		return s.is_out() or s.pinned or not s.group.knows.is_empty()  # Who finds you that way doesn't shoot until his next turn.
	if Alarm.sends(m, s):
		_attack(m, s)
	elif s.errand == "back":
		var plan := next_step(m, s)
		m.walk_now(s, plan.path)
		if not s.is_out() and not s.pinned and s.hex == plan.path[-1]:
			s.errand = plan.errand
			m.face_now(s, plan.facing)
	return s.is_out() or s.pinned or (s.moved and _shoot(m, s))


## Goes to where it can shoot at someone it knows of, or else nearer to him, through cover.
static func _attack(m: Mission, s: Squad) -> void:
	var fears := _fears(m, s)
	var goal := m.alarm.flag
	for id: int in fears:
		if not m.soldiers[id].is_out() and (goal == m.alarm.flag or m.level.distance(s.hex, fears[id]) < m.level.distance(s.hex, goal)):
			goal = fears[id]
	if goal < 0:
		return
	var nobody := PackedByteArray()
	nobody.resize(m.level.count)
	var from_goal := Reach.find(m.level, goal, m.level.count, 0, Tank.take(m, nobody)).steps
	if from_goal[s.hex] >= 0 and from_goal[s.hex] <= 1:
		m.alarm.is_searching = m.alarm.is_searching or goal == m.alarm.flag
		m.look_about(s)
		return
	var others := m._enemies().filter(func(o: Squad) -> bool: return o != s and o.group.role == "reserve")
	var reach := m.reach(s.id)
	var best := -1
	var most := -0x7fffffff
	for hex in reach.hexes:
		if others.any(func(o: Squad) -> bool: return m.level.distance(o.hex, hex) < int(Alarm.numbers.apart)):
			continue
		var chance := 0
		for id: int in fears:
			if not m.soldiers[id].is_out() and fears[id] != hex:
				chance = maxi(chance, Plans.shot(m, s, hex, m.soldiers[id], fears[id], false, m.soldiers[id].pinned != Squad.FREE).chance)
		var worth := -_danger(m, s, hex) - (0 if m.level.has_cover(hex) else 10)
		if chance >= int(Odds.numbers.enemy_shoots_from):
			worth += 10000 + chance * 2
		elif from_goal[hex] < 0 or (from_goal[s.hex] >= 0 and from_goal[hex] >= from_goal[s.hex]):
			continue
		else:
			worth -= from_goal[hex] * 10
		if worth > most:
			most = worth
			best = hex
	if best >= 0:
		m.walk_now(s, reach.path(best))


## 5. Stay in cover and watch.
static func _watch(m: Mission, s: Squad) -> void:
	if not s.moved and _is_open(m, s, s.hex):
		_go_safer(m, s, s.type.sneak())
	if s.is_out() or s.pinned:
		return
	var near := s.group.place
	var fears := _fears(m, s)
	for id: int in fears:
		var at: int = fears[id]
		if m.soldiers[id].is_out():
			continue
		if near < 0 or m.level.distance(s.hex, at) < m.level.distance(s.hex, near):
			near = at
	if near >= 0:
		m.look_at(s, near)
	m.watch(s)


## Who of yours it knows of, and where it saw him last: id -> hex. Without who was rescued just now: nobody shoots at him, and he can't shoot either.
static func _fears(m: Mission, s: Squad) -> Dictionary:
	var all := {}
	if not m.is_open:
		for id: int in s.group.knows:
			if not m.soldiers[id].spared:
				all[id] = s.group.knows[id]
		return all
	for other in m.foes(s):
		all[other.id] = other.hex
	return all


## Whether an enemy it knows can shoot at it there without anything in between.
static func _is_open(m: Mission, s: Squad, hex: int) -> bool:
	var fears := _fears(m, s)
	return fears.keys().any(func(id: int) -> bool:
		var other := m.soldiers[id]
		return not other.is_out() and Plans.shot(m, other, fears[id], s, hex, false, false).problem == "" and m.level.cover(hex, fears[id]).cover == "")


## How bad it is to stand on a hex: the chances of all enemies it knows, from where it saw them last, added up.
static func _danger(m: Mission, s: Squad, hex: int) -> int:
	var sum := 0
	var fears := _fears(m, s)
	for id: int in fears:
		if not m.soldiers[id].is_out() and fears[id] != hex:
			sum += int(Plans.shot(m, m.soldiers[id], fears[id], s, hex, false, false).chance)
	return sum


## Goes to the safest hex within some steps, the nearest of those. False when it is best off here.
static func _go_safer(m: Mission, s: Squad, most: int) -> bool:
	if s.stays:
		return false
	var reach := m.reach(s.id)
	var least := _danger(m, s, s.hex)
	var best := -1
	for hex in reach.hexes:
		if reach.steps[hex] > most:
			break
		if s.route.is_empty() and s.group.role != "reserve" and m.level.distance(hex, s.post) > LEASH:
			continue
		var danger := _danger(m, s, hex)
		if danger < least:
			least = danger
			best = hex
	if best >= 0:
		m.move_now(s, best)
	return best >= 0
