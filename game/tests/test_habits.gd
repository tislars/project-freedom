extends TestSuite
## They learn (design, section 9): what counts as a habit, and what the enemy has prepared for it in each mission that you reach by winning.

const MISSIONS: Array[String] = ["ostrel", "orrin", "corvane", "wendrel", "brannock"]
const PLACED: Array[String] = [Habits.PAIRS, Habits.OLD_HAND, Habits.LOOKS]  ## Those that are placed by hand for each set.

## A way for one man who sneaks to the job, one hex for each turn, and is never noticed. He touches nobody. For what the written ways don't show.
const UNSEEN := {
	"ostrel 1 pairs wood": "9,14 9,14 9,9 13,4 17,1 23,2 28,3 27,6 27,6",
	"orrin 1 pairs east": "36,18 35,17 33,14 30,13 27,13 27,17 27,17 26,17 25,16 25,16",
	"corvane 0 pairs south": "22,25 19,25 15,26 11,23 12,18 14,15 18,13 23,13 23,13",
	"corvane 1 pairs south": "22,25 21,24 16,24 11,23 12,19 13,17 18,18 22,19 27,19 27,15 24,13 24,13",
	"wendrel 0 pairs west": "2,11 3,16 4,18 6,22 12,22 18,22 20,17 21,11 21,11 20,7 20,7",
	"wendrel 0 pairs east": "35,3 34,4 31,8 27,5 23,6 19,7 19,8 19,8 19,8 20,7 20,7",
	"brannock 0 pairs west": "2,17 0,13 2,8 7,8 12,8 16,6 19,7 18,11 19,11 19,11",
	"brannock 1 pairs west": "6,18 5,19 10,20 13,16 17,15 19,11 19,11",
	"corvane 1 looks south": "22,24 17,23 13,21 11,18 14,17 17,13 22,13 24,13 24,13",
	"wendrel 1 looks west": "2,9 2,9 2,11 3,12 4,18 4,21 10,22 16,22 19,21 18,17 19,11 21,7 21,7",
}


## A field with one of everything of yours, and a target far away from the rest.
static func field() -> Mission:
	var m := Mission.on(Level.from_data({"name": "Test", "cols": 40, "rows": 14}), 1)
	for type: String in ["scout", "rifleman", "gunner", "engineer"]:
		m.add(Squad.OURS, type, m.level.at(4, 2 + m.soldiers.size() * 3), 0)
	return m


## A mission in which yours did this: action -> how often.
static func after(did: Dictionary) -> Mission:
	var m := field()
	m.did = did
	return m


static func filled(id: String, set_number: int, habit: String = "", start: String = "") -> Dictionary:
	var it := Setup.fill(Setup.read(id), 1, {"set": set_number, "start": start})
	if habit != "":
		Habits.adapt(it, habit)
	return it


static func named(data: Dictionary, name: String) -> Dictionary:
	return data.enemies.filter(func(d: Dictionary) -> bool: return d.name == name)[0]


## One enemy right before the soldier who acts, who looks away.
func done(who: int, action: String, skill: String = "") -> Mission:
	var m := field()
	var s := m.soldiers[who]
	if skill != "":
		s.learn(skill)
	var other := m.add(Squad.THEIRS, "enemy_rifleman", m.level._neighbour(s.hex, 0), 0)
	m.look_round()
	same(m.act(who, action, other.hex if action in Plans.ON_GROUND else other.id).is_empty(), false, "he can: " + action)
	return m


# What counts.


func test_what_yours_do_is_counted() -> void:
	for one: Array in [[0, "takedown"], [0, "knife", "knife"], [0, "pull", "pull"], [1, "knock_out"], [0, "distract"], [1, "shoot"], [1, "storm"], [1, "grenades"], [2, "suppress"]]:
		var m := done(one[0], one[1], one[2] if one.size() > 2 else "")
		same(m.did, {one[1]: 1}, "counted once")


