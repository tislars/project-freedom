class_name Sneaker
extends Route
## A commander that looks for a quiet way: past everybody, or over a man who would be missed too late. What it did is a route, written down in `lines`.
## In a try it decides with what your side knows then: who is in view, their ghosts, the orders of who was observed, and what it saw before.
## It uses more than a first game in one way: a later try remembers what your side saw in the ones before (`seen`), like someone who starts the same mission again. It never looks at who was not seen, or at the numbers of chance.
## It plans for one after the other, throws no stones and opens no wire. So where it finds nothing, there can still be a way.

const AHEAD := 11  ## How many turns it looks ahead.
const TURNS := 18  ## A quiet way that takes longer is none.
const STAYS := 2  ## The third of the lists of red(), after sneaking and walking.
const FAR := 9  ## Out of there, once they know.

static var _reds := {}  ## Level, hex and facing -> three sets of hexes: where someone is noticed or seen who sneaks, who walks, and who is still.
static var _ways := {}  ## Level, from and to -> the way of a patrol in one turn.

var lines: PackedStringArray = []
var seen: Dictionary = {}  ## What your side saw, also in the tries before: id -> {"turns": turn -> pose, "round": [pose for each turn]}. A pose is a hex and a facing.
var follows: bool = true  ## Whether the others come along, or wait where they start.
var walks: bool = true  ## Whether they walk where nobody hears it, or only sneak.
var scouts: bool = false  ## Whether who does the job stays behind the scout, to find out who is there.
var is_bold: bool = false  ## Whether it takes a man sooner than it goes round him.
var why: String = ""  ## Why it gave up.
var strikes: int = 0  ## How many it took.
var _bodies: Dictionary = {}  ## Whom it took: id -> the turn in which that comes out.
var _no: Dictionary = {}  ## Hexes that turned out wrong in this turn.
var _poses: Dictionary = {}  ## What it expects: id -> for each turn from now the poses in the enemy's turn, the first is where he stands during yours.
var _danger: Dictionary = {}
var _ready_turn: int = 0
var _stood: Array = []
var _stuck: int = 0


## Tries a mission again and again, from each start in turn. `data_of` gives the filled mission for a start. Returns the best try that was quiet, or the last one.
static func find(data_of: Callable, starts: Array, number: int, tries: int, told: Array = [], stories: bool = false) -> Sneaker:
	var memory := {}
	var last: Sneaker = null
	var best: Sneaker = null
	for i in tries:
		for start: String in starts:
			var it := Sneaker.new()
			it.m = Mission.from_data(data_of.call(start), number)
			it.seen = memory
			it.follows = i % 2 == 0
			it.walks = i % 4 < 2
			it.scouts = i < 2
			it.is_bold = i % 3 == 2
			it.lines.append("start " + start)
			var began := Time.get_ticks_msec()
			it.play_on()
			told.append("%s %d%s%s%s: %s, %s, %d taken, %d ms" % [start, i, " all" if it.follows else "", " walk" if it.walks else "", " scout" if it.scouts else "", it.m.over, it.why, it.strikes, Time.get_ticks_msec() - began])
			if stories:
				told.append("\n".join(it.lines) + "\n" + "\n".join(it.story))
			last = it
			if it.is_quiet() and (best == null or it.price() < best.price()):
				best = it
		if best != null and (best.price() < 10 or i >= tries / 2):
			break
	return best if best != null else last


## What a quiet way is worth, less is better: its turns, and much for turns in a row without anything to do.
func price() -> int:
	return m.turn + (10 if longest_idle() > 1 or (1 in idle and 2 in idle) else 0)


func is_quiet() -> bool:
	return won() and losses() == 0 and downs == 0 and why == ""


func play_on() -> void:
	_note([])
	_head()
	lines.append("turn 1")
	while m.over == "" and why == "":
		_play_turn()
		if m.over != "":
			break
		_end_turn()
		if m.over == "":
			lines.append("turn %d" % m.turn)
			_check()
	if won():
		lines.append_array(["turn %d" % (m.turn + 1), "expect won", "expect losses 0"])


