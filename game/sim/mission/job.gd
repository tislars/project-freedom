class_name Job
extends RefCounted
## What a mission is about, how far it is, and getting out (design, section 8). What to do is in Mission.win, from the mission's data:
## {"kind": "all_out"}, {"kind": "take", "place"}, {"kind": "blow_up", "place"}, {"kind": "free", "place", "soldiers"} or {"kind": "break_out", "edge", "count"}.
## With "among", some places of which "place" is one, you don't know which it is until one of yours observes an enemy with "tells" in its data, or stands on one of them.
## Mission.stray has who can join you on the way: he does when one of yours stands next to him.
## With "get_out" the mission only ends when nobody of yours is left in it. All but the first two have that unless they say no.

const GET_OUT: Array[String] = ["blow_up", "free", "break_out"]

var state: String = ""  ## "done" or "failed".
var work: Dictionary = {}  ## Who works on the big charge: id -> [hex, how many turns of work are left].
var freed: PackedInt32Array = []  ## Who was held and is yours now.
var learned: bool = false  ## You know which of the places it is.
var too_near: Dictionary = {}  ## Who was hidden but too near an enemy to slip away, after the enemy's last turn: id -> his hex.
var _near_when: int = 0  ## The mission as it was when _near_then was worked out. Neither is saved.
var _near_then: Array = []


static func gets_out(m: Mission) -> bool:
	return m.win.get("get_out", m.win.get("kind", "") in GET_OUT)


## The hexes it is about.
static func hexes(m: Mission) -> PackedInt32Array:
	return m.level.places.get(m.win.get("place", ""), m.level.edges.get(m.win.get("edge", ""), PackedInt32Array()))


## Whether you still have to find out which place it is.
func is_unsure(m: Mission) -> bool:
	return m.win.has("among") and not learned


## The hexes as far as you know: of all the places that it can be.
func known_hexes(m: Mission) -> PackedInt32Array:
	if not is_unsure(m):
		return hexes(m)
	var list := PackedInt32Array()
	for id: String in m.win.among:
		list.append_array(m.level.places[id])
	return list


## After each action: did you find out where it is, and does someone join you?
func find_out(m: Mission) -> void:
	var standing := _ours(m).filter(func(s: Squad) -> bool: return not s.is_out())
	if is_unsure(m):
		var on := known_hexes(m)
		if standing.any(func(s: Squad) -> bool: return s.hex in on) or m.groups.values().any(func(g: Group) -> bool: return g.tells and g.observed):
			learned = true
			m._say({"kind": "learned", "place": m.win.place, "hexes": hexes(m)})
	for d: Dictionary in m.stray.duplicate():
		var at := m.level.at(int(d.hex[0]), int(d.hex[1]))
		if standing.any(func(s: Squad) -> bool: return s.hex == at or m.level.can_touch(s.hex, at)):
			m.stray.erase(d)
			_join(m, d)


static func _join(m: Mission, d: Dictionary) -> Squad:
	var s := m.add(Squad.OURS, d.type, m.free_hex(m.level.at(int(d.hex[0]), int(d.hex[1]))), int(d.get("facing", 0)), d.name)
	s.strength = int(d.get("strength", s.strength))
	s.learn(d.get("skill", ""))
	if d.has("held"):  # He was down before. They left him his gun, and nothing that runs out.
		s.fallen = true
		for action: String in s.uses:
			s.uses[action] = 0
	m._say({"kind": "freed", "id": s.id, "at": s.hex, "name": s.name})
	m.look_round()
	return s


## The hexes where yours can leave.
static func exits(m: Mission) -> PackedInt32Array:
	var list := PackedInt32Array()
	for id: String in m.level.edges:
		if m.exits.is_empty() or id in m.exits:
			list.append_array(m.level.edges[id])
	return list


## Who of yours is on the place, for as long as they stand.
static func holders(m: Mission) -> PackedInt32Array:
	var on := hexes(m) if m.win.get("kind", "") in ["take", "free"] else PackedInt32Array()
	return PackedInt32Array(_ours(m).filter(func(s: Squad) -> bool: return not s.is_out() and s.hex in on).map(func(s: Squad) -> int: return s.id))


