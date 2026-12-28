class_name Mission
extends RefCounted
## A mission being played: the whole state, and the only functions that change it.
## Each action returns what happened, as events that a screen plays one after another (docs/MISSION-API.md). An action that isn't allowed returns none and changes nothing.
## What an action would do is worked out in Plans, and what the enemy does in Guards.

const VERSION := 7  ## One more when a saved mission can no longer be read as it is.

var id: String  ## Its file in data/missions/.
var name: String
var setup: Dictionary = {}  ## How it began: "start" and "set", when there was a choice. Give it to start() to play the same again.
var level_id: String
var level: Level
var soldiers: Array[Squad] = []
var _ghosts_when: int = 0  ## The mission as it was when the ghosts were worked out: the screen asks for them many times. Neither is saved.
var _ghosts: Array[Dictionary] = []
var tanks: Array[Squad] = []  ## Those of the soldiers that are a tank, also as a wreck.
var groups: Dictionary = {}  ## Of the enemy: name -> Group
var win: Dictionary = {}  ## What has to be done, from its data, see Job. Empty: nothing, and it never ends.
var job := Job.new()  ## How far that is.
var stray: Array = []  ## Who can join you on the way, from its data: {"name", "type", "hex", "facing"}. See Job. With "held" the enemy has him, see Setup.hold().
var coat: String = ""  ## The type of yours that can take the coat of a fallen enemy, once, from its data. "" when there is none, or it was taken. See Coat.
var find: Dictionary = {}  ## What lies off your way, from its data: {"kind", "hex", "where"}, and "by", who took it. See Finds.
var left: PackedInt32Array = []  ## Yours who were down but alive when the others got away, who went down last first.
var holder: int = -1  ## Who of yours stayed behind so that the others got home, see Hold.
var exits: PackedStringArray = []  ## The edges where yours can leave. Empty: all of the level.
var is_open: bool = false  ## Everyone knows everyone from the start: "open" in its data. Nobody can hide.
var day: Day = Day.named("")  ## What kind of day it is: what it changes is asked here, see Day.
var tracks: Array[Dictionary] = []  ## In the crops, until the turn of the enemy is over, see Tracks.
var alarm: Alarm = null  ## What the enemy does together. Without it each group is on its own.
var charges: Array[Dictionary] = []  ## That lie somewhere, see Works.
var traps: Array[Dictionary] = []  ## Tripwires, see Skills: {"hex", "id"}, who laid it.
var trails: Array[Dictionary] = []  ## Where yours walked, for the nose of a dog, see Nose.
var smokes: Array[Dictionary] = []  ## Clouds, see Smoke: {"hex", "hexes", "till"}, all it covers, and the turn at whose end it is gone.
var flocks: Array[Dictionary] = []  ## Geese, see Geese: {"hex", "till"}, the turn at whose end they mind somebody again.
var opening: Array[Dictionary] = []  ## What is being opened: {"hexes", "turn"}, the two hexes it lies between and when it is open.
var changes: Array[Dictionary] = []  ## What was opened or broken, see Level.changed(). `level` is the place as it is now.
var saved: Array[Dictionary] = []  ## Who of yours saved whom: {"by", "who", "how"}, names, see Bond. The campaign makes bonds of it.
var did: Dictionary = {}  ## How often yours did what, by action, and "lane_fires", "trap_fires" and "blast" for what went off. See Habits.
var over: String = ""  ## "won" or "lost" once it has ended.
var turn: int = 1
var side: int = Squad.OURS  ## Whose turn it is.
var seed_number: int
var drawn: int = 0  ## How many numbers of the seed are used.
var diary := Diary.new()  ## What the campaign writes down of it. No rule reads it.
var hearsay := Hearsay.new()  ## What the enemy makes of it, for their report afterwards. No rule reads it either.

var round_key: Array = []  ## See Plans._round(), which keeps its last answer here. Not saved.
var round_way: Reach = null
var _kept: Dictionary = {}  ## Answers, see kept(). Not saved.
var _kept_when: Array = []  ## The mission as it was when they were given.
var _keeps: int = 0  ## Above 0 while kept() asks.
var _noticed: Dictionary = {}  ## Groups that noticed something in this action, and where. They react when it is over.
var _saw: Dictionary = {}  ## Those of them that saw it.
var _scents: Dictionary = {}  ## Those of them whose dog smelled it, and the event that tells of it.
var _cackles: PackedInt32Array = []  ## The geese that yours set off in this action. They are heard when it is over.
var _turning: Dictionary = {}  ## Groups that turn to something when the action is over.
var _witnesses: Array[Dictionary] = []  ## Who just saw a friend fall and where, {"who", "at"}, until Notice.tell_witnesses().
var _accident: bool = false  ## What falls now looks like an accident, see Loads.
var _waits: bool = false  ## Two strike in the same moment: the witnesses wait until both have, see Together.
var _in_red: Dictionary = {}  ## Who of yours was in someone's red during this turn of the enemy.
var _stops: bool = false  ## Whether the last step brought an enemy into view that you never saw before.
var _events: Array[Dictionary] = []  ## What has happened in the action that is going on.


## Starts a mission from data/missions/. `choice` is where yours start and which routes the enemy has, and `held` who of yours was left behind, see Setup.
static func start(mission_id: String, with_seed: int, choice: Dictionary = {}, held: Dictionary = {}) -> Mission:
	var data := Setup.fill(Setup.read(mission_id), with_seed, choice)
	if not held.is_empty():
		Setup.hold(data, held)
	var m := from_data(data, with_seed)
	m.id = mission_id
	return m