## Quiet is over when one of them knows, before the job is done.
func _check() -> void:
	_learn_where()
	_remember()
	var still := _mine().map(func(s: Squad) -> int: return s.hex)
	_stuck = _stuck + 1 if still == _stood else 0
	_stood = still
	if _stuck >= 4:
		why = "nobody knows what to do"
	elif m.turn > TURNS:
		why = "it takes too long"
	elif m.job.state == "" and (marks.size() > 0 or (m.alarm and m.alarm.is_on())):
		why = "they know, turn %d: %s" % [_turn, ", ".join(marks.map(func(d: Dictionary) -> String: return _who(d.id)))]
	elif downs > 0:
		why = "somebody went down"


func _play_turn() -> void:
	_no = {}
	_forget()
	_remember()
	for s in _mine():  # A second blow for who is out cold.
		for other in m.foes(s):
			if other.is_cold() and not s.acted and _strike(s, other):
				break
	if m.job.state == "done" or (m.win.kind == "blow_up" and not m.job.needs_work(m)):
		_get_away()
	else:
		_go_for_it()
	for s in _mine():
		_stay_out_of_it(s)
		_watch_someone(s)


# The way there.


func _go_for_it() -> void:
	var worker := _worker()
	if worker == null:
		why = "nobody can do it"
		return
	var goals := _goals()
	var gone := {}  # Whom it means to take, and in how many turns.
	var hunter: Squad = null
	for again in 3:
		var plan := _best_strike(worker, goals)
		if plan.is_empty():
			break
		hunter = m.soldiers[plan.by]
		gone = {plan.id: plan.turn}
		var before := hunter.hex
		if _step(hunter, plan.path) and plan.turn == 0:
			gone = {}
			if _strike(hunter, m.soldiers[plan.id]):
				continue  # Maybe somebody else can take another.
		if hunter.moved or hunter.hex == before:
			break
	var eyes := _mine().filter(func(s: Squad) -> bool: return s.can("observe") and s != worker)
	if scouts and not eyes.is_empty() and eyes[0] != hunter:
		_follow(eyes[0], worker, goals, gone)
	for again in 4:
		var plan := _plan(worker, goals, gone)
		if scouts and not eyes.is_empty() and not plan.path.is_empty() and _steps_to(goals)[plan.path[0]] < _steps_to(goals)[eyes[0].hex] + 4:
			break
		if worker.moved or not _step(worker, plan.path):
			break
		if goals[worker.hex] == 1:
			break
	if goals[worker.hex] == 1:
		_work(worker)
	if m.turn - 1 in idle and _acts == 0 and m.over == "":
		for s in _mine():
			if s != worker and s != hunter:
				_go_and_look(s)
	for s in _mine():
		if m.over == "" and s != worker and s != hunter and not s.moved and (follows or s.can("observe")):
			_follow(s, worker, goals, gone)


func _work(s: Squad) -> void:
	if m.win.kind == "blow_up" and not s.acted and _is_calm(s):
		_order(s, "work")
	elif m.win.kind == "break_out" and not s.acted:
		_order(s, "leave")


## Who does the job: an engineer for a charge, otherwise the scout.
func _worker() -> Squad:
	var all := _mine()
	for wish: String in ["charge", "observe"] if m.win.kind == "blow_up" else ["observe"]:
		for s in all:
			if s.can(wish):
				return s
	return all[0] if not all.is_empty() else null


func _goals() -> PackedByteArray:
	var goals := _nobody()
	var hexes: PackedInt32Array = m.objective().hexes
	for hex in hexes:
		if m.win.kind == "blow_up":
			for r in range(-1, 2):
				for c in range(-1, 2):
					var near := m.level.at(m.level.column(hex) + c, m.level.row(hex) + r)
					if near >= 0 and m.level.can_stand(near) and near not in hexes and m.level.can_touch(near, hex):
						goals[near] = 1
		elif m.level.can_stand(hex):
			goals[hex] = 1
	return goals


## Whom to take so that the job can be done, or done sooner: {"by", "id", "turn", "path"}. Empty when it is best to touch nobody.
func _best_strike(worker: Squad, goals: PackedByteArray) -> Dictionary:
	var best := {}
	var least := _worth(_plan(worker, goals, {}), {}) - (0.5 if strikes > 0 else 0.0)
	var all: Array[Dictionary] = []
	for s in _mine():
		if s != worker and not s.moved and not s.acted and (s.can("takedown") or s.can("knock_out")):
			all.append_array(_strikes_of(s))
	var tried := {}
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
	for one in all:
		if tried.get(one.id, 0) >= 4 or one.cost - 4.0 >= least:
			continue
		tried[one.id] = tried.get(one.id, 0) + 1
		var worth: float = _worth(_plan(worker, goals, {one.id: one.turn}), one) + one.cost - (4.0 if is_bold else 0.0)
		if worth < least:
			least = worth
			best = one
	return best if not best.is_empty() or least < 30 else _clear_the_view(worker, goals, all)


