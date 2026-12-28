class_name Tank
extends RefCounted
## What is different about a tank (design, section 6). It takes up its hex and the six around it, also as a wreck. The other rules ask here who stands where, what it stops and what harms it.
## You always hear it, so you always know where it is.

const TIP := "Bullets do nothing to a tank. A charge under it or next to it does, or a grenade from right beside or behind it."
const BODY := 130  ## How near to its middle a line of sight must pass to be stopped, in centimetres.
const HARMLESS: Array[String] = ["shoot", "suppress", "storm", "takedown", "knock_out", "knife", "pull"]


## How many hexes around his own someone takes up.
static func wide(s: Squad) -> int:
	return 1 if s.type.is_tank else 0


## The tank on a hex, or null.
static func at(m: Mission, hex: int) -> Squad:
	for t in m.tanks:
		if m.level.distance(t.hex, hex) <= 1:
			return t
	return null


## The hexes that someone on a hex takes up.
static func hexes(level: Level, s: Squad, hex: int) -> PackedInt32Array:
	var list := PackedInt32Array([hex])
	for d in 6 if s.type.is_tank else 0:
		if level._neighbour(hex, d) >= 0:
			list.append(level._neighbour(hex, d))
	return list


## Nobody can go where a tank or its wreck stands.
static func take(m: Mission, taken: PackedByteArray) -> PackedByteArray:
	for t in m.tanks:
		for hex in hexes(m.level, t, t.hex):
			taken[hex] = 1
	return taken


## Who stands where someone wants to go, or null.
static func in_the_way(m: Mission, s: Squad, hex: int) -> Squad:
	for other in m.soldiers:
		if other != s and (other.is_there() or other.type.is_tank) and m.level.distance(other.hex, hex) <= wide(s) + wide(other):
			return other
	return null


## Whether one stands between two hexes: nobody sees or shoots through it. `but` is the one that looks.
static func blocks(m: Mission, a: int, b: int, but: Squad = null) -> bool:
	for t in m.tanks:
		if t != but and t.hex != a and t.hex != b and Geometry.passes(m.level.centres[a], m.level.centres[b], m.level.centres[t.hex], BODY):
			return true
	return false


## Whether its engine drowns a noise on a hex. A shot or a blast is always heard.
static func drowns(m: Mission, noise: int, hex: int) -> bool:
	return noise < 3 and m.tanks.any(func(t: Squad) -> bool: return not t.is_out() and m.level.distance(t.hex, hex) <= int(Senses.numbers.engine))


## Whether a grenade from a hex harms it: only from right next to it, and not from its front.
static func is_open_to(m: Mission, t: Squad, from: int) -> bool:
	return m.level.distance(t.hex, from) == 2 and not m.level.in_front(t.hex, t.facing, from)


# How it drives.


## 1 for each hex where its middle can't be: nothing may stand on or between the seven.
static func no_room(m: Mission) -> PackedByteArray:
	var taken := PackedByteArray()
	taken.resize(m.level.count)
	var next := m.level.next
	for hex in m.level.count:
		for d in 6:
			var to := next[hex * 6 + d]
			if to < 0 or next[to * 6 + (d + 2) % 6] < 0:
				taken[hex] = 1
				break
	return taken


## How far it gets on a way before a friend is in it.
static func until(m: Mission, path: PackedInt32Array, friends: Dictionary) -> PackedInt32Array:
	for i in range(1, path.size()):
		if friends.keys().any(func(hex: int) -> bool: return m.level.distance(hex, path[i]) <= 1):
			return path.slice(0, i)
	return path


## It drives over nobody. Who of yours is in its way, it finds.
static func stop(m: Mission, s: Squad, other: Squad) -> void:
	if s.type.is_tank and other.side == Squad.OURS and not other.is_out():
		m.hearsay.because(m, s.group, "seen", other.hex)
		Notice.expose(m, other)
		m._in_red[other.id] = true
		Notice.know(m, s.group, other.hex, other)


static func act(m: Mission, s: Squad) -> void:
	if not m.is_open and s.group.mark != "!":
		Guards._live(m, s)
		if not s.route.is_empty() and s.hex != s.route[s.step].x:
			s.errand = "back"  # Something stopped it on the way.
	elif not m.is_open and s.group.found == m.turn and not Guards._is_alarm(m):
		m.look_at(s, s.group.place)
	elif not _fight(m, s):
		m.watch(s)


## It shoots at who is in its front. It can also turn, or drive to its post, but not in the same turn as it turns.
static func _fight(m: Mission, s: Squad) -> bool:
	if Guards._shoot(m, s):
		return true
	var near := _nearest(m, s, m.foes(s).map(func(o: Squad) -> int: return o.hex))
	if near < 0 and Guards._move_on(m, s):
		return true
	if near < 0:
		near = _nearest(m, s, Guards._fears(m, s).values() + [s.group.place])
	if s.moved or near < 0 or near == s.hex or m.level.in_front(s.hex, s.facing, near):
		return false
	m.look_at(s, near)
	return true


static func _nearest(m: Mission, s: Squad, all: Array) -> int:
	var near := -1
	for hex: int in all:
		if hex >= 0 and (near < 0 or m.level.distance(s.hex, hex) < m.level.distance(s.hex, near)):
			near = hex
	return near
