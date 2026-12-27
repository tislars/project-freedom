extends TestSuite
## The borrowed coat (ADR-101): from afar he is one of them, near by they look twice.


## Corin stands behind a guard at (12,5) who looks west, with a fallen man beside him. With `worn` he has that coat on already.
static func fresh(worn: bool = false, parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 30, "rows": 14}
	data.merge(parts)
	var m := Mission.on(Level.from_data(data), 1)
	m.coat = "" if worn else "scout"
	m.add(Squad.OURS, "scout", m.level.at(20, 5), 0, "Corin").coat = worn
	m.add(Squad.OURS, "rifleman", m.level.at(22, 11), 0, "Harker")
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 5), 3)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(21, 5), 3)
	m.look_round()
	m.soldiers[3].strength = 0
	return m


## Corin in the coat, so many hexes in front of the guard.
static func before_him(far: int, parts: Dictionary = {}) -> Mission:
	var m := fresh(true, parts)
	m.soldiers[0].hex = m.level.at(12 - far, 5)
	return m


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


static func names(m: Mission, soldier: int) -> Array:
	return m.actions(soldier).map(func(one: Dictionary) -> String: return one.action)


static func again(m: Mission) -> Mission:
	return Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)


func test_he_takes_the_coat_of_a_fallen_enemy() -> void:
	var m := fresh()
	yes("coat" in names(m, 0) and "coat_off" not in names(m, 0), "it is in the bar")
	yes("coat" not in names(m, 1), "not for a rifleman")
	same(Array(m.places(0, "coat")), [m.level.at(21, 5)], "from the man beside him")
	var shown := m.preview(0, "coat", m.level.at(21, 5))
	same([shown.problem, shown.noise], ["", []], "without a sound")
	var events := m.act(0, "coat", m.level.at(21, 5))
	same(events, [{"kind": "coat", "id": 0, "at": m.level.at(21, 5), "on": 1}], "it is told")
	yes(m.soldiers[0].coat and m.soldiers[0].acted, "it takes his action")
	m.end_turn()
	yes("coat" not in names(m, 0) and "coat_off" in names(m, 0), "one coat for each mission")


func test_only_next_to_a_man_he_saw_fall() -> void:
	var m := fresh()
	m.soldiers[0].hex = m.level.at(18, 5)
	yes("coat" not in names(m, 0), "too far away")
	same(m.preview(0, "coat", m.level.at(21, 5)).problem, "Not here", "and it can't be done")
	same(Array(m.places(0, "coat", m.level.at(20, 5))), [m.level.at(21, 5)], "from where he may go")
	m.soldiers[0].hex = m.level.at(20, 5)
	m.soldiers[3].spotted = false
	yes("coat" not in names(m, 0), "nothing tells of a man who fell out of view")
	m.soldiers[3].spotted = true
	m.soldiers[3].strength = 6
	m.soldiers[3].cold = 9
	yes("coat" not in names(m, 0), "who is out cold keeps his")
	m = fresh()
	m.coat = ""
	yes("coat" not in names(m, 0) and m.act(0, "coat", m.level.at(21, 5)).is_empty(), "nor in a mission without one")


func test_what_they_make_of_him() -> void:
	for far in range(1, 10):
		var m := before_him(far)
		var want := Senses.NOTICED if far <= 4 else Senses.NOTHING
		same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), want, "%d away" % far)
		same(m.is_hidden(0), far > 4, "what you are told, %d away" % far)
	var m := before_him(6)
	m.soldiers[0].coat = false
	same(m.is_hidden(0), false, "without it he is noticed there")


func test_at_night_away_from_the_lamps_it_brings_little() -> void:
	var m := before_him(3, {"time": "night"})
	same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), Senses.NOTICED, "in the dark, near by")
	m = before_him(6, {"time": "night"})
	same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), Senses.NOTHING, "nobody sees that far there anyway")


