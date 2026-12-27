class_name Search
extends RefCounted
## How someone who saw something and found nobody keeps looking (design, section 7): a few turns longer, in the places near by where one could hide.
## He only knows the place, never where you are: what he does depends on nothing but the level, that place and his friends. How the reserve searches houses is in Sweep.


## He came to the place and nobody is there. Not after a noise, and not when he has houses to search.
static func begin(m: Mission, s: Squad) -> void:
	if not s.group.saw or s.stays or s.type.is_tank or Sweep.is_on(m, s):
		return
	s.errand = "search"
	s.search = int(Senses.numbers.search.turns)
	s.group.searched.append(s.hex)


## Whether anyone of a group is at it. With `coming` also who is still on his way to the place, to search there.
static func is_on(m: Mission, g: Group, coming: bool = false) -> bool:
	return m.soldiers.any(func(s: Squad) -> bool: return s.group == g and (s.errand == "search" or (coming and g.saw and s.errand == "go")) and not s.is_out() and not s.is_cold())


## One turn of it. False when he doesn't search, or there is nothing left to look at.
static func go(m: Mission, s: Squad) -> bool:
	if s.errand != "search":
		return false
	var plan := Guards.next_step(m, s)
	s.errand = plan.errand
	if plan.get("about", 0) == 0:
		return false
	s.search -= 1
	m.walk_now(s, plan.path)
	if s.is_out() or s.pinned:
		return true
	Sweep.find_beside(m, s)
	m.look_about(s)
	s.group.searched.append(s.hex)
	return true


## The way to the nearest place where someone could hide and nobody has looked yet. Empty when he can't get to one this turn. `friends` and `gone` as in Guards.next_step().
static func path(m: Mission, s: Squad, friends: Dictionary, gone: Dictionary) -> PackedInt32Array:
	var from := Array(s.group.searched)
	for other in m.soldiers:
		if other != s and other.group == s.group and other.errand == "search" and gone.has(other.id):
			from.append(gone[other.id])
	var taken := PackedByteArray()
	taken.resize(m.level.count)
	for hex: int in friends:
		taken[hex] = 1
	var is_reserve := s.group.role == "reserve"
	var way := Reach.find(m.level, s.hex, s.type.speed, 0, taken)
	for hex in way.hexes:
		if not can_hide(m, hex) or m.level.distance(hex, s.group.place) > int(Senses.numbers.search.near):
			continue
		if s.route.is_empty() and not is_reserve and m.level.distance(hex, s.post) > Guards.LEASH:
			continue
		if is_reserve and friends.keys().any(func(at: int) -> bool: return friends[at] and m.level.distance(at, hex) < int(Alarm.numbers.apart)):
			continue  # One burst must not pin both.
		if not from.any(func(at: int) -> bool: return Sweep.finds(m, at, hex)):
			return way.path(hex)
	return PackedInt32Array()


## Crops, bushes and houses.
static func can_hide(m: Mission, hex: int) -> bool:
	return m.level.hides(hex) or m.level.house[hex] >= 0