## When someone is in the way whom others would see fall: one of those others first.
func _clear_the_view(worker: Squad, goals: PackedByteArray, all: Array[Dictionary]) -> Dictionary:
	for id: int in _poses:
		if not _plan(worker, goals, {id: 0}).found:
			continue
		for one in all:
			for k in range(one.turn, AHEAD):
				if one.id != id and _sees(_poses[one.id][k][0], _poses[id][k][0].x):
					return one
	return {}


## How good a plan for the job is, less is better: the turns, or how far off it stays. Two men missed before it is done are the alarm.
func _worth(plan: Dictionary, strike: Dictionary) -> float:
	var ends: int = m.turn + plan.turn + 1
	var signs := m.alarm.signs if m.alarm else 0
	for id: int in _bodies:
		signs += 1 if _bodies[id] >= m.turn and _bodies[id] <= ends else 0
	if not strike.is_empty() and _comes_out(strike) <= ends:
		signs += 1
	return (plan.turn if plan.found else 30.0 + plan.near) + (25.0 if m.alarm and signs >= int(Alarm.numbers.signs) else 0.0)


## The turn in which they learn that he is gone: at a report, or a turn after someone who walks by finds him.
func _comes_out(strike: Dictionary) -> int:
	var comes: int = m.turn + strike.turn
	while Alarm.report_in(comes) != 0:
		comes += 1
	for id: int in _poses:
		if id == strike.id:
			continue
		for k in range(strike.turn, AHEAD):
			if m.turn + k + 1 >= comes:
				break
			for pose: Vector2i in _poses[id][k]:
				if _sees_body(pose, strike.at):
					comes = m.turn + k + 1
					break
	return comes


func _sees_body(pose: Vector2i, hex: int) -> bool:
	return pose.x != hex and m.level.distance(pose.x, hex) <= Senses.sight(m, hex) and m.level.in_front(pose.x, pose.y, hex) and m.sees(pose.x, hex, true)


func _strike(s: Squad, other: Squad) -> bool:
	for action: String in ["takedown", "knock_out"]:
		if s.can(action) and not other.is_out():
			var shown := m.preview(s.id, action, other.id)
			if shown.problem == "" and shown.seen_by.is_empty() and _order(s, "%s #%d" % [action, other.id]):
				if not _bodies.has(other.id):
					strikes += 1
				_bodies[other.id] = _comes_out({"id": other.id, "turn": 0, "at": other.hex})
				return true
	return false


## The others stay a little behind who does the job, and the scout goes ahead of him. Nobody goes where he would be seen.
func _follow(s: Squad, worker: Squad, goals: PackedByteArray, gone: Dictionary) -> void:
	var plan := _plan(worker, goals, gone)
	var ahead: int = plan.path[mini(plan.path.size() - 1, 2 if s.can("observe") else 0)] if not plan.path.is_empty() else worker.hex
	var near := _nobody()
	for hex in m.level.count:
		var far := m.level.distance(hex, ahead)
		if m.level.can_stand(hex) and far <= (3 if s.can("observe") else 6) and (far > 1 or s.can("observe")) and goals[hex] == 0 and m.level.has_cover(hex):
			near[hex] = 1
	if near[s.hex] == 0:
		var way := _plan(s, near, gone)
		if way.found:
			_step(s, way.path)


## After a turn without anything to do: to the nearest hex from which he can observe someone whose orders you don't know yet.
func _go_and_look(s: Squad) -> void:
	if s.moved or s.acted or not s.can("observe") or s.is_out():
		return
	for again in 3:
		var from := _turn_of(s, PackedInt32Array([s.hex]), 0, {}, _nobody()).keys()
		from.sort_custom(func(a: int, b: int) -> bool: return m.level.distance(a, s.hex) < m.level.distance(b, s.hex) or (m.level.distance(a, s.hex) == m.level.distance(b, s.hex) and a < b))
		var to := -1
		for hex: int in from:
			if m.targets(s.id, hex, "observe").any(func(t: Dictionary) -> bool: return t.problem == ""):
				to = hex
				break
		if to < 0 or to == s.hex or _step(s, PackedInt32Array([to])) or s.moved:
			break
	_watch_someone(s)


