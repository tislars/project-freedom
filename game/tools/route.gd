class_name Route
extends RefCounted
## Plays a way through a mission that is written down turn by turn, with the real rules and a fixed seed, and tells what came of it.
## The files are in tests/routes/, docs/MISSION-API.md describes them. Run one with game/tools/route.sh.

const ARROWS := ">\\/<\\/"  ## For the six directions.
const GROUND := {"road": "=", "path": "=", "yard": ".", "floor": "_", "crops": ",", "bushes": "\"", "water": "~", "bridge": "#", "ford": "+", "field": "."}

var m: Mission
var problems: PackedStringArray = []  ## What couldn't be done as written, and what wasn't as expected.
var story: PackedStringArray = []  ## What happened, line by line, also what your side doesn't know.
var maps: bool = false  ## Whether the story has a map of each turn.
var only_known: bool = false  ## Whether the story and the maps only have what your side knows, to play as a player does.
var marks: Array[Dictionary] = []  ## Each time a group knew of you for the first time or again: {"turn", "id"}.
var wonders: int = 0  ## How often one only noticed something.
var worst: String = "quiet"  ## The highest state of the alarm.
var alarm_turn: int = 0  ## When it sounded, 0 for never.
var downs: int = 0  ## How often one of yours went down.
var idle: PackedInt32Array = []  ## The turns in which nobody did an action.
var _acts: int = 0
var _turn: int = 1  ## The enemy's turn still counts as this one.
var _last: Dictionary = {}  ## The marks and who is out, to see what changed.
var _where: Dictionary = {}  ## Where they were, for the same.
var _line: int = 0


## The file of a way against one of the sets of a mission: the first has no letter, then "_b", "_c" and so on.
static func file_of(mission: String, set_number: int, way: String) -> String:
	return "res://tests/routes/%s%s_%s.txt" % [mission, "" if set_number == 0 else "_" + String.chr(97 + set_number), way]


## Plays a file. With a seed of -1 the one in the file counts, and without `on_day` the day in the file.
static func play(file: String, with_seed: int = -1, with_maps: bool = false, as_player: bool = false, on_day: String = "") -> Route:
	var text := FileAccess.get_file_as_string(file)
	return on(begin(text, with_seed, on_day), text, with_maps, as_player)


## The mission that a route is written for, before its first turn.
static func begin(text: String, with_seed: int = -1, on_day: String = "") -> Mission:
	var mission := ""
	var number := with_seed
	var choice := {}
	var held := {}
	var learnt := {}
	var habit := ""
	var day := ""
	for line in text.split("\n"):
		var words := line.get_slice("#", 0).split(" ", false)
		if words.size() == 2 and words[0] == "mission":
			mission = words[1]
		elif words.size() == 2 and words[0] == "seed" and with_seed < 0:
			number = words[1].to_int()
		elif words.size() == 2 and words[0] in ["start", "set"]:
			choice[words[0]] = words[1] if words[0] == "start" else words[1].to_int()
		elif words.size() == 2 and words[0] == "habit":
			habit = words[1]
		elif words.size() == 2 and words[0] == "day":
			day = words[1]
		elif words.size() == 3 and words[0] == "held":
			held = {"name": words[1], "type": words[2], "strength": Soldier.hurt(words[2])}
		elif words.size() == 3 and words[0] == "skill":
			learnt[words[1]] = words[2]
	var data := Setup.fill(Setup.read(mission), maxi(number, 0), choice)
	if not held.is_empty():
		Setup.hold(data, held)
	Habits.adapt(data, habit)
	if on_day != "":
		day = on_day
	data.day = day
	var m_ := Mission.from_data(data, maxi(number, 0))
	m_.id = mission
	for s in m_.soldiers:
		if s.side == Squad.OURS and learnt.has(s.name):
			s.learn(learnt[s.name])
	return m_


## Plays the text of a route on a mission that has started.
static func on(mission: Mission, text: String, with_maps: bool = false, as_player: bool = false) -> Route:
	var it := Route.new()
	it.m = mission
	it.maps = with_maps
	it.only_known = as_player
	it._note([])
	it._head()
	for line in text.split("\n"):
		it._line += 1
		it._read((" " + line.strip_edges()).replace("\t", " ").get_slice(" # ", 0).strip_edges())
	return it


func won() -> bool:
	return m.over == "won"


## How many of yours are gone for good.
func losses() -> int:
	return m.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and s.fate == "lost").size()