func test_only_what_was_done_counts() -> void:
	var m := field()
	m.act(1, "storm", 0)
	same(m.did, {}, "what can't be done doesn't")
	var enemy := m.add(Squad.THEIRS, "enemy_rifleman", m.level._neighbour(m.soldiers[1].hex, 0), 3)
	m.is_open = true
	m.act_now(enemy, "shoot", 1)
	same(m.did, {}, "nor what the enemy does")


func test_a_man_is_taken_once() -> void:
	var m := done(1, "knock_out")
	m.soldiers[1].start_turn()
	m.act(1, "knock_out", 4)
	same([m.soldiers[4].is_out(), m.did], [true, {"knock_out": 1}], "to finish who is out cold is no second man")


func test_what_goes_off_counts_when_it_does() -> void:
	var m := field()
	m.act(3, "charge", m.level._neighbour(m.soldiers[3].hex, 0))
	same(Habits._times(m, Habits._about(Habits.SOONER).deeds), 0, "a charge that lies there is silent")
	m.end_turn()
	m.act(3, "set_off", m.charges[0].hex)
	same(Habits._times(m, Habits._about(Habits.SOONER).deeds), 1, "it counts when it goes off, once")
	m = field()
	m.charges.append({"hex": m.level.at(20, 5), "turn": 0, "job": 0, "fuse": 1, "id": 3})
	m.end_turn()
	same(m.did, {"blast": 1}, "also by itself")
	m = field()
	var enemy := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(20, 5), 0)
	m.traps.append({"hex": enemy.hex, "id": 1})
	Skills.spring(m, enemy)
	same(m.did, {"trap_fires": 1}, "a tripwire")
	enemy = m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(22, 5), 0)
	Deeds._fire_lane(m, m.soldiers[2], enemy)
	same(m.did, {"trap_fires": 1, "lane_fires": 1}, "a fire lane")


func test_the_big_charge_is_no_habit() -> void:
	var m := Mission.from_data({"name": "Test", "win": {"kind": "blow_up", "place": "spot"}, "soldiers": [{"name": "Marek", "type": "engineer", "hex": [3, 3], "facing": 0}, {"name": "Vale", "type": "rifleman", "hex": [30, 9], "facing": 0}], "enemies": []}, 1,
			Level.from_data({"name": "Test", "cols": 40, "rows": 14, "places": [{"id": "spot", "hexes": [[4, 3]]}], "edges": [{"id": "east", "hexes": [[39, 5]]}]}))
	m.charges.append({"hex": m.level.at(4, 3), "turn": 0, "job": 1})
	yes(not m.act(1, "set_off", m.level.at(4, 3)).is_empty(), "it goes off")
	same([m.job.state, m.did.get("blast", 0), Habits.of(m)], ["done", 0, Habits.LOOKS], "that was the job")


func test_the_count_is_saved() -> void:
	var m := done(0, "takedown")
	var data: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	same(Mission.from_dict(data, m.level).did, {"takedown": 1}, "after JSON, in whole numbers")
	data.erase("did")
	same(Mission.from_dict(data, m.level).did, {}, "an older save has none")


# Which habit it is.


func test_one_stone_is_no_habit() -> void:
	for want: Array in [
			[{}, Habits.LOOKS, "touched nobody"], [{"observe": 4, "open": 1, "work": 2}, Habits.LOOKS, "that is no attack"], [{"distract": 1}, Habits.LOOKS, "nor is a stone"],
			[{"takedown": 1}, "", "one man"], [{"takedown": 1, "distract": 1, "shoot": 4}, "", "a bit of everything"], [{"shoot": 4}, "", "a few shots"], [{"cut_down": 1}, Habits.LOOKS, "a hedge is nobody"],
			[{"takedown": 1, "knock_out": 1}, Habits.PAIRS, "two men, in any way"], [{"pull": 1, "knife": 1}, Habits.PAIRS, "also as a veteran"],
			[{"distract": 2}, Habits.OLD_HAND, "two stones"], [{"distract": 2, "takedown": 1}, Habits.OLD_HAND, "with one man"],
			[{"shoot": 2, "storm": 1, "grenades": 1, "suppress": 1}, Habits.SOONER, "five attacks"], [{"blast": 2, "trap_fires": 1, "lane_fires": 2}, Habits.SOONER, "also what went off"]]:
		same(Habits.of(after(want[0])), want[1], want[2])