func test_an_old_hand_always_knows() -> void:
	for far: int in [2, 7]:
		var m := before_him(far)
		m.soldiers[2].stays = true
		same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), Senses.SEEN if far <= 4 else Senses.NOTICED, "%d away" % far)
	var m := before_him(2)
	m.soldiers[2].stays = true
	yes("coat" in kinds(m.end_turn()) and m.soldiers[0].exposed and not m.soldiers[0].coat, "he sees through it, and it is gone")


func test_who_knows_that_you_are_there_is_not_fooled() -> void:
	var m := before_him(7)
	m.soldiers[2].group.mark = "!"
	same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), Senses.SEEN, "he looks at everyone")


## Near by he gets a ?, and when he has reason to look again in a later turn he knows.
func test_the_second_time_they_know() -> void:
	var m := before_him(3)
	m.end_turn()
	same([m.soldiers[2].group.mark, m.soldiers[0].coat, m.soldiers[0].exposed], ["?", true, false], "he looks twice")
	m.soldiers[2].pinned = Squad.PINNED  # So that he stays where he is.
	m.end_turn()
	same([m.soldiers[2].group.mark, m.soldiers[0].coat], ["!", false], "then he knows")


func test_he_walks_and_never_sneaks() -> void:
	var m := fresh(true)
	var reach := m.reach(0)
	yes(Array(reach.hexes).all(func(hex: int) -> bool: return reach.pace(hex) == "walk"), "no step is a sneak")
	same(reach.steps[reach.hexes[-1]], 12, "as far as ever")
	var shown := m.preview(0, "move", m.level.at(16, 5))
	same([shown.pace, Array(shown.hears), shown.hidden], ["walk", [2], 0], "they hear him within 4 hexes, and turn round")
	same([m.preview(0, "move", m.level.at(17, 5)).hears, m.preview(0, "move", m.level.at(17, 5)).hidden], [[], 1], "not further away")


func test_past_a_guard_in_the_open() -> void:
	var m := fresh(true)
	m.soldiers[0].hex = m.level.at(6, 11)
	var shown := m.preview(0, "move", m.level.at(5, 3))
	same([Array(shown.eyes), shown.hidden], [[], 1], "nobody looks up from 5 hexes and more")
	var events := m.move(0, m.level.at(5, 3))
	yes("mark" not in kinds(events) and m.soldiers[0].coat, "and so it goes")
	m = fresh(true)
	m.soldiers[0].coat = false
	m.soldiers[0].hex = m.level.at(6, 11)
	yes(not m.preview(0, "move", m.level.at(5, 3)).eyes.is_empty(), "without it he is noticed")


func test_an_attack_ends_it() -> void:
	var m := before_him(6)
	var shown := m.preview(0, "shoot", 2)
	same([shown.problem, shown.chance, shown.if_unseen if shown.has("if_unseen") else 0], ["", 75, 0], "no ambush from a coat")
	var events := m.act(0, "shoot", 2)
	yes(kinds(events)[0] == "coat" and events[0].on == 0 and not m.soldiers[0].coat, "it is gone first")


func test_after_a_takedown_he_is_himself_again() -> void:
	var m := fresh(true)
	m.soldiers[0].hex = m.level.at(13, 5)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(19, 5), 3)
	m.look_round()
	yes(m.is_hidden(0), "one behind him looks his way, from 6 hexes")
	same([m.preview(0, "takedown", 2).problem, m.preview(0, "takedown", 2).hidden], ["", 0], "he can take the guard, but is seen then")
	m.act(0, "takedown", 2)
	yes(not m.soldiers[0].coat and not m.is_hidden(0), "and so it is")


func test_he_can_take_it_off() -> void:
	var m := before_him(6)
	same(m.preview(0, "coat_off", m.soldiers[0].hex).hidden, 0, "the preview says what they see then")
	same(m.act(0, "coat_off", m.soldiers[0].hex), [{"kind": "coat", "id": 0, "at": m.soldiers[0].hex, "on": 0}], "off")
	m.end_turn()
	yes("coat_off" not in names(m, 0) and m.reach(0).pace(m.level.at(5, 5)) == "sneak", "and he sneaks again")


