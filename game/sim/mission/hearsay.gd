class_name Hearsay
extends RefCounted
## What the officer of the enemy hears of a mission, for his report after it (design, section 9): what first drew the attention of his men, whom they saw, and from how many places it was loud.
## Hooked in where a group notices, calls or is missed. No rule reads it, and nobody gets anything of it before the mission is over, see facts(). ReportWords makes the sentences.

const HARD: Array[String] = ["seen", "shot", "blast", "fight", "attack", "fall", "body", "knocked"]  ## After these he knows that somebody was there. The rest can be explained away.
const APART := 4  ## Shots from places nearer to each other than this many hexes count as one.
## What a noise is, by the event right before it. What isn't here is just a noise, and something new can be added without any harm.
const SOUNDS := {"shot": "shot", "suppress": "shot", "lane_fires": "shot", "cut_down": "shot", "storm": "fight", "grenade": "blast", "blast": "blast", "trap_fires": "blast", "stone": "stone", "bell": "bell", "smoke": "stone", "move": "steps", "climb": "steps",
		"open": "work", "work": "work", "cackle": "geese", "geese": "geese", "accident": "accident", "falls": "accident"}

var notes: Array[Dictionary] = []  ## Until the first alarm, in order: {"why", "where", "group", "told"}. Each reason once for a group.
var seen: Array = []  ## Whom they saw: [the group, his id]. The group is "" once it was told.
var loud: Array = []  ## The places that shots and blasts were heard from, not that of the job: [what it was, its hex].
var is_whole: bool = true  ## Not in a mission of an older save: that has no report.
var alarm: Dictionary = {}  ## The note that brought the first alarm.

var _last: Dictionary = {}  ## Group -> the number of its last note.
var _turned: Dictionary = {}  ## Group -> the number of the note that made it know.
var _sound: String = ""  ## What the last thing was that can be heard. Not saved: it is only for within an action.
var _own: String = ""  ## The same without the geese: they are heard first, and then what he did himself.


## Every event of the mission goes through here once, to know what is heard next.
func follow(m: Mission, e: Dictionary) -> void:
	if not SOUNDS.has(e.kind) or e.has("id") and (e.id < 0 or m.soldiers[e.id].side != Squad.OURS):
		return
	_sound = "job" if e.get("job", 0) == 1 else "knock" if e.get("knock", 0) == 1 else SOUNDS[e.kind]
	if _sound != "geese":
		_own = _sound


## The next noise is that of geese, whatever happened after they cackled.
func geese() -> void:
	_sound = "geese"


## A noise of yours: what it is to who hears it.
func sound(m: Mission, level: int, at: int) -> String:
	var it := _sound
	_sound = _own if it == "geese" else ""
	if level >= 3 and it != "job" and loud.all(func(one: Array) -> bool: return m.level.distance(one[1], at) >= APART):
		loud.append([it, at])
	return it


## A group is about to notice something. Who knows already has nothing to add.
func because(m: Mission, g: Group, why: String, hex: int = -1) -> void:
	if m.is_open or g.mark == "!" or not alarm.is_empty():
		return
	for i in notes.size():
		if notes[i].group == g.name and notes[i].why == why:
			_last[g.name] = i
			return
	_last[g.name] = notes.size()
	notes.append({"why": why, "where": Diary._where(m.level, hex) if hex >= 0 else "", "group": g.name, "told": false})


## A group knows that you are there, and perhaps whom.
func knows(g: Group, s: Squad, by_itself: bool) -> void:
	if g.mark != "!" and by_itself and _last.has(g.name) and not _turned.has(g.name):
		_turned[g.name] = _last[g.name]
	if s == null or not s.exposed:
		return
	var by := g.name if alarm.is_empty() else ""
	if seen.all(func(one: Array) -> bool: return one != [by, s.id] and one != ["", s.id]):
		seen.append([by, s.id])