## `on_level` is only for a level that has no file.
static func from_data(data: Dictionary, with_seed: int, on_level: Level = null) -> Mission:
	var m := on(on_level if on_level else Level.named(data.level), with_seed)
	m.name = data.name
	m.level_id = data.get("level", "")
	m.setup = whole(data.get("setup", {}))
	m.win = whole(data.get("win", {}))
	m.stray = whole(data.get("stray", []))
	m.coat = data.get("coat", "")
	m.find = whole(data.get("find", {}))
	m.is_open = data.get("open", false)
	m.day = Day.named(data.get("day", ""))
	m.exits = PackedStringArray(data.get("exits", []))
	Geese.from_data(m, data.get("geese", []))
	for d: Dictionary in data.soldiers:
		var s := m.add(Squad.OURS, d.type, m.level.at(int(d.hex[0]), int(d.hex[1])), int(d.facing), d.name)
		s.strength = int(d.get("strength", s.type.strength))
		s.take(d.get("quirk", ""))
		s.learn(d.get("skill", ""))
		s.bond = d.get("bond", "")
		for action: String in d.get("more", {}):
			if s.uses.has(action):
				s.uses[action] += int(d.more[action])
	for d: Dictionary in data.enemies:
		var s := m.add(Squad.THEIRS, d.type, m.level.at(int(d.hex[0]), int(d.hex[1])), int(d.facing), d.get("name", ""), d.get("group", ""))
		for stop: Array in d.get("route", []):
			s.route.append(Vector2i(m.level.at(int(stop[0]), int(stop[1])), int(stop[2]) if stop.size() > 2 else -1))
		s.looks = PackedInt32Array(d.get("looks", []))
		s.stays = d.get("stays", false)
		s.group.role = d.get("role", "")
		s.group.tells = s.group.tells or d.get("tells", false)
		s.group.slips = d.get("slips", s.group.slips)
		if d.has("alarm_post"):
			s.alarm_post = Vector2i(m.level.at(int(d.alarm_post[0]), int(d.alarm_post[1])), int(d.alarm_post[2]) if d.alarm_post.size() > 2 else s.facing)
	if data.has("alarm"):
		m.alarm = Alarm.from_data(data.alarm, m.level)
	m.look_round()
	if data.has("told"):
		Talk.know(m, data.told)
	m.diary.begin(m)
	return m


## An empty mission on a level.
static func on(on_level: Level, with_seed: int) -> Mission:
	var m := Mission.new()
	m.level = on_level
	m.seed_number = with_seed
	return m


func add(of_side: int, type: String, hex: int, facing: int = 0, called: String = "", in_group: String = "") -> Squad:
	var s := Squad.new()
	s.id = soldiers.size()
	s.side = of_side
	s.type = SquadType.all[type]
	s.name = called if called != "" else s.type.name
	s.hex = hex
	s.post = hex
	s.post_facing = facing
	s.facing = facing
	s.strength = s.type.strength
	if of_side == Squad.THEIRS:
		var key := in_group if in_group != "" else "#%d" % s.id
		if not groups.has(key):
			groups[key] = Group.new()
			groups[key].name = key
			groups[key].reported = hex
		s.group = groups[key]
	for action in s.type.actions:
		if SquadType.data.actions[action].has("uses"):
			s.uses[action] = SquadType.number(action, "uses")
	soldiers.append(s)
	if s.type.is_tank:
		tanks.append(s)
	return s


## Your side takes in who is in view. For the start of a mission.
func look_round() -> void:
	for s in soldiers:
		if s.side == Squad.THEIRS:
			Notice.look_at(self, s)


# What you can ask. Nothing here changes the state or draws a number.


## Asks something that changes nothing, such as all a screen wants to know after a tap. Meanwhile an answer is worked out once, and it is kept for the next time as long as the whole mission is the same. That is looked at each time, so nothing has to tell that it changed.
func kept(ask: Callable) -> Variant:
	if _keeps == 0:
		var now := [hash(to_dict()), level]
		if now != _kept_when:
			_kept_when = now
			_kept.clear()
	_keeps += 1
	var answer: Variant = ask.call()
	_keeps -= 1
	return answer


## The answer that was kept for this question, or a new one. Outside kept() always a new one. Each gets a copy, unless it is something that nobody changes.
func recall(question: Array, ask: Callable) -> Variant:
	if _keeps == 0:
		return ask.call()
	if not _kept.has(question):
		_kept[question] = ask.call()
	var answer: Variant = _kept[question]
	return answer.duplicate(true) if answer is Dictionary or answer is Array else answer.duplicate() if answer is PackedInt32Array else answer


## The same as if nothing had been kept, for a question about a mission that is a little different.
func afresh(ask: Callable) -> Variant:
	var before := _keeps
	_keeps = 0
	var answer: Variant = ask.call()
	_keeps = before
	return answer


## The same, for a question that asks much itself: what it works out is kept until it has its answer.
func apart(ask: Callable) -> Variant:
	var before := [_keeps, _kept]
	_keeps = 1
	_kept = {}
	var answer: Variant = ask.call()
	_keeps = before[0]
	_kept = before[1]
	return answer


