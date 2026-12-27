class_name Tally
extends Route
## A route that also counts who shot at whom and what it did, for balance.gd. The rules, the commander and the story are those of a Route.

const CAMP := 12  ## How many turns who camps stays where he is.
const TURNS := 30  ## After this turn a game that isn't over counts as not won.

## What each kind of attack did: "side|type|how|chance" -> [times, hits, damage, who fell]. `how` is "shot", "watch", "grenade", "blast", "storm", "takedown", "suppress" or "lane_fires". Only shots have a chance, 0 for the rest.
var deeds: Dictionary = {}
var felled: Dictionary = {}  ## "who>whom" by type -> how often one of either side fell to the other, a friend down too.
var from_where: Dictionary = {}  ## "side|why|near" -> how many shots: the chance or "hidden", and "far" when it was from further than anyone sees in daylight.
var pins: Dictionary = {OURS: 0, THEIRS: 0}  ## How often each side was pinned.
var written: String = ""  ## How it stood when the route had been played as written.
var done: int = 0  ## The turn in which the job was done when they still have to get out, 0 when not.
var empty: int = 0  ## How many turns after that nobody was seen or shot at, and no enemy they know was within NEAR.
var lost_after: int = 0  ## Who was lost after that.
var _tense: bool = false
var _cause: Array = []  ## The attack that is going on, for what it does to others: [key, type].

const NEAR := 8

const OURS := Squad.OURS
const THEIRS := Squad.THEIRS


## Plays the text of a route on a mission that has started, and lets the commander finish it. With `gives_up` the commander also takes over at the first line that can't be done, as a player would.
## With `camps` they lie still for the first turns, see _camp().
static func of(mission: Mission, text: String, gives_up: bool, camps: String = "") -> Tally:
	var it := Tally.new()
	it.m = mission
	it._note([])
	it._head()
	for line in text.split("\n"):
		it._line += 1
		line = (" " + line.strip_edges()).replace("\t", " ").get_slice(" # ", 0).strip_edges()
		if mission.over == "" and not line.begins_with("expect") and not line.begins_with("ask"):
			it._read(line)
		if gives_up and not it.problems.is_empty():
			break
	it.written = mission.over
	if camps != "":
		it._camp(camps == "lie")
	it._read("fight %d" % maxi(TURNS - mission.turn, 0))
	return it


## They wait for loners as in the way "wait", but shoot back once somebody knows of them, without going for the job. The commander of "wait" lets himself be shot.
func _camp(stays: bool) -> void:
	var homes := m.soldiers.map(func(s: Squad) -> int: return s.hex)
	while m.over == "" and m.turn <= CAMP:
		var found := m.known(OURS).any(func(s: Squad) -> bool: return s.exposed or (s.side == THEIRS and s.group.mark == "!"))
		for s in Commander.order(m):
			if m.over == "" and not s.is_out():
				var events: Array[Dictionary] = []
				if not found:
					events = Commander.wait(m, s)
				elif not Commander._rescue(m, s, events):
					Commander.fight(m, s, false, -1, events, homes[s.id] if stays and s.id < homes.size() else -1)
				_note(events)
		if m.over == "":
			_end_turn()


## Everything in one line of JSON.
func result() -> Dictionary:
	var ours := m.soldiers.filter(func(s: Squad) -> bool: return s.side == OURS)
	var fates := {}
	for one in m.fates():
		var key := "%s %s" % [m.soldiers[one.id].type.id, one.fate if one.fate != "" else "going"]
		fates[key] = fates.get(key, 0) + 1
	var full := 0
	for s: Squad in ours:
		full += s.type.strength
	return {"won": 1 if won() else 0, "written": 1 if written == "won" else 0, "over": m.over, "turns": m.turn, "lost": losses(), "downs": downs, "strength": strength_lost(), "full": full,
			"men": ours.size(), "enemies": m.soldiers.size() - ours.size(), "felled_enemies": m.soldiers.filter(func(s: Squad) -> bool: return s.side == THEIRS and s.is_out()).size(),
			"after": m.turn - done if done > 0 and won() else -1, "empty": empty, "lost_after": lost_after, "alarm": alarm_turn, "marks": marks.size(), "idle": idle.size(), "problems": problems.size(), "fates": fates, "deeds": deeds, "felled": felled, "from_where": from_where, "pins": [pins[OURS], pins[THEIRS]]}


func _end_turn() -> void:
	var is_after := done > 0 and m.turn > done
	_tense = _tense or m.known(THEIRS).any(func(s: Squad) -> bool: return s.exposed) or _is_near()
	super()
	_tense = _tense or _is_near()
	if is_after and not _tense:
		empty += 1
	_tense = false


func _is_near() -> bool:
	return m.known(OURS).any(func(o: Squad) -> bool: return o.side == THEIRS and not o.is_cold() and m.soldiers.any(func(s: Squad) -> bool: return s.side == OURS and not s.is_out() and m.level.distance(s.hex, o.hex) <= NEAR))


func _note(events: Array[Dictionary]) -> void:
	_cause = []
	for e in events:
		_tense = _tense or e.kind in ["exposed", "shot", "hurt", "suppress"]
		if e.kind == "job" and e.state == "done" and m.win.kind != "break_out":
			done = _turn
		if done > 0 and e.kind == "out" and m.soldiers[e.id].side == OURS:
			lost_after += 1
	for i in events.size():
		var e := events[i]
		match e.kind:
			"shot":
				_cause = [_count(e, "watch" if e.watch == 1 else "shot", e.chance), _type(e.id)]
				deeds[_cause[0]][1] += e.hit
				deeds[_cause[0]][2] += e.damage
				var key := "%s|%s|%s" % ["theirs" if e.id < 0 or m.soldiers[e.id].side == THEIRS else "ours", "%d" % e.chance if e.why != "hidden" else "hidden", "far" if e.from >= 0 and m.level.distance(e.from, e.at) > int(Senses.numbers.light) else "near"]
				from_where[key] = from_where.get(key, 0) + 1
			"smoke", "grenade", "blast", "storm", "takedown", "knock_out", "suppress", "lane_fires":
				_cause = [_count(e, e.kind, 0), _type(e.id)]
			"hurt":
				if not _cause.is_empty():
					deeds[_cause[0]][1] += 1
					deeds[_cause[0]][2] += e.damage
			"pinned":
				pins[m.soldiers[e.id].side] += 1
			"down", "out":
				# Whoever lay there too long is out as well, but nobody felled him now.
				if i > 0 and events[i - 1].kind in ["shot", "hurt"] and not _cause.is_empty():
					deeds[_cause[0]][3] += 1
					var key := "%s>%s" % [_cause[1], m.soldiers[e.id].type.id]
					felled[key] = felled.get(key, 0) + 1
			"side":
				_cause = []
	super(events)


func _count(e: Dictionary, how: String, chance: int) -> String:
	var side := THEIRS if e.id < 0 else m.soldiers[e.id].side
	var key := "%s|%s|%s|%d" % ["ours" if side == OURS else "theirs", _type(e.id), how, chance]
	if not deeds.has(key):
		deeds[key] = [0, 0, 0, 0]
	deeds[key][0] += 1
	return key


func _type(id: int) -> String:
	return "unseen" if id < 0 else m.soldiers[id].type.id