static func _ours(m: Mission) -> Array[Squad]:
	return m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS)


## Whether there is a big charge to place.
func needs_work(m: Mission) -> bool:
	return m.win.get("kind", "") == "blow_up" and state == "" and not m.charges.any(func(c: Dictionary) -> bool: return c.job == 1)


## How many turns someone still has to work from a hex, before he holds there.
func work_left(s: Squad, from: int) -> int:
	return work[s.id][1] if work.has(s.id) and work[s.id][0] == from else SquadType.number("work", "turns_engineer" if s.can("charge") else "turns")


func plan_work(m: Mission, s: Squad, plan: Dictionary, from: int) -> Dictionary:
	if not needs_work(m):
		return Plans._no(plan, 1, "No target", "There is nothing to work on.")
	if not Array(hexes(m)).any(func(hex: int) -> bool: return hex == from or m.level.can_touch(from, hex)):
		return Plans._no(plan, 2, "Not near", "%s must stand next to it." % s.name)
	plan.turns = work_left(s, from)
	if plan.turns == 0:
		return Plans._no(plan, 3, "Hold here", "%s is ready when he still stands here after the enemy's turn." % s.name)
	plan.chance = 100
	plan.why = "always"
	return plan


func do_work(m: Mission, s: Squad) -> void:
	work[s.id] = [s.hex, work_left(s, s.hex) - 1]
	var near := hexes(m)[0]
	for hex in hexes(m):
		if m.level.distance(s.hex, hex) < m.level.distance(s.hex, near):
			near = hex
	m._aim(s, near)
	m._say({"kind": "work", "id": s.id, "from": s.hex, "at": near, "facing": s.facing, "left": work[s.id][1]})


static func leave(m: Mission, s: Squad, how: String) -> void:
	s.fate = "home"
	s.down_till = 0
	s.lane = PackedInt32Array()
	s.pinned = Squad.FREE
	m._say({"kind": "home", "id": s.id, "at": s.hex, "how": how})


## The enemy's turn is over. `stood` is who was on the place when it began.
func after_enemy(m: Mission, stood: PackedInt32Array) -> void:
	var was_done := state == "done"
	too_near = {}
	for id: int in work.keys():
		var s := m.soldiers[id]
		if s.is_out() or s.hex != work[id][0]:
			work.erase(id)
		elif work[id][1] == 0 and needs_work(m):
			m.charges.append({"hex": hexes(m)[0], "turn": m.turn, "job": 1})
			m._say({"kind": "ready", "id": id, "at": hexes(m)[0]})
	if not needs_work(m):
		work = {}
	if state == "" and Array(stood).any(func(id: int) -> bool: return id in holders(m)):
		if m.win.kind == "free":
			_free(m)
		set_state(m, "done")
	if was_done and gets_out(m) and m.down().is_empty():  # Nobody slips away from a friend who lies there.
		for s in _ours(m):
			if s.is_out() or not Senses.is_hidden(m, s, s.hex, s.is_still(), s.is_low(), false):
				continue
			if m._enemies().any(func(o: Squad) -> bool: return not o.is_cold() and m.level.distance(o.hex, s.hex) <= clear_of(m)):
				too_near[s.id] = s.hex
				m._say({"kind": "too_near", "id": s.id, "at": s.hex})
			else:
				leave(m, s, "slip")


## How near an enemy keeps him from slipping away: 0, so nobody does, while there is no alarm.
static func clear_of(m: Mission) -> int:
	return SquadType.number("leave", "clear" if m.alarm and m.alarm.is_on() else "clear_quiet")


## The same after their next turn, as far as your side can know: a known enemy with a ! calls the others before anyone slips away.
static func _clear_then(m: Mission) -> int:
	var calls := m.alarm != null and m.known(Squad.OURS).any(func(s: Squad) -> bool: return s.group and s.group.mark == "!" and not s.is_cold())
	return SquadType.number("leave", "clear") if calls else clear_of(m)