## Who has nothing to do goes where nobody will look in the next turns, if that isn't here.
func _stay_out_of_it(s: Squad) -> void:
	for again in 3:
		if m.over != "" or s.moved or s.acted or s.is_out():
			return
		var backs := []
		var now := PackedInt32Array([s.hex])
		for k in 4:
			var back := _turn_of(s, now, k, {}, _nobody())
			if back.is_empty():
				break
			backs.append(back)
			now = PackedInt32Array(back.keys())
		if backs.is_empty():
			return
		var best := now[0]
		for hex in now:
			if m.level.distance(hex, s.hex) < m.level.distance(best, s.hex):
				best = hex
		if not _step(s, _trace(backs, backs.size() - 1, best)):
			if _no.is_empty():
				return


func _watch_someone(s: Squad) -> void:
	if s.acted or not s.can("observe") or m.over != "" or s.is_out():
		return
	var list := m.targets(s.id, -1, "observe").filter(func(t: Dictionary) -> bool: return t.problem == "")
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return m.level.distance(s.hex, m.soldiers[a.id].hex) < m.level.distance(s.hex, m.soldiers[b.id].hex))
	if not list.is_empty():
		_order(s, "observe #%d" % list[0].id)
		_remember()


# Out of there.


## The charge lies there: first everybody goes where they won't come soon, then it goes off. After that they slip away.
func _get_away() -> void:
	if _ready_turn == 0:
		_ready_turn = m.turn
	var is_done := m.job.state == "done"
	_dangers(0, {})  # So that it knows what to expect.
	var alarmed := not is_done or (m.alarm and m.alarm.is_on())
	var goals := _nobody()
	var coming := _where_they_go() if alarmed else []
	for hex in m.level.count:
		if m.level.can_stand(hex) and coming.all(func(at: int) -> bool: return m.level.distance(at, hex) >= FAR):
			goals[hex] = 1
	var all := true
	for s in _mine():
		for again in 3:
			var plan := _plan(s, goals, {}, 6)
			if s.moved or goals[s.hex] == 1 and _is_calm(s) or not _step(s, plan.path):
				break
		all = all and goals[s.hex] == 1 and m.is_hidden(s.id)
	if not is_done and (all or m.turn - _ready_turn >= 3):
		for s in _mine():
			for charge in m.charges:
				var shown := m.preview(s.id, "set_off", charge.hex)
				if charge.job == 1 and shown.problem == "" and not shown.hits.any(func(hit: Dictionary) -> bool: return m.soldiers[hit.id].side == Squad.OURS):
					if marks.is_empty():
						lines.append("  expect marks 0")
					_order(s, "set_off")
					return


## Where those your side knows of can be a turn after the bang, as far as it knows: at their alarm post or on the way there, the reserve on its way to the job.
func _where_they_go() -> Array:
	var list := []
	var job: int = m.objective().hexes[0]
	for id: int in _poses:
		var s := m.soldiers[id]
		var from: int = _poses[id][0][0].x
		list.append(from)
		var orders := m.orders(id)
		var to: int = job if s.group.role == "reserve" else orders.get("alarm_post", -1)
		if to >= 0 and to != from:
			var way := Reach.find(m.level, from, m.level.count, 0, _nobody()).path(to if m.level.can_stand(to) else _beside(to))
			if not way.is_empty():
				list.append(way[mini(way.size() - 1, s.type.speed)])
	return list


func _beside(hex: int) -> int:
	for to in m.level.next.slice(hex * 6, hex * 6 + 6):
		if to >= 0 and m.level.can_stand(to):
			return to
	return hex


# Doing it.


func _mine() -> Array[Squad]:
	return m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out())


## Gives an order and writes it down.
func _order(s: Squad, words: String) -> bool:
	var problem := _do(s, words.split(" "))
	if problem == "":
		lines.append("  %s %s" % [s.name, words])
		_forget()
	return problem == ""


