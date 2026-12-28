class_name Nose
extends RefCounted
## What a dog smells (design, section 7). It walks beside its handler and has no turn of its own: the type of the handler has a "nose", how far it reaches in hexes.
## It smells all round, also who lies still in cover, and only walls stop it. Smelling isn't seeing: who is smelled stays hidden, but the handler gets a ? and goes there.
## A walk leaves a trail until the enemy's next turn is over, a sneak doesn't. The trails are in Mission.trails: {"id", who walked, "hexes" in the order he went, "found", the groups whose dog followed it}.


## Whether the dog of an enemy smells what is on a hex, `at` for if it stood elsewhere. Not while it minds a stone, nor when its handler is out cold.
static func smells(m: Mission, s: Squad, hex: int, at: int = -1) -> bool:
	if s.type.nose == 0 or s.is_out() or s.is_cold() or s.lured >= m.turn or m.is_open:
		return false
	if at < 0:
		at = s.hex
	return m.level.distance(at, hex) <= s.type.nose and m.level.clear(at, hex)


## Every hex that it smells now, also where nobody can stand, so its line on the ground has no holes.
static func hexes(m: Mission, s: Squad) -> PackedInt32Array:
	var list := PackedInt32Array()
	if s.type.nose > 0:
		for hex in m.level.count:
			if smells(m, s, hex):
				list.append(hex)
	return list


## Every hex that it will smell on its way in its next turn, as far as its ghost tells.
static func next(m: Mission, s: Squad) -> PackedInt32Array:
	var list := PackedInt32Array()
	if s.type.nose == 0 or s.is_out() or s.is_cold() or s.lured >= m.turn or m.is_open:
		return list
	for one in m.ghosts():
		if one.id == s.id:
			for hex in m.level.count:
				if Array(one.path).any(func(from: int) -> bool: return m.level.distance(from, hex) <= s.type.nose and m.level.clear(from, hex)):
					list.append(hex)
	return list


## The dogs you know that would smell him if he ended his move there.
static func at(m: Mission, s: Squad, hex: int) -> PackedInt32Array:
	return PackedInt32Array(m.foes(s).filter(func(other: Squad) -> bool: return smells(m, other, hex)).map(func(other: Squad) -> int: return other.id))


## One of yours has come somewhere: only where he ends counts, so he can also get away from it.
static func arrive(m: Mission, s: Squad) -> void:
	if s.side == Squad.OURS and not s.is_out():
		for other in m._enemies():
			_notice(m, other, s)


## A dog where it is now, at each step of its handler in the enemy's turn: first who is there, then where somebody walked.
static func sniff(m: Mission, s: Squad) -> void:
	if s.type.nose == 0 or m.side != Squad.THEIRS:
		return
	for other in m.soldiers:
		if other.side == Squad.OURS and not other.is_out():
			_notice(m, s, other)
	if s.group.mark == "!" or m._noticed.has(s.group):
		return
	for one in m.trails:
		if s.group.name not in one.found and one.hexes.any(func(hex: int) -> bool: return smells(m, s, hex)):
			one.found.append(s.group.name)
			m._noticed[s.group] = int(one.hexes[-1])
			m.hearsay.because(m, s.group, "dog", int(one.hexes[-1]))
			m._scents[s.group] = {"kind": "trail", "id": s.id, "of": int(one.id), "at": int(one.hexes[-1])}
			return


static func _notice(m: Mission, dog: Squad, s: Squad) -> void:
	if m._noticed.has(dog.group) or not smells(m, dog, s.hex):
		return
	m._noticed[dog.group] = s.hex
	m.hearsay.because(m, dog.group, "dog", s.hex)
	if not dog.group.knows.has(s.id):
		m._scents[dog.group] = {"kind": "smelled", "id": dog.id, "of": s.id, "at": s.hex}


## One of yours takes a step. Without a dog in the mission nobody asks for it.
static func leave(m: Mission, s: Squad) -> void:
	if s.side != Squad.OURS or s.pace != "walk" or m.is_open or m.soldiers.all(func(other: Squad) -> bool: return other.type.nose == 0):
		return
	for one in m.trails:
		if one.id == s.id:
			one.hexes.append(s.hex)
			return
	m.trails.append({"id": s.id, "hexes": [s.hex], "found": []})


## The dogs you know that come to smell him or his trail in their next turn, as far as their ghosts tell: {"him", "trail"}, lists of enemy ids. `path` is where he goes first, and `but` who won't do what its ghost shows.
static func coming(m: Mission, s: Squad, path: PackedInt32Array, walks: bool, but: Array) -> Dictionary:
	var found := {"him": PackedInt32Array(), "trail": PackedInt32Array()}
	if m.is_open or m.soldiers.all(func(other: Squad) -> bool: return other.type.nose == 0):
		return found
	var trail: Array = []
	for one in m.trails:
		if one.id == s.id:
			trail = one.hexes.duplicate()
	if walks:
		trail.append_array(path.slice(1))
	for next in m.ghosts():
		var dog := m.soldiers[next.id]
		if dog.type.nose == 0 or next.id in but:
			continue
		var stops: Array = [dog.hex] + Array(next.path)
		if stops.any(func(from: int) -> bool: return smells(m, dog, path[-1], from)):
			found.him.append(next.id)
		elif dog.group.mark != "!" and stops.any(func(from: int) -> bool: return trail.any(func(hex: int) -> bool: return smells(m, dog, hex, from))):
			found.trail.append(next.id)
	return found