func strength_lost() -> int:
	var sum := 0
	for s in m.soldiers:
		sum += s.type.strength - s.strength if s.side == Squad.OURS else 0
	return sum


## The most turns in a row in which nobody did an action.
func longest_idle() -> int:
	var most := 0
	var row := 0
	for i in idle.size():
		row = row + 1 if i > 0 and idle[i] == idle[i - 1] + 1 else 1
		most = maxi(most, row)
	return most


## What it cost, to compare ways: not winning is worst, then men lost, then who went down, then turns.
func cost() -> int:
	return (0 if won() else 10000) + 1000 * losses() + 100 * downs + m.turn


func summary() -> String:
	return "%s in %d turns, lost %d, down %d, strength lost %d, alarm: %s%s, ! %d, ? %d, idle %s" % [m.over if m.over != "" else "not over", m.turn, losses(), downs, strength_lost(),
			worst, " on turn %d" % alarm_turn if alarm_turn > 0 else "", marks.size(), wonders, Array(idle)]


## For a test that fails: what was wrong and the whole story.
func report() -> String:
	return "\n".join(problems) + "\n" + "\n".join(story) + "\n" + summary()


func _wrong(what: String) -> void:
	problems.append("line %d, turn %d: %s" % [_line, m.turn, what])
	story.append("  *** " + problems[-1])


func _read(line: String) -> void:
	var words := line.split(" ", false)
	if words.is_empty() or words[0] in ["mission", "seed", "start", "set", "skill", "held", "habit", "day"]:
		return
	match words[0]:
		"turn":
			while m.turn < words[1].to_int() and m.over == "":
				_end_turn()
			if m.turn != words[1].to_int() and m.over == "":
				_wrong("it is turn %d already" % m.turn)
		"expect":
			_expect(words.slice(1))
		"ask":
			_ask(words)
		"wait", "fight", "fetch":  # The commander takes over for some turns. With "fetch" he goes for what lies off his way first.
			var fetched := Commander.fetches
			Commander.fetches = fetched or words[0] == "fetch"
			for i in words[1].to_int():
				for s in Commander.order(m):
					if m.over == "" and not s.is_out():
						var from := s.hex
						var events := Commander.wait(m, s) if words[0] == "wait" else Commander.play(m, s)
						if s.hex != from:
							story.append("  %s goes %s to %s%s" % [s.name, _at(from), _at(s.hex), "" if m.is_hidden(s.id) else ", not hidden"])
						_note(events)
				if m.over == "":
					_end_turn()
			Commander.fetches = fetched
		_:
			var may_fail := words[0] == "?"
			if m.over != "":
				if not may_fail:  # Some are home a turn earlier with one seed than with another.
					_wrong("it is over: " + m.over)
				return
			var who := _named(words[1] if may_fail else words[0])
			if who == null:
				_wrong("nobody is called " + words[0])
				return
			for part in " ".join(words.slice(2 if may_fail else 1)).split(";", false):
				var problem := _do(who, part.split(" ", false))
				if problem != "":
					if not may_fail:
						_wrong("%s: %s: %s" % [who.name, part.strip_edges(), problem])
					return


## Does one thing. Returns why not, or "".
func _do(s: Squad, words: PackedStringArray) -> String:
	var verb := words[0]
	if s.is_out():
		return "is out"
	if verb in ["move", "sneak", "towards", "creep", "careful"]:
		return _move(s, verb, _hex(words[1]))
	var target := s.hex
	if verb in Plans.BUILT and verb not in Plans.ON_GROUND:
		var tags := m.targets(s.id, -1, verb)
		if words[1] == "best":
			tags = tags.filter(func(t: Dictionary) -> bool: return t.problem == "")
			tags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.chance > b.chance or (a.chance == b.chance and m.soldiers[a.id].strength < m.soldiers[b.id].strength))
			if tags.is_empty():
				return "no target"
			target = tags[0].id
		else:
			var other := _named(words[1])
			if other == null:
				return "nobody is there"
			target = other.id
			if tags.all(func(t: Dictionary) -> bool: return t.id != target):
				return "is out" if other.is_out() else "your side doesn't know of him"
	elif verb == "lane":
		target = m.lane_target(_hex(words[1]), words[2].to_int())
	elif verb == "set_off" and words.size() == 1:
		var all := m.places(s.id, verb)
		target = all[0] if not all.is_empty() else -1
	elif words.size() > 1:
		target = _hex(words[1])
	var shown := m.preview(s.id, verb, target)
	if shown.problem != "":
		return "%s. %s" % [shown.problem, shown.tip]
	_acts += 1
	story.append("  %s %s%s" % [s.name, " ".join(words), ": %d%%, %s" % [shown.chance, shown.why] if shown.chance < 100 or shown.why == "hidden" else ""])
	_note(m.act(s.id, verb, target))
	return ""


