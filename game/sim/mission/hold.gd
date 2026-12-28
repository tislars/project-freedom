class_name Hold
extends RefCounted
## One stays behind so that the others get home at once (design, section 8). Plans asks here whether he can, and Deeds has it done.
## What becomes of him is for the campaign to say: Campaign.if_he_holds().


## Those of yours who would get home: everyone else who is still in it, also who is down.
static func others(m: Mission, s: Squad) -> PackedInt32Array:
	return PackedInt32Array(m.soldiers.filter(func(o: Squad) -> bool: return o != s and o.side == Squad.OURS and o.is_there()).map(func(o: Squad) -> int: return o.id))


## Whether there is a reason to: the job is done, it is an alarm, and somebody else still has to get out. Who was freed can't when he is the last of them, because then the job was for nothing.
static func is_time(m: Mission, s: Squad) -> bool:
	if s.side != Squad.OURS or s.is_out() or m.over != "" or m.job.state != "done" or not Job.gets_out(m) or m.alarm == null or not m.alarm.is_on():
		return false
	return not others(m, s).is_empty() and (m.win.kind != "free" or Array(m.job.freed).any(func(id: int) -> bool: return id != s.id and (m.soldiers[id].fate == "home" or m.soldiers[id].is_there())))


static func plan(m: Mission, s: Squad, it: Dictionary) -> Dictionary:
	if not is_time(m, s):
		return Plans._no(it, 0, "Not now", "Only in the alarm, once the job is done and others still have to get out.")
	it.homes = others(m, s)
	return Works._sure(it)


## He turns to the nearest enemy he knows of. The mission is over after it: nobody else is left in it.
static func do(m: Mission, s: Squad) -> void:
	var near: Squad = null
	for other in m.foes(s):
		if near == null or m.level.distance(s.hex, other.hex) < m.level.distance(s.hex, near.hex):
			near = other
	if near:
		m._aim(s, near.hex)
	m.holder = s.id
	m._say({"kind": "hold", "id": s.id, "at": s.hex, "facing": s.facing})
	for id in others(m, s):
		Job.leave(m, m.soldiers[id], "held")
	s.fate = "lost"
	s.pinned = Squad.FREE
	s.lane = PackedInt32Array()
