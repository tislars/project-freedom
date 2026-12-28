class_name Alarm
extends RefCounted
## What the enemy as a whole knows and does about it (design, section 7): calls, reports, who is missing, the reserve and the reinforcements.
## Only missions with "alarm" in their data have one. In the others each group is on its own.

const QUIET := "quiet"
const SUSPICIOUS := "suspicious"
const ALARM := "alarm"

static var numbers: Dictionary = SquadType.data.alarm

var state: String = QUIET
var signs: int = 0  ## Groups that were missed, since the last alarm.
var flag: int = -1  ## Where they think you are: the place of the last call.
var sought: int = -1  ## The last flag, as long as they search the houses near it, see Sweep.
var unsearched: PackedInt32Array = []  ## What the reserve still has to look at in them.
var is_searching: bool = false  ## One of the reserve has been at the flag, so now they search.
var _seen_when: Array = []  ## For what Sweep worked out what is seen from where. Neither is saved.
var _seen_from: Dictionary = {}
var heard: int = 0  ## The turn of the last call.
var due: int = 0  ## The turn in which the reinforcements come, 0 when nobody has called them.
var wave_in: int = 0  ## How many turns after the call that is.
var early: int = 0  ## How many turns sooner they come than usual, below 0 later.
var wave: Array = []  ## Who they are, until they are here: {"type", "name", "group", "hex", "facing", "goal", "look"}.
var waits: bool = false  ## It started suspicious, and the reserve has not gone looking since.
var line_missed: bool = false  ## They found out that the telephone is cut.
var reports_known: bool = false  ## You have seen a report, or observed someone.


## `data` is the "alarm" of a mission: {"wave": [{"type", "hex", "facing", "goal": [column, row, facing], "group", "name"}], "signs" and "early" of one that starts suspicious, see campaign.json}.
static func from_data(data: Dictionary, level: Level) -> Alarm:
	var it := Alarm.new()
	it.wave_in = int(data.get("wave_in", numbers.wave))
	var from := start_of(data)
	it.signs = from.signs
	it.early = from.early
	if it.signs > 0:  # The reserve waits: nobody knows yet where to look.
		it.state = SUSPICIOUS
		it.waits = true
	for d: Dictionary in data.get("wave", []):
		it.wave.append({"type": d.type, "name": d.get("name", ""), "group": d.get("group", ""), "role": d.get("role", "wave"), "hex": level.at(int(d.hex[0]), int(d.hex[1])), "facing": int(d.facing),
				"goal": level.at(int(d.goal[0]), int(d.goal[1])), "look": int(d.goal[2]) if d.goal.size() > 2 else int(d.facing)})
	return it


## What it starts with: "signs", never so many that it starts in the alarm, and "early", never so early that the reinforcements are there at once. Below 0 they come later.
static func start_of(data: Dictionary) -> Dictionary:
	return {"signs": mini(int(data.get("signs", 0)), int(numbers.signs) - 1), "early": mini(int(data.get("early", 0)), int(data.get("wave_in", numbers.wave)) - int(numbers.wave_least))}


func is_on() -> bool:
	return state == ALARM


## Whether someone sends the reserve. A mission without an officer does without him. Who is out cold sends nobody until he wakes.
static func is_led(m: Mission) -> bool:
	var officers := m.soldiers.filter(func(s: Squad) -> bool: return s.type.is_officer)
	return officers.is_empty() or officers.any(func(s: Squad) -> bool: return not s.is_out() and not s.is_cold())


## Whether an enemy goes where he is sent: to a sign, in the alarm, and through the houses.
static func sends(m: Mission, s: Squad) -> bool:
	return s.group.role == "reserve" and is_led(m)


## Whether your side knows that nobody sends the reserve. Not when he fell where none of yours saw it.
static func is_seen_lost(m: Mission) -> bool:
	return not is_led(m) and m.soldiers.all(func(s: Squad) -> bool: return not s.type.is_officer or s.spotted or s.is_cold())


## Someone falls or is knocked out. Without an officer everyone he sent goes back to his post. Who noticed something himself still looks at that.
static func lose(m: Mission, fallen: Squad) -> void:
	if m.alarm == null or not fallen.type.is_officer or is_led(m):
		return
	for s in m._enemies():
		if s.group.role != "reserve" or not (m.alarm.is_on() or s.group.sent and s.errand == "go"):
			continue
		s.errand = "" if s.hex == s.post else "back"
		if s.group.sent and s.group.mark == "?":
			s.group.mark = ""
			Notice.say_mark(m, s.group)
		s.group.sent = false