## The first turn of a plan. Not when the screen would warn. True when he went somewhere.
func _step(s: Squad, path: PackedInt32Array) -> bool:
	if path.is_empty() or path[0] == s.hex or s.moved or s.acted or m.over != "":
		return false
	var to := path[0]
	var shown := m.preview(s.id, "move", to)
	var risks := m.risks(s.id, shown) if shown.problem == "" else {}
	if shown.problem != "" or shown.hidden == 0 or not shown.eyes.is_empty() or not shown.hears.is_empty() or not risks.later.is_empty() or not _is_clear(shown.path, shown.pace) or (shown.pace == "walk" and _is_heard(to, 0, {})):
		_no[to] = true
		return false
	var before := lines.size()
	var from := s.hex
	if not _order(s, "careful %d,%d" % [m.level.column(to), m.level.row(to)]):
		_no[to] = true
		return false
	if s.hex == to:
		lines[before] = lines[before].replace("careful", "move")
	_remember()
	return s.hex != from


## Also not past who it only remembers.
func _is_clear(path: PackedInt32Array, pace: String) -> bool:
	var danger := _dangers(0, {})
	return Array(path.slice(1)).all(func(hex: int) -> bool: return danger[1 if pace == "walk" else 0][hex] == 0)


## Whether he can stay here for a turn.
func _is_calm(s: Squad) -> bool:
	var how := STAYS if s.is_still() else (1 if s.pace == "walk" else 0)
	return m.is_hidden(s.id) and m.risks(s.id).later.is_empty() and _dangers(0, {})[2 + how][s.hex] == 0


# What it knows of them.


## Where one of yours was when somebody noticed him: the next time not there in that turn.
func _learn_where() -> void:
	for s in m.soldiers:
		if s.side == Squad.THEIRS and s.group.mark != "" and s.spotted:
			if not seen.has("not"):
				seen["not"] = {}
			for turn in [m.turn - 1, m.turn]:
				if not seen["not"].has(turn):
					seen["not"][turn] = {}
				seen["not"][turn][s.group.place] = true


func _forget() -> void:
	_poses = {}
	_danger = {}


## Takes in who is in view now, and the orders of who was observed. Where he is only counts while he does what he always does.
func _remember() -> void:
	for s in m.known(Squad.OURS):
		if s.side != Squad.THEIRS or s.is_cold():
			continue
		if not seen.has(s.id):
			seen[s.id] = {"turns": {}, "round": []}
		var it: Dictionary = seen[s.id]
		if s.group.mark == "" and s.errand == "" or it.turns.is_empty():
			it.turns[m.turn] = Vector2i(s.hex, s.facing)
		var orders := m.orders(s.id)
		if not orders.is_empty():
			it.round = orders.route.map(func(stop: Dictionary) -> Vector2i: return Vector2i(stop.hex, stop.facing))
			if not orders.looks.is_empty():
				it.round = Array(orders.looks).map(func(facing: int) -> Vector2i: return Vector2i(orders.route[0].hex, facing))
	_forget()


func _expect_them() -> void:
	var ghosts := {}
	for ghost in m.ghosts():
		ghosts[ghost.id] = ghost
	var old := {}
	for one in m.remembered():
		old[one.id] = Vector2i(one.hex, one.facing)
	for s in m.soldiers:
		if s.side != Squad.THEIRS or _bodies.has(s.id) or not (ghosts.has(s.id) or seen.has(s.id) or old.has(s.id)):
			continue
		var round_: Array = seen.get(s.id, {}).get("round", [])
		var turns: Dictionary = seen.get(s.id, {}).get("turns", {})
		var list := []
		var pose: Vector2i
		if ghosts.has(s.id):
			var ghost: Dictionary = ghosts[s.id]
			var first: Array[Vector2i] = [Vector2i(s.hex, s.facing)]
			for i in range(1, ghost.path.size()):
				first.append(Vector2i(ghost.path[i], m.level.direction(ghost.path[i - 1], ghost.path[i])))
			for d in 6 if ghost.about == 1 else 0:
				first.append(Vector2i(ghost.hex, d))
			pose = Vector2i(ghost.hex, ghost.facing)
			first.append(pose)
			list.append(first)
		else:
			pose = round_[(m.turn - 1) % round_.size()] if not round_.is_empty() else turns.get(m.turn, old.get(s.id, turns.values()[0] if not turns.is_empty() else Vector2i()))
			if pose.y < 0:
				pose.y = _arriving(round_, (m.turn - 1) % round_.size())
		# He is in view and was observed, so his ghost says which stop is next.
		var is_usual := not round_.is_empty() and s.group.mark == "" and (s.errand == "" or not ghosts.has(s.id))
		var at: int = s.step if ghosts.has(s.id) else m.turn - 1
		while list.size() < AHEAD:
			var k := list.size()
			var poses: Array[Vector2i] = [pose]
			if is_usual:
				var next: Vector2i = round_[(at + k + 1) % round_.size()]
				poses.append_array(_between(pose, next, s.type.speed))
			elif turns.has(m.turn + k + 1) and s.group.mark == "":
				poses.append(turns[m.turn + k + 1])
			list.append(poses)
			pose = poses[-1]
		_poses[s.id] = list