func test_the_alarm_ends_it() -> void:
	var m := fresh(true)
	m.alarm = Alarm.from_data({}, m.level)
	Notice.know(m, m.soldiers[2].group, m.level.at(2, 2))
	yes("coat" in kinds(m.end_turn()) and m.alarm.is_on() and not m.soldiers[0].coat, "they look everyone in the face")
	m = fresh()
	m.alarm = Alarm.from_data({}, m.level)
	Notice.know(m, m.soldiers[2].group, m.level.at(2, 2))
	m.end_turn()
	same(m.preview(0, "coat", m.level.at(21, 5)).problem, "Too late", "and nobody puts one on")


func test_his_red_is_smaller() -> void:
	var m := before_him(6)
	var all := m.red(2)
	var his := m.red(2, -1, 0)
	yes(not all.dark.is_empty() and Array(his.dark).is_empty(), "nobody knows him at once")
	yes(Array(his.light).all(func(hex: int) -> bool: return m.level.distance(hex, m.soldiers[2].hex) <= 4) and his.light.size() == all.dark.size(), "only near by they notice him")
	same(m.red(2, -1, 1), all, "for a friend it is as it was")


func test_a_preview_agrees_with_what_happens() -> void:
	for hex: Array in [[13, 4], [9, 9], [6, 6], [4, 5], [17, 6]]:
		var m := before_him(6)
		m.soldiers[0].hex = m.level.at(6, 9)
		var to := m.level.at(hex[0], hex[1])
		var shown := m.preview(0, "move", to)
		if shown.problem == "":
			m.move(0, to)
			same(m.is_hidden(0), shown.hidden == 1, "to %s" % [hex])


func test_an_officer_knows_his_men() -> void:
	for far: int in [2, 7]:
		var m := before_him(far)
		m.soldiers[2].type = SquadType.all.enemy_officer
		same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), Senses.SEEN if far <= 4 else Senses.NOTICED, "%d away" % far)
		same(m.red(2, -1, 0), m.red(2), "and his red is as it was")


func test_a_dog_smells_him_in_any_coat() -> void:
	var m := fresh(true)
	m.soldiers[2].type = SquadType.all.enemy_handler
	m.soldiers[0].hex = m.level.at(17, 5)
	var shown := m.preview(0, "move", m.level.at(15, 5))
	same(Array(shown.smelled_by), [2], "the preview says so")
	yes("smelled" in kinds(m.move(0, m.level.at(15, 5))) and m.soldiers[2].group.mark == "?" and m.soldiers[0].coat, "it doesn't look at coats, and he comes to see")
	m = fresh(true)
	m.soldiers[2].type = SquadType.all.enemy_handler
	m.soldiers[0].hex = m.level.at(20, 9)
	m.move(0, m.level.at(18, 5))
	same(m.trails.map(func(one: Dictionary) -> int: return int(one.id)), [0], "and he walks, so he leaves a trail")


func test_in_the_fog_it_only_helps_at_5_and_6() -> void:
	for far in range(3, 9):
		var m := before_him(far)
		m.day = Day.named("fog")
		same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), Senses.NOTICED if far <= 4 else Senses.NOTHING, "in it, %d away" % far)
		m.soldiers[0].coat = false
		same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]) != Senses.NOTHING, far <= 6, "without it, %d away" % far)


func test_in_the_rain_nobody_hears_him_but_his_track_tells() -> void:
	var m := fresh(true, {"ground": [{"kind": "crops", "points": [[0, 0], [3000, 0], [3000, 2000], [0, 2000]]}]})
	m.day = Day.named("rain")
	var shown := m.preview(0, "move", m.level.at(16, 5))
	same([Array(shown.hears), shown.hidden], [[], 1], "behind him he isn't heard")
	yes(not Tracks.of(m, shown.path).is_empty(), "but he leaves a track as anyone")


func test_smoke_hides_him_near_by_too() -> void:
	var m := before_him(4)
	m.smokes.append(Smoke._cloud(m, m.level.at(10, 5)))
	same(Senses.perceives_now(m, m.soldiers[2], m.soldiers[0]), Senses.NOTHING, "nobody looks through it")
	m = before_him(6)
	var both := m.red(2, m.level.at(10, 5), 0)
	yes(both.dark.is_empty() and both.light.size() < m.red(2, -1, 0).light.size(), "a preview of smoke counts with the coat")