## The hex he can reach now that is nearest to another, along the way there.
static func nearest(m: Mission, s: Squad, to: int, sneaking: bool = false) -> int:
	var nobody := PackedByteArray()
	nobody.resize(m.level.count)
	var way := Reach.find(m.level, to, m.level.count, 0, nobody).steps
	var reach := m.reach(s.id)
	var best := s.hex
	for hex in reach.hexes:
		if way[hex] >= 0 and way[hex] < way[best] and (not sneaking or reach.pace(hex) == "sneak"):
			best = hex
	return best


func _move(s: Squad, verb: String, to: int) -> String:
	if verb in ["towards", "creep"]:
		to = nearest(m, s, to, verb == "creep")
		if only_known and to == s.hex:
			return "can't get any nearer"  # To a tree, say. Who plays by hand has to know that he stays.
	for again in 5:  # Someone he didn't know of stops him, and then he goes on.
		if s.hex == to:
			return ""
		var shown := m.preview(s.id, "move", to)
		if shown.problem != "":
			return "%s. %s" % [shown.problem, shown.tip]
		if verb == "sneak" and shown.pace != "sneak":
			return "that is a walk"
		var from := s.hex
		var events := m.move(s.id, to)
		story.append("  %s %s %s to %s%s" % [s.name, {"walk": "walks", "sneak": "sneaks"}.get(shown.pace, "goes"), _at(from), _at(s.hex), "" if m.is_hidden(s.id) else ", not hidden"])
		_note(events)
		if s.is_out():
			return "he fell on the way"
		if verb == "careful":  # Someone new makes him stop and think again. He may still move.
			return ""
	return "" if s.hex == to else "stopped at " + _at(s.hex)


func _expect(words: PackedStringArray) -> void:
	var got := ""
	match words[0]:
		"won", "lost", "going":
			got = m.over if m.over != "" else "going"
			words = PackedStringArray(["the mission", words[0]])
		"alarm":
			got = m.alarm.state if m.alarm else "quiet"
		"marks":
			got = str(marks.size())
		"losses":
			got = str(losses())
		"turns":  # At most.
			got = words[1] if m.turn <= words[1].to_int() else str(m.turn)
		"find":
			got = Finds.state(m)
		"job":
			got = m.job.state if m.job.state != "" else "open"
		_:
			var s := _named(words[0])
			if s == null:
				_wrong("nobody is called " + words[0])
				return
			var is_true: bool = {"hidden": not s.is_out() and Senses.is_hidden(m, s, s.hex, s.is_still(), s.is_low(), false), "exposed": s.exposed, "out": s.is_out(), "down": s.is_down(), "home": s.fate == "home", "standing": not s.is_out(),
					"?": s.group and s.group.mark == "?", "!": s.group and s.group.mark == "!", "unaware": s.group and s.group.mark == ""}.get(words[1], s.hex == _hex(words[1]))
			got = words[1] if is_true else "not so, he is at %s with %d" % [_at(s.hex), s.strength]
	if got != words[1]:
		_wrong("expected %s, but %s" % [" ".join(words), got])


func _end_turn() -> void:
	if _acts == 0 and not (m.job.state == "done" and Job.gets_out(m)):  # Then walking is all there is to do.
		idle.append(m.turn)
	_acts = 0
	for s in m.soldiers:
		if only_known and s.side == Squad.OURS and s.is_there() and m.risks(s.id).values().any(func(list: PackedInt32Array) -> bool: return not list.is_empty()):
			story.append("  Careful, %s:\n%s" % [s.name, "\n".join(_risks(s))])
	story.append("  -- the enemy")
	_note(m.end_turn())
	if m.over == "":
		_head()


