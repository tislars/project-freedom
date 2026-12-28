class_name Tracks
extends RefCounted
## In the rain crops keep a track of who goes through them (design, section 7), until the enemy's next turn is over.
## Who sees any of it looks at the last hex of it, as if he had seen something there. It doesn't tell who made it, nor where he is now.
## They are in Mission.tracks: {"id", who made it, "hexes" in the order he went, "found", the groups that have seen it}.


## The hexes of a path on which he would leave one. Not where he stood before.
static func of(m: Mission, path: PackedInt32Array) -> PackedInt32Array:
	if not m.day.keeps_tracks or m.is_open:
		return PackedInt32Array()
	return PackedInt32Array(Array(path.slice(1)).filter(func(hex: int) -> bool: return m.level.ground[hex] == "crops"))


## One of yours takes a step.
static func leave(m: Mission, s: Squad, from: int) -> void:
	if s.side != Squad.OURS or of(m, PackedInt32Array([from, s.hex])).is_empty():
		return
	for one in m.tracks:
		if one.id == s.id:
			one.hexes.append(s.hex)
			return
	m.tracks.append({"id": s.id, "hexes": [s.hex], "found": []})


## An enemy looks where it faces now. Once each, and not who has something better to look at.
static func look(m: Mission, watcher: Squad) -> void:
	if m.side != Squad.THEIRS or watcher.group.mark == "!":
		return
	for one in m.tracks:
		if watcher.group.name not in one.found and not m._noticed.has(watcher.group) and sees(m, one.hexes, watcher.hex, watcher.facing):
			one.found.append(watcher.group.name)
			m._noticed[watcher.group] = int(one.hexes[-1])
			m._saw[watcher.group] = true
			m.hearsay.because(m, watcher.group, "track")
			m._say({"kind": "track", "id": watcher.id, "at": int(one.hexes[-1])})
			return


## Whether someone who stands there and looks that way sees any of it.
static func sees(m: Mission, hexes: Array, at: int, facing: int) -> bool:
	return hexes.any(func(hex: int) -> bool:
		return hex == at or (m.level.distance(at, hex) <= Senses.sight(m, hex) and m.level.in_front(at, facing, hex) and m.sees(at, hex, false)))


## The enemies you know who will see it in their next turn, from where they stand or on the way of their ghost. `path` is what he would add to it first, and `turned` who looks another way by then.
static func seen_by(m: Mission, s: Squad, path: PackedInt32Array = [], turned: Dictionary = {}) -> PackedInt32Array:
	var hexes: Array = []
	for one in m.tracks:
		if one.id == s.id:
			hexes = one.hexes.duplicate()
	hexes.append_array(of(m, path))
	var found := PackedInt32Array()
	if hexes.is_empty():
		return found
	for next in m.ghosts():
		var other := m.soldiers[next.id]
		if other.group.mark == "!" or other.is_cold():
			continue
		var stops: Array = [[other.hex, turned.get(next.id, other.facing)]]
		if not turned.has(next.id):  # Else it won't do what its ghost shows.
			stops.append([next.hex, next.facing])
			for i in range(1, next.path.size()):
				stops.append([next.path[i], m.level.direction(next.path[i - 1], next.path[i])])
			for d in 6 if next.about == 1 else 0:
				stops.append([next.hex, d])
		if stops.any(func(stop: Array) -> bool: return sees(m, hexes, stop[0], stop[1])):
			found.append(next.id)
	return found