## Each is weighed by how often it takes to be a habit. When they are equal the order of the table counts: men, stones, shots.
func test_what_you_did_most() -> void:
	for want: Array in [
			[{"takedown": 3, "shoot": 5}, Habits.PAIRS, "three men are more than five shots"], [{"takedown": 2, "shoot": 6}, Habits.SOONER, "six shots are more than two men"],
			[{"takedown": 2, "distract": 3}, Habits.OLD_HAND, "three stones for two men"],
			[{"distract": 2, "takedown": 2, "shoot": 5}, Habits.PAIRS, "all equal: men first"], [{"shoot": 5, "distract": 2}, Habits.OLD_HAND, "then stones"]]:
		same(Habits.of(after(want[0])), want[1], want[2])


func test_the_words() -> void:
	same(Habits.words(""), "", "no habit")
	same(Habits.words("piano"), "", "one that isn't there")
	for habit: String in PLACED + [Habits.SOONER] as Array[String]:
		yes(Habits.words(habit).ends_with(".") and Habits.words(habit).length() <= 60, "one short text: " + habit)


# What they change.


func test_nothing_prepared_changes_nothing() -> void:
	for habit: String in ["", "piano"] + PLACED:
		var it := Setup.fill(Setup.read("test_yard"), 1)
		var before := JSON.stringify(it)
		same([Habits.adapt(it, habit), JSON.stringify(it) == before], [false, true], "'%s'" % habit)
	for alarm: Dictionary in [{}, {"alarm": {}}, {"alarm": {"wave": []}}]:
		var it := {"enemies": []}.merged(alarm)
		var before := JSON.stringify(it)
		same([Habits.adapt(it, Habits.SOONER), JSON.stringify(it) == before], [false, true], "nobody who could come sooner")


func test_a_turn_sooner_also_after_a_rest() -> void:
	var it := filled("ostrel", 0)
	yes(Habits.adapt(it, Habits.SOONER), "they can")
	same(int(it.alarm.early), 1, "a turn")
	it = filled("ostrel", 0)
	it.alarm.merge(Campaign.story.rest, true)
	Habits.adapt(it, Habits.SOONER)
	same([int(it.alarm.early), int(it.alarm.signs)], [2, 1], "it adds up")
	var m := Mission.from_data(it, 1)
	m.alarm._raise(m)
	same(m.alarm.due, 1 + int(Alarm.numbers.wave) - 2, "and so they come")


func test_every_set_is_ready_for_every_habit() -> void:
	for id in MISSIONS:
		var data := Setup.read(id)
		var raw := JSON.stringify(data)
		yes(Setup.sets(id) >= 2, id + ": more than one set")
		for i in Setup.sets(id):
			for habit: String in PLACED + [Habits.SOONER] as Array[String]:
				var what := "%s %d %s: " % [id, i, habit]
				var before := Setup.fill(data, 1, {"set": i})
				var it := Setup.fill(data, 1, {"set": i})
				yes(Habits.adapt(it, habit), what + "prepared")
				yes(JSON.stringify(it) != JSON.stringify(before), what + "something is different")
				same(JSON.stringify(data) == raw, true, what + "the data itself stays as it was")
				_check(what, id, before, it)