func _head() -> void:
	_turn = m.turn
	story.append("== Turn %d%s" % [m.turn, "" if m.alarm == null else ", %s, signs %d%s" % [m.alarm.state, m.alarm.signs, ", reinforcements on turn %d" % m.alarm.due if m.alarm.due >= m.turn else ""]])
	for d: Dictionary in m.objective().get("stray", []):
		story.append("  %s %s at %s" % [d.name, "is held" if d.has("held") else "waits", _at(d.hex)])
	if not m.find.is_empty():
		var it := m.loose_end()
		story.append("  %s at %s: %s" % [it.name, _at(it.hex), it.state])
	for s in m.soldiers:
		if s.is_there() and s.side == Squad.OURS:
			story.append("  %-8s %-8s %2d %s" % [s.name, _at(s.hex), s.strength, "down" if s.is_down() else ("hidden" if Senses.is_hidden(m, s, s.hex, true, true, false) else ("exposed" if s.exposed else "in their red"))])
	for s in m.soldiers:
		if only_known and m.knows_something(s.id):
			story.append("  %s at %s knows something" % [_who(s.id), _at(s.hex)])
	if maps:
		story.append(draw(m, only_known))


## Tells what the first tap would show, and changes nothing: "ask Corin", "ask Corin move 9,8" or "ask Corin shoot #5 9,8" for from there.
func _ask(words: PackedStringArray) -> void:
	var s := _named(words[1]) if words.size() > 1 else null
	if s == null or s.side != Squad.OURS:
		_wrong("ask whom?")
		return
	if words.size() == 2:
		var reach := m.reach(s.id)
		var bands := {"sneak": PackedStringArray(), "walk": PackedStringArray()}
		for hex in reach.hexes:
			if bands.has(reach.pace(hex)):
				bands[reach.pace(hex)].append(_at(hex))
		story.append("  ? %s %s, %d strength, moved %s, acted %s, hidden %s\n    sneak: %s\n    walk: %s" % [s.name, _at(s.hex), s.strength, s.moved, s.acted, m.is_hidden(s.id), " ".join(bands.sneak), " ".join(bands.walk)])
		for action: Dictionary in m.actions(s.id):
			story.append("    %s: %s" % [action.name, "can" if action.problem == "" else "%s. %s" % [action.problem, action.tip]])
		for tag: Dictionary in m.targets(s.id):
			story.append("    shoot %s: %s" % [_who(tag.id), "%d%%, %s" % [tag.chance, tag.why] if tag.problem == "" else tag.problem])
		return
	if words.size() < 4:
		_wrong("ask what?")
		return
	var is_man := words[2] in Plans.BUILT and words[2] not in Plans.ON_GROUND
	var target := -1
	if is_man:
		var other := _named(words[3])
		target = other.id if other else -1
	elif words[2] == "lane" and words.size() > 4:
		target = m.lane_target(_hex(words[3]), words[4].to_int())
	else:
		target = _hex(words[3])
	if target < 0 or (is_man and m.soldiers[target].side == Squad.THEIRS and m.soldiers[target] not in m.known(Squad.OURS)):
		_wrong("nobody you know is there")
		return
	var last := 5 if words[2] == "lane" else 4  # A lane has a direction as well.
	var from := _hex(words[last]) if words.size() > last else -1
	var shown := m.preview(s.id, words[2], target, from)
	if shown.problem != "":
		story.append("  ? %s: %s. %s" % [" ".join(words.slice(1)), shown.problem, shown.tip])
		return
	var lines := PackedStringArray(["  ? %s: %s, hidden there %s, %d%% %s%s" % [" ".join(words.slice(1)), shown.pace, shown.hidden, shown.get("chance", 100), shown.get("why", ""), ", if unseen" if shown.get("if_unseen", 0) == 1 else ""]])
	for one: Dictionary in shown.cackles:
		lines.append("    sets off the geese at %s" % _at(one.at))
	for eye: Dictionary in shown.eyes:
		lines.append("    %s at %s by %s" % ["seen" if eye.sees == 1 else "noticed", _at(eye.at), _who(eye.id)])
	for threat: Dictionary in shown.watchers + shown.threats:
		lines.append("    %s can shoot at him: %d%%%s" % [_who(threat.id), threat.chance, ", on the way" if threat.has("at") else (", but won't know" if threat.get("knows", 1) == 0 else "")])
	if not shown.seen_by.is_empty():
		lines.append("    %s will see him fall" % ", ".join(Array(shown.seen_by).map(func(id: int) -> String: return _who(id))))
	if words[2] in ["move", "distract", "observe", "work", "open", "charge", "leave"]:  # Not the one he is about to take out.
		lines.append_array(_risks(s, shown))
	if not shown.get("smelled_by", PackedInt32Array()).is_empty():
		lines.append("    smelled there by %s" % _who(shown.smelled_by[0]))
	if not shown.hears.is_empty():
		lines.append("    heard by %s" % ", ".join(Array(shown.hears).map(func(id: int) -> String: return _who(id))))
	story.append("\n".join(lines))


