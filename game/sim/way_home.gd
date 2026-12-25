class_name WayHome
extends RefCounted
## Which units have an open way to their own edge, an entry area or an exit, and where it is closed.

const AROUND := 200  ## Movement points a route goes around to avoid a closed hex.


## Per hex, 1 where the way of this side is closed: an enemy that can still fight stands on it or watches it.
## One that was cut off itself closes nothing. rushing: ids of units that rushed or rode this turn.
static func closed(b: Battle, side: int, rushing: Dictionary = {}) -> PackedByteArray:
	var shut := PackedByteArray()
	shut.resize(b.map.count)
	for e in b.units:
		if e.side == side or not e.alive or e.broken or e.cut > 0:
			continue
		shut[e.hex] = 1
		if e.type.watch == 0 or e.pinned() or rushing.has(e.id) or b.smoke.has(e.hex):
			continue
		for h in b.map.ahead(e.hex, e.facing, e.type.watch):
			if b.smoke.is_empty() or (not b.smoke.has(h) and b.map.clear(e.hex, h, b.smoke)):
				shut[h] = 1
	return shut


## The units of this side that are cut off: id to a hex in the middle of where the shortest way is closed.
static func cut_off(b: Battle, side: int, shut: PackedByteArray) -> Dictionary:
	var found := {}
	if not shut.has(1):
		return found
	var open := shut.duplicate()
	for u in b.units:
		if u.side == side and u.alive and not u.broken:
			open[u.hex] = 0
	# Soldiers and vehicles can go to the same hexes, except over ice and a wrecked bridge.
	var apart := b.conditions.ice or (b.charge != null and b.charge.wreck >= 0)
	for foot: bool in ([true, false] if apart else [true]):
		var next := b.map.next_home[side * 2 + int(foot)]
		var cost := b.map.foot_cost if foot else b.map.wheel_cost
		var leads := PackedByteArray()  # 1 leads home, 2 doesn't by the shortest way, 3 not at all.
		leads.resize(b.map.count)
		for h in b.doors[side]:
			if open[h] == 0:
				leads[h] = 1
		for u in b.units:
			if u.side != side or not u.alive or (apart and u.type.foot != foot) or u.hex in b.doors[side]:
				continue
			if not _leads_home(u.hex, next, open, leads) and not _way_around(b.map, u.hex, next, open, leads, cost):
				found[u.id] = _where(u.hex, next, open)
	return found


static func _leads_home(from: int, next: PackedInt32Array, open: PackedByteArray, leads: PackedByteArray) -> bool:
	var h := from
	while next[h] >= 0:
		h = next[h]
		if open[h] == 1 or leads[h] >= 2:
			leads[from] = maxi(leads[from], 2)
			return false
		if leads[h] == 1:
			break
	# The unit's own hex may be closed to others.
	if open[from] == 0:
		leads[from] = 1
	return true


## Searches outwards from here for an open hex from which the shortest way is free.
static func _way_around(map: BattleMap, from: int, next: PackedInt32Array, open: PackedByteArray, leads: PackedByteArray, cost: PackedInt32Array) -> bool:
	var seen := {from: true}
	var queue := PackedInt32Array([from])
	var i := 0
	while i < queue.size():
		var h := queue[i]
		i += 1
		for d in 6:
			var to := map.near[h * 6 + d]
			if to < 0 or open[to] == 1 or cost[to] == 0 or leads[to] == 3 or seen.has(to):
				continue
			if leads[to] == 1 or (leads[to] == 0 and _leads_home(to, next, open, leads)):
				return true
			seen[to] = true
			queue.append(to)
	for h in queue:
		if open[h] == 0:
			leads[h] = 3
	return false


static func _where(from: int, next: PackedInt32Array, open: PackedByteArray) -> int:
	var on := PackedInt32Array()
	var h := from
	while next[h] >= 0:
		h = next[h]
		if open[h] == 1:
			on.append(h)
	return on[on.size() / 2]


## The way home of this unit, from its own hex, around everything that closes it in this battle or view.
static func route(b: Battle, u: Unit) -> PackedInt32Array:
	var extra := PackedInt32Array()
	extra.resize(b.map.count)
	var shut := closed(b, u.side)
	for h in b.map.count:
		extra[h] = shut[h] * AROUND
	for f in b.units:
		if f.side == u.side and not f.broken:
			extra[f.hex] = 0
	var flood := b.map.flood(u.hex, u.type.foot, extra)
	var best := BattleMap.FAR
	var to := u.hex
	for h in b.map.count:
		if flood[0][h] < best and (b.map.edge(u.side, h) or h in b.doors[u.side]):
			best = flood[0][h]
			to = h
	return PackedInt32Array([u.hex]) + BattleMap.route(flood[1], to)
