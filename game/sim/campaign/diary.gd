class_name Diary
extends RefCounted
## What the campaign writes down of a mission (design, section 9): a few chosen moments, and where each of yours stood at the end of each turn.
## It only reads the events that the screen gets, so it never knows more than you do. DiaryWords makes sentences of it.

const ATTACKS: Array[String] = ["shot", "suppress", "storm", "grenade", "lane_fires"]
const NEAR := 2  ## So many hexes from a house is still beside it.

## In the order in which they happened: {"what", "who"} and what belongs to it.
## "down", "lost": "hex", "where". "rescued": "by". "joined", "found" (he had been missing). "took": "find", see Finds. "job": who did it, a list. "alarm": "why", "seen", "attack", "blast", "missed", "phone" or "" when you can't know. "home": "how", "turn". "stayed": "hex", "where", who held them off for the others. "broke_off".
var notes: Array[Dictionary] = []
var ways: Dictionary = {}  ## Id of yours -> {"name", "hexes"}: where he began, and stood after each turn. Without the turns in which he stayed.
var size: Array = [0, 0]  ## Columns and rows of the level, to know later whether the hexes still mean the same.
var is_whole: bool = false  ## It was there from the first turn. Not in a mission of an older save.
var is_unseen: bool = true  ## The enemy never knew of anyone, and missed nobody, as far as you know.
var cause: Dictionary = {}  ## What may bring the alarm: {"why", "who", "turn"}.

var _before: Dictionary = {}  ## The event before this one.
var _blower: String = ""  ## Who set off the big charge. The job is done in the same action.


func begin(m: Mission) -> void:
	is_whole = true
	is_unseen = not m.is_open
	_all_stand(m)


## Every event of the mission goes through here once.
func note(m: Mission, e: Dictionary) -> void:
	var s: Squad = m.soldiers[e.id] if e.get("id", -1) >= 0 else null
	var is_ours := s != null and s.side == Squad.OURS
	match e.kind:
		"side":
			if e.side == Squad.THEIRS:
				_all_stand(m)
		"down", "out":
			if is_ours:
				_stand(m, s)
				notes.append({"what": "down" if e.kind == "down" else "lost", "who": s.name, "hex": s.hex, "where": _where(m.level, s.hex)})
		"rescued":
			notes.append({"what": "rescued", "who": m.soldiers[e.target].name, "by": s.name})
		"freed":
			_stand(m, s)
			if not m.win.get("soldiers", []).any(func(d: Dictionary) -> bool: return d.name == s.name):  # They are the job.
				notes.append({"what": "found" if s.fallen else "joined", "who": s.name})
		"took":
			notes.append({"what": "took", "who": s.name, "find": e.find})
		"home":
			_stand(m, s)
			notes.append({"what": "home", "who": s.name, "how": e.how, "turn": m.turn})
		"hold":
			_stand(m, s)
			notes.append({"what": "stayed", "who": s.name, "hex": s.hex, "where": _where(m.level, s.hex)})
		"exposed":
			is_unseen = false
			_blame(m, "seen", s.name)
		"hidden":
			if cause.get("why", "") == "seen" and cause.who == s.name:
				cause = {}
		"sign":
			is_unseen = false
		"blast":
			if e.job == 1:
				_blower = s.name
			_blame(m, "blast", "")
		"alarm":
			if e.state == Alarm.ALARM:
				_alarm(m)
		"job":
			if e.state == "done":
				_job(m)
		"end":
			if e.won == 1:
				_job(m)
			_all_stand(m)
	if e.kind in ATTACKS and is_ours:
		_blame(m, "attack", s.name)
	_before = e


## Before the others leave, when you break it off.
func break_off() -> void:
	notes.append({"what": "broke_off"})


func _all_stand(m: Mission) -> void:
	size = [m.level.cols, m.level.rows]
	for s in m.soldiers:
		if s.side == Squad.OURS and s.is_there():
			_stand(m, s)


func _stand(m: Mission, s: Squad) -> void:
	if not ways.has(s.id):
		ways[s.id] = {"name": s.name, "hexes": []}
	var hexes: Array = ways[s.id].hexes
	if hexes.is_empty() or hexes[-1] != s.hex:
		hexes.append(s.hex)


## The first reason counts, as long as it is fresh: who finds you calls the others in the turn after it. Only an attack that gave him away itself is the better reason.
func _blame(m: Mission, why: String, who: String) -> void:
	var gave_away: bool = why == "attack" and _before.get("kind", "") == "exposed" and m.soldiers[_before.id].name == who and cause.get("why", "") == "seen" and cause.who == who
	if gave_away or not _is_fresh(m):
		cause = {"why": why, "who": who, "turn": m.turn}


func _is_fresh(m: Mission) -> bool:
	return not cause.is_empty() and cause.turn >= m.turn - 1


## Only the first time.
func _alarm(m: Mission) -> void:
	is_unseen = false
	if notes.any(func(n: Dictionary) -> bool: return n.what == "alarm"):
		return
	if _before.get("kind", "") == "sign":
		notes.append({"what": "alarm", "why": "phone" if _before.phone == 1 else "missed", "who": ""})
	else:
		notes.append({"what": "alarm", "why": cause.why if _is_fresh(m) else "", "who": cause.who if _is_fresh(m) else ""})


## Who took the place, or set off the big charge.
func _job(m: Mission) -> void:
	if notes.any(func(n: Dictionary) -> bool: return n.what == "job"):
		return
	var who: Array = []
	if m.win.get("kind", "") == "blow_up":
		who = [_blower] if _blower != "" else []
	else:
		who = Array(Job.holders(m)).filter(func(id: int) -> bool: return id not in m.job.freed).map(func(id: int) -> String: return m.soldiers[id].name)
	notes.append({"what": "job", "who": who})


## In or by which house, or on what ground: "in inn", "by inn", "on crops", or "".
static func _where(level: Level, hex: int) -> String:
	if level.house[hex] >= 0:
		return "in " + level.houses[level.house[hex]]
	if level.ground[hex] in ["bridge", "ford", "water"]:
		return "on " + level.ground[hex]
	var best := -1
	for other in level.count:
		if level.house[other] >= 0 and level.distance(hex, other) <= NEAR and (best < 0 or level.distance(hex, other) < level.distance(hex, best)):
			best = other
	if best >= 0:
		return "by " + level.houses[level.house[best]]
	return "on " + level.ground[hex] if level.ground[hex] in ["crops", "bushes"] else ""


func to_dict() -> Dictionary:
	return {"notes": notes.duplicate(true), "ways": ways.keys().map(func(id: int) -> Dictionary: return {"id": id, "name": ways[id].name, "hexes": ways[id].hexes.duplicate()}),
			"size": size.duplicate(), "whole": is_whole, "unseen": is_unseen, "cause": cause.duplicate()}


## With whole numbers, see Mission.whole(). A mission of an older save has none, and is written down from here on.
static func from_dict(d: Dictionary) -> Diary:
	var it := Diary.new()
	it.notes.assign(d.get("notes", []))
	for one: Dictionary in d.get("ways", []):
		it.ways[one.id] = {"name": one.name, "hexes": one.hexes}
	it.size = d.get("size", [0, 0])
	it.is_whole = d.get("whole", false)
	it.is_unseen = d.get("unseen", true)
	it.cause = d.get("cause", {})
	return it