## What the screen also warns of: who comes to see him in the enemy's turn, and whom his side lost sight of.
func _risks(s: Squad, plan: Dictionary = {}) -> PackedStringArray:
	var risks := m.risks(s.id, plan)
	var lines := PackedStringArray()
	for id: int in risks.later:
		lines.append("    %s comes to see him in its turn" % _who(id))
	for id: int in risks.smells:
		lines.append("    %s comes to smell him in its turn" % _who(id))
	for id: int in risks.trail:
		lines.append("    %s comes to find his trail in its turn" % _who(id))
	for id: int in risks.tracked:
		lines.append("    %s will see his track" % _who(id))
	for id: int in risks.near:
		lines.append("    %s was close by there, and is out of view now" % _who(id))
	for id: int in risks.lost:
		lines.append("    %s was looking there, and is out of view now" % _who(id))
	return lines


## Writes down what happened, and what changed that isn't told.
func _note(events: Array[Dictionary]) -> void:
	for e in events:
		match e.kind:
			"shot":
				story.append("     %s shoots at %s: %d%%, %s" % [_who(e.id), _who(e.target), e.chance, "%d, %d left" % [e.damage, e.strength] if e.hit == 1 else "missed"])
			"hurt":
				story.append("     %s loses %d, %d left" % [_who(e.id), e.damage, e.strength])
			"down":
				downs += 1
				story.append("     %s is down" % _who(e.id))
			"pinned", "out", "exposed", "hidden", "home", "freed", "ready", "call", "rescued", "too_near", "took":
				story.append("     %s: %s" % [_who(e.get("target", e.id)), e.kind])
			"suppress", "storm", "takedown", "pull", "dragged", "knock_out", "cold", "woke", "grenade", "smoke", "stone", "lane_fires", "blast", "work", "lane", "bell", "load":
				if e.get("id", -1) < 0 or m.soldiers[e.id].side == Squad.THEIRS or story.is_empty() or not story[-1].begins_with("  " + m.soldiers[e.id].name):
					story.append("     %s: %s %s" % [_who(e.id), e.kind, _at(e.get("at", -1))])
			"cackle":
				story.append("     The geese at %s cackle" % _at(e.at))
			"track":
				story.append("     %s sees a track at %s" % [_who(e.id), _at(e.at)])
			"slipped":
				story.append("     %s lets slip where %s" % [_who(e.id), ", ".join(Array(e.about).map(func(id: int) -> String: return "%s is, at %s" % [_who(id), _at(m.soldiers[id].hex)])) if not e.about.is_empty() else "nobody is"])
			"smelled", "trail":
				story.append("     the dog of %s %s %s" % [_who(e.id), "smells" if e.kind == "smelled" else "finds the trail of", _who(e.of)])
			"alarm":
				story.append("     The alarm is now: " + e.state)
			"sign", "wave", "job", "opened":
				story.append("     %s %s" % [e.kind, e.get("signs", e.get("state", ""))])
			"end":
				story.append("== " + ("Won" if e.won == 1 else "Lost"))
		if e.kind in ["storm", "takedown", "pull", "knock_out", "grenade", "smoke", "suppress", "shot", "stone", "charge", "blast", "work", "rescued", "observe", "open", "lane", "bell", "load"] and e.id >= 0 and m.soldiers[e.id].side == Squad.OURS:
			_acts += 1
	for s in m.soldiers:
		if s.side == Squad.OURS or (only_known and not s.is_out() and s not in m.known(Squad.OURS)):
			continue
		if only_known and s.is_out() and _where.get(s.id, -1) < 0:
			continue  # He fell where nobody of yours has ever seen him.
		if _where.get(s.id, s.hex) != s.hex and not s.is_out():
			story.append("     %s goes %s to %s" % [_who(s.id), _at(_where[s.id]), _at(s.hex)])
		_where[s.id] = s.hex
		var mark := s.group.mark if not s.is_out() else "out"
		if _last.get(s.id, "") != mark:
			if mark == "!":
				marks.append({"turn": _turn, "id": s.id})
			wonders += 1 if mark == "?" else 0
			story.append("     %s at %s: %s" % [_who(s.id), _at(s.hex), mark if mark != "" else "calm again"])
		_last[s.id] = mark
	if m.alarm and m.alarm.state != "quiet" and worst != "alarm":
		worst = m.alarm.state
		alarm_turn = _turn if worst == "alarm" else 0