## Everyone still in the fight that a side knows of. Reach, previews, targets and the enemy see nobody else, so what a side may know is decided here and nowhere else.
## You know who is in view, and during your turn also who was. The enemy knows who of yours is exposed.
func known(to_side: int) -> Array[Squad]:
	return soldiers.filter(func(s: Squad) -> bool:
		return not s.is_out() and (s.side == to_side or is_open or (s.exposed if s.side == Squad.OURS else s.spotted)))


## The enemies you saw before and don't see now, where you saw them last: {"id", "hex", "facing", "turn"}.
func remembered() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in soldiers:
		if s.side == Squad.THEIRS and not s.is_out() and not s.spotted and s.last_hex >= 0:
			list.append({"id": s.id, "hex": s.last_hex, "facing": s.last_facing, "turn": s.last_turn})
	return list


## Yours who are down and can still be rescued: {"id", "hex", "turns"}, how many of your turns are left with this one.
func down() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in soldiers:
		if s.is_down():
			list.append({"id": s.id, "hex": s.hex, "turns": mini(s.down_till - turn + 1, SquadType.number("rescue", "turns"))})
	return list


## What has to be done and how far it is: "kind", "state" ("", "done" or "failed"), "hexes" it is about, "get_out" 1 if everyone has to leave after it, "exits" where they can, and for each kind its own:
## "count" and "over" for break_out, "ready" 1 when the big charge lies there, and "held", who can be freed: {"name", "type", "hex", "facing"}.
## "hexes" are of all the places it can be while "unsure" is 1, and "held" is empty then. "stray" is who can join you on the way, the same as "held", with "held" 1 for who has a guard.
func objective() -> Dictionary:
	var about := {"kind": win.get("kind", ""), "state": job.state, "hexes": job.known_hexes(self), "get_out": 1 if Job.gets_out(self) else 0, "exits": Job.exits(self)}
	if win.has("among"):
		about.unsure = 1 if job.is_unsure(self) else 0
	if not stray.is_empty():
		about.stray = stray.map(_who_waits)
	match about.kind:
		"break_out":
			about.count = int(win.count)
			about.over = soldiers.filter(func(s: Squad) -> bool: return s.fate == "home" and s.hex in about.hexes).size()
		"blow_up":
			about.ready = 1 if charges.any(func(c: Dictionary) -> bool: return c.job == 1) else 0
		"free":
			about.held = win.soldiers.map(_who_waits) if job.freed.is_empty() and not job.is_unsure(self) else []
	return about


func _who_waits(d: Dictionary) -> Dictionary:
	var who := {"name": d.name, "type": d.type, "hex": level.at(int(d.hex[0]), int(d.hex[1])), "facing": int(d.get("facing", 0))}
	if d.has("held"):
		who.held = 1
	return who


## What lies off your way: {"kind", "name", "hex", "state" ("there", "carried", "home" or "lost"), "by", who has it or -1}. Empty when the mission has none.
func loose_end() -> Dictionary:
	return {"kind": find.kind, "name": Finds.all[find.kind].name, "hex": Finds.hex(self), "state": Finds.state(self), "by": int(find.get("by", -1))} if not find.is_empty() else {}


## What became of each of yours: {"id", "fate"}, "home", "wounded" (home, but was down), "lost", or "" for who is still in it.
func fates() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for s in soldiers:
		if s.side == Squad.OURS:
			var fate := s.fate if s.fate != "" or over == "" else ("lost" if s.is_out() else "home")
			list.append({"id": s.id, "fate": "wounded" if fate == "home" and s.fallen else fate})
	return list


## Whether one of yours is hidden, as far as you can know.
func is_hidden(soldier: int) -> bool:
	var s := soldiers[soldier]
	return Senses.is_hidden(self, s, s.hex, s.is_still(), s.is_low(), true)


## Whether he slips away at the end of the enemy's next turn as far as you can know, from where he stands or with the preview of what he does first: "" when nobody can now, "friend" when one is down, "seen" when he isn't hidden,
## "near" a known enemy, "again" when someone was too near him on this hex a turn ago, or "slip". An enemy you don't know can still keep him there.
func way_home(soldier: int, plan: Dictionary = {}) -> String:
	var s := soldiers[soldier]
	var path: PackedInt32Array = plan.get("path", PackedInt32Array([s.hex]))
	return job.way_home(self, s, path[-1], plan.get("hidden", 1 if is_hidden(soldier) else 0) == 1)


## The hexes too near an enemy you know, where he will be after his turn, to slip away from. Empty when nobody can be, or before the job is done.
func too_near() -> PackedInt32Array:
	return recall(["too near"], Job.near_known.bind(self)) if job.state == "done" and Job.gets_out(self) and over == "" else PackedInt32Array()


## The red of an enemy you know: {"dark", "light"}, lists of hexes. Empty for one you don't know. With `smoke` as it would be with a cloud on that hex, with `mine` as it is for that one of yours: in their coat he is safe from afar.
func red(soldier: int, smoke: int = -1, mine: int = -1) -> Dictionary:
	var s := soldiers[soldier]
	if s.side != Squad.THEIRS or s not in known(Squad.OURS):
		return {"dark": PackedInt32Array(), "light": PackedInt32Array()}
	var coat := mine >= 0 and soldiers[mine].coat
	if smoke >= 0:
		return Smoke.with_one(self, smoke, Senses.red.bind(self, s, coat))
	return recall(["red", soldier, coat], Senses.red.bind(self, s, coat))


## Which enemies you know of see, hear or smell who comes to stand on a hex, and could shoot at him there, as they stand now. Any hex, for one of yours or for an ordinary soldier. See Danger.
func danger(hex: int, soldier: int = -1) -> Dictionary:
	return recall(["danger", hex, soldier], Danger.at.bind(self, hex, soldier))