## Where those your side knows will be after their turn, as far as you can know, when that can keep someone from slipping away. Without who is still out cold then.
## The screen asks this for everyone after every tap, so the answer is kept as long as nothing in the mission changes.
static func _near(m: Mission) -> Array:
	if _clear_then(m) == 0:
		return []
	var now := hash(m.to_dict())
	if m.job._near_when != now:
		m.job._near_when = now
		m.job._near_then = _look_ahead(m)
	return m.job._near_then


static func _look_ahead(m: Mission) -> Array:
	return m.ghosts().filter(func(g: Dictionary) -> bool: return m.soldiers[g.id].cold <= m.turn).map(func(g: Dictionary) -> int: return g.hex)


## The hexes from which nobody will slip away because of an enemy your side knows.
static func near_known(m: Mission) -> PackedInt32Array:
	var foes := _near(m)
	var far := _clear_then(m)
	var list := PackedInt32Array()
	for hex in m.level.count:
		if foes.any(func(at: int) -> bool: return m.level.distance(at, hex) <= far):
			list.append(hex)
	return list


## See Mission.way_home. `hidden` is whether he is on that hex.
func way_home(m: Mission, s: Squad, hex: int, hidden: bool) -> String:
	if state != "done" or not gets_out(m) or s.is_out() or m.over != "":
		return ""
	if not m.down().is_empty():
		return "friend"
	if not hidden:
		return "seen"
	var far := _clear_then(m)
	if _near(m).any(func(at: int) -> bool: return m.level.distance(at, hex) <= far):
		return "near"
	return "again" if too_near.get(s.id, -1) == hex and far > 0 else "slip"


func _free(m: Mission) -> void:
	for d: Dictionary in m.win.soldiers:
		freed.append(_join(m, d).id)


func set_state(m: Mission, to: String) -> void:
	state = to
	if gets_out(m):  # Otherwise it is over, and that is told.
		m._say({"kind": "job", "state": to})


## Something happened: is it done, can it still be done, and is it over? "won", "lost" or "".
func check(m: Mission) -> String:
	if m.win.is_empty():
		return ""
	var standing := _ours(m).filter(func(s: Squad) -> bool: return not s.is_out()).size()
	var home := _ours(m).filter(func(s: Squad) -> bool: return s.fate == "home").size()
	match m.win.kind:
		"all_out":
			if state == "" and m._enemies().is_empty():
				set_state(m, "done")
		"break_out":
			var over_it := _ours(m).filter(func(s: Squad) -> bool: return s.fate == "home" and s.hex in hexes(m)).size()
			if state == "" and over_it >= int(m.win.count):
				set_state(m, "done")
			elif state == "" and over_it + standing + m.down().size() < int(m.win.count):
				set_state(m, "failed")
		"free":
			if state == "done" and Array(freed).all(func(id: int) -> bool: return m.soldiers[id].fate == "lost"):
				set_state(m, "failed")
	if state == "done" and m._enemies().is_empty():
		for s in _ours(m):
			if s.is_down():  # Nobody is left who would keep them from fetching him.
				leave(m, s, "carried")
				home += 1
	if state == "done" and not gets_out(m):
		return "won"
	if standing > 0:
		return ""
	return "won" if state == "done" and home > 0 and (m.win.kind != "free" or Array(freed).any(func(id: int) -> bool: return m.soldiers[id].fate == "home")) else "lost"


func to_dict() -> Dictionary:
	return {"state": state, "freed": Array(freed), "learned": learned, "work": work.keys().map(func(id: int) -> Array: return [id, work[id][0], work[id][1]]), "too_near": too_near.keys().map(func(id: int) -> Array: return [id, too_near[id]])}


static func from_dict(d: Dictionary) -> Job:
	var it := Job.new()
	it.state = d.state
	it.freed = PackedInt32Array(d.freed)
	it.learned = d.get("learned", false)
	for one: Array in d.work:
		it.work[int(one[0])] = [int(one[1]), int(one[2])]
	for one: Array in d.get("too_near", []):
		it.too_near[int(one[0])] = int(one[1])
	return it