## How many of your turns are left before they all report, with this one.
static func report_in(turn: int) -> int:
	return posmod(-turn, int(numbers.report))


## What your side may know of it.
func lamp(m: Mission) -> Dictionary:
	return {"state": state, "signs": signs, "signs_most": int(numbers.signs), "report": report_in(m.turn) if reports_known else -1,
			"wave": maxi(due - m.turn, 0) if due > 0 and not wave.is_empty() else -1, "unseen": maxi(m.turn - 1 - heard, 0) if is_on() else -1, "unseen_most": int(numbers.calm), "flag": flag, "searches": 1 if not is_on() and is_searching and not Sweep.is_done(m) and not is_seen_lost(m) else 0, "stands": 1 if is_seen_lost(m) else 0,
			"cut": 1 if m.level.is_cut_off and due == 0 and not wave.is_empty() else 0, "from": sides(m.level) if due > 0 else PackedStringArray()}


## The sides of the map the reinforcements come from, each once. Who come together count as one, by the edge that one of them is nearest to.
func sides(level: Level) -> PackedStringArray:
	var nearest := {}
	for i in wave.size():
		var c := level.column(wave[i].hex)
		var r := level.row(wave[i].hex)
		var far := {"north": r, "east": level.cols - 1 - c, "south": level.rows - 1 - r, "west": c}
		var together: String = wave[i].group if wave[i].group != "" else str(i)
		for side: String in far:
			if not nearest.has(together) or far[side] < nearest[together][0]:
				nearest[together] = [far[side], side]
	var found := PackedStringArray()
	for side: String in ["north", "east", "south", "west"]:
		if nearest.values().any(func(one: Array) -> bool: return one[1] == side):
			found.append(side)
	return found


## The start of the enemy's turn, before anyone moves.
func begin(m: Mission) -> void:
	var callers: Array[Group] = []
	for g: Group in m.groups.values():
		# Who found you in its own turn, just now, calls next turn.
		if g.news and g.mark == "!" and g.found != m.turn and m._is_awake(g):
			callers.append(g)
	if is_on() and callers.is_empty() and m.turn - heard >= int(numbers.calm):
		_calm_down(m)
	if Sweep.is_done(m):
		Sweep.plan(m, -1)
	for g: Group in m.groups.values():
		if g.body != "" and m._is_awake(g):
			_miss(m, m.groups[g.body], g.body_at, "body")
		g.body = ""
	if not callers.is_empty():
		_take_calls(m, callers)
	if report_in(m.turn) == 0:
		_take_reports(m)
	if due == m.turn:
		_arrive(m)


func _take_calls(m: Mission, callers: Array[Group]) -> void:
	var was := flag
	var sees_him := false
	for g in callers:
		g.news = false
		m.hearsay.tell(g)
		if g.place >= 0 and (not sees_him or not g.knows.is_empty()):  # Who saw someone counts for more than who heard something.
			flag = g.place
			sees_him = not g.knows.is_empty()
		for s in m.soldiers:
			if s.group == g and not s.is_out() and not is_on():
				m._say({"kind": "call", "id": s.id, "at": s.hex})
				break
	Sweep.plan(m, flag)
	if is_on() and flag != was:
		m._say({"kind": "flag", "at": flag})
	for g in callers:
		for other: Group in m.groups.values():
			other.knows.merge(g.knows)
	heard = m.turn
	m.hearsay.raise(callers)
	_raise(m)


func _take_reports(m: Mission) -> void:
	for g: Group in m.groups.values():
		if not m._is_awake(g):
			_miss(m, g, g.reported, "missed")
			continue
		m.hearsay.tell(g)
		for s in m.soldiers:
			if s.group == g and not s.is_out():
				g.reported = s.hex
				reports_known = reports_known or s.spotted
				m._say({"kind": "report", "id": s.id, "at": s.hex})
				break
	if m.level.is_cut_off and not line_missed:
		line_missed = true
		_count(m, m.level.telephone, "phone")