## The hexes where the dog of an enemy you know smells you. Empty for one without a dog, and while a stone holds its attention.
func nose(soldier: int) -> PackedInt32Array:
	var s := soldiers[soldier]
	return Nose.hexes(self, s) if s.side == Squad.THEIRS and s in known(Squad.OURS) else PackedInt32Array()


## The same for its way in the enemy's next turn, as far as its ghost tells.
func nose_next(soldier: int) -> PackedInt32Array:
	var s := soldiers[soldier]
	return Nose.next(self, s) if s.side == Squad.THEIRS and s in known(Squad.OURS) else PackedInt32Array()


## Where yours walked and a dog can still pick it up: {"id", "hexes"}. Only while you know of a dog.
func trail_marks() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if known(Squad.OURS).any(func(s: Squad) -> bool: return s.type.nose > 0 and s.side == Squad.THEIRS):
		for one in trails:
			list.append({"id": one.id, "hexes": PackedInt32Array(one.hexes)})
	return list


## The houses your side looks into, and the hexes in them that nobody sees: {"house", "unseen"}. With a soldier and a hex as if he stood there.
func rooms(soldier: int = -1, hex: int = -1) -> Array[Dictionary]:
	return Rooms.looked_into(self, soldiers[soldier] if soldier >= 0 else null, hex)


## The enemies of a soldier that he can do something with. For yours who you know, for theirs who its own group knows and has in view, but nobody who was rescued just now.
func foes(of: Squad) -> Array[Squad]:
	return known(of.side).filter(func(s: Squad) -> bool:
		return s.side != of.side and (of.side == Squad.OURS or not s.spared and (is_open or (knows(of, s) and _group_sees(of.group, s)))))


## Whether the group of an enemy knows of one of yours.
func knows(enemy: Squad, s: Squad) -> bool:
	return is_open or enemy.group.knows.has(s.id)


func _group_sees(g: Group, s: Squad) -> bool:
	return soldiers.any(func(o: Squad) -> bool: return o.group == g and not o.is_out() and sees(o.hex, s.hex, s.is_low()))


## Where each enemy you know will be after its next turn, if nothing disturbs it: {"id", "path", "hex", "facing", "about"}, 1 when it searches there and looks all round.
func ghosts() -> Array[Dictionary]:
	return recall(["ghosts"], _ghosts_now)


func _ghosts_now() -> Array[Dictionary]:
	var now := hash(to_dict())
	if _ghosts_when != now:
		_ghosts_when = now
		_ghosts = _next_places()
	return _ghosts


func _next_places() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var gone := {}
	for s in Guards.order(self):
		if s in known(Squad.OURS):
			var plan := Guards.next_step(self, s, true, gone)
			gone[s.id] = plan.path[-1]
			list.append({"id": s.id, "path": plan.path, "hex": plan.path[-1], "facing": plan.facing, "about": plan.get("about", 0)})
	return list


## Whether you see that an enemy knows something. Who observes him from near by hears what.
func knows_something(soldier: int) -> bool:
	return Talk.knows_something(self, soldiers[soldier])


## Whom you only heard of: {"id", "hex", "inside"}, see Talk.
func told() -> Array[Dictionary]:
	return Talk.told(self)


## What the lamp shows: {"state", "signs", "signs_most", "report", "wave", "unseen", "unseen_most", "flag"}, see docs/MISSION-API.md. Empty when the mission has no alarm.
func lamp() -> Dictionary:
	return alarm.lamp(self) if alarm else {}


## Whether they come to look in the house of a hex, because it is near where they think you are.
func is_searched(hex: int) -> bool:
	return Sweep.is_due(self, hex)


## The orders of an enemy that was observed: {"role", "route", "looks", "alarm_post"}. `route` is its stops, one for each turn: {"hex", "facing"}. Empty for others.
func orders(soldier: int) -> Dictionary:
	var s := soldiers[soldier]
	if s.side != Squad.THEIRS or not s.group.observed or s.is_out():
		return {}
	var stops: Array[Dictionary] = []
	for stop: Vector2i in s.route if not s.route.is_empty() else [Vector2i(s.post, s.post_facing)]:
		stops.append({"hex": stop.x, "facing": stop.y})
	return {"role": s.group.role, "route": stops, "looks": s.looks, "alarm_post": s.alarm_post.x if not s.route.is_empty() else -1}


## Whether your turns can run by themselves for now: "" when it is quiet, otherwise why not. `events` is what the last turn of the enemy brought.
func ahead(events: Array[Dictionary] = []) -> String:
	if over != "" or side != Squad.OURS:
		return "Not now"
	if alarm and alarm.is_on():
		return "Alarm"
	if not smokes.is_empty():
		return "Your smoke won't last"
	for e in events:
		if e.kind not in ["side", "move", "turn", "lost", "report", "cackle"]:
			return "Something changed"
	if _enemies().any(func(s: Squad) -> bool: return s.is_cold() and s.spotted):
		return "He won't stay out"
	var mine := soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and s.is_there())
	for s: Squad in mine:
		if s.is_down() or s.pinned or not is_hidden(s.id):
			return "%s needs you" % s.name
	if mine.any(func(s: Squad) -> bool: return not Tracks.seen_by(self, s).is_empty()):
		return "They see a track"
	for ghost in ghosts():
		if soldiers[ghost.id].group.mark != "":
			return "They are looking"
		for s: Squad in mine:
			if level.distance(ghost.hex, s.hex) <= Senses.sight(self, s.hex) and level.in_front(ghost.hex, ghost.facing, s.hex) and sees(ghost.hex, s.hex, true):
				return "Someone comes near"
	for s: Squad in mine:
		var dogs := Nose.coming(self, s, PackedInt32Array([s.hex]), false, [])
		if not dogs.him.is_empty() or not dogs.trail.is_empty():
			return "The dog comes near"
	return ""


