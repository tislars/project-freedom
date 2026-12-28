class_name Notice
extends RefCounted
## Who notices whom: yours who come into view, and what a group of the enemy sees, hears and finds. It changes the mission and tells of it as events.
## What a sense makes of someone is in Senses. A group reacts when an action is over, see settle().


## Whether an enemy is in view of any of yours. A tank and a dog are heard from everywhere, and some of yours have good ears (Quirks), but not in the rain.
static func _is_in_view(m: Mission, s: Squad) -> bool:
	return m.is_open or s.type.is_tank or s.type.nose > 0 or m.soldiers.any(func(o: Squad) -> bool: return o.side == Squad.OURS and not o.is_out() and (m.sees(o.hex, s.hex, s.is_low()) or (o.ears > 0 and not m.day.hushes and m.level.distance(o.hex, s.hex) <= o.ears)))


## Takes in an enemy that is in view. True when you never saw it before.
static func look_at(m: Mission, s: Squad) -> bool:
	if s.is_out() or not _is_in_view(m, s):
		return false
	var is_new := s.last_hex < 0
	var was := s.spotted
	s.spotted = true
	s.last_hex = s.hex
	s.last_facing = s.facing
	s.last_turn = m.turn
	s.told = false
	if not was and not m.is_open:
		m._say({"kind": "spotted", "id": s.id, "at": s.hex, "facing": s.facing, "new": 1 if is_new else 0})
	return is_new


## In the enemy's turn you also lose who goes out of view.
static func follow(m: Mission, s: Squad) -> void:
	if _is_in_view(m, s):
		look_at(m, s)
	elif s.spotted:
		m._say({"kind": "lost", "id": s.id, "at": s.last_hex})
		s.spotted = false


## An enemy looks where it faces now.
static func sense(m: Mission, watcher: Squad, react: bool = true) -> void:
	if watcher.is_out() or watcher.is_cold() or m.is_open:
		return
	for s in m.soldiers:
		if s.side == Squad.OURS and not s.is_out():
			perceive(m, watcher, s)
	Nose.sniff(m, watcher)
	Use.miss(m, watcher)
	_find_cold(m, watcher)
	Tracks.look(m, watcher)
	if m.alarm:
		_find_bodies(m, watcher)
	if react:
		settle(m)


## A body that nobody has missed yet makes it go and look. It is a sign once it has told of it.
static func _find_bodies(m: Mission, watcher: Squad) -> void:
	if watcher.group.body != "" or watcher.group.mark == "!":
		return
	for s in m.soldiers:
		if s.side == Squad.THEIRS and s.is_out() and not s.group.counted and m.level.can_stand(s.hex) and not m._is_alive(s.group) \
				and m.level.distance(watcher.hex, s.hex) <= Senses.sight(m, s.hex) and m.level.in_front(watcher.hex, watcher.facing, s.hex) and m.sees(watcher.hex, s.hex, true):
			watcher.group.body = s.group.name
			watcher.group.body_at = s.hex
			if not (s.crushed and watcher.group.noticed > 0):  # He found out what the noise was, and is no wiser.
				m._noticed[watcher.group] = s.hex
				m._saw.erase(watcher.group)
			m.hearsay.because(m, watcher.group, "body", s.hex)
			return


## A friend who is out cold makes it go and look. It isn't a sign: he will tell of it himself.
static func _find_cold(m: Mission, watcher: Squad) -> void:
	if watcher.group.mark == "!":
		return
	for s in m._enemies():
		if s.is_cold() and s.group != watcher.group and m.level.distance(watcher.hex, s.hex) <= Senses.sight(m, s.hex) and m.level.in_front(watcher.hex, watcher.facing, s.hex) and m.sees(watcher.hex, s.hex, true):
			m._noticed[watcher.group] = s.hex
			m._saw.erase(watcher.group)
			m.hearsay.because(m, watcher.group, "cold", s.hex)
			return


static func perceive(m: Mission, watcher: Squad, s: Squad) -> void:
	if m.is_open or watcher.is_cold():
		return
	var what := Senses.perceives_now(m, watcher, s)
	if watcher.group.knows.has(s.id) and m.sees(watcher.hex, s.hex, s.is_low()):
		watcher.group.knows[s.id] = s.hex
		watcher.group.place = s.hex
		watcher.group.news = true
	if what != Senses.NOTHING:
		m._in_red[s.id] = true
	if what == Senses.SEEN:
		m.hearsay.because(m, watcher.group, "seen", s.hex)
		expose(m, s)
		know(m, watcher.group, s.hex, s)
	elif what == Senses.NOTICED:
		m._noticed[watcher.group] = s.hex
		m._saw[watcher.group] = true
		m.hearsay.because(m, watcher.group, "coat" if s.coat else "glimpse", s.hex)