## Which way he looks when he comes to a stop without a direction.
func _arriving(round_: Array, i: int) -> int:
	var before: Vector2i = round_[posmod(i - 1, round_.size())]
	return _between(Vector2i(before.x, 0), Vector2i(round_[i].x, -1), 99)[-1].y


func _between(from: Vector2i, to: Vector2i, speed: int) -> Array[Vector2i]:
	var poses: Array[Vector2i] = []
	if from.x != to.x:
		var key := [m.level_id, from.x, to.x]
		if not _ways.has(key):
			_ways[key] = Reach.find(m.level, from.x, m.level.count, 0, _nobody()).path(to.x).slice(0, speed + 1)
		var way: PackedInt32Array = _ways[key]
		for i in range(1, way.size()):
			poses.append(Vector2i(way[i], m.level.direction(way[i - 1], way[i])))
	var facing := to.y if to.y >= 0 else (poses[-1].y if not poses.is_empty() else from.y)
	poses.append(Vector2i(poses[-1].x if not poses.is_empty() else from.x, facing))
	return poses


## Where someone in a pose notices who sneaks, who walks, and who is still.
func _red_of(pose: Vector2i) -> Array:
	var key := [m.level_id, m.changes.size(), pose]
	if not _reds.has(key):
		var watcher := Squad.new()
		watcher.group = Group.new()
		watcher.type = SquadType.all.enemy_rifleman
		watcher.side = Squad.THEIRS
		watcher.strength = 1
		var lists := [{}, {}, {}]
		var far := int(Senses.numbers.light)
		for r in range(m.level.row(pose.x) - far, m.level.row(pose.x) + far + 1):
			for c in range(m.level.column(pose.x) - far, m.level.column(pose.x) + far + 1):
				var hex := m.level.at(c, r)
				if hex < 0 or not m.level.can_stand(hex):
					continue
				for how in 3:
					if Senses.perceives(m, watcher, hex, how == STAYS, how != 1, pose.y, pose.x) != Senses.NOTHING:
						lists[how][hex] = true
		_reds[key] = lists
	return _reds[key]


## Five maps for a turn from now, above 0 where it is wrong: to go through sneaking or walking, and to end up after sneaking, walking or staying. `gone` are not there any more from that turn.
func _dangers(k: int, gone: Dictionary) -> Array:
	if _poses.is_empty():
		_expect_them()
	var away := gone.keys().filter(func(id: int) -> bool: return gone[id] <= k and _poses.has(id))
	var key := [k, away, away.map(func(id: int) -> int: return gone[id])]
	if _danger.has(key):
		return _danger[key]
	var maps: Array
	if away.is_empty():
		maps = [_nobody(), _nobody(), _nobody(), _nobody(), _nobody()]
		for id: int in _poses:
			_add(maps, _hexes_of(id, k), 1)
		for id: int in _bodies:
			_expect_visitors(maps, id, _bodies[id], k)
		for place: int in seen.get("not", {}).get(m.turn + k, {}):
			var near := Array(_reach_two(place))
			_add(maps, [near, near, near, near, near], 1)
	else:
		maps = _dangers(k, {}).map(func(map: PackedByteArray) -> PackedByteArray: return map.duplicate())
		for id: int in away:
			_add(maps, _hexes_of(id, k), -1)
			_expect_visitors(maps, id, _comes_out({"id": id, "turn": gone[id], "at": _poses[id][gone[id]][0].x}), k)
	_danger[key] = maps
	return maps