## Whether one soldier has another in view, from where they would stand, as far as one can see on this day. `but` is a tank that looks from where it doesn't stand yet.
func sees(a: int, b: int, b_is_low: bool, but: Squad = null) -> bool:
	return (day.sight == Day.FAR or level.distance(a, b) <= day.sight) and level.clear(a, b) and not Tank.blocks(self, a, b, but) and not Smoke.blocks(self, a, b) and not (b_is_low and level.hides(b) and level.distance(a, b) > 1)


## Where a soldier can move to. Nobody can pass a hex where someone stands.
## With `shuns` he goes round those hexes too.
func reach(soldier: int, shuns: PackedInt32Array = []) -> Reach:
	return recall(["reach", soldier, shuns], _find_reach.bind(soldier, shuns))


func _find_reach(soldier: int, shuns: PackedInt32Array) -> Reach:
	var s := soldiers[soldier]
	var taken := PackedByteArray()
	taken.resize(level.count)
	for other in known(s.side):
		if other.side == s.side or s.side == Squad.OURS:
			taken[other.hex] = 1
	for other in foes(s):
		taken[other.hex] = 1
	for other in soldiers:
		if other.is_down():
			taken[other.hex] = 1
	taken = Tank.take(self, taken)
	for hex in shuns:
		taken[hex] = 1
	var far := 0
	var gone := s.steps - s.again
	var quiet := s.sneak() - gone
	if Plans.why_no_move(self, s) == "":
		far = (SquadType.crawl() if s.pinned else s.type.speed) - gone
	return Reach.find(level, s.hex, far, 0 if s.pace == "walk" else quiet, taken)


## What an action would do, worked out by the same functions as the action itself. `action` is "move", with a hex as target, or one from the soldier's type.
## With `from` it first moves there. See docs/MISSION-API.md for what comes back.
func preview(soldier: int, action: String, target: int, from: int = -1) -> Dictionary:
	return recall(["preview", soldier, action, target, from], Plans.preview.bind(self, soldiers[soldier], action, target, from))


## Who of yours could strike another enemy in the same moment as he does this: {"id", "action", "target"} for each way. See Together.
func pairs(soldier: int, action: String, target: int) -> Array[Dictionary]:
	return Together.find(self, soldiers[soldier], action, target)


## What the two would do, `with` one of pairs(): {"problem", "tip", "first", "second", "seen_by"}, with a preview of each. `seen_by` leaves out the two who fall.
func preview_together(soldier: int, action: String, target: int, with: Dictionary) -> Dictionary:
	return Together.preview(self, soldiers[soldier], action, target, with)


## The same for two who have a bond (Bond), when one or both have to go there first: also "from", where the friend strikes from, "mine", where this one does: `from`, or where he stands, and "again": the friend has moved already, and comes once more.
func pairs_as_one(soldier: int, action: String, target: int, from: int = -1) -> Array[Dictionary]:
	var s := soldiers[soldier]
	return Bond.find(self, s, action, target, from if from >= 0 else s.hex)


## As preview_together(), `with` one of pairs_as_one(). Both previews have the way there.
func preview_as_one(soldier: int, action: String, target: int, with: Dictionary) -> Dictionary:
	return Bond.preview(self, soldiers[soldier], action, target, with)


## What may go wrong in the enemy's turn although a preview calls him hidden, as far as you can know: {"lost", "near", "later", "tracked"}, lists of enemy ids.
## `lost` are those you lost sight of, who looked at his way when you saw them last. `later` are those whose ghost comes to see or notice him, `tracked` those who will see his track in the crops.
## With a preview he does that first, without it is about where he stands now.
func risks(soldier: int, plan: Dictionary = {}) -> Dictionary:
	return Plans.risks(self, soldiers[soldier], plan)


## Every enemy its side knows, or for "rescue" every friend who is down, with what the action would do from a hex. For the tags on the enemies.
func targets(soldier: int, from: int = -1, action: String = "shoot") -> Array[Dictionary]:
	var s := soldiers[soldier]
	var list: Array[Dictionary] = []
	for other in Plans.whom(self, s, action):
		var plan := Plans.of(self, s, action, other.id, from if from >= 0 else s.hex)
		plan.id = other.id
		plan.erase("stage")
		list.append(plan)
	return list


## For close combat (Plans.CLOSE): whom he can do it to if he moves first, and from where: enemy id -> hex. He sneaks there when that is enough, by the shortest way.
func within_reach(soldier: int, action: String) -> Dictionary:
	var s := soldiers[soldier]
	var found := {}
	if action not in Plans.CLOSE or Plans.why_no_move(self, s) != "" or not s.can(action):
		return found
	var way := reach(soldier)
	for other in foes(s):
		var beside: Array = range(6).map(func(d: int) -> int: return way.hexes.find(level._neighbour(other.hex, d))).filter(func(i: int) -> bool: return i >= 0 and (Skills.can_pull(self, way.hexes[i], other.hex) if action == "pull" else level.is_next(way.hexes[i], other.hex)))
		beside.sort()  # The nearest first, so whatever he can sneak to comes before a walk.
		for i: int in beside:
			if Plans.of(self, s, action, other.id, way.hexes[i]).problem == "":
				found[other.id] = way.hexes[i]
				break
	return found