## A group knows that you are there, and with `s` also who and where. `by_itself` is false when it only sees friends fight.
static func know(m: Mission, g: Group, place: int, s: Squad = null, by_itself: bool = true) -> void:
	if m.is_open or not m._is_alive(g):
		return
	m.hearsay.knows(g, s, by_itself)
	g.news = g.news or by_itself
	if s and s.exposed and not g.knows.has(s.id):
		g.knows[s.id] = s.hex
	g.place = place
	if g.mark != "!":
		g.mark = "!"
		m._turning[g] = true
		if m.side == Squad.THEIRS:
			g.found = m.turn
		say_mark(m, g)


## Something is there. The second time, in a later round, it knows. With `saw` it didn't just hear it. Who searches follows a stone (`lures`) and gives up the search, but that doesn't count as a new first time.
static func suspect(m: Mission, g: Group, place: int, saw: bool = false, lures: bool = false) -> void:
	if m.is_open or not m._is_alive(g):
		return
	var is_lured := lures and g.mark == "?" and Search.is_on(m, g)
	if g.mark != "!" and g.noticed > 0 and g.noticed < m.turn and not is_lured:
		know(m, g, place)
		return
	g.place = place
	if g.mark == "!":
		g.news = true
		return
	g.saw = saw
	g.sent = false
	g.searched.clear()
	if not is_lured:
		g.noticed = m.turn
	for s in m.soldiers:
		if s.group == g and not s.type.is_tank:  # That drives on.
			s.errand = "" if s.stays else "go"
	m._turning[g] = true
	if g.mark != "?":
		g.mark = "?"
		say_mark(m, g)


static func say_mark(m: Mission, g: Group) -> void:
	for s in m.soldiers:
		if s.group == g and not s.is_out():
			m._say({"kind": "mark", "id": s.id, "mark": g.mark, "at": s.hex})


## After an action: who noticed something reacts, and turns to it. A tank turns in its own turn.
static func settle(m: Mission) -> void:
	for g: Group in m._noticed:
		if m._scents.has(g):
			m._say(m._scents[g])
		suspect(m, g, m._noticed[g], m._saw.has(g))
	m._noticed = {}
	m._saw = {}
	m._scents = {}
	for g: Group in m._turning:
		for s in m.soldiers:
			if s.group == g and not s.is_out() and not s.type.is_tank:
				m._aim(s, g.place, true)
	m._turning = {}


## An enemy falls, or is knocked out: who sees it knows, and so does his group. Not a man of his own group who looks the other way. When it was an accident he only wonders, see Loads.
static func miss(m: Mission, fallen: Squad) -> void:
	if m._accident:
		return
	for other in m._enemies():
		if other == fallen or other.is_cold():
			continue
		if sees_fall(m, other, fallen):
			m._witnesses.append({"who": other, "at": fallen.hex})
	if not m._waits:
		tell_witnesses(m)


## Whoever saw a friend fall knows, unless he fell himself in the same moment, see Together.
static func tell_witnesses(m: Mission) -> void:
	var all := m._witnesses
	m._witnesses = []
	for one in all:
		if not one.who.is_out() and not one.who.is_cold():
			m.hearsay.because(m, one.who.group, "fall", one.at)
			know(m, one.who.group, one.at)


## Whether an enemy looks at the place where a friend of his falls.
static func sees_fall(m: Mission, other: Squad, fallen: Squad) -> bool:
	return m.level.distance(other.hex, fallen.hex) <= Senses.sight(m, fallen.hex) and m.level.in_front(other.hex, other.facing, fallen.hex) and m.sees(other.hex, fallen.hex, false)


static func expose(m: Mission, s: Squad) -> void:
	if s.side == Squad.OURS and not s.exposed and not s.is_out():
		s.exposed = true
		if not m.is_open:
			m._say({"kind": "exposed", "id": s.id})
		Coat.drop(m, s)


## With `lures`, for a stone or the bell, also who has a ! turns to it, unless he has one of yours in view.
## `far` as in Senses.hears().
static func noise(m: Mission, noise: int, at: int, by: Squad, lures: bool = false, far: int = -1) -> void:
	if noise == 0 or m.is_open or Tank.drowns(m, noise, at):
		return
	m._say({"kind": "noise", "level": noise, "at": at, "reach": far if far >= 0 else Senses.carries(noise)})
	var what := m.hearsay.sound(m, noise, at)
	for other in m._enemies():
		if not Senses.hears(m, other, noise, at, far):
			continue
		m.hearsay.because(m, other.group, what, at)
		if by.attacked and at == by.hex and m.sees(other.hex, by.hex, false):
			know(m, other.group, at, by)  # It looks up, and sees who does it.
		elif noise >= 3:
			know(m, other.group, at)
		elif lures and Senses.is_busy(m, other):
			continue
		else:
			suspect(m, other.group, at, false, lures)
			if lures:
				other.lured = m.turn
				m._turning[other.group] = true