func _who(id: int) -> String:
	return "someone" if id < 0 else (m.soldiers[id].name if m.soldiers[id].side == Squad.OURS else "#%d %s" % [id, m.soldiers[id].name])


## Someone by name, by number as "#5", or by the hex where he is as "12,4".
func _named(word: String) -> Squad:
	if word.begins_with("#"):
		var id := word.substr(1).to_int()
		return m.soldiers[id] if id < m.soldiers.size() else null
	for s in m.soldiers:
		if s.name == word or ("," in word and s.hex == _hex(word) and s.is_there()):
			return s
	return null


func _hex(word: String) -> int:
	return m.level.at(word.get_slice(",", 0).to_int(), word.get_slice(",", 1).to_int())


func _at(hex: int) -> String:
	return "%d,%d" % [m.level.column(hex), m.level.row(hex)] if hex >= 0 else "somewhere"


## A map in letters, four wide for each hex. Yours with three letters, small when hidden. Theirs with their number, and an arrow where they look.
## : and ' are where one sees and notices you. | and - are what you can't walk through. @ is a thing, G a flock of geese, g a quiet one, * where the job is, $ a charge.
## With only_known just the enemies your side sees now, and with a number and a dot where it saw one before.
static func draw(m: Mission, only_known: bool = false) -> String:
	var level := m.level
	var red := {}
	var who := {}
	var tanks := {}
	var known := m.known(Squad.OURS)
	for s in m.soldiers:
		if only_known and s.side == Squad.THEIRS and s not in known:
			continue
		if s.type.is_tank:
			for hex in Tank.hexes(level, s, s.hex):
				tanks[hex] = true
		if s.is_there():
			who[s.hex] = s
		if s.side == Squad.THEIRS and not s.is_out():
			var it := Senses.red(m, s)
			for hex: int in it.light:
				red[hex] = red.get(hex, "'")
			for hex: int in it.dark:
				red[hex] = ":"
	var goal: PackedInt32Array = m.objective().hexes if only_known else Job.hexes(m)
	var before := {}
	if only_known:
		for old: Dictionary in m.remembered():
			before[old.hex] = old.id
	var rows := PackedStringArray(["     " + "".join(range(level.cols).map(func(c: int) -> String: return "%-4d" % c))])
	for r in level.rows:
		var row := "%-4d%s" % [r, "  " if r & 1 else ""]
		var under := " ".repeat(level.cols * 4 + 8).split("")
		for c in level.cols:
			var hex := level.at(c, r)
			var ground: String = "@" if not level.can_stand(hex) and level.ground[hex] != "water" else GROUND.get(level.ground[hex], ".")
			if Geese.is_flock(m, hex):
				ground = "G" if hex in Geese.ready(m) else "g"
			if hex in goal and level.can_stand(hex):
				ground = "*"
			if m.charges.any(func(charge: Dictionary) -> bool: return charge.hex == hex):
				ground = "$"
			var text: String = red.get(hex, " ") + ("T" if tanks.has(hex) else ground) + " "
			if before.has(hex) and not who.has(hex):
				text = "%-3s" % ("%d." % before[hex])
			if who.has(hex):
				var s: Squad = who[hex]
				text = "%-3s" % s.name.left(3)
				if s.side == Squad.THEIRS:
					text = "%-3s" % ("%d%s" % [s.id, "!" if s.group.mark == "!" else ("?" if s.group.mark == "?" else ARROWS[s.facing])])
				elif Senses.is_hidden(m, s, s.hex, s.is_still(), s.is_low(), false):
					text = text.to_lower()
			for d in 3:
				var to := level._neighbour(hex, d)
				if to >= 0 and not level.between(hex, to).is_empty():
					if d == 0:
						text += "|"
					else:
						under[4 + 4 * c + (2 if r & 1 else 0) + (2 if d == 1 else 0)] = "-"
			row += "%-4s" % text
		rows.append(row.rstrip(" "))
		var marks_under := "".join(under).rstrip(" ")
		if marks_under != "":
			rows.append(marks_under)
	return "\n".join(rows)