func test_he_puts_out_a_lamp_in_it() -> void:
	var m := fresh(true, {"time": "night", "things": [{"kind": "lamp", "x": 3280, "y": 775}]})
	var lamps := m.level.lamps.keys()
	yes(not lamps.is_empty(), "there is a lamp")
	if lamps.is_empty():
		return
	m.soldiers[0].hex = lamps[0] if m.level.can_stand(lamps[0]) else Array(m.level.next.slice(lamps[0] * 6, lamps[0] * 6 + 6)).filter(func(hex: int) -> bool: return hex >= 0 and m.level.can_stand(hex))[0]
	yes("lamp" in kinds(m.act(0, "use", lamps[0])) and m.soldiers[0].coat, "one of them would, so it stays on")


## The coat goes before the two blows, so that the screen shows those side by side.
func test_together_ends_it_first() -> void:
	var m := fresh(true)
	m.soldiers[0].hex = m.level.at(13, 5)
	m.soldiers[3].strength = 6
	m.soldiers[1].hex = m.level.at(22, 5)
	m.look_round()
	var with := m.pairs(0, "takedown", 2)
	yes(not with.is_empty(), "they can")
	if with.is_empty():
		return
	same(kinds(m.act_together(0, "takedown", 2, with[0])).slice(0, 3), ["coat", "together", "takedown"], "then both at once")
	yes(not m.soldiers[0].coat, "and it is gone")


func test_whoever_is_the_scout_can_wear_it() -> void:
	var m := fresh()
	m.soldiers[0].name = "Tove"
	m.soldiers[0].quirk = "ears"
	m.soldiers[0].ears = 4
	yes("coat" in names(m, 0), "it goes by his type")
	m.act(0, "coat", m.level.at(21, 5))
	same([m.soldiers[0].coat, m.soldiers[0].ears, m.soldiers[0].sneak()], [true, 4, 0], "and Tove hears as well in it")


## An old hand sees through it halfway: from there on the others see him for who he is, and the preview says so.
func test_who_else_sees_him_after_an_old_hand() -> void:
	var m := fresh(true)
	var other := m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 11), 3)
	m.look_round()
	var path := PackedInt32Array(range(1, 9).map(func(row: int) -> int: return m.level.at(8, row)))
	var seen := func(id: int) -> Array: return Plans._eyes(m, m.soldiers[0], path, "walk").filter(func(eye: Dictionary) -> bool: return eye.id == id)
	var before: int = seen.call(other.id).size()
	m.soldiers[2].stays = true
	yes(seen.call(2).any(func(eye: Dictionary) -> bool: return eye.sees == 1), "the old hand knows him")
	yes(seen.call(other.id).size() > before, "from there on the other guard looks up from further away")
	m.soldiers[0].hex = path[0]
	m._events = []
	Deeds.walk(m, m.soldiers[0], path, "walk")
	Notice.settle(m)
	yes(not m.soldiers[0].coat and other.group.mark != "", "and so it goes")


func test_it_is_saved() -> void:
	var m := again(fresh())
	same([m.coat, m.soldiers[0].coat], ["scout", false], "the coat that can be had")
	m = again(before_him(6))
	same([m.coat, m.soldiers[0].coat], ["", true], "and the one he wears")
	var old := m.to_dict()
	old.erase("coat")
	old.soldiers.map(func(one: Dictionary) -> void: one.erase("coat"))
	same(Mission.from_dict(JSON.parse_string(JSON.stringify(old)), m.level).soldiers[0].coat, false, "an older save has none")


## By day it is much too strong, see ADR-101.
func test_only_two_missions_by_night_have_one() -> void:
	for file in DirAccess.get_files_at("res://data/missions"):
		if file.ends_with(".json"):
			var coat: String = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/" + file)).get("coat", "")
			same(coat, "scout" if file in ["corvane.json", "kestrane.json"] else "", file)
			if coat != "":
				yes(Mission.start(file.get_basename(), 1).level.is_night, "by night: " + file)