## The rules for a mission map, for one that has changed.
func _check(what: String, id: String, before: Dictionary, it: Dictionary) -> void:
	same(it.enemies.size(), before.enemies.size(), what + "as many men")
	yes(it.enemies.filter(func(d: Dictionary) -> bool: return d.has("stays")).size() <= 2, what + "at most two old hands")
	for i: int in it.enemies.size():
		var d: Dictionary = it.enemies[i]
		var was: Dictionary = before.enemies[i]
		same([d.name, d.type, d.get("tells", false), d.get("slips", ""), d.get("role", "")], [was.name, was.type, was.get("tells", false), was.get("slips", ""), was.get("role", "")], what + "he is who he was")
		yes(not d.has("stays") or d.type == "enemy_rifleman" and not d.has("route") and not d.has("role") and not d.has("tells"), what + "can be an old hand")
		yes(not (d.has("route") and d.has("looks")), what + "a round or a post")
		yes(not d.has("looks") or d.looks[0] == d.facing or before.enemies[i].get("looks", []) == d.looks, what + "he looks first where he looked")
	var m := Mission.from_data(it, 1)
	yes(m.groups.size() <= 9, what + "at most 9 groups")
	var used := {}
	for s in m.soldiers:
		yes(m.level.can_stand(s.hex) and not used.has(s.hex), what + "%s stands on a free hex" % s.name)
		used[s.hex] = true
		if s.alarm_post.x >= 0:
			yes(m.level.can_stand(s.alarm_post.x), what + "a free alarm post")
		if s.route.is_empty():
			continue
		same(s.route[0].x, s.hex, what + "a patrol starts at its first stop")
		for i in s.route.size():
			var to := s.route[(i + 1) % s.route.size()].x
			var nobody := PackedByteArray()
			nobody.resize(m.level.count)
			yes(m.level.can_stand(to) and (to == s.route[i].x or Reach.find(m.level, s.route[i].x, s.type.speed, 0, nobody).has(to)), what + "stop %d of %s is one turn further" % [i + 1, s.name])
	for start in Setup.starts(id):
		same(_seen(it, id, start.id).filter(func(one: String) -> bool: return one not in _seen(before, id, start.id)), [], what + "nobody new sees who starts in the " + start.id)


## Who of yours is in someone's red as it begins, from a start: he could notice or see him there.
static func _seen(it: Dictionary, id: String, start: String) -> Array:
	var data := it.duplicate(true)
	var hexes: Array = Setup.read(id).starts.filter(func(d: Dictionary) -> bool: return d.id == start)[0].hexes
	var m := Mission.from_data(data, 1)
	var list := []
	for hex: Array in hexes:
		for s in m.soldiers:
			if s.side == Squad.THEIRS and Senses.perceives(m, s, m.level.at(int(hex[0]), int(hex[1])), false, false) != Senses.NOTHING:
				list.append("%s by %s" % [hex, s.name])
	return list


## One guard joins one patrol. The two are where their data says every turn, next to each other, and neither is in the other's way.
func test_a_pair_walks_together() -> void:
	for id in MISSIONS:
		for i in Setup.sets(id):
			var what := "%s %d: " % [id, i]
			var before := filled(id, i)
			var it := filled(id, i, Habits.PAIRS)
			var m := Mission.from_data(it, 1)
			same(m.groups.size(), Mission.from_data(before, 1).groups.size() - 1, what + "one group less")
			var pairs := m.groups.values().filter(func(g: Group) -> bool: return m.soldiers.filter(func(s: Squad) -> bool: return s.group == g).size() == 2)
			same(pairs.size(), 1, what + "one pair")
			var two := m.soldiers.filter(func(s: Squad) -> bool: return s.group == pairs[0])
			same(two.filter(func(s: Squad) -> bool: return named(before, s.name).has("route")).size(), 1, what + "a patrol and who stood guard")
			same(two[0].route.size(), two[1].route.size(), what + "as many stops")
			m.win = {}
			for s in m.soldiers:
				if s.side == Squad.OURS:
					s.fate = "home"
			for t in two[0].route.size() * 2 + 1:
				for s: Squad in two:
					same(s.hex, s.route[t % s.route.size()].x, what + "turn %d, %s is at his stop" % [t + 1, s.name])
				yes(m.level.distance(two[0].hex, two[1].hex) == 1, what + "turn %d: side by side" % (t + 1))
				m.end_turn()
			yes(two.all(func(s: Squad) -> bool: return s.group.mark == ""), what + "nothing disturbs them")