## The targets that make sense for an action aimed at the ground: hexes, or for a fire lane its line (see lane_target).
func places(soldier: int, action: String, from: int = -1) -> PackedInt32Array:
	var s := soldiers[soldier]
	return Plans.places(self, s, action, from if from >= 0 else s.hex)


## Those of places() for a stone or a grenade where an enemy you know hears it, or is hit.
func touching(soldier: int, action: String, from: int = -1) -> PackedInt32Array:
	var s := soldiers[soldier]
	return Plans.touching(self, s, action, from if from >= 0 else s.hex)


## The number that stands for a fire lane from a hex in a direction, as target of "lane".
func lane_target(hex: int, d: int) -> int:
	return hex * 6 + d


## The bar: each action of the soldier, with why it can't be used now and what would help: {"action", "problem", "tip", "left"}.
func actions(soldier: int, from: int = -1) -> Array[Dictionary]:
	var s := soldiers[soldier]
	return Plans.bar(self, s, from if from >= 0 else s.hex)


# What you can do.


func move(soldier: int, hex: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	var plan := Plans.move(self, s, hex)
	if plan.problem != "":
		return []
	_events = []
	move_now(s, hex)
	_check_end()
	return _events


## Does an action of the soldier's type. The target is a soldier or a hex, depending on the action.
func act(soldier: int, action: String, target: int) -> Array[Dictionary]:
	var s := soldiers[soldier]
	if Plans.of(self, s, action, target, s.hex).problem != "":
		return []
	_events = []
	act_now(s, action, target)
	_check_end()
	return _events


## Two strike in the same moment, `with` one of pairs(). It takes the action of both.
func act_together(soldier: int, action: String, target: int, with: Dictionary) -> Array[Dictionary]:
	if with not in pairs(soldier, action, target):
		return []
	_events = []
	Together.do(self, soldiers[soldier], action, target, with)
	_check_end()
	return _events


## Two who have a bond go there and strike in the same moment, `with` one of pairs_as_one(). Without a "together" among the events something came in between: they didn't strike, and still can later, unless the friend came once more.
func act_as_one(soldier: int, action: String, target: int, with: Dictionary) -> Array[Dictionary]:
	if with not in pairs_as_one(soldier, action, target, with.get("mine", -1)):
		return []
	_events = []
	Bond.do(self, soldiers[soldier], action, target, with)
	_check_end()
	return _events


## Ends your turn and plays the whole turn of the enemy.
func end_turn() -> Array[Dictionary]:
	if side != Squad.OURS or over != "":
		return []
	_events = []
	_end_side()
	_check_end()
	if over != "":
		return _events
	var stood := Job.holders(self)
	var acting := Guards.order(self)  # Without who arrives now.
	_start_side(Squad.THEIRS)
	_in_red = {}
	for s in _enemies():
		Notice.follow(self, s)
		Notice.sense(self, s)
	if alarm:
		alarm.begin(self)
	Guards.wake(self)
	for s in acting:
		if over == "" and not s.is_out():
			Guards.act(self, s)
			_check_end()
	if over == "":
		Works.burn_down(self)
		_check_end()
		Smoke.lift(self)  # Before they look for the last time, as after any turn.
	if over == "":
		for s in _enemies():
			Notice.follow(self, s)
			Notice.sense(self, s)
		for s in soldiers:
			if s.exposed and not s.is_out() and not _in_red.has(s.id) and not s.is_marked() and not is_open:
				s.exposed = false
				s.gave_away = -1
				for g: Group in groups.values():
					g.knows.erase(s.id)
				_say({"kind": "hidden", "id": s.id})
		tracks.clear()
		_end_side()
		job.after_enemy(self, stood)
		_check_end()
	trails.clear()
	if over == "":
		turn += 1
		_start_side(Squad.OURS)
		Works.finish_openings(self)
		Notice.settle(self)
	return _events


## You break it off, at any moment. It counts as lost. Who is down stays behind, whom they know of gets away hurt, and the others get home.
func give_up() -> Array[Dictionary]:
	if over != "":
		return []
	_events = []
	diary.break_off()
	for s in soldiers:
		if s.side == Squad.OURS and not s.is_out():
			s.fallen = s.fallen or s.exposed
			Job.leave(self, s, "edge")
	over = "lost"
	_finish()
	return _events


# Saving.


## The whole state, fit for JSON. JSON has no large whole numbers, so the seed is text.
func to_dict() -> Dictionary:
	return {"version": VERSION, "id": id, "name": name, "setup": setup.duplicate(), "level": level_id, "win": win.duplicate(true), "stray": stray.duplicate(true), "find": find.duplicate(true), "coat": coat, "left": Array(left), "holder": holder, "job": job.to_dict(), "alarm": alarm.to_dict() if alarm else {}, "exits": Array(exits), "open": is_open, "day": day.id, "tracks": tracks.duplicate(true), "over": over, "turn": turn, "side": side, "seed": str(seed_number), "drawn": drawn, "diary": diary.to_dict(), "hearsay": hearsay.to_dict(),
			"charges": charges.duplicate(true), "traps": traps.duplicate(true), "trails": trails.duplicate(true), "smokes": smokes.duplicate(true), "geese": flocks.duplicate(true), "opening": opening.duplicate(true), "changes": changes.duplicate(true), "did": did.duplicate(), "saved": saved.duplicate(true),
			"groups": groups.values().map(func(g: Group) -> Dictionary: return g.to_dict()),
			"soldiers": soldiers.map(func(s: Squad) -> Dictionary: return s.to_dict())}


## `on_level` is only for a level that has no file.
static func from_dict(d: Dictionary, on_level: Level = null) -> Mission:
	var m := on(on_level if on_level else Level.named(d.level), (d.seed as String).to_int())
	m.id = d.id
	m.name = d.name
	m.setup = whole(d.get("setup", {}))
	m.level_id = d.level
	m.win = whole(d.win)
	m.stray = whole(d.get("stray", []))
	m.coat = d.get("coat", "")
	m.find = whole(d.get("find", {}))  # Older saves have none, and get none halfway.
	m.left = PackedInt32Array(d.get("left", []))  # Older saves have none.
	m.holder = int(d.get("holder", -1))  # Older saves have none.
	m.job = Job.from_dict(d.job)
	m.exits = PackedStringArray(d.exits)
	m.alarm = null if d.alarm.is_empty() else Alarm.from_dict(whole(d.alarm))
	m.is_open = d.open
	m.day = Day.named(d.get("day", ""))  # Older saves have none.
	m.tracks.assign(whole(d.get("tracks", [])))
	m.over = d.over
	m.turn = int(d.turn)
	m.side = int(d.side)
	m.drawn = int(d.drawn)
	m.diary = Diary.from_dict(whole(d.get("diary", {})))
	m.hearsay = Hearsay.from_dict(whole(d.get("hearsay", {})))
	m.charges.assign(whole(d.charges))
	m.traps.assign(whole(d.traps))
	m.trails.assign(whole(d.get("trails", [])))  # Older saves have none.
	m.smokes.assign(whole(d.get("smokes", [])))  # Older saves have none.
	m.opening.assign(whole(d.opening))
	Geese.settle(m, whole(d.get("geese", [])))  # Older saves have none, and get none halfway.
	m.did = whole(d.get("did", {}))  # Older saves have none.
	m.saved.assign(d.get("saved", []))  # Nor this.
	for one: Dictionary in whole(d.changes):
		m.changes.append(one)
		m.level = m.level.changed(one)
	for one: Dictionary in d.groups:
		m.groups[one.name] = Group.from_dict(one)
	for one: Dictionary in d.soldiers:
		var s := Squad.from_dict(one)
		s.group = m.groups.get(one.group)
		s.id = m.soldiers.size()
		m.soldiers.append(s)
		if s.type.is_tank:
			m.tanks.append(s)
	return m


## JSON makes every number a fraction. This makes them whole again.
static func whole(value: Variant) -> Variant:
	if value is float:
		return int(value)
	if value is Array:
		return value.map(whole)
	if value is Dictionary:
		var it := {}
		for key: String in value:
			it[key] = whole(value[key])
		return it
	return value


# What changes the state. Only for this class and Guards.


func move_now(s: Squad, hex: int) -> void:
	var plan := Plans.move(self, s, hex)
	Deeds.walk(self, s, plan.path, plan.pace)
	Geese.be_heard(self, s)  # First, so whoever saw or heard himself goes there instead.
	Nose.arrive(self, s)
	Notice.settle(self)
	if s.side == Squad.OURS and not s.is_out():
		Notice.noise(self, day.noise_of(s.pace), s.hex, s)
	Notice.settle(self)


## An enemy goes along a path that it worked out itself.
func walk_now(s: Squad, path: PackedInt32Array) -> void:
	Deeds.walk(self, s, path, "walk")
	Notice.settle(self)


func act_now(s: Squad, action: String, target: int) -> void:
	var noise := Plans.noise_of(self, action, target, s.hex)
	var lures := Plans.is_lure(self, action, target)
	var far := Plans.carries(self, action, target)
	# Whether it may is decided by what its side knows, what it does by what is true.
	Deeds.do(self, s, action, target, Plans.of(self, s, action, target, s.hex, false))
	Geese.land(self, action, target)
	Geese.be_heard(self, s)
	if s.side == Squad.OURS and noise.x > 0:
		Notice.noise(self, noise.x, noise.y, s, lures, far)
	Notice.settle(self)


## Something is opened or broken. The level itself is shared, so the mission goes on with another one.
func change(what: Dictionary) -> void:
	changes.append(what)
	level = level.changed(what)
	_say({"kind": "opened", "what": what})
	look_round()
	for s in _enemies():
		Notice.sense(self, s, false)


func face_now(s: Squad, facing: int) -> void:
	_face(s, facing)
	Notice.sense(self, s)


## It looks in all directions, and then where it looked before.
func look_about(s: Squad) -> void:
	var facing := s.facing
	for d in 6:
		s.facing = d
		Notice.sense(self, s, false)
	s.facing = facing
	Notice.settle(self)


## It has seen nothing, and forgets about it. But the next time counts as the second.
func calm(g: Group) -> void:
	if g.mark == "?":
		g.mark = ""
		Notice.say_mark(self, g)


func look_at(s: Squad, hex: int) -> void:
	_aim(s, hex, true)


## The nearest hex where nobody is, for someone who comes in.
func free_hex(near: int) -> int:
	var taken := soldiers.filter(func(s: Squad) -> bool: return s.is_there()).map(func(s: Squad) -> int: return s.hex)
	if near not in taken and Tank.at(self, near) == null:
		return near
	var nobody := PackedByteArray()
	nobody.resize(level.count)
	for hex in Reach.find(level, near, level.count, 0, nobody).hexes:
		if hex not in taken and Tank.at(self, hex) == null:
			return hex
	return near


func watch(s: Squad) -> void:
	s.watching = true
	_say({"kind": "watch", "id": s.id, "facing": s.facing})


## Every event goes through here, so nothing is told about an enemy you don't know.
func _say(event: Dictionary) -> void:
	for key: String in ["id", "target"]:
		if event.has(key) and soldiers[event[key]].side == Squad.THEIRS and not is_open and not soldiers[event[key]].spotted:
			if key == "target" or event.kind != "shot":
				return
			event.merge({"id": -1, "from": -1}, true)  # A bullet from nowhere.
			break
	_events.append(event)
	diary.note(self, event)
	hearsay.follow(self, event)


## Counts what one of yours does, for how the enemy prepares for it in the next mission.
func _did(s: Squad, what: String) -> void:
	if s.side == Squad.OURS:
		did[what] = did.get(what, 0) + 1


## Whether someone of a group can still call or report.
func _is_awake(g: Group) -> bool:
	return soldiers.any(func(s: Squad) -> bool: return s.group == g and not s.is_out() and not s.is_cold())


func _is_alive(g: Group) -> bool:
	return soldiers.any(func(s: Squad) -> bool: return s.group == g and not s.is_out())


## Looks at a hex, unless it is pinned.
func _aim(s: Squad, hex: int, tell: bool = false) -> void:
	if s.pinned or hex == s.hex:
		return
	if tell:
		_face(s, level.direction(s.hex, hex))
	else:
		s.facing = level.direction(s.hex, hex)


func _face(s: Squad, facing: int) -> void:
	if s.facing != facing and not s.pinned:
		s.facing = facing
		_say({"kind": "turn", "id": s.id, "facing": facing})
	if s.spotted:
		s.last_facing = s.facing


func _attacked(target: Squad, by: Squad) -> void:
	if target.is_out():
		return
	target.cold = 0  # That wakes him.
	if target.side == Squad.THEIRS:
		hearsay.because(self, target.group, "attack", by.hex)
		Notice.know(self, target.group, by.hex, by)
	if by.id not in target.attacked_by:
		target.attacked_by.append(by.id)


func _pin(s: Squad) -> void:
	if s.pinned or s.is_out() or s.type.is_tank:
		return
	s.pinned = Squad.PINNED
	s.watching = false
	s.lane = PackedInt32Array()
	_say({"kind": "pinned", "id": s.id, "at": s.hex})


func _hurt(s: Squad, damage: int) -> void:
	damage = mini(damage, s.strength)
	s.strength -= damage
	_say({"kind": "hurt", "id": s.id, "at": s.hex, "damage": damage, "strength": s.strength})
	if s.is_out():
		_fall(s)


func _fall(s: Squad) -> void:
	s.pinned = Squad.FREE
	s.watching = false
	s.lane = PackedInt32Array()
	if s.side == Squad.THEIRS:
		_say({"kind": "out", "id": s.id, "at": s.hex})
		Notice.miss(self, s)
		Alarm.lose(self, s)
	elif s.fallen:
		_lose(s)
	else:
		Coat.drop(self, s)
		s.fallen = true
		s.down_till = turn + SquadType.number("rescue", "turns")
		_say({"kind": "down", "id": s.id, "at": s.hex, "turns": SquadType.number("rescue", "turns")})


## One of yours is gone for good.
func _lose(s: Squad) -> void:
	s.down_till = 0
	s.fate = "lost"
	_say({"kind": "out", "id": s.id, "at": s.hex})


func _enemies() -> Array[Squad]:
	return soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS and not s.is_out())