## A group calls or reports, so what it noticed is known.
func tell(g: Group) -> void:
	for one in notes:
		one.told = one.told or one.group == g.name
	for one: Array in seen:
		one[0] = "" if one[0] == g.name else one[0]


## A sign that something is wrong: "missed", "body" or "phone".
func sign(m: Mission, why: String, hex: int) -> void:
	if alarm.is_empty():
		notes.append({"why": why, "where": Diary._where(m.level, hex) if why == "body" else "", "group": "", "told": true})


## The first alarm: by who calls, or by the signs.
func raise(callers: Array[Group]) -> void:
	if not alarm.is_empty():
		return
	var first := notes.size()
	for g in callers:
		first = mini(first, _turned.get(g.name, _last.get(g.name, first)))
	if callers.is_empty():
		first = notes.find_custom(func(one: Dictionary) -> bool: return one.group == "")
	alarm = notes[first].duplicate() if first >= 0 and first < notes.size() else {"why": "", "where": ""}


## What the officer knows when it is over, fit for JSON. Empty before that, where everyone knew everyone, and when it wasn't there from the first turn.
## "why" and "where" are what they first noticed, "" when nothing. "sure": somebody was there. "seen" and "loud" are how many people and places, "men" how many he lost, "found" whether one of them was found, "alone" 1 when nobody of his is left there,
## "done" the job was done to him, "tried" it was, and still came to nothing. "fell" is how many of yours didn't get away.
func facts(m: Mission) -> Dictionary:
	if m.over == "" or m.is_open or not is_whole:
		return {}
	var alive := func(name: String) -> bool: return name == "" or m._is_alive(m.groups[name])
	var known := notes.filter(func(one: Dictionary) -> bool: return one.told or alive.call(one.group))
	var hard := known.filter(func(one: Dictionary) -> bool: return one.why in HARD)
	var soft := known.filter(func(one: Dictionary) -> bool: return one.why not in ["job", "missed"])
	var men := m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS and s.is_out()).size()
	var is_alone := men > 0 and m._enemies().is_empty()
	var by_us: bool = not alarm.is_empty() and alarm.why != "job"
	var first: Dictionary = alarm if by_us else hard[0] if not hard.is_empty() else {"why": "silence", "where": ""} if is_alone else {"why": loud[0][0], "where": Diary._where(m.level, loud[0][1])} if not loud.is_empty() else soft[0] if not soft.is_empty() else alarm
	var who := {}
	for one: Array in seen:
		if alive.call(one[0]):
			who[one[1]] = true
	return {"why": first.get("why", "none"), "where": first.get("where", ""), "sure": by_us or not hard.is_empty() or is_alone or not who.is_empty() or not loud.is_empty(), "alarm": not alarm.is_empty(), "seen": who.size(), "loud": loud.size(),
			"men": men, "found": known.any(func(one: Dictionary) -> bool: return one.why in ["body", "fall"]), "alone": is_alone, "done": m.job.state == "done" or m.over == "won",
			"tried": m.job.state == "failed" and not m.job.freed.is_empty(), "fell": m.fates().filter(func(one: Dictionary) -> bool: return one.fate == "lost").size()}


func to_dict() -> Dictionary:
	return {"whole": is_whole, "notes": notes.duplicate(true), "seen": seen.duplicate(true), "loud": loud.duplicate(true), "alarm": alarm.duplicate(), "last": _last.duplicate(), "turned": _turned.duplicate()}


## With whole numbers, see Mission.whole(). A mission of an older save has none.
static func from_dict(d: Dictionary) -> Hearsay:
	var it := Hearsay.new()
	it.is_whole = d.get("whole", false)
	it.notes.assign(d.get("notes", []))
	it.seen = d.get("seen", [])
	it.loud = d.get("loud", [])
	it.alarm = d.get("alarm", {})
	it._last = d.get("last", {})
	it._turned = d.get("turned", {})
	return it