func test_an_old_hand_and_who_looks_round() -> void:
	for id in MISSIONS:
		for i in Setup.sets(id):
			var before := filled(id, i)
			for habit: String in [Habits.OLD_HAND, Habits.LOOKS]:
				var it := filled(id, i, habit)
				var changed := range(it.enemies.size()).filter(func(n: int) -> bool: return JSON.stringify(it.enemies[n]) != JSON.stringify(before.enemies[n]))
				same(changed.size(), 1, "%s %d %s: one man" % [id, i, habit])
				var now: Dictionary = it.enemies[changed[0]]
				var was: Dictionary = before.enemies[changed[0]]
				yes(not was.has("route") and not was.has("role"), "who stood guard")
				if habit == Habits.OLD_HAND:
					yes(now.stays and not was.has("stays"), "%s %d: an ordinary man before" % [id, i])
				else:
					var ways := func(d: Dictionary) -> int: return d.get("looks", [d.facing]).reduce(func(all: Dictionary, f: float) -> Dictionary: return all.merged({int(f): true}), {}).size()
					yes(ways.call(now) > ways.call(was), "%s %d: he looks more ways" % [id, i])


func test_a_stone_does_not_move_him() -> void:
	for id in MISSIONS:
		for i in Setup.sets(id):
			var name: String = Setup.read(id).sets[i].learned.old_hand[0].name
			for habit: String in ["", Habits.OLD_HAND]:
				var m := Mission.from_data(filled(id, i, habit), 1)
				var man: Squad = m.soldiers.filter(func(s: Squad) -> bool: return s.name == name)[0]
				Notice.suspect(m, man.group, man.hex)
				same(man.errand, "" if habit != "" else "go", "%s %d '%s': %s" % [id, i, habit, name])


## A quiet way that touches nobody. The ways in tests/routes/ have the others.
func test_there_is_still_a_way_in() -> void:
	for key: String in UNSEEN:
		var at := key.split(" ")
		var m := Mission.from_data(filled(at[0], at[1].to_int(), at[2], at[3]), 1)
		var man := m.soldiers[4 if at[0] in ["orrin", "corvane", "brannock"] else 0]
		for word in (UNSEEN[key] as String).split(" "):
			var hex := m.level.at(word.get_slice(",", 0).to_int(), word.get_slice(",", 1).to_int())
			if hex != man.hex:
				same(m.preview(man.id, "move", hex).get("pace", ""), "sneak", "%s: he sneaks to %s" % [key, word])
				m.move(man.id, hex)
			if m.win.kind == "blow_up" and m.preview(man.id, "work", hex).problem == "":
				m.act(man.id, "work", hex)
			m.end_turn()
			same(m.groups.values().filter(func(g: Group) -> bool: return g.mark != "").size(), 0, "%s: nobody notices him at %s" % [key, word])
		yes(m.job.state == "done" or m.charges.any(func(c: Dictionary) -> bool: return c.job == 1), key + ": the job is done, or only has to go off")


## The written quiet way still works as it is, also when they learnt something else. But for the two sets where a man looks round at the wrong moment: they have a way above.
func test_the_quiet_ways_still_work() -> void:
	for id in MISSIONS:
		for i in Setup.sets(id):
			for habit: String in [Habits.OLD_HAND, Habits.SOONER, Habits.LOOKS]:
				if UNSEEN.keys().any(func(key: String) -> bool: return key.begins_with("%s %d %s" % [id, i, habit])):
					continue
				var text := FileAccess.get_file_as_string(Route.file_of(id, i, "quiet"))
				var start := "" if "\nstart " not in text else text.get_slice("\nstart ", 1).get_slice("\n", 0)
				var route := Route.on(Mission.from_data(filled(id, i, habit, start), 1), text)
				same([route.problems.size(), route.won(), route.losses()], [0, true, 0], "%s %d %s: %s" % [id, i, habit, route.summary()])


func test_the_same_seed_gives_the_same_game() -> void:
	for habit: String in PLACED + [Habits.SOONER] as Array[String]:
		var stories := []
		for again in 2:
			var m := Mission.from_data(filled("orrin", 1, habit), 7)
			for t in 6:
				for s in Commander.order(m):
					if m.over == "" and not s.is_out():
						Commander.play(m, s)
				m.end_turn()
			stories.append(JSON.stringify(m.to_dict()))
		same(stories[0] == stories[1], true, habit)