func _draw(below: int) -> int:
	drawn += 1
	return Odds.draw(seed_number, drawn) % below


func _start_side(next_side: int) -> void:
	side = next_side
	for s in soldiers:
		if s.side == side:
			s.start_turn()
	_say({"kind": "side", "side": side, "turn": turn})


## Whoever began the turn pinned gets up at its end. Whoever is down for too long is lost.
func _end_side() -> void:
	for s in soldiers:
		if side == Squad.OURS and s.is_down() and turn >= s.down_till:
			_lose(s)
		if s.side == side and s.pinned == Squad.LAST_TURN and not s.is_cold():
			s.pinned = Squad.FREE
			_say({"kind": "free", "id": s.id})


func _check_end() -> void:
	if over == "":
		job.find_out(self)
		Finds.take(self)
		over = job.check(self)
		if over != "":
			_finish()


## Who is still down is lost. The campaign may find him again, if somebody got away to tell of him.
func _finish() -> void:
	if soldiers.any(func(s: Squad) -> bool: return s.side == Squad.OURS and (s.fate == "home" or not s.is_out())):
		var there := soldiers.filter(func(s: Squad) -> bool: return s.is_down())
		there.sort_custom(func(a: Squad, b: Squad) -> bool: return a.down_till > b.down_till or a.down_till == b.down_till and a.id < b.id)
		left = PackedInt32Array(there.map(func(s: Squad) -> int: return s.id) if holder < 0 else [holder])  # Who held took everyone else out of it.
	for s in soldiers:
		if s.is_down():
			_lose(s)
	_say({"kind": "end", "won": 1 if over == "won" else 0, "soldiers": fates()})