## Once he is missed the reserve comes to look where he last reported, everybody knows that. So nobody is near there in the turns after it.
func _expect_visitors(maps: Array, id: int, comes: int, k: int) -> void:
	if m.turn + k < comes or m.turn + k > comes + 4 or m.alarm == null:
		return
	var report := comes - 1
	while report > 0 and Alarm.report_in(report) != 0:
		report -= 1
	var it: Dictionary = seen.get(id, {"turns": {}, "round": []})
	var place := m.soldiers[id].last_hex
	if not it.round.is_empty():
		place = it.round[maxi(report - 1, 0) % it.round.size()].x
	elif it.turns.has(maxi(report, 1)):
		place = it.turns[maxi(report, 1)].x
	var near := []
	for hex in m.level.count:
		if m.level.distance(hex, place) <= 6 and m.level.clear(hex, place):
			near.append(hex)
	_add(maps, [near, near, near, near, near], 1)


func _add(maps: Array, lists: Array, by: int) -> void:
	for i in 5:
		var map: PackedByteArray = maps[i]
		maps[i] = null  # So that it isn't copied.
		for hex: int in lists[i]:
			map[hex] += by
		maps[i] = map


## What one of them adds to those maps, each hex once.
func _hexes_of(id: int, k: int) -> Array:
	var key := ["of", id, k]
	if not _danger.has(key):
		var poses: Array = _poses[id][k]
		var sets: Array = [{}, {}, {}, {}, {}]
		for i in poses.size():
			var red := _red_of(poses[i])
			for how in 3:
				sets[2 + how].merge(red[how])
				if i == 0 and how < 2:
					sets[how].merge(red[how])
			for set_: Dictionary in sets if i == 0 else sets.slice(2):
				set_[poses[i].x] = true
		_danger[key] = sets.map(func(one: Dictionary) -> PackedInt32Array: return PackedInt32Array(one.keys()))
	return _danger[key]


func _reach_two(hex: int) -> PackedInt32Array:
	var list := PackedInt32Array()
	for r in range(-1, 2):
		for c in range(-1, 2):
			var near := m.level.at(m.level.column(hex) + c, m.level.row(hex) + r)
			if near >= 0 and m.level.distance(near, hex) <= 1:
				list.append(near)
	return list


func _nobody() -> PackedByteArray:
	var list := PackedByteArray()
	list.resize(m.level.count)
	return list


# Planning for one.


## The quickest way to one of the goals on which nobody notices him, as far as it can know: {"found", "turn", "path", "near"}. `path` is where he ends each turn, `near` how far he still is when there is none.
func _plan(s: Squad, goals: PackedByteArray, gone: Dictionary, most: int = AHEAD) -> Dictionary:
	var result := {"found": false, "turn": most, "path": PackedInt32Array(), "near": 99}
	var from_goal := _steps_to(goals)
	var backs := []
	var now := PackedInt32Array([s.hex])
	var best := [-1, -1]
	for k in most:
		var back := _turn_of(s, now, k, gone, goals)
		backs.append(back)
		now = PackedInt32Array(back.keys())
		for hex in now:
			if goals[hex] == 1:
				result.found = true
				result.turn = k
				result.near = 0
				result.path = _trace(backs, k, hex)
				return result
			if from_goal[hex] >= 0 and from_goal[hex] < result.near:
				result.near = from_goal[hex]
				best = [k, hex]
		if now.is_empty():
			break
	if best[0] >= 0:
		result.path = _trace(backs, best[0], best[1])
	return result


func _trace(backs: Array, k: int, hex: int) -> PackedInt32Array:
	var path := PackedInt32Array()
	while k >= 0:
		path.append(hex)
		hex = backs[k][hex]
		k -= 1
	path.reverse()
	return path


## Where he can be after a turn, from any of these hexes: hex -> where he came from.
func _turn_of(s: Squad, now: PackedInt32Array, k: int, gone: Dictionary, goals: PackedByteArray) -> Dictionary:
	var danger := _dangers(k, gone)
	var back := {}
	for hex in now:
		if danger[2 + STAYS][hex] == 0:
			back[hex] = hex
	if k == 0 and (s.moved or s.acted):
		return back
	for how in 2 if walks else 1:
		var most := s.type.speed if how == 1 else s.type.sneak()
		if k == 0:  # He may have gone a part of the way.
			most = -1 if how == 0 and s.pace == "walk" else most - s.steps
		var from := _spread(s, now, k, danger[how], most)
		for hex: int in from:
			if back.has(hex) or danger[2 + how][hex] > 0 or (k == 0 and _no.has(hex)) or (how == 1 and _is_heard(hex, k, gone)):
				continue
			back[hex] = from[hex]
	return back


