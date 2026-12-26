class_name Job
extends RefCounted
## What a mission is about, how far it is, and getting out (design, section 8). What to do is in Mission.win, from the mission's data:
## {"kind": "all_out"}, {"kind": "take", "place"}, {"kind": "blow_up", "place"}, {"kind": "free", "place", "soldiers"} or {"kind": "break_out", "edge", "count"}.
## With "get_out" the mission only ends when nobody of yours is left in it. All but the first two have that unless they say no.

const GET_OUT: Array[String] = ["blow_up", "free", "break_out"]

var state: String = ""  ## "done" or "failed".
var work: Dictionary = {}  ## Who works on the big charge: id -> [hex, how many turns of work are left].
var freed: PackedInt32Array = []  ## Who was held and is yours now.


static func gets_out(m: Mission) -> bool:
	return m.win.get("get_out", m.win.get("kind", "") in GET_OUT)


## The hexes it is about.
static func hexes(m: Mission) -> PackedInt32Array:
	return m.level.places.get(m.win.get("place", ""), m.level.edges.get(m.win.get("edge", ""), PackedInt32Array()))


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
			if not s.is_out() and Senses.is_hidden(m, s, s.hex, s.is_still(), s.is_low(), false):
				leave(m, s, "slip")


func _free(m: Mission) -> void:
	for d: Dictionary in m.win.soldiers:
		var s := m.add(Squad.OURS, d.type, m.free_hex(m.level.at(int(d.hex[0]), int(d.hex[1]))), int(d.get("facing", 0)), d.name)
		freed.append(s.id)
		m._say({"kind": "freed", "id": s.id, "at": s.hex, "name": s.name})
	m.look_round()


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
	return {"state": state, "freed": Array(freed), "work": work.keys().map(func(id: int) -> Array: return [id, work[id][0], work[id][1]])}


static func from_dict(d: Dictionary) -> Job:
	var it := Job.new()
	it.state = d.state
	it.freed = PackedInt32Array(d.freed)
	for one: Array in d.work:
		it.work[int(one[0])] = [int(one[1]), int(one[2])]
	return it
