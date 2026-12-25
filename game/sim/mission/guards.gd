class_name Guards
extends RefCounted
## What an enemy soldier does in its own turn: the first of the fixed orders of the design (section 7) that fits.


static func act(m: Mission, s: Squad) -> void:
	if not (_crawl_to_cover(m, s) or _get_out(m, s) or _shoot(m, s)):
		_watch(m, s)
	s.attacked_by = PackedInt32Array()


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
	var near: Squad = null
	for other in m.foes(s):
		if near == null or m.level.distance(s.hex, other.hex) < m.level.distance(s.hex, near.hex):
			near = other
	if near:
		m.look_at(s, near.hex)
	m.watch(s)


## Whether an enemy it knows can shoot at it there without anything in between.
static func _is_open(m: Mission, s: Squad, hex: int) -> bool:
	return m.foes(s).any(func(other: Squad) -> bool:
		return Plans.shot(m, other, other.hex, s, hex, false, false).problem == "" and m.level.cover(hex, other.hex).cover == "")


## How bad it is to stand on a hex: the chances of all enemies it knows, added up.
static func _danger(m: Mission, s: Squad, hex: int) -> int:
	var sum := 0
	for one in Plans.threats(m, s, hex, false):
		sum += int(one.chance)
	return sum


## Goes to the safest hex within some steps, the nearest of those. False when it is best off here.
static func _go_safer(m: Mission, s: Squad, most: int) -> bool:
	var reach := m.reach(s.id)
	var least := _danger(m, s, s.hex)
	var best := -1
	for hex in reach.hexes:
		if reach.steps[hex] > most:
			break
		var danger := _danger(m, s, hex)
		if danger < least:
			least = danger
			best = hex
	if best >= 0:
		m.move_now(s, best)
	return best >= 0