## Walks out from all of them at once: hex -> which one it came from.
func _spread(s: Squad, now: PackedInt32Array, k: int, wrong: PackedByteArray, most: int) -> Dictionary:
	var from := {}
	var taken := {}
	if k == 0:
		for other in m.soldiers:
			if other != s and other.is_there() and other.side == Squad.OURS:
				taken[other.hex] = true
	for id: int in _bodies:
		if not m.soldiers[id].is_out():
			taken[m.soldiers[id].hex] = true
	for hex in now:
		from[hex] = hex
	var edge := now
	for step in maxi(most, 0):
		var next := PackedInt32Array()
		for hex in edge:
			for d in 6:
				var to := m.level.next[hex * 6 + d]
				if to >= 0 and wrong[to] == 0 and not from.has(to) and not taken.has(to):
					from[to] = from[hex]
					next.append(to)
		edge = next
	return from


func _is_heard(hex: int, k: int, gone: Dictionary) -> bool:
	for id: int in _poses:
		if not (gone.has(id) and gone[id] <= k) and m.level.distance(_poses[id][k][0].x, hex) <= Senses.carries(1):
			return true
	return false


## Whom he can take, and when: {"by", "id", "turn", "path", "at"}, at most four moments for each.
func _strikes_of(s: Squad) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var count := {}
	var now := PackedInt32Array([s.hex])
	var backs := []
	_dangers(0, {})
	for k in AHEAD - 3:
		var danger := _dangers(k, {})
		var from := _spread(s, now, k, danger[0], s.type.sneak())
		for id: int in _poses:
			if count.get(id, 0) >= 4 or m.soldiers[id].type.is_tank or m.soldiers[id].group.mark == "!":
				continue
			var at: int = _poses[id][k][0].x
			for hex in m.level.next.slice(at * 6, at * 6 + 6):
				if hex < 0 or not from.has(hex) or not m.level.is_next(hex, at) or (k == 0 and _no.has(hex)):
					continue
				if _dangers(k, {id: k})[2][hex] > 0 or _is_missed(id, at, k):
					continue
				count[id] = count.get(id, 0) + 1
				var path := _trace(backs, k - 1, from[hex]) if k > 0 else PackedInt32Array()
				path.append(hex)
				list.append({"by": s.id, "id": id, "turn": k, "path": path, "at": at, "cost": 2.0 - 0.1 * k + (0.0 if s.can("takedown") else 1.0)})
				break
		var back := _turn_of(s, now, k, {}, _nobody())
		backs.append(back)
		now = PackedInt32Array(back.keys())
		if now.is_empty():
			break
	return list


## Whether a friend of his sees him fall.
func _is_missed(id: int, at: int, k: int) -> bool:
	for other: int in _poses:
		if other != id and _sees(_poses[other][k][0], at):
			return true
	return false


func _sees(pose: Vector2i, at: int) -> bool:
	return pose.x != at and m.level.distance(pose.x, at) <= Senses.sight(m, at) and m.level.in_front(pose.x, pose.y, at) and m.sees(pose.x, at, false)


## How many steps each hex is from the nearest goal, -1 when there is no way.
func _steps_to(goals: PackedByteArray) -> PackedInt32Array:
	var key := ["steps", goals]
	if not _danger.has(key):
		var steps := PackedInt32Array()
		steps.resize(m.level.count)
		steps.fill(-1)
		var edge := PackedInt32Array()
		for hex in goals.size():
			if goals[hex] == 1:
				steps[hex] = 0
				edge.append(hex)
		var i := 0
		while i < edge.size():
			var hex := edge[i]
			i += 1
			for to in m.level.next.slice(hex * 6, hex * 6 + 6):
				if to >= 0 and steps[to] < 0:
					steps[to] = steps[hex] + 1
					edge.append(to)
		_danger[key] = steps
	return _danger[key]
