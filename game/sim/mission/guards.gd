class_name Guards
extends RefCounted
## What an enemy soldier does in its own turn: the first of the fixed orders of the design (section 7) that fits.


const LEASH := 15  ## How far a guard goes from its post, in hexes.


static func act(m: Mission, s: Squad) -> void:
	if not m.is_open and s.group.mark != "!":
		_live(m, s)
	elif not m.is_open and s.group.found == m.turn:
		m.look_at(s, s.group.place)  # It has only just found you.
	elif not (_crawl_to_cover(m, s) or _get_out(m, s) or _shoot(m, s)):
		_watch(m, s)
	s.attacked_by = PackedInt32Array()


# Before it knows that you are there.


## What it does next if nothing disturbs it: {"path", "facing", "step", "errand"}. It goes round friends that stand in the way now. With `known_only` just round those you know, so that a ghost gives nobody away.
static func next_step(m: Mission, s: Squad, known_only: bool = false) -> Dictionary:
	var friends := {}
	for other in m.soldiers:
		if other.is_down() or (other.side == s.side and other != s and not other.is_out() and (other.spotted or not known_only)):
			friends[other.hex] = true
	var stay := {"path": PackedInt32Array([s.hex]), "facing": s.facing, "step": s.step, "errand": s.errand}
	if m.is_open or s.group.mark == "!" or s.pinned:
		return stay
	if s.errand == "go":
		return _way(m, s, friends, s.group.place, -1, s.step, "go")
	var step := s.step
	if s.errand == "" and not (s.route.is_empty() and s.looks.is_empty()):
		step = (s.step + 1) % maxi(s.route.size(), s.looks.size())
	if not s.route.is_empty():
		return _way(m, s, friends, s.route[step].x, s.route[step].y, step, "back")
	return _way(m, s, friends, s.post, s.looks[step] if not s.looks.is_empty() else s.post_facing, step, "back")


## One turn on the way to a hex, or to the nearest it can get.
static func _way(m: Mission, s: Squad, friends: Dictionary, goal: int, facing: int, step: int, errand: String) -> Dictionary:
	var path := _path(m, s, {}, goal, errand)
	if Array(path).any(func(hex: int) -> bool: return friends.has(hex)):
		path = _path(m, s, friends, goal, errand)
	var arrives := path.size() - 1 <= s.type.speed
	path = path.slice(0, s.type.speed + 1)
	var looks := s.facing if path.size() == 1 else m.level.direction(path[-2], path[-1])
	if arrives and facing >= 0:
		looks = facing
	return {"path": path, "facing": looks, "step": step, "errand": ("" if errand == "back" else "back") if arrives else errand}


static func _path(m: Mission, s: Squad, friends: Dictionary, goal: int, errand: String) -> PackedInt32Array:
	if s.hex == goal:
		return PackedInt32Array([s.hex])
	var taken := PackedByteArray()
	taken.resize(m.level.count)
	for hex: int in friends:
		taken[hex] = 1
	var reach := Reach.find(m.level, s.hex, m.level.count, 0, taken)
	var near := s.hex
	for hex in reach.hexes:
		if errand == "go" and s.route.is_empty() and m.level.distance(hex, s.post) > LEASH:
			continue
		if m.level.distance(hex, goal) < m.level.distance(near, goal):
			near = hex
	return reach.path(near) if near != s.hex else PackedInt32Array([s.hex])


## Its round, or a look at what it noticed.
static func _live(m: Mission, s: Squad) -> void:
	if s.errand != "go":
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


## 5. Stay in cover and watch.
static func _watch(m: Mission, s: Squad) -> void:
	if _is_open(m, s, s.hex):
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


## Who of yours it knows of, and where it saw him last: id -> hex.
static func _fears(m: Mission, s: Squad) -> Dictionary:
	if not m.is_open:
		return s.group.knows
	var all := {}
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
	var reach := m.reach(s.id)
	var least := _danger(m, s, s.hex)
	var best := -1
	for hex in reach.hexes:
		if reach.steps[hex] > most:
			break
		if s.route.is_empty() and m.level.distance(hex, s.post) > LEASH:
			continue
		var danger := _danger(m, s, hex)
		if danger < least:
			least = danger
			best = hex
	if best >= 0:
		m.move_now(s, best)
	return best >= 0