## A group is gone, and that was noticed for the first time.
func _miss(m: Mission, g: Group, last: int, why: String) -> void:
	if g.counted:
		return
	g.counted = true
	_count(m, last, why)


## One more sign that something is wrong, there.
func _count(m: Mission, last: int, why: String = "missed") -> void:
	if is_on():
		return
	m.hearsay.sign(m, why, last)
	signs += 1
	m._say({"kind": "sign", "signs": signs, "phone": 1 if last == m.level.telephone else 0})
	if signs >= int(numbers.signs):
		flag = last
		Sweep.plan(m, flag)
		heard = m.turn
		m.hearsay.raise([])
		_raise(m)
		return
	_set_state(m, SUSPICIOUS)
	_search(m, last)


func _set_state(m: Mission, to: String) -> void:
	if state != to:
		state = to
		m._say({"kind": "alarm", "state": state, "flag": flag})


## The reserve goes to look, not all on one spot. Without an officer nobody sends it.
func _search(m: Mission, place: int) -> void:
	waits = false
	Sweep.plan(m, -1)  # This comes first.
	if not is_led(m):
		return
	var goals := PackedInt32Array()
	for s in m._enemies():
		if s.group.role != "reserve" or s.group.mark == "!":
			continue
		var goal := place
		if not goals.is_empty():
			var nobody := PackedByteArray()
			nobody.resize(m.level.count)
			for hex in Reach.find(m.level, place, m.level.count, 0, nobody).hexes:
				if Array(goals).all(func(other: int) -> bool: return m.level.distance(hex, other) >= int(numbers.apart)):
					goal = hex
					break
		goals.append(goal)
		s.group.place = goal
		s.group.saw = false
		s.group.sent = true
		s.errand = "go"
		if s.group.mark == "":
			s.group.mark = "?"
			Notice.say_mark(m, s.group)


func _raise(m: Mission) -> void:
	if is_on():
		return
	waits = false
	_set_state(m, ALARM)
	Coat.drop_all(m)
	if due == 0 and not wave.is_empty() and not m.level.is_cut_off:
		due = m.turn + wave_in - early
	for g: Group in m.groups.values():
		if g.mark != "!":
			g.mark = "!"
			Notice.say_mark(m, g)
	for s in m._enemies():
		if not s.route.is_empty():  # From now on it guards its alarm post.
			s.post = s.alarm_post.x if s.alarm_post.x >= 0 else s.hex
			s.post_facing = s.alarm_post.y if s.alarm_post.x >= 0 else s.facing
			s.route.clear()
		s.looks = PackedInt32Array()
		s.errand = "" if s.hex == s.post else "back"


## Nobody has seen or heard you for a while. They stay where they are, and know what they lost.
func _calm_down(m: Mission) -> void:
	signs = 0
	flag = -1
	var goes_on := Sweep.go_on(m)
	line_missed = m.level.is_cut_off
	_set_state(m, SUSPICIOUS)
	for g: Group in m.groups.values():
		g.counted = g.counted or not m._is_alive(g)
		g.knows.clear()
		g.place = -1
		if m._is_alive(g):
			g.mark = "?" if goes_on and g.role == "reserve" and is_led(m) else ""
			Notice.say_mark(m, g)
	for s in m._enemies():
		s.errand = "back"


func _arrive(m: Mission) -> void:
	m._say({"kind": "wave"})
	for d: Dictionary in wave:
		var s := m.add(Squad.THEIRS, d.type, m.free_hex(d.hex), d.facing, d.name, d.group)
		s.post = d.goal
		s.post_facing = d.look
		s.errand = "back"
		s.group.role = d.role
		s.group.reported = s.hex
		s.group.mark = "!" if is_on() else ""
		Notice.look_at(m, s)
	wave = []


func to_dict() -> Dictionary:
	return {"state": state, "signs": signs, "flag": flag, "sought": sought, "unsearched": Array(unsearched), "is_searching": is_searching, "heard": heard, "due": due, "wave_in": wave_in, "early": early, "wave": wave.duplicate(true), "reports_known": reports_known, "line_missed": line_missed, "waits": waits}


## With whole numbers, see Mission.whole().
static func from_dict(d: Dictionary) -> Alarm:
	var it := Alarm.new()
	for key: String in d:
		it.set(key, d[key])
	return it
