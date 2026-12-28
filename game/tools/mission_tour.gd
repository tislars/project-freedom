class_name MissionTour
extends RefCounted
## The tour's parts `mission` (fingers, taps, tags and the actions) and `stealth` (hiding, being seen, winning and losing): plays the screen of the new game with real touches, checks what docs/INTERFACE.md promises (section 9), and takes pictures.
## Most scenes put a few soldiers where they are needed, in the real village. Runs with --fixed-fps, so seconds are those of the game.

const LEVEL := "village"
const CALLS := 100  ## The limit of #158.
const MEMORY := 150.0  ## MB, the limit of ADR-064.

var tour: SceneTree  ## tools/tour.gd
var main: Control
var f: Fingers
var s: MissionScreen
var most_memory: float = 0.0  ## Of pictures, in MB.
var left: bool = false  ## The player went back from the mission.
var slowest: float = 0.0  ## Of your own actions.
var slowest_turn: float = 0.0
var most_calls: int = 0


func _init(tour_: SceneTree, main_: Control) -> void:
	tour = tour_
	main = main_
	f = Fingers.new(tour)
	f.out = "res://../out/tour-20-"


func check(ok: bool, what: String) -> void:
	tour.check(ok, what)


func play() -> void:
	await _first_minute()
	await _fingers_and_taps()
	await _three_in_a_row()
	await _pin_and_storm()
	await _ground_actions()
	_limits()


func play_stealth() -> void:
	await _silent()
	await _seen_falling()
	await _into_the_red()
	await _nothing_unknown()
	await _knock()
	await _rescue()
	await _pages()
	_limits()


## The bridge guard, once in silence by its written way (tests/routes/bridge_guard_quiet.txt) and once badly.
func play_bridge() -> void:
	await _by_the_book()
	await _lose_the_bridge()
	_limits()


## The jobs, the alarm and getting out, on the level of the bridge guard.
func play_jobs() -> void:
	await _orders()
	await _he_talks()
	await _alarm_and_wave()
	await _they_search()
	await _blow_the_bridge()
	await _get_out()
	await _get_clear()
	await _set_free()
	await _telephone()
	_limits()


## The missions between Halden and the last one, by their written ways: seven in silence, and two with a fight.
func play_road() -> void:
	for file: String in ["ostrel_quiet", "sorrel_quiet", "orrin_quiet", "orrin_ambush", "corvane_quiet", "keldrow_quiet", "keldrow_b_quiet", "wendrel_quiet", "wendrel_ambush", "kestrane_quiet"]:
		await _by_file(file)
	await _ahead()
	_limits()


## Turns by themselves: until something changes, and until a tap.
func _ahead() -> void:
	trial("ostrel")
	await f.wait(0.5)
	await f.press(s._sheet.buttons["Start"])
	await f.wait(0.3)
	await f.press(s.bar.end)
	await f.wait(0.35)
	check(s.ahead.visible and s.mission.turn == 1, "while it is quiet, End turn also offers Ahead")
	await picture("ahead")
	await f.press(s.ahead)
	await f.wait(0.2)
	await f.tap(s.room().get_center())
	await _until_it_stops()
	check(s.mission.turn == 2 and "You stopped" in s.bar.line, "a tap stops it after this turn: " + s.bar.line)
	await f.press(s.bar.end)
	await f.wait(0.35)
	await f.press(s.ahead)
	await _until_it_stops()
	check(s.mission.turn > 3 and s.mission.over == "" and not s.busy and s.bar.line.begins_with("Turn %d. " % s.mission.turn), "turns run by themselves, and it says why they stop: %s %s" % [s.bar.line, s.playback.kinds])
	await picture("ahead-stops")
	await f.press(s.menu)
	await picture("ahead-menu")


func _until_it_stops() -> void:
	RenderingServer.render_loop_enabled = false
	while s.running:
		await tour.process_frame


func _by_file(file: String) -> void:
	var id := file.get_slice("_", 0)
	var choice := {}
	var number := 1
	for line in FileAccess.get_file_as_string("res://tests/routes/%s.txt" % file).split("\n"):
		var words := line.split(" ", false)
		if words.size() == 2 and words[0] in ["start", "set"]:
			choice[words[0]] = words[1] if words[0] == "start" else words[1].to_int()
		elif words.size() == 2 and words[0] == "seed":
			number = words[1].to_int()
	trial(id, number, choice)
	await f.wait(0.4)
	await picture(file + "-1")
	await f.press(s._sheet.buttons["Start"])
	await f.wait(0.3)
	await picture(file + "-2")
	await follow(file)
	await f.wait(0.5)
	check(s.mission.over == "won" and s._sheet != null, "%s is won by its written way: %s, turn %d" % [file, s.mission.over, s.mission.turn])
	await picture(file + "-won")


## What stands in a village and works for you.
func play_village() -> void:
	await _bell()
	await _lamp()
	await _geese()
	await LoadTour.new(self).play()
	_limits()


## The third and fourth set of Halden, which the workshop found, each by its quiet way.
func play_patrols() -> void:
	await _by_file("halden_c_quiet")
	check(s.mission.setup.set == 2, "that was the third set")
	await _by_file("halden_d_quiet")
	check(s.mission.setup.set == 3, "that was the fourth set")
	_limits()


## Engineer's work and the eight skills.
func play_skills() -> void:
	await _open_and_blow()
	await _skills_one()
	await _skills_two()
	await _smoke()
	_limits()


## The tank of Brannock: what a tap on it says, what a bullet does to it, and Harker beside it with his last grenade.
func play_tank() -> void:
	var file := "brannock_b_ambush"
	trial("brannock", 1, {"start": "west", "set": 1})
	await f.wait(0.4)
	await f.press(s._sheet.buttons["Start"])
	var tank: Squad = s.mission.tanks[0]
	check(s.views.has(tank.id) and s.views[tank.id].is_tank(), "you know where it is from the start")
	await f.show(tank.hex)
	await f.tap(f.body(tank.id))
	check(s.studied == tank.id and s.bar.line == MissionWords.TANK, "a tap on it says what it does: " + s.bar.line)
	await picture("tank-1-road")
	s._forget()
	await follow(file, 4)
	await f.show(tank.hex)
	await picture("tank-2-guns")
	await follow(file, 5, 4)
	await go(2, 16, 15)
	await strike(2, "shoot", f.called("Crew"))
	await go(1, 22, 17)
	await choose(1)
	await f.tap(f.body(tank.id))
	check("Armoured" in s.bar.line, "a rifle does nothing to it: " + s.bar.line)
	await picture("tank-3-armoured")
	await f.press(s.bar.actions["grenades"])
	await f.tap(f.body(tank.id))
	check(s.target == tank.hex and "{out}" in s.big.ask.damage, "a grenade from beside it does: %s" % [s.big.ask])
	await picture("tank-4-beside")
	await confirm()
	check(tank.is_out() and s.views[tank.id].pose == "fallen", "and it burns")
	await picture("tank-5-wreck")
	await end_turn()
	check(not s.mission.lamp().is_empty() and s.mission.over == "", "and it goes on")
	await picture("tank-6-after")
	await _officer()
	_limits()


## The borrowed coat at the gate of Corvane (ADR-101), by its written way: he takes it, walks in past the machine gun, and takes it off again.
func play_coat() -> void:
	var file := "corvane_coat"
	trial("corvane", 1, {"start": "south", "set": 0})
	await f.wait(0.4)
	await f.press(s._sheet.buttons["Start"])
	await follow(file, 6)
	var corin := s.mission.soldiers[0]
	await choose(0)
	check(s.bar.actions.has("coat") and not s.bar.actions["coat"].pale, "beside the man he took, the coat is in the bar")
	await picture("coat-1-offer")
	await f.press(s.bar.actions["coat"])
	await f.wait(0.4)
	check(s.big.visible and s.bar.line == MissionWords.COAT_ON, "the first tap says what it costs: " + s.bar.line)
	await picture("coat-2-first-tap")
	check(apart() and not corin.coat, "nothing is covered, and nothing has happened")
	await confirm()
	check(corin.coat and s.shown[0].coat and s.views[0].side == "ours", "he wears it, and is still drawn as yours")
	await picture("coat-3-worn")
	await end_turn()
	await choose(0)
	check(s.mission.reach(0).hexes.size() > 0 and "their coat" in s.bar.line and Paper.wide(s.bar.line, 20, Paper.plain) < s.bar.size.x - 40, "the line says what it does: " + s.bar.line)
	await picture("coat-4-walks")
	await follow(file, 11, 7)
	await f.show(spot(30, 14))
	await choose(0)
	var his := s.mission.red(f.called("Gate"), -1, 0)
	check(his.dark.is_empty() and s.mission.red(f.called("Gate")).light.size() > 0, "for him the machine gun has no dark red")
	await f.show(spot(29, 13))
	await picture("coat-5-gate")
	await f.tap(await clear_of(spot(25, 9)))
	await f.wait(0.4)
	check(s.ghost == spot(25, 9) and s.plan.hidden == 1 and s.plan.eyes.is_empty(), "past the lamp and the gun, and nobody looks up: " + s.bar.line)
	await picture("coat-6-past-the-gun")
	s._forget()
	s._refresh()
	await go(0, 25, 9)
	check(corin.coat and corin.hex == spot(25, 9) and s.mission.soldiers[f.called("Gate")].group.mark == "", "he is in, and the gunner knows of nothing")
	await choose(0)
	await picture("coat-7-inside")
	await aim(0, "coat_off", corin.hex)
	await picture("coat-8-take-it-off")
	await confirm()
	check(not corin.coat and not s.shown[0].coat and s.mission.is_hidden(0), "and he is himself again")
	await picture("coat-9-himself")
	await follow(file, 0, 12)
	await f.wait(0.5)
	check(s.mission.over == "won", "and so it is won: %s, turn %d" % [s.mission.over, s.mission.turn])
	await _coat_by_the_rails()
	_limits()


## The same at Kestrane, straight to the ammunition.
func _coat_by_the_rails() -> void:
	var file := "kestrane_b_coat"
	trial("kestrane", 1, {"start": "west", "set": 1})
	await f.wait(0.4)
	await f.press(s._sheet.buttons["Start"])
	await follow(file, 7)
	check(s.mission.soldiers[0].coat, "he wears one here too")
	await choose(0)
	await f.show(spot(23, 20))
	await f.tap(await clear_of(spot(25, 18)))
	await f.wait(0.4)
	check(s.ghost == spot(25, 18) and s.plan.hidden == 1 and s.plan.eyes.is_empty(), "past the machine gun to the ammunition: " + s.bar.line)
	await picture("coat-10-rails")


## The dog of Keldrow: its reach on the ground, what a place inside it says, and round it unseen. Then what happens to who comes too near, and to who walked by.
func play_dog() -> void:
	var file := "keldrow_quiet"
	trial("keldrow", 1, {"set": 0})
	await f.wait(0.4)
	await f.press(s._sheet.buttons["Start"])
	var dog := _dog()
	check(s.views.has(dog.id) and s.views[dog.id].visible and s.ink.noses.any(func(one: Dictionary) -> bool: return not one.later and not one.line.is_empty()), "you know where it is from the start, and how far it smells")
	await f.show(dog.hex)
	await picture("dog-1-reach")
	await f.tap(f.body(dog.id))
	check(s.studied == dog.id and s.bar.line == MissionWords.DOG.format({"far": 3}), "a tap on it says what it does: " + s.bar.line)
	await picture("dog-2-tapped")
	s._forget()
	await follow(file, 2)
	var corin := f.called("Corin")
	await choose(corin)
	await f.show(dog.hex)
	await picture("dog-3-beside")
	var inside := _place_for(corin, func(plan: Dictionary) -> bool: return not plan.smelled_by.is_empty() and plan.hidden == 1)
	await aim_here(inside)
	check("the dog smells him" in s.bar.line and s.signs.steps.any(func(step: Dictionary) -> bool: return step.get("paw", 0) == 1), "a place inside it says so: " + s.bar.line)
	await picture("dog-4-inside")
	for again in 3:  # He can meet somebody on the way.
		if s.mission.soldiers[corin].hex != inside:
			await go(corin, s.mission.level.column(inside), s.mission.level.row(inside))
	check("smelled" in s.playback.kinds and dog.group.mark == "?" and s.mission.is_hidden(corin), "and there it smells him, though nobody sees him")
	await picture("dog-5-smelled")
	await end_turn()
	await picture("dog-6-looks")
	await _by_file(file)
	await _trail()
	_limits()


func _dog() -> Squad:
	return s.mission.soldiers.filter(func(one: Squad) -> bool: return one.type.nose > 0)[0]


## The first place that he can go to of which this is true.
func _place_for(id: int, fits: Callable) -> int:
	for hex in s.mission.reach(id).hexes:
		if fits.call(s.mission.preview(id, "move", hex)):
			return hex
	check(false, "there is such a place")
	return s.mission.soldiers[id].hex


## Who walks past it leaves a trail, and it goes after him.
func _trail() -> void:
	var from := Level.named(LEVEL)
	for hex in from.count:  # Somewhere in the open, with the dog looking the other way.
		var column := from.column(hex)
		var row := from.row(hex)
		if column < 8 or column > from.cols - 12 or row < 6 or row > from.rows - 8 or [Vector2i(0, 0), Vector2i(-4, 3), Vector2i(4, 3), Vector2i(0, 3)].any(func(by: Vector2i) -> bool: return not from.can_stand(from.at(column + by.x, row + by.y)) or from.house[from.at(column + by.x, row + by.y)] >= 0):
			continue
		await scene([["enemy_handler", column, row, 4], ["rifleman", column - 4, row + 3, 0, "Harker"]])
		break
	var dog := _dog()
	var harker := f.called("Harker")
	await choose(harker)
	var past := _place_for(harker, func(plan: Dictionary) -> bool: return plan.pace == "walk" and plan.smelled_by.is_empty() and plan.watchers.is_empty() and plan.hears.is_empty() and not s.mission.risks(harker, plan).trail.is_empty())
	await aim_here(past)
	check("follow his trail" in s.bar.line, "walking past it says so: " + s.bar.line)
	await picture("dog-7-past")
	await f.wait(0.4)
	await aim_here(past)
	await done()
	check(not s.ink.prints.is_empty(), "his steps stay on the ground")
	await picture("dog-8-prints")
	var before := dog.hex
	await end_turn()
	check("trail" in s.playback.kinds and dog.hex != before, "and it goes after him")
	await picture("dog-9-follows")


## Their officer: what a tap on him says, also with all there is to say, and what the lamp says once he is gone.
func _officer() -> void:
	Comfort.turn("larger_text", true)
	var data := Setup.fill(Setup.read("orrin"), 0, {"set": 0})
	data.soldiers[0].merge({"hex": [18, 3], "facing": 2}, true)
	var m := Mission.from_data(data, 5)
	m.id = "orrin"
	await _open(m)
	var man := f.called("Officer")
	await f.show(m.soldiers[man].hex)
	await strike(0, "observe", man)
	check(s.studied == man and "4 turns" in s.bar.line and "Without him" in s.bar.line and "knows something" in s.bar.line, "all there is to say of him: " + s.bar.line)
	await picture("officer-1-orders-large")
	Comfort.turn("larger_text", false)
	trial("wendrel", 1, {"start": "west", "set": 0})
	await f.wait(0.4)
	await f.press(s._sheet.buttons["Start"])
	await follow("wendrel_officer", 6)
	man = f.called("Officer")
	await f.show(s.mission.soldiers[man].hex)
	await f.tap(f.body(man))
	check(s.studied == man and "Without him the reserve stays" in s.bar.line, "a tap on him says what he is for: " + s.bar.line)
	check("officer" not in s.lamp.facts, "the lamp doesn't speak of him yet: " + s.lamp.facts)
	await picture("officer-2-tap")
	var told: Array[String] = []
	s.playback.said.connect(func(text: String) -> void: told.append(text))
	await go(0, 15, 20)
	await strike(0, "takedown", man)
	check(s.mission.soldiers[man].is_out() and "The officer is out. Nobody sends the reserve now" in told, "the line says what it brings: %s" % [told])
	check("No officer, no reserve" in s.lamp.facts, "and so does the lamp: " + s.lamp.facts)
	await picture("officer-3-gone")
	Comfort.turn("larger_text", true)
	await bridge([["Harker", "rifleman", 22, 13, 5], ["Corin", "scout", 14, 23, 0]], [["enemy_officer", 28, 11, 3], ["enemy_rifleman", 25, 9, 2, {"role": "reserve"}]], {"kind": "take", "place": "bridge"},
			{"alarm": {"wave": [{"type": "enemy_rifleman", "hex": [11, 10], "facing": 0, "goal": [19, 11, 0], "group": "a"}, {"type": "enemy_rifleman", "hex": [39, 18], "facing": 3, "goal": [20, 12, 0], "group": "b"}]}}, func(m_: Mission) -> void:
				m_.soldiers[2].spotted = true
				m_._hurt(m_.soldiers[2], 99)
				m_.alarm.flag = m_.level.at(20, 17)
				m_.alarm.heard = 1
				m_.alarm._raise(m_))
	await f.wait(0.4)
	check("No officer, no reserve" in s.lamp.facts and "Reinforcements" in s.lamp.facts and s.lamp.get_global_rect().end.x < s.menu.get_global_rect().position.x, "all of it fits in larger text: " + s.lamp.facts)
	await f.show(s.mission.soldiers[3].hex)
	await f.tap(f.body(3))
	check(s.studied == 3, "a tap on the reserve: " + s.bar.line)
	await picture("officer-4-alarm-large")
	Comfort.turn("larger_text", false)


## What docs/INTERFACE.md and ADR-064 promise about speed.
func _limits() -> void:
	check(slowest <= 3.0, "in control again within 3 s after an action: %.1f at most" % slowest)
	check(slowest_turn <= 10.0, "and within 10 s after End turn: %.1f at most" % slowest_turn)
	check(most_calls <= CALLS, "the busiest picture takes %d draw calls, of at most %d" % [most_calls, CALLS])
	check(most_memory <= MEMORY, "and all pictures together %.0f MB, of at most %.0f" % [most_memory, MEMORY])


# --- Helpers ---


func state() -> String:
	return JSON.stringify(s.mission.to_dict())


## Everything the player can read or see, apart from the drawing itself.
func seen() -> String:
	return str([s.map.shown(0), s.map.shown(1), s.bar.line, s.lamp.words, s.lamp.goal, s.lamp.state, s.signs.tags.map(func(tag: Dictionary) -> Array: return [tag.id, tag.text, tag.more, tag.back]),
			s.signs.people.map(func(one: Dictionary) -> Array: return [one.id, one.strength, one.mark, one.hidden, one.hears]), s.signs.steps, s.ink.routes, s._pale.size(), s.big.ask])


func picture(name: String) -> void:
	await f.picture(name)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	if calls > CALLS:
		print("     %d draw calls in %s" % [calls, name])
	most_calls = maxi(most_calls, calls)
	if memory() > MEMORY:  # Those of the mission before may still be on their way out. What stays is too much.
		print("     %.0f MB in %s" % [memory(), name])
		await f.wait(0.5)
	most_memory = maxf(most_memory, memory())


## MB of all pictures as they are on the tablet: where they can't be packed, those of Pictures take four times as much, see ADR-064.
static func memory() -> float:
	var bytes: float = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	if not Pictures.packs():
		for it: Texture2D in Pictures._all.values():
			bytes -= it.get_width() * it.get_height() * 4 * 4 / 3.0 * 0.75
	return bytes / 1048576.0


func spot(column: int, row: int) -> int:
	return s.mission.level.at(column, row)


## A scene in the village: [type, column, row, facing, name] for each. Yours have a name.
func scene(people: Array, with_seed: int = 1, change: Callable = Callable()) -> void:
	var m := Mission.on(Level.named(LEVEL), with_seed)
	m.id = "village_fight"
	m.name = "The village fight"
	m.level_id = LEVEL
	m.win = {"kind": "all_out"}
	for one: Array in people:
		m.add(Squad.OURS if one.size() > 4 else Squad.THEIRS, one[0], m.level.at(one[1], one[2]), one[3], one[4] if one.size() > 4 else "")
	if change.is_valid():
		change.call(m)
	m.look_round()
	await _open(m)


## A mission on its own.
func trial(id: String, number: int = 1, choice: Dictionary = {}) -> void:
	var it := MissionScreen.new()
	it.start(id, number, choice)
	_show(it)


## In the place of the page that was there. `main` only has to have _swap.
func _show(it: MissionScreen) -> void:
	s = it
	f.screen = it
	left = false
	main._swap(it)
	it.closed.connect(func() -> void: left = true)
	it.again.connect(func() -> void: trial(it.mission.id, 2))


func _open(m: Mission) -> void:
	s = MissionScreen.new()
	s.open(m)
	_show(s)
	await f.wait(0.3)
	if s._sheet.buttons.has("Start"):
		await f.press(s._sheet.buttons["Start"])


## Waits for the playback of your own action.
func done() -> void:
	var took := await f.ready()
	if took > 3.0:
		print("     slow, %.1f s: %s" % [took, s.playback.kinds])
	slowest = maxf(slowest, took)


func choose(id: int) -> void:
	await f.press(s.bar.soldiers[id])
	await f.wait(0.4)


func end_turn() -> void:
	await f.press(s.bar.end)
	await f.wait(0.35)
	await f.press(s.bar.end)
	var took := await f.ready()
	if took > 9.0:
		print("     slow turn, %.1f s: %s" % [took, s.playback.kinds])
	slowest_turn = maxf(slowest_turn, took)


## Whether every tag shows the number that the rules use, from where he would stand.
func honest() -> bool:
	var tags := s.signs.tags.filter(func(tag: Dictionary) -> bool: return tag.text != "")
	return not tags.is_empty() and tags.all(func(tag: Dictionary) -> bool:
		var chance: int = s.mission.preview(s.selected, s.action, tag.id, s.ghost).chance
		return tag.text == "%d%%" % chance)


## Whether no tag lies over a soldier, a ? or !, a panel or another tag.
func apart() -> bool:
	var rects: Array[Rect2] = []
	for tag in s.signs.tags:
		if s.signs.tag_rect(tag.id).has_area():
			rects.append(s.signs.tag_rect(tag.id))
	if s.big.visible:
		rects.append(s.big.get_global_rect())
	for i in rects.size():
		for other: Rect2 in s.signs.bodies() + s.signs.mark_rects() + s.signs.panels + rects.slice(i + 1):
			if rects[i].grow(-2).intersects(other):
				print("     covers: ", rects[i], other)
				return false
	return true


# --- The scenes ---


## From the home page into the real mission, with the three hints.
func _first_minute() -> void:
	trial("village_fight", 7)
	await f.wait(0.4)
	await picture("brief")
	check(s._sheet.buttons.has("Start"), "a briefing of one sentence comes first")
	await f.press(s._sheet.buttons["Start"])
	await picture("start")
	check(s.signs.hint.get("text", "").begins_with("Tap"), "hint 1: " + s.signs.hint.get("text", ""))
	check(s._foes().any(func(foe: Squad) -> bool: return s.room().has_point(f.body(foe.id))), "the first look has an enemy in it")
	await choose(f.called("Harker"))
	check("sneak" in s.signs.hint.get("text", ""), "hint 2 is how to go somewhere, also with somebody to shoot at: " + s.signs.hint.get("text", ""))
	check(s.signs.hint.text.split(" ").size() <= 10, "of at most 10 words")
	await picture("selected")


## What a finger may and may not do.
func _fingers_and_taps() -> void:
	var before := state()
	var middle := s.room().get_center()
	s._on_tap(Vector2(-5000, -5000), Vector2(-9000, -9000))  # Lets go of Harker.
	var looked := s.view.looks_at()
	for from: Vector2 in [middle, f.body(1), f.body(6)]:
		await f.swipe(from, from + Vector2(-160, -60))
		await f.swipe(from, from + Vector2(150, 70))
	var zoom := s.view.zoom()
	await f.pinch(middle, 120, 260)
	check(s.view.zoom() > zoom and s.view.looks_at() != looked, "one finger moves the view, two zoom")
	check(state() == before and s.selected == -1 and s.target == -1 and s.ghost == -1, "and never select, move or shoot")
	s.view.zoom_to(zoom)
	s._first_look()
	# One tap, and two quick ones.
	var harker := f.called("Harker")
	await f.tap(f.body(harker))
	check(s.selected == harker, "a tap on a soldier selects him")
	await f.wait(0.4)
	var hex := spot(8, 18)
	var at := f.hex_at(hex)
	await f.tap(at)
	check(s.ghost == hex and s.ink.path.size() > 1, "a tap on a hex shows a ghost there, and the path")
	await f.tap(at)
	await f.tap(at)
	check(state() == before, "more taps within 0.3 s change nothing")
	check(honest(), "the tags show the chances from the ghost, as the rules have them")
	await picture("ghost")
	await f.tap(f.body(6))
	check(s.target == 6 and s.big.visible, "a tap on an enemy opens the large tag")
	await f.tap(f.body(6))
	check(state() == before, "and a quick second tap doesn't fire")
	await f.wait(0.4)
	await f.tap(at)
	check(s.target == -1 and s.ghost == hex and state() == before, "back to the ghost, still nothing has happened")
	# Move in three taps: him, the place, again.
	s._on_tap(Vector2(-5000, -5000), Vector2(-9000, -9000))
	s._on_tap(Vector2(-5000, -5000), Vector2(-9000, -9000))
	check(s.selected == -1, "a tap beside everything lets go")
	await f.wait(0.4)
	await f.tap(f.body(harker))
	await f.wait(0.4)
	await f.tap(at)
	await f.tap_again(at)
	await f.wait(0.5)
	await picture("sneaks")
	check((s.views[harker] as SoldierView).pose == "sneak", "he sneaks along the path")
	await done()
	check(s.mission.soldiers[harker].hex == hex and s.selected == harker, "three taps: he has moved, and stays selected")
	check(honest(), "the tags show the chances from here")
	# Shoot in three taps, of which the first was his selection.
	await f.tap(f.body(6))
	await f.wait(0.2)
	await picture("large-tag")
	check(apart(), "the large tag covers nobody")
	check(s.big.ask.chance == "100%" and "nobody sees him" in s.big.ask.why, "from hiding it is certain, if nobody sees him")
	var strength := s.mission.soldiers[6].strength
	await f.tap_again(f.body(6))
	check(s.busy and s.mission.soldiers[6].strength < strength, "the second tap fires")
	await f.wait(0.42)
	await picture("shot")
	var going := state()
	await f.tap(f.body(6))
	check(state() == going and s.playback.hurried, "a tap while something plays only makes it faster")
	await done()
	check(s.mission.soldiers[harker].acted and s.selected == -1, "and he is done")
	await f.wait(0.4)
	await picture("after")
	# End turn says who is left.
	before = state()
	await f.press(s.bar.end)
	await f.press(s.bar.end)
	check(state() == before and "Corin" in s.bar.line and "Harker" not in s.bar.line, "End turn first says who can still act: " + s.bar.line)
	await f.wait(0.35)
	await f.press(s.bar.end)
	var took := await f.ready()
	if took > 9.0:
		print("     slow turn, %.1f s: %s" % [took, s.playback.kinds])
	slowest_turn = maxf(slowest_turn, took)
	check(s.mission.turn == 2, "and then ends it")
	await f.wait(0.4)
	await picture("turn-2")


## Three enemies side by side, in the open and in the know: tags, a hit and a miss.
func _three_in_a_row() -> void:
	for with_seed in range(1, 30):  # A seed with a miss first and then a hit.
		var probe := Mission.on(Level.named(LEVEL), with_seed)
		probe.is_open = true
		probe.win = {}
		probe.add(Squad.OURS, "rifleman", probe.level.at(12, 17), 0, "Harker")
		probe.add(Squad.OURS, "rifleman", probe.level.at(12, 18), 0, "Vale")
		probe.add(Squad.THEIRS, "enemy_rifleman", probe.level.at(18, 17), 3)
		var first: Dictionary = probe.act(0, "shoot", 2).filter(func(e: Dictionary) -> bool: return e.kind == "shot")[0]
		var next: Dictionary = probe.act(1, "shoot", 2).filter(func(e: Dictionary) -> bool: return e.kind == "shot")[0]
		if first.hit == 0 and next.hit == 1:
			await scene([["rifleman", 12, 17, 0, "Harker"], ["rifleman", 12, 18, 0, "Vale"], ["enemy_rifleman", 18, 16, 3], ["enemy_rifleman", 18, 17, 3], ["enemy_rifleman", 18, 18, 3]], with_seed,
					func(m: Mission) -> void: m.is_open = true)
			break
	await choose(0)
	await f.show(spot(15, 17))
	await f.wait(0.1)
	await picture("three")
	check(s.signs.tags.size() == 3 and honest(), "three enemies, three honest tags")
	check(apart(), "that cover nobody and not each other")
	await f.tap(f.hex_at(spot(14, 17)))
	await picture("three-ghost")
	check(s.signs.tags.all(func(tag: Dictionary) -> bool: return tag.back != "") and honest(), "from a ghost they also say who can shoot back")
	check(apart(), "and still cover nothing")
	await f.wait(0.4)
	s._on_tap(Vector2(-5000, -5000), Vector2(-9000, -9000))
	await choose(0)
	await f.tap(f.body(3))
	await f.wait(0.4)
	var before := state()
	await f.tap(f.body(4))
	check(state() == before and s.target == 4, "a second tap on another enemy is a new preview")
	await f.tap_again(f.body(4))
	await f.wait(0.75)
	await picture("miss")
	await done()
	check(s.mission.soldiers[4].strength == 6, "a miss")
	await choose(1)
	await f.tap(f.body(3))
	await f.tap_again(f.body(3))
	await f.wait(0.75)
	await picture("hit")
	await done()
	check(s.mission.soldiers[3].strength < 6, "a hit")
	await end_turn()
	await f.wait(0.4)
	await picture("shot-at")
	check(not s.effects.lines.is_empty(), "the shots at you stay on the map")


## Brandt pins, Harker storms. And what can't be done says why.
func _pin_and_storm() -> void:
	await scene([["rifleman", 14, 18, 0, "Harker"], ["gunner", 10, 18, 0, "Brandt"], ["scout", 9, 20, 0, "Corin"], ["enemy_rifleman", 17, 18, 3], ["enemy_rifleman", 28, 22, 3]], 3, func(m: Mission) -> void:
		for one in m.soldiers:
			one.exposed = one.side == Squad.OURS
		for g: Group in m.groups.values():
			g.mark = "!")
	var silent := 0
	for id in 3:
		await choose(id)
		for one in s.mission.actions(id):
			if one.problem != "":
				await f.press(s.bar.actions[one.action])
				if s.bar.line != one.tip or one.tip == "" or one.problem.split(" ").size() > 2:
					silent += 1
	check(silent == 0, "every action that can't be used says why in two words, and what helps")
	await choose(0)
	await f.press(s.bar.actions["storm"])
	check("Brandt can pin him" in s.bar.line, "such as: " + s.bar.line)
	await picture("why-not")
	# Four taps: him, the action (its one target shows at once), again.
	await choose(1)
	await f.press(s.bar.actions["suppress"])
	if s.target == -1:
		await f.tap(f.body(3))
	check(s.target == 3 and s.big.visible, "Suppress shows what it does")
	await f.wait(0.35)
	await picture("suppress")
	await f.tap(s.big.get_global_rect().get_center())
	check(s.busy, "the large tag is itself a button")
	await f.wait(0.5)
	await picture("suppressing")
	await done()
	check(s.mission.soldiers[3].pinned != Squad.FREE, "Brandt has pinned him")
	await choose(0)
	await f.tap(f.hex_at(spot(16, 18)))
	await f.wait(0.4)
	await f.press(s.bar.actions["storm"])
	check(s.target == 3 and s.big.ask.chance == "100%", "from the ghost next to him the storm is certain")
	await f.wait(0.35)
	await picture("storm")
	await f.tap(s.big.get_global_rect().get_center())
	await f.wait(1.0)
	await picture("storming")
	await done()
	var before: Dictionary = s.view._roofs[s.mission.level.houses[s.mission.level.house[spot(17, 21)]]]
	check(before.pale or before.open, "the roof before them is out of the way")
	check(s.mission.soldiers[3].is_out() and s.mission.soldiers[0].hex == spot(17, 18), "Harker goes there, storms, and stands on his hex")
	await picture("stormed")


## A lane, a grenade near a friend, and the roof of a house.
func _ground_actions() -> void:
	await scene([["gunner", 11, 18, 0, "Brandt"], ["rifleman", 17, 21, 0, "Harker"], ["rifleman", 13, 19, 0, "Vale"], ["enemy_rifleman", 15, 18, 3]], 5)
	await choose(1)
	await f.wait(0.3)
	check(s.view._roofs[s.mission.level.houses[s.mission.level.house[spot(17, 21)]]].open, "the roof is off where Harker is")
	await picture("inside")
	await choose(0)
	await f.press(s.bar.actions["lane"])
	var lane := spot(16, 16)
	await f.tap(f.hex_at(lane))
	check(s.target >= 0 and not s.signs.wedges.is_empty(), "a tap shows a lane, with arrows to turn it")
	await f.wait(0.35)
	await picture("lane")
	var was := s.target
	var way: int = s.signs.wedges.ways[0]
	await f.tap(s.view.to_screen(LevelProjection.to_picture(s.signs.wedges.at + Vector2.from_angle(way * TAU / 6) * 220.0)))
	check(s.target != was and s.target % 6 == way, "an arrow turns it")
	await f.wait(0.35)
	await f.tap(f.hex_at(Plans.lane_hexes(s.mission, s.target)[0]))
	await done()
	check(s.mission.soldiers[0].lane.size() == 6, "and a tap on it lays it")
	await picture("lane-lies")
	await choose(2)
	await f.press(s.bar.actions["grenades"])
	await f.wait(0.35)
	await picture("grenades")
	var close := -1
	for hex in s._places:
		if s.mission.level.distance(hex, spot(13, 19)) == 1:
			close = hex
	await f.tap(f.hex_at(close))
	check(not s.big.ask.friends.is_empty(), "the tag says that it hits a friend: " + s.bar.line)
	await f.wait(0.35)
	await picture("friend")
	var before := state()
	await f.tap(f.hex_at(close))
	await f.tap(s.big.get_global_rect().get_center())
	check(state() == before, "a tap isn't enough for that")
	f.touch(0, s.big.get_global_rect().get_center(), true)
	await f.wait(0.6)
	f.touch(0, s.big.get_global_rect().get_center(), false)
	check(s.busy, "holding the tag for half a second is")
	await f.wait(0.45)
	await picture("grenade")
	await done()
	await choose(1)
	await f.tap(f.hex_at(s.mission.reach(1).hexes[-1]))
	check(s.ghost != -1, "a place in the preview")
	before = state()
	await f.tap_again(f.body(1))
	check(s.selected == 1 and s.ghost == -1 and state() == before, "a tap on the selected soldier only takes the preview away")


## A guard looks the other way. Corin sneaks up and takes him down, and nobody notices.
func _silent() -> void:
	await scene([["scout", 13, 18, 0, "Corin"], ["enemy_rifleman", 17, 18, 0], ["enemy_rifleman", 19, 15, 0]], 9)
	await choose(0)
	var next := spot(16, 18)
	await f.tap(f.hex_at(next))
	check(s.plan.hidden == 1 and s.plan.hears.is_empty() and s.plan.eyes.is_empty(), "the preview: sneaks, unseen and unheard")
	await f.wait(0.4)
	await picture("sneak-up")
	await f.tap(f.hex_at(next))
	await done()
	await f.press(s.bar.actions["takedown"])
	check(s.target == 1 and s.big.ask.noise == "{silent} Silent" and s.big.ask.chance == "100%", "a certain takedown, and silent")
	await f.wait(0.35)
	await picture("takedown")
	s.sound.made.clear()
	await f.tap(f.body(1))
	await f.wait(0.3)
	await picture("takes-down")
	await done()
	check(s.mission.soldiers[1].is_out() and s.mission.is_hidden(0) and s.shown[2].mark == "", "he is out, and nobody knows")
	check(not ("rifles" in s.sound.made or "mg" in s.sound.made or "burst" in s.sound.made), "no shot was heard")
	var music := s.sound.music
	await f.wait(MissionMusic.REST - 2.0)
	check(music.playing and music.loud == 0.0, "nor any music, also some seconds after it")
	await f.wait(MissionMusic.REST_BACK + 2.5)
	check(music.loud == 1.0, "and then it is back")
	await picture("silence")


## The same, but a friend of his looks that way. The preview says so.
func _seen_falling() -> void:
	await scene([["scout", 13, 18, 0, "Corin"], ["enemy_rifleman", 17, 18, 0], ["enemy_rifleman", 25, 18, 3]], 9)
	await choose(0)
	await f.tap(f.hex_at(spot(16, 18)))
	await f.wait(0.4)
	await f.press(s.bar.actions["takedown"])
	await f.wait(0.35)
	check(s.target == 1 and Array(s.plan.seen_by) == [2] and "sees him fall" in s.bar.line, "the line says who will see him fall: " + s.bar.line)
	await picture("seen-falling")


## On purpose into the red. The preview says who sees him, and that is what happens.
func _into_the_red() -> void:
	await scene([["scout", 11, 18, 0, "Corin"], ["rifleman", 9, 17, 0, "Harker"], ["enemy_rifleman", 19, 18, 3], ["enemy_rifleman", 27, 16, 3], ["enemy_rifleman", 22, 12, 2]], 4)
	await picture("red")
	await _grey("red")
	await choose(0)
	var hex := spot(16, 18)
	await f.tap(f.hex_at(hex))
	var foretold: Array = s.plan.eyes.filter(func(eye: Dictionary) -> bool: return eye.sees == 1).map(func(eye: Dictionary) -> int: return eye.id)
	check(2 in foretold and not s.signs.steps.is_empty(), "the preview has eyes on the steps in red: " + s.bar.line)
	await picture("into-red")
	await f.tap_again(f.hex_at(hex))
	await done()
	check(s.shown[2].mark == "!" and s.mission.groups.values().any(func(g: Group) -> bool: return g.knows.has(0)), "he saw him, as foretold")
	await picture("seen")
	await _grey("seen")
	await choose(1)
	await f.press(s.bar.actions["distract"])
	await end_turn()
	await f.wait(0.4)
	await picture("found")
	s.view.look_at_ground(Vector2(400, 2900))
	await f.wait(0.1)
	await picture("arrows")


func _grey(name: String) -> void:
	var image := tour.root.get_texture().get_image()
	image.convert(Image.FORMAT_L8)
	image.save_png(ProjectSettings.globalize_path(f.out + name + "-grey.png"))


## The same scene with an enemy that nobody has seen, at two places. The screen may not differ.
func _nothing_unknown() -> void:
	var told: Array[String] = []
	for column in [31, 34]:
		await scene([["scout", 11, 18, 0, "Corin"], ["enemy_rifleman", 19, 18, 3], ["enemy_rifleman", column, 5, 3]], 4)
		check(s.mission.known(Squad.OURS).size() == 2, "an enemy at column %d that nobody sees" % column)
		var all := seen()
		await choose(0)
		all += seen()
		for hex: int in [spot(15, 17), spot(14, 20)]:
			await f.tap(f.hex_at(hex))
			await f.wait(0.35)
			all += seen()
		await f.tap(f.body(1))
		all += seen()
		for action: String in ["distract", "takedown"]:
			await f.press(s.bar.actions[action])
			all += seen()
		told.append(all)
		check(not s.views.has(2) and s.signs.people.size() == 2, "isn't drawn")
	check(told[0] == told[1], "and changes nothing on the screen")


## A stone where nobody known hears it, an old hand, and a knock on the wall of a house.
func _knock() -> void:
	var level := Level.named(LEVEL)
	var inside := -1
	var outside := -1
	for hex in level.count:
		for d in 6:
			var next := level._neighbour(hex, d)
			if level.houses.find("farm") == level.house[hex] and level.can_stand(hex) and next >= 0 and level.house[next] < 0 and level.can_stand(next) and not level.clear(next, hex):
				inside = hex
				outside = next
	await scene([["scout", level.column(outside), level.row(outside), 0, "Corin"], ["enemy_rifleman", 21, 18, 0], ["enemy_rifleman", 24, 20, 3]], 4, func(m: Mission) -> void: m.soldiers[1].stays = true)
	await f.wait(0.3)
	await f.tap(f.body(1))
	await f.wait(0.3)
	check("won't leave his post" in s.bar.line, "an old hand says so: " + s.bar.line)
	await picture("old-hand")
	await choose(0)
	await f.press(s.bar.actions["distract"])
	check(s._places.has(inside), "he can knock on the wall")
	await picture("stone-places")
	await f.tap(f.hex_at(inside))
	await f.wait(0.35)
	check("knock" in s.bar.line, "it says that it is a knock: " + s.bar.line)
	await picture("knock")
	await f.tap_again(f.hex_at(inside))
	await f.wait(0.3)
	await picture("knocks")
	await done()
	check(s.mission.soldiers[0].acted, "he knocked")


## One of yours goes down. The screen says so, and a friend rescues him.
func _rescue() -> void:
	await scene([["rifleman", 9, 18, 0, "Harker"], ["scout", 14, 18, 0, "Corin"], ["enemy_rifleman", 17, 18, 3]], 2, func(m: Mission) -> void:
		m.soldiers[1].strength = 1
		m.is_open = true)
	await end_turn()
	await f.wait(0.4)
	check(s.mission.soldiers[1].is_down() and s.shown[1].down == 2 and s.mission.over == "", "Corin is down, with 2 turns to rescue him")
	await picture("down")
	await f.tap(f.body(1))
	check("down" in s.bar.line and s.target == -1, "a tap on him says what it takes: " + s.bar.line)
	await choose(0)
	await f.tap(f.hex_at(spot(13, 18)))
	await f.wait(0.4)
	await f.tap(f.body(1))
	check(s.action == "rescue" and s.big.visible, "with someone next to him a tap on him is a rescue")
	check("Nobody shoots at Corin" in s.bar.line, "and he is safe until next turn: " + s.bar.line)
	await f.wait(0.35)
	await picture("rescue")
	await f.tap(s.big.get_global_rect().get_center())
	await done()
	check(not s.mission.soldiers[1].is_out() and s.shown[1].strength > 0, "and he is back")
	await picture("rescued")


# --- Jobs ---


## A mission on the level of the bridge guard. Soldiers are [name, type, column, row, facing, skill], enemies [type, column, row, facing] and more of their data.
func bridge(ours: Array, theirs: Array, win: Dictionary, more: Dictionary = {}, change: Callable = Callable()) -> void:
	var data := {"name": "The bridge guard", "level": "bridge_guard", "win": win,
			"soldiers": ours.map(func(o: Array) -> Dictionary: return {"name": o[0], "type": o[1], "hex": [o[2], o[3]], "facing": o[4], "skill": o[5] if o.size() > 5 else ""}),
			"enemies": theirs.map(func(o: Array) -> Dictionary: return ({"type": o[0], "hex": [o[1], o[2]], "facing": o[3]} as Dictionary).merged(o[4] if o.size() > 4 else {}))}
	data.merge(more)
	var m := Mission.from_data(data, 5)
	m.id = "bridge_guard"
	if change.is_valid():
		change.call(m)
		m.look_round()
	await _open(m)
	s.data.erase("goal")
	s._refresh()


## Chooses an action on the ground, aims and does it.
func aim(id: int, action: String, hex: int) -> void:
	if s.selected != id:
		await choose(id)
	check(s.bar.actions.has(action) and not s.bar.actions[action].pale, "%s can %s" % [s.mission.soldiers[id].name, action])
	await f.press(s.bar.actions[action])
	if s.target != hex:
		await f.tap(f.hex_at(hex))
	check(s.target == hex and s.big.visible, "%s: %s" % [action, s.bar.line])


## The screen proposes the lane that lies most across his view. An arrow turns it when another way is wanted.
func lay_lane(id: int, hex: int, way: int) -> void:
	if s.selected != id:
		await choose(id)
	await f.press(s.bar.actions["lane"])
	await aim_here(hex)
	var want := s.mission.lane_target(hex, way)
	if s.target != want:
		await f.wait(0.35)
		await f.tap(s.view.to_screen(LevelProjection.to_picture(s.signs.wedges.at + Vector2.from_angle(way * TAU / 6) * 220.0)))
	check(s.target == want and s.big.visible, "lane: %s" % s.bar.line)
	await confirm()
	check(s.mission.soldiers[id].lane == Plans.lane_hexes(s.mission, want), "and the lane lies")


func confirm() -> void:
	await f.wait(0.4)
	await f.tap(s.big.get_global_rect().get_center())
	await done()


func _orders() -> void:
	var data := Setup.read("bridge_guard")
	data.alarm = {}
	var m := Mission.from_data(data, 1)
	m.id = "bridge_guard"
	await _open(m)
	check("Quiet" in s.lamp.words and s.lamp.facts == "Men missed {off}{off}{to}{alert}", "the lamp: %s, %s" % [s.lamp.words, s.lamp.facts])
	await go(0, 21, 21)
	await strike(0, "observe", 5)
	check(s.studied == 5 and s.signs.orders.size() == 1 and s.signs.orders[0].stops.size() == 4, "his round is drawn, a dot for each turn: " + s.bar.line)
	check("Report" in s.lamp.facts, "and now you know when they report: " + s.lamp.facts)
	await picture("orders")


## Who carries the sign lets something slip, but only to who is near.
func _he_talks() -> void:
	for large: bool in [false, true]:
		Comfort.turn("larger_text", large)
		var data := Setup.fill(Setup.read("halden"), 0, {"start": "south", "set": 0})
		data.soldiers[0].merge({"hex": [27, 15] if not large else [25, 16], "facing": 3}, true)
		var m := Mission.from_data(data, 5)
		m.id = "halden"
		await _open(m)
		var man := m.soldiers.filter(func(one: Squad) -> bool: return one.group != null and one.group.slips != "")[0] as Squad
		var gun := m.soldiers.filter(func(one: Squad) -> bool: return one.name == "Gun")[0] as Squad
		check(s.signs.people.filter(func(one: Dictionary) -> bool: return one.talks).map(func(one: Dictionary) -> int: return one.id) == [man.id], "one has the sign")
		check(s.signs.notes.size() == 1, "nothing is told yet")
		await f.show(man.hex)
		await f.tap(f.body(man.id))
		check("knows something" in s.bar.line, "a tap says so: " + s.bar.line)
		await picture("talks" + ("-large" if large else ""))
		await strike(0, "observe", man.id)
		if not large:
			check(s.studied == man.id and m.told().is_empty() and m.knows_something(man.id), "from afar only his orders: " + s.bar.line)
			continue
		check(m.told().size() == 1 and s.signs.notes.any(func(note: Dictionary) -> bool: return note.text == "Machine gunner") and "in that house" in s.bar.line, "now you know who is inside: " + s.bar.line)
		check(s.signs.orders.size() == 2 and not s.views.has(gun.id), "his orders are drawn, and he isn't in view")
		await f.show(gun.hex)
		await picture("talked-large")
	Comfort.turn("larger_text", false)


func _alarm_and_wave() -> void:
	await bridge([["Harker", "rifleman", 22, 13, 5], ["Corin", "scout", 14, 23, 0]], [["enemy_rifleman", 28, 11, 3], ["enemy_rifleman", 25, 9, 2]], {"kind": "take", "place": "bridge"},
			{"alarm": {"wave_in": 3, "wave": [{"type": "enemy_rifleman", "hex": [11, 10], "facing": 0, "goal": [19, 11, 0]}, {"type": "enemy_rifleman", "hex": [11, 11], "facing": 0, "goal": [20, 12, 0]}]}})
	await strike(0, "shoot", 2)
	await end_turn()
	if s.mission.lamp().state != "alarm":
		await end_turn()
	check(s.lamp.state == "alert" and s.lamp.words.begins_with("Alarm") and "Reinforcements" in s.lamp.facts, "the alarm: %s, %s" % [s.lamp.words, s.lamp.facts])
	check(s.lamp.facts.ends_with(", north"), "and it says from where they come")
	check(s.signs.flags.size() == 1, "a flag shows where they think you are")
	await _music_is("alarm")
	await picture("alarm")
	await choose(0)
	check("stays exposed until he moves" in s.bar.line, "who shot from here isn't hidden here again: " + s.bar.line)
	await picture("marked")
	for i in 4:
		if s.mission.over == "" and s.mission.lamp().wave >= 0:
			await end_turn()
	check(s.mission.over != "" or s.mission.lamp().wave < 0 and "Reinforcements" not in s.lamp.facts, "the reinforcements came: " + s.lamp.facts)
	await picture("wave")


## The music goes to where the lamp is, and nowhere else.
func _music_is(state: String) -> void:
	await f.wait(MissionMusic.REST + MissionMusic.REST_BACK)
	var music := s.sound.music
	var played: Array = range(3).map(func(i: int) -> float: return roundf(db_to_linear((music.stream as AudioStreamSynchronized).get_sync_stream_volume(i)) * 100) / 100)
	check(played == MissionMusic.MIX[state] and s.lamp_now.state == state and music.volume_db == MissionMusic.LOUD, "the music follows the lamp, %s: %s" % [state, played])


## Whoever looks for you shows with his ghost which house is next, and who wants to hide there is warned.
func _they_search() -> void:
	await bridge([["Harker", "rifleman", 14, 21, 5], ["Corin", "scout", 22, 23, 5]], [["enemy_rifleman", 24, 20, 0, {"role": "reserve"}]], {"kind": "take", "place": "bridge"}, {"alarm": {"wave": []}}, func(m: Mission) -> void:
		m.alarm.flag = m.level.at(20, 17)
		m.alarm.heard = 1
		m.alarm._raise(m)
		Sweep.plan(m, m.alarm.flag)
		m.alarm.is_searching = true)
	var barn: int = s.mission.level.houses.find("barn")
	check(s.mission.level.house[s.mission.ghosts()[0].hex] == barn, "his ghost goes into the barn")
	await picture("search")
	var inside := -1
	for hex in s.mission.reach(0).hexes:
		if s.mission.level.house[hex] == barn and s.mission.preview(0, "move", hex).hidden == 1:
			inside = hex
	await choose(0)
	await f.tap(f.hex_at(inside))
	check("They will search that house" in s.bar.line, "the line warns: " + s.bar.line)
	await picture("search-warning")
	s.mission.alarm._calm_down(s.mission)
	s.lamp_now = s.mission.lamp()
	s._refresh()
	check("They search houses" in s.lamp.facts, "and after the alarm the lamp: " + s.lamp.facts)
	await picture("search-after")


func _blow_the_bridge() -> void:
	await bridge([["Marek", "engineer", 27, 12, 0], ["Corin", "scout", 24, 16, 5]], [["enemy_rifleman", 17, 3, 3]], {"kind": "blow_up", "place": "bridge"})
	check("Blow up the bridge" in s.lamp.goal, "the job: " + s.lamp.goal)
	await choose(0)
	check(s.bar._names[5] == "work", "the big charge can be placed here, so it has the sixth place and not Knock out")
	await aim(0, "work", spot(27, 12))
	await picture("work")
	await confirm()
	await end_turn()
	check(s.mission.objective().ready == 1 and "set it off" in s.lamp.goal, "it lies there: " + s.lamp.goal)
	await go(0, 23, 14)
	check(s.bar._names[5] == "set_off", "now Set off has the sixth place")
	await f.press(s.bar.actions["set_off"])
	check(s.big.visible, "Set off: " + s.bar.line)
	await picture("set-off")
	await confirm()
	check(s.mission.objective().state == "done" and "slip away" in s.lamp.goal and not s.ink.exits.is_empty(), "done, and the ways out are marked: " + s.lamp.goal)
	await f.show(spot(27, 12))
	await f.wait(0.4)
	await picture("bridge-gone")
	await end_turn()
	if s.mission.over == "":
		await end_turn()
	check(s.mission.over == "won", "who is hidden slips away, and it is won")
	await f.wait(0.2)
	await picture("home")


func _get_out() -> void:
	var win := {"kind": "break_out", "edge": "south", "count": 1}
	await bridge([["Marek", "engineer", 6, 25, 1], ["Vale", "rifleman", 8, 23, 0]], [["enemy_rifleman", 17, 3, 3]], win, {}, func(m: Mission) -> void:
		m.charges.append({"hex": m.level.at(9, 24), "turn": 0, "job": 0}))
	s.mission.soldiers[1].strength = 0
	s.mission.soldiers[1].fallen = true
	s.mission.soldiers[1].down_till = 3
	s._sync()
	await choose(0)
	check(s.bar._names[5] == "set_off" and s.bar.on_map == ["leave"] and s.signs.buttons.size() == 1, "two for the sixth place: the second is a button on the map")
	await picture("two-actions")
	await f.tap(s.signs.buttons[0].rect.get_center())
	check(s.action == "leave" and s.big.visible, "Leave from the map: " + s.bar.line)
	var before := state()
	await f.wait(0.4)
	await f.tap(s.big.get_global_rect().get_center())
	check(state() == before and "Vale" in s.bar.line, "who leaves a friend behind must hold: " + s.bar.line)
	await picture("leave")
	f.touch(0, s.big.get_global_rect().get_center(), true)
	await f.wait(0.7)
	f.touch(0, s.big.get_global_rect().get_center(), false)
	await done()
	check(s.mission.soldiers[0].fate == "home" and s.shown[0].home and not s.views[0].visible, "Marek is home, and not on the map any more")
	await picture("left")


## The job is done in the alarm: one is clear, one is too near an enemy they see.
func _get_clear() -> void:
	await bridge([["Corin", "scout", 14, 23, 0], ["Harker", "rifleman", 8, 23, 0]], [["enemy_rifleman", 20, 23, 0]], {"kind": "take", "place": "bridge", "get_out": true}, {"alarm": {"wave": []}}, func(m: Mission) -> void:
		m.job.state = "done"
		m.alarm.state = Alarm.ALARM
		m.alarm.heard = m.turn
		m.soldiers[2].group.mark = "!"
		m.soldiers[1].pinned = Squad.PINNED  # He shows both signs.
		m.look_round())
	s._sync()
	s._refresh()
	check([s.mission.way_home(0), s.mission.way_home(1)] == ["near", "slip"], "one is too near, the other is clear: %s, %s" % [s.mission.way_home(0), s.mission.way_home(1)])
	check("Get clear" in s.lamp.goal and not s.ink.clear.is_empty(), "a red line shows how near is too near: " + s.lamp.goal)
	await picture("clear")
	await choose(0)
	check("too near" in s.bar.line, "and the bar says it: " + s.bar.line)
	await f.show(spot(10, 24))
	await f.tap(f.at(10, 24))
	check("can slip away from there" in s.bar.line, "a place says so before he goes: " + s.bar.line)
	await picture("clear-there")
	await f.wait(0.4)
	await f.tap(f.at(13, 23))
	check("too near" in s.bar.line, "and one step isn't enough: " + s.bar.line)
	await end_turn()
	check(s.mission.soldiers[1].fate == "home" and s.mission.soldiers[0].fate == "", "Harker is home, Corin isn't: " + s.bar.line)
	await picture("too-near")


func _set_free() -> void:
	await bridge([["Corin", "scout", 28, 10, 2], ["Harker", "rifleman", 26, 13, 5]], [["enemy_rifleman", 17, 3, 3]], {"kind": "free", "place": "bridge", "soldiers": [{"name": "Lena", "type": "rifleman", "hex": [28, 11], "facing": 3}]})
	check(s._held.size() == 1 and "Free Lena" in s.lamp.goal, "who is held sits there: " + s.lamp.goal)
	await picture("held")
	await end_turn()
	check(s.bar.soldiers.size() == 3 and s.mission.soldiers[-1].name == "Lena" and s.views[s.mission.soldiers[-1].id].visible, "Lena is one of yours, and in the bar")
	await go(s.mission.soldiers[-1].id, 24, 12)
	await picture("freed")


## The telephone at Halden: what a tap says, how it is cut, and what a grenade does to it.
func _telephone() -> void:
	for way: String in ["open", "grenades"]:
		var data := Setup.fill(Setup.read("halden"), 0, {"start": "north", "set": 0})
		data.soldiers[1].merge({"hex": [19, 6], "facing": 1}, true)
		if way == "open":
			data.soldiers[4].merge({"hex": [19, 11], "facing": 1}, true)
		data.enemies = data.enemies.filter(func(d: Dictionary) -> bool: return d.name in ["Bridge", "Path"])
		var m := Mission.from_data(data, 5)
		m.id = "halden"
		await _open(m)
		var at := m.level.telephone
		s.view.look_at_ground(s.centred(Vector2(m.level.centre(at))))
		await f.wait(0.4)
		await f.tap(s.view.to_screen(s.signs.phone.at))
		check("reinforcements" in s.bar.line, "a tap says what it is: " + s.bar.line)
		if way == "open":
			await picture("telephone")
		await aim(4 if way == "open" else 1, way, at if way == "open" else spot(19, 12))
		check("no reinforcements" in s.big.ask.why.to_lower(), "and the tag what it brings: " + s.big.ask.why)
		await picture("telephone-" + way)
		await confirm()
		if way == "open":
			check(not s.signs.phone.cut, "not cut yet")
			await end_turn()
		check(s.signs.phone.cut and "{phone_cut}" in s.lamp.facts, "it is dead, and the lamp shows it: " + s.lamp.facts)
		if way == "grenades":
			await end_turn()
			check("No reinforcements" in s.lamp.facts, "the alarm without lorries: " + s.lamp.facts)
		await picture("telephone-dead-" + way)


# --- What stands in a village ---


## The bell of Halden, from the hex behind the door: what it is, what it would do, the ringing, and he still gets out.
func _bell() -> void:
	var data := Setup.fill(Setup.read("halden"), 0, {"start": "north", "set": 0})
	data.soldiers[0].merge({"hex": [24, 11], "facing": 0}, true)
	data.soldiers[1].merge({"hex": [15, 9], "facing": 1}, true)
	data.enemies = data.enemies.filter(func(d: Dictionary) -> bool: return d.name in ["Bridge", "Path"])
	var m := Mission.from_data(data, 5)
	m.id = "halden"
	await _open(m)
	var rope := m.level.bell
	await f.show(rope)
	await f.wait(0.4)
	await f.tap(s.view.to_screen(s.signs.uses[0].at))
	check("church bell" in s.bar.line and "15 hexes" in s.bar.line, "a tap says what it is: " + s.bar.line)
	await picture("bell")
	await choose(0)
	check(not s.bar.actions.has("use"), "nothing in the bar of who is far away")
	await choose(1)
	await f.show(rope)
	await picture("bell-chosen")
	await aim(1, "use", rope)
	check("still go" in s.bar.line, "and it says that he can still go: " + s.bar.line)
	check(s.mission.preview(1, "use", rope).hears.size() == 1 and "Nobody" not in s.bar.line and apart(), "who hears it is told, and the large tag covers nobody")
	await picture("bell-tag")
	await confirm()
	check(s.sound.made.has("bell") and s.mission.level.is_rung and s.signs.uses.is_empty(), "it rang, and its sign is gone")
	check(s.selected == 1 and not s.mission.reach(1).hexes.is_empty(), "he stays chosen, with the ground where he can go: " + s.bar.line)
	await picture("bell-rung")
	await go(1, 17, 5)
	check(m.soldiers[1].hex == spot(17, 5) and s.selected != 1, "and he goes, once")
	await end_turn()
	await picture("bell-after")


## A lamp of Sorrel: out, missed by a guard who looks that way later, and lit again.
func _lamp() -> void:
	var data := Setup.fill(Setup.read("sorrel"), 0, {"set": 0})
	data.soldiers[0].merge({"hex": [18, 0], "facing": 1}, true)
	data.enemies = data.enemies.filter(func(d: Dictionary) -> bool: return d.name == "North")
	data.enemies[0].merge({"hex": [18, 7], "facing": 1, "looks": [1, 5, 5, 5]}, true)
	data.enemies[0].erase("route")
	var m := Mission.from_data(data, 5)
	m.id = "sorrel"
	await _open(m)
	var lamp := spot(18, 1)
	await f.show(spot(18, 3))
	await f.wait(0.4)
	await f.tap(s.view.to_screen(s.signs.uses.filter(func(one: Dictionary) -> bool: return one.hex == lamp)[0].at))
	check("put it out" in s.bar.line, "a tap on a lamp says what it is: " + s.bar.line)
	await choose(0)
	await f.show(spot(18, 3))
	await picture("lamp-lit")
	await aim(0, "use", lamp)
	check("Nobody you know" in s.bar.line and apart(), "the preview says who looks at it: " + s.bar.line)
	await picture("lamp-tag")
	await confirm()
	check(s.mission.level.is_dark(spot(18, 3)) and not s.map.shown(2).unlit.is_empty(), "it is dark there, also on the screen")
	await picture("lamp-dark")
	await go(1, 30, 13)
	await end_turn()
	check(m.soldiers[-1].group.mark == "?", "he looks that way now, and misses it")
	await picture("lamp-missed")
	await go(0, 24, 1)  # Out of his way.
	for i in 3:
		if not s.mission.level.lamps.has(lamp):
			await end_turn()
	check(s.mission.level.lamps.has(lamp) and s.map.shown(2).is_empty(), "he lit it again: " + s.bar.line)
	await picture("lamp-again")


## The geese in the yard of Wendrel: what they are, who would set them off, a stone among them, and how they sleep it off.
func _geese() -> void:
	var data := Setup.fill(Setup.read("wendrel"), 0, {"start": "west", "set": 0})
	data.soldiers[0].merge({"hex": [23, 14], "facing": 3}, true)
	data.soldiers[1].merge({"hex": [18, 17], "facing": 0}, true)
	data.enemies = data.enemies.filter(func(d: Dictionary) -> bool: return d.name in ["Stable", "Garden"])
	var m := Mission.from_data(data, 5)
	m.id = "wendrel"
	await _open(m)
	var hex: int = m.flocks[0].hex
	var flock: GeeseView = s.flocks[hex]
	var gunner: Squad = m.soldiers.filter(func(one: Squad) -> bool: return one.type.id == "enemy_gunner")[0]
	await f.show(hex)
	await f.wait(0.4)
	await f.tap(f.hex_at(hex))
	check("within 2 hexes" in s.bar.line and s.ink.flocks.size() == 1, "a tap says what they do, with a line round where: " + s.bar.line)
	await picture("geese-1-tapped")
	await choose(1)
	await f.show(hex)
	await aim_here(spot(21, 11))
	check("sets off the geese" in s.bar.line and flock.look == "up_1" and s.ink.flocks.size() == 1, "a way past them says so, and their wings are up: " + s.bar.line)
	check(s.ink.noises.any(func(one: Dictionary) -> bool: return one.at == Vector2(m.level.centre(hex)) and one.far == 9.0 * Level.WIDE), "with how far they are heard")
	await picture("geese-2-way")
	await choose(0)
	check(flock.look == "calm", "nothing of that stays")
	await f.show(hex)
	await aim(0, "distract", hex)
	check("heard up to 9" in s.bar.line and Array(s.plan.hears) == [gunner.id] and apart(), "a stone among them: " + s.bar.line)
	await picture("geese-3-stone")
	await confirm()
	check("cackle" in s.playback.kinds and s.sound.made.has("cackle") and gunner.group.mark == "?" and flock.look == "asleep", "they cackle, he hears it, and they sleep")
	await picture("geese-4-asleep")
	check(await f.drawn_in(2.0) == 0, "they stand still: nothing is drawn")
	await f.tap(f.hex_at(hex))
	check("worn out" in s.bar.line and "turn 3" in s.bar.line, "a tap says until when: " + s.bar.line)
	await end_turn()
	check(flock.look == "asleep", "a turn later they still sleep")
	await picture("geese-5-looks")
	await end_turn()
	check(flock.look == "calm" and m.turn == 3, "and then they are awake")
	Comfort.turn("larger_text", true)
	await _open(m)
	await f.show(hex)
	await f.tap(f.hex_at(hex))
	check("nobody listens" in s.bar.line, "in the alarm the tap says that nobody cares: " + s.bar.line)
	await picture("geese-6-larger")
	Comfort.turn("larger_text", false)


# --- Work and skills ---


func _open_and_blow() -> void:
	await bridge([["Marek", "engineer", 12, 8, 4], ["Ansel", "engineer", 13, 13, 0, "fuse"], ["Harker", "rifleman", 11, 14, 0, "trap"]], [["enemy_rifleman", 17, 3, 3]], {"kind": "all_out"})
	await aim(0, "open", s.mission.places(0, "open")[0])
	await picture("open")
	await confirm()
	await aim(1, "fuse", s.mission.places(1, "fuse")[-1])
	await confirm()
	await aim(2, "trap", s.mission.places(2, "trap")[0])
	await confirm()
	check(s.ink.things.size() == 2, "a charge and a tripwire lie there")
	await picture("laid")
	await go_away(1, 9, 12)
	await end_turn()
	check(s.signs.gaps.size() == 1, "the hedge is open")
	await choose(0)
	await f.press(s.bar.actions["charge"])
	await picture("charge")
	await f.press(s.bar.actions["shoot"])
	await go_away(0, 18, 8)
	await go_away(2, 8, 14)
	await end_turn()
	check(s.mission.charges.is_empty() and s.ink.things.any(func(one: Dictionary) -> bool: return one.kind == "crater"), "the fuse burnt down")
	await picture("blown")


## Walks if he still can.
func go_away(id: int, column: int, row: int) -> void:
	if s.mission.reach(id).has(spot(column, row)):
		await go(id, column, row)


func _skills_one() -> void:
	await bridge([["Corin", "scout", 20, 13, 0, "knife"], ["Harker", "rifleman", 8, 8, 4, "climb"], ["Brandt", "gunner", 7, 10, 5, "go"]], [["enemy_rifleman", 23, 13, 0]], {"kind": "all_out"})
	await strike(0, "knife", 3)
	check(s.mission.soldiers[3].is_out(), "the knife takes him out")
	await bridge([["Corin", "scout", 20, 6, 0, "pull"], ["Harker", "rifleman", 8, 8, 4, "climb"], ["Brandt", "gunner", 7, 10, 5, "go"]], [["enemy_rifleman", 21, 6, 0], ["enemy_rifleman", 17, 3, 3]], {"kind": "all_out"}, {"alarm": {}})
	await go(1, 7, 8)
	await strike(2, "go", 1)
	check(not s.mission.reach(1).hexes.is_empty(), "Go! lets Harker move once more")
	await choose(1)
	await picture("go")
	await aim(1, "climb", s.mission.places(1, "climb")[0])
	await picture("climb")
	await confirm()
	check(s.mission.level.row(s.mission.soldiers[1].hex) == 7, "Harker is over the hedge")
	await choose(0)
	await f.press(s.bar.actions["pull"])
	check(s.target == 3 and "where Corin is" in s.bar.line, "through the window, and it says where the body will lie: " + s.bar.line)
	await picture("pull")
	await f.wait(0.4)
	await confirm()
	check(s.mission.soldiers[3].is_out() and s.views[3].visible and s.views[3].ground == Vector2(s.mission.level.centre(spot(20, 6))), "he lies outside, with Corin")
	await picture("pulled")


func _skills_two() -> void:
	await bridge([["Brandt", "gunner", 12, 11, 4, "cut_down"], ["Marek", "engineer", 14, 11, 1, "patch"], ["Harker", "rifleman", 13, 11, 0]], [["enemy_rifleman", 17, 3, 3]], {"kind": "all_out"}, {}, func(m: Mission) -> void: m.soldiers[2].strength = 4)
	await strike(1, "patch", 2)
	check(s.shown[2].strength == 7, "Harker has 3 back")
	await choose(0)
	await f.press(s.bar.actions["cut_down"])
	check(not s._places.is_empty(), "there is something to cut down: " + s.bar.line)
	await picture("cut-down")
	await aim_here(s._places[0])
	await confirm()
	check(s.signs.gaps.size() == 1, "a hole in the hedge")
	await picture("hole")


## Harker throws smoke: they lose sight of Brandt, it hangs still, and after two turns it is gone. By day, and then by night.
func _smoke() -> void:
	await bridge([["Harker", "rifleman", 12, 11, 0, "smoke"], ["Brandt", "gunner", 14, 11, 0]], [["enemy_rifleman", 20, 11, 3], ["enemy_rifleman", 21, 9, 3]], {"kind": "all_out"}, {}, func(m: Mission) -> void:
		for who in m.soldiers:
			who.exposed = who.side == Squad.OURS
		for g: Group in m.groups.values():
			g.mark = "!"
			g.knows = {0: m.soldiers[0].hex, 1: m.soldiers[1].hex})
	await choose(0)
	await f.press(s.bar.actions["smoke"])
	await picture("smoke-places")
	var hex := -1
	for one in s._places:
		if hex < 0 or s.mission.preview(0, "smoke", one).saves.size() > s.mission.preview(0, "smoke", hex).saves.size():
			hex = one
	await aim_here(hex)
	check(s.target == hex and "can shoot at" in s.bar.line, "it says whom it saves: " + s.bar.line)
	await f.wait(0.35)
	await picture("smoke-preview")
	var red := s.mission.red(2, hex)
	await confirm()
	check(s.mission.smokes.size() == 1 and s.clouds.has(hex) and s.signs.clouds.size() == 1, "a cloud hangs there, with how long it stays")
	check(s.mission.red(2) == red, "the red is what the preview showed")
	await picture("smoke")
	check(await f.drawn_in(2.0) == 0, "it hangs still: nothing is drawn")
	await choose(1)
	await picture("smoke-chosen")
	await end_turn()
	check(s.playback.shots.is_empty() and "1 turn" in s.signs.clouds[0].text, "nobody shot, and it says that one turn is left")
	await picture("smoke-thin")
	await end_turn()
	check(s.clouds.is_empty() and s.signs.clouds.is_empty(), "it is gone")
	await picture("smoke-gone")
	var m := Mission.start("sorrel", 1)
	var who := m.soldiers[0]
	Smoke.put(m, m.level.line(who.hex, 0, 3)[-1])
	await _open(m)
	await f.show(who.hex)
	await picture("smoke-night")
	check(s.clouds.size() == 1, "and by night, from a mission that was going on")


## Plays a written way (tests/routes) with fingers, up to but not including this turn. 0: to the end.
func follow(file: String, until: int = 0, since: int = 1) -> void:
	var turn := 1
	for line in FileAccess.get_file_as_string("res://tests/routes/%s.txt" % file).split("\n"):
		var words := line.strip_edges().split(" ", false)
		if words.is_empty() or words[0] in ["#", "mission", "seed", "set", "start", "held", "expect"] or s.mission.over != "":
			continue
		if words[0] == "turn":
			turn = words[1].to_int()
			while turn >= since and s.mission.turn < turn and s.mission.over == "":
				await end_turn()
			if turn == until:
				return
			continue
		if turn < since:
			continue
		if words[0] == "?":
			words.remove_at(0)
		var id := f.called(words[0])
		for part in " ".join(words.slice(1)).split(";", false):
			await _follow_one(id, part.split(" ", false))


func _follow_one(id: int, words: PackedStringArray) -> void:
	var who := s.mission.soldiers[id]
	var verb := words[0]
	var level := s.mission.level
	if verb in ["move", "sneak", "towards", "creep"]:
		var to := level.at(words[1].get_slice(",", 0).to_int(), words[1].get_slice(",", 1).to_int())
		if verb in ["towards", "creep"]:
			to = Route.nearest(s.mission, who, to, verb == "creep")
		for again in 5:  # Someone he didn't know of can stop him, and then he goes on.
			if to == who.hex:
				break
			await go(id, level.column(to), level.row(to))
		check(who.hex == to, "and %s is there" % who.name)
	elif verb == "lane":
		await lay_lane(id, level.at(words[1].get_slice(",", 0).to_int(), words[1].get_slice(",", 1).to_int()), words[2].to_int())
	elif verb in Plans.ON_GROUND:
		var at := who.hex if verb in ["work", "leave"] else s.mission.places(id, verb)[0] if words.size() < 2 else level.at(words[1].get_slice(",", 0).to_int(), words[1].get_slice(",", 1).to_int())
		await aim(id, verb, at)
		await confirm()
	else:
		await strike(id, verb, f.called(words[1]))


func aim_here(hex: int) -> void:
	await f.show(hex)
	await f.tap(f.hex_at(hex))


func go(id: int, column: int, row: int) -> void:
	await choose(id)
	var hex := spot(column, row)
	if not s.room().grow(-30).has_point(f.at(column, row)):
		await f.show(hex)
	var at := await clear_of(hex)
	await f.tap(at)
	check(s.ghost == hex, "%s can go to %d,%d%s" % [s.mission.soldiers[id].name, column, row, "" if s.ghost == hex else ": " + s.bar.line])
	if s.ghost != hex:
		s._forget()
		s._refresh()
		return
	await f.wait(0.4)
	await f.tap(at)
	await done()


## Where a player would put his finger to choose this hex: beside whoever or whatever covers its middle.
func clear_of(hex: int) -> Vector2:
	for again in 2:
		for off: Vector2 in [Vector2.ZERO, Vector2(55, 0), Vector2(-55, 0), Vector2(0, 50), Vector2(0, -50), Vector2(40, 40), Vector2(-40, 40), Vector2(40, -40), Vector2(-40, -40)]:
			var picture := LevelProjection.to_picture(Vector2(s.mission.level.centre(hex)) + off)
			if s.room().has_point(s.view.to_screen(picture)) and s._who_at(picture, hex) == s.NONE:
				return s.view.to_screen(picture)
		await f.show(hex)
	return f.hex_at(hex)


func strike(id: int, action: String, target: int) -> void:
	if s.selected != id:
		await choose(id)
	await f.press(s.bar.actions[action])
	if s.target != target:
		if not s.room().grow(-20).has_point(f.body(target)):
			await f.show(s.mission.soldiers[target].hex)
		await f.tap(f.body(target))
	check(s.target == target and s.big.visible, "%s: %s" % [action, s.bar.line])
	await f.wait(0.4)
	await f.tap(s.big.get_global_rect().get_center())
	await done()


func _by_the_book() -> void:
	trial("bridge_guard", 1)
	await f.wait(0.4)
	await picture("bridge-brief")
	await f.press(s._sheet.buttons["Start"])
	await picture("bridge")
	check("bridge" in s.lamp.goal and s.signs.notes.size() == 1, "the job stands under the lamp: " + s.lamp.goal)
	await go(0, 21, 21)
	await strike(0, "observe", 5)
	await go(1, 17, 20)
	await go(2, 15, 24)
	await end_turn()
	await end_turn()
	await go(0, 23, 20)
	await strike(0, "takedown", 5)
	await end_turn()
	await go(0, 26, 16)
	await picture("bridge-near")
	await end_turn()
	await go(0, 28, 12)
	await strike(0, "takedown", 4)
	for one: Dictionary in s.signs.people:
		check(not s.signs.note_rects().any(func(r: Rect2) -> bool: return r.intersects(s.signs.body(one.view))), "the name of the place covers nobody")
	await picture("bridge-taken")
	await end_turn()
	await f.wait(0.2)
	check(s.mission.over == "won" and s.mission.turn <= 7, "the bridge guard is won in silence, in %d turns" % s.mission.turn)
	check(s.signs.people.all(func(one: Dictionary) -> bool: return one.mark != "!"), "and nobody ever knew they were there")
	await picture("bridge-won")


## Straight at them, and nobody ever does anything about it.
func _lose_the_bridge() -> void:
	trial("bridge_guard", 3)
	await f.wait(0.4)
	await f.press(s._sheet.buttons["Start"])
	for i in 25:
		if s.mission.over != "":
			break
		for one: Squad in s._able():
			var best := -1
			for hex: int in s.mission.reach(one.id).hexes:
				if best < 0 or s.mission.level.distance(hex, spot(22, 11)) < s.mission.level.distance(best, spot(22, 11)):
					best = hex
			if s.mission.over == "" and best >= 0 and one.hex != best:
				await choose(one.id)
				await f.show(best)
				await f.tap(f.hex_at(best))
				await f.wait(0.4)
				await f.tap(f.hex_at(best))
				await done()
		if s.mission.over == "":
			await end_turn()
	await f.wait(0.2)
	check(s.mission.over == "lost" and s._sheet.buttons.has("Again"), "the bridge guard is lost, in turn %d" % s.mission.turn)
	await picture("bridge-lost")


## How it ends: a win, Again, a loss, Back. And the menu.
func _pages() -> void:
	await scene([["scout", 13, 18, 0, "Corin"], ["enemy_rifleman", 14, 18, 0]], 9)
	await choose(0)
	await f.press(s.bar.actions["takedown"])
	await f.wait(0.35)
	await f.tap(f.body(1))
	await done()
	await f.wait(0.2)
	check(s.mission.over == "won" and is_instance_valid(s._sheet) and s._sheet.buttons.keys() == ["Again", "Back"], "won, with Again and Back")
	await picture("won")
	await f.press(s._sheet.buttons["Again"])
	await f.wait(0.3)
	check(s.mission.turn == 1 and s.mission.over == "" and s._sheet.buttons.has("Start"), "Again starts it from the briefing")
	await f.press(s._sheet.buttons["Start"])
	await f.press(s.menu)
	await f.wait(0.1)
	await picture("menu")
	await f.press(s._sheet.buttons["Symbols"])
	await f.wait(0.3)
	await picture("symbols")
	check(s._sheet.buttons.has("Continue") and SymbolKey.MEANS.all(func(one: Array) -> bool: return Paper.wide(one[1], Comfort.letters(28), Paper.plain) < 380), "every symbol explained, in one line each")
	await f.press(s._sheet.buttons["Back"])
	s.back()
	check(not is_instance_valid(s._sheet) or s._sheet == null, "the back button closes the menu")
	await scene([["scout", 14, 18, 0, "Corin"], ["enemy_rifleman", 17, 18, 3], ["enemy_gunner", 17, 16, 3]], 2, func(m: Mission) -> void:
		m.soldiers[0].strength = 1
		m.is_open = true)
	for i in 6:
		if s.mission.over == "":
			await end_turn()
	await f.wait(0.2)
	check(s.mission.over == "lost" and s._sheet.buttons.has("Again"), "lost, with a page")
	await picture("lost")
	await f.press(s._sheet.buttons["Back"])
	check(left, "Back leaves the mission")


# --- Close combat and rooms ---


func play_close() -> void:
	await _look_inside()
	await _knock_out()
	await _together()
	await _as_one()
	await _first_times()


## What to do about a ?, a !, a report and someone who is down, each told once ever.
func _first_times() -> void:
	MissionSound.keep("hints", 3)  # An older player, who had the first three.
	MissionSound.keep("told", [])
	var alarm := func(m: Mission) -> void: m.alarm = Alarm.from_data({}, m.level)
	var watched := [["scout", 11, 18, 0, "Corin"], ["rifleman", 9, 17, 0, "Harker"], ["enemy_rifleman", 19, 18, 3], ["enemy_rifleman", 27, 16, 3]]
	await scene(watched, 4, alarm)
	check(s.signs.hint.is_empty(), "nothing happened yet, so there is no hint")
	await scene(watched, 4, func(m: Mission) -> void: m.soldiers[2].stays = true)
	await go(0, 13, 18)
	check(s.shown[2].mark == "?" and s.signs.hint.is_empty(), "an old hand doesn't come to look, so nobody says so")
	await scene(watched, 4, alarm)
	await go(0, 13, 18)
	await _told("wonder", "comes to look")
	for what: String in ["larger_text", "left_handed"]:
		Comfort.turn(what, true)
	await scene(watched, 4, alarm)
	await go(0, 13, 18)
	check(s.shown[2].mark == "?" and s.signs.hint.is_empty(), "the next time he gets a ? it says nothing")
	await scene(watched, 4, alarm)
	await go(0, 16, 18)
	await _told("knows", "call the others")
	for what: String in ["larger_text", "left_handed"]:
		Comfort.turn(what, false)
	await scene([["scout", 9, 18, 0, "Corin"], ["rifleman", 8, 17, 0, "Harker"], ["enemy_rifleman", 14, 18, 0], ["enemy_rifleman", 27, 16, 0]], 4, alarm)
	for i in 4:
		await end_turn()
	await _told("report", "every 4 turns")
	await scene([["rifleman", 9, 18, 0, "Harker"], ["scout", 14, 18, 0, "Corin"], ["enemy_rifleman", 17, 18, 3]], 2, func(m: Mission) -> void:
		m.soldiers[1].strength = 1
		m.is_open = true)
	await end_turn()
	await f.wait(0.4)
	await picture("hint-down")
	check("rescue" in s.signs.hint.get("text", ""), "someone down: " + s.signs.hint.get("text", ""))
	_hint_is_apart()
	await f.wait(1.0)
	await go(0, 13, 18)
	check("rescue" in s.signs.hint.get("text", "") and "down" not in s._told, "it stays while there is something to do")
	_hint_is_apart()
	await f.tap(f.body(1))
	await f.wait(0.35)
	await f.tap(s.big.get_global_rect().get_center())
	await done()
	check(s.signs.hint.is_empty() and MissionSound.setting("told", []).size() == 4, "and is gone when he is rescued: %s" % [MissionSound.setting("told", [])])


func _told(key: String, text: String) -> void:
	await f.wait(0.4)
	await picture("hint-" + key)
	check(text in s.signs.hint.get("text", ""), "a hint for %s: %s" % [key, s.signs.hint.get("text", "")])
	check(s.signs.hint.get("text", "").split(" ").size() <= 10, "of at most 10 words")
	_hint_is_apart()
	s._on_tap(Vector2(-5000, -5000), Vector2(-9000, -9000))
	check(key not in s._told, "a tap at once doesn't put it away")
	await f.wait(1.0)
	s._on_tap(Vector2(-5000, -5000), Vector2(-9000, -9000))
	check(key in MissionSound.setting("told", []) and s.signs.hint.is_empty(), "a tap after that does, for good")


func _hint_is_apart() -> void:
	var rect := s.signs.hint_rect
	check(rect.has_area() and s.room().encloses(rect) and not (s.signs.bodies() + s.signs.mark_rects() + s.signs.panels).any(func(other: Rect2) -> bool: return other.intersects(rect)), "it is on the screen and covers nobody: %s" % rect)


## You can look into a house before you go in, and see what is left to look at.
func _look_inside() -> void:
	await scene([["scout", 13, 24, 0, "Corin"], ["rifleman", 11, 24, 0, "Vale"], ["enemy_rifleman", 34, 3, 0]], 3)
	var level := s.mission.level
	var house: int = level.house[spot(17, 21)]
	var name_ := level.houses[house]
	var blind := -1  # A place inside, before anyone has looked.
	var peek := -1
	for hex: int in s.mission.reach(0).hexes:
		if level.house[hex] == house and blind < 0 and not level.clear(spot(13, 24), hex) and not level.clear(spot(11, 24), hex):
			blind = hex
		elif level.house[hex] < 0 and s.mission.rooms(0, hex).any(func(room: Dictionary) -> bool: return room.house == house and room.unseen.size() > 2) and peek < 0:
			peek = hex
	check(blind >= 0 and peek >= 0, "he can get in, and to a place to look in")
	await choose(0)
	check(not s.view._roofs[name_].open, "the roof is on")
	await f.tap(f.hex_at(blind))
	check("Nobody has looked inside yet" in s.bar.line and "hidden" not in s.bar.line, "going in blind says so: " + s.bar.line)
	await f.wait(0.4)
	await picture("blind")
	await f.tap(f.hex_at(peek))
	check("looks inside" in s.bar.line, "the line says that he looks in: " + s.bar.line)
	check(s.view._roofs[name_].open and not s.map.shown(2).is_empty(), "the roof is off, with what he wouldn't see in shadow")
	await f.wait(0.5)
	await picture("peek")
	await f.tap(f.hex_at(peek))
	await done()
	check(s.view._roofs[name_].open, "and stays off while he looks in")
	await picture("looks-in")


## Two guards who see each other: one friend for each, and one tap more. Also with larger text.
func _together() -> void:
	var people := [["scout", 16, 18, 0, "Corin"], ["rifleman", 26, 18, 3, "Harker"], ["enemy_rifleman", 17, 18, 0], ["enemy_rifleman", 25, 18, 3], ["enemy_rifleman", 34, 3, 0]]
	for large: bool in [true, false]:
		Comfort.turn("larger_text", large)
		await scene(people, 9)
		await choose(0)
		await f.press(s.bar.actions["takedown"])
		await f.wait(0.4)
		var tags := s.signs.tags.filter(func(tag: Dictionary) -> bool: return tag.text == "Together")
		check(s.target == 2 and tags.size() == 1 and tags[0].id == 3 and tags[0].more == "Harker", "the other guard has a tag: Together, Harker")
		check("Tap him too: Harker" in s.bar.line, "the line says what for: " + s.bar.line)
		await picture("together-offer" + ("-large" if large else ""))
		check(apart(), "the tags cover nobody")
		var before := state()
		await f.tap(f.body(3))
		await f.tap(f.body(3))
		check(state() == before and s._pair.chosen.get("id", -1) == 1 and "Harker" in s.big.ask.also, "a quick double tap only shows it: " + s.bar.line)
		await f.wait(0.4)
		await picture("together" + ("-large" if large else ""))
		check(apart() and s.room().encloses(s.big.get_global_rect()), "nothing is covered, and the large tag is on the screen")
	s._on_portrait(0)
	check(s._pair.chosen.is_empty() and s.target == MissionScreen.NONE, "his portrait takes it back")
	await f.press(s.bar.actions["takedown"])
	await f.wait(0.4)
	await f.tap(s.signs.tag_rect(3).get_center())
	await f.wait(0.4)
	await f.tap(f.body(3))
	await f.wait(0.25)
	await picture("together-strike")
	await done()
	check("together" in s.playback.kinds and s.mission.soldiers[2].is_out() and s.mission.soldiers[3].is_cold(), "both are down")
	check(s.shown[2].strength == 0 and s.shown[3].cold and s.shown[3].mark == "" and "mark" not in s.playback.kinds, "and nobody knows")
	check(s.mission.soldiers[0].acted and s.mission.soldiers[1].acted and s.selected == MissionScreen.NONE, "both have acted")
	await picture("together-after")


## The same two guards, but both of yours stand further off: only who have a bond can go there first and strike together.
func _as_one() -> void:
	var people := [["scout", 12, 18, 0, "Corin"], ["rifleman", 30, 18, 3, "Harker"], ["enemy_rifleman", 17, 18, 0], ["enemy_rifleman", 25, 18, 3], ["enemy_rifleman", 34, 3, 0]]
	var bond := func(m: Mission) -> void:
		m.soldiers[0].bond = "Harker"
		m.soldiers[1].bond = "Corin"
	await scene(people, 9)
	await choose(0)
	await f.press(s.bar.actions["takedown"])
	check(s.target == 2 and s.ghost != MissionScreen.NONE and s.signs.tags.all(func(tag: Dictionary) -> bool: return tag.text != "Together"), "without a bond nobody goes along")
	for large: bool in [true, false]:
		Comfort.turn("larger_text", large)
		await scene(people, 9, bond)
		await choose(0)
		await f.press(s.bar.actions["takedown"])
		await f.wait(0.4)
		var tags := s.signs.tags.filter(func(tag: Dictionary) -> bool: return tag.text == "Together")
		check(tags.size() == 1 and tags[0].id == 3 and tags[0].more == "{walk} Harker", "the other guard has a tag: Together, and Harker goes there")
		check("goes there first" in s.bar.line, "and so says the line: " + s.bar.line)
		await picture("as-one-offer" + ("-large" if large else ""))
		check(apart(), "the tags cover nobody")
		var before := state()
		await f.tap(f.body(3))
		check(state() == before and s._pair.is_as_one() and "Both go" in s.big.ask.first and "Harker" in s.big.ask.also, "a tap shows both: " + s.bar.line)
		check(s.ink.path.size() > 1 and s.ink.path_too.size() > 1 and not s.effects.aim.is_empty() and not s.effects.aim_too.is_empty(), "both ways and both blows")
		await f.wait(0.4)
		await picture("as-one" + ("-large" if large else ""))
		check(apart() and s.room().encloses(s.big.get_global_rect()), "nothing is covered, and the large tag is on the screen")
	s._on_portrait(0)
	check(s._pair.chosen.is_empty() and s.ink.path_too.is_empty(), "his portrait takes it back")
	await f.press(s.bar.actions["takedown"])
	await f.wait(0.4)
	await f.tap(f.body(3))
	await f.wait(0.4)
	await f.tap(f.body(3))
	while s.busy and s.shown[2].strength > 0 and not s.shown[3].cold:
		await tour.process_frame
	await picture("as-one-strike")
	await done()
	check(s.playback.kinds.count("move") == 2 and "together" in s.playback.kinds and s.mission.soldiers[2].is_out() and s.mission.soldiers[3].is_cold(), "both went, and both are down: %s" % [s.playback.kinds])
	check("mark" not in s.playback.kinds and s.mission.soldiers[0].struck, "nobody knows, and it is done for this mission")
	for large: bool in [true, false]:
		Comfort.turn("larger_text", large)
		await scene(people, 9, func(m: Mission) -> void:
			bond.call(m)
			m.soldiers[1].hex = m.level.at(29, 18)
			m.move(1, m.level.at(30, 18)))
		await choose(0)
		await f.press(s.bar.actions["takedown"])
		await f.wait(0.4)
		check("comes once more" in s.bar.line and s.signs.tags.any(func(tag: Dictionary) -> bool: return tag.text == "Together" and tag.more == "{walk} Harker again"), "who has moved comes once more: " + s.bar.line)
		check(apart(), "the tags cover nobody")
		await f.tap(f.body(3))
		await f.wait(0.4)
		check("Harker comes once more" in s.bar.line and "again" in s.big.ask.first, "and so says the line: " + s.bar.line)
		check(apart() and s.room().encloses(s.big.get_global_rect()), "nothing is covered")
		await picture("as-one-again" + ("-large" if large else ""))
	await f.tap(f.body(3))
	await done()
	check(s.mission.soldiers[2].is_out() and s.mission.soldiers[3].is_cold(), "and it is done")
	await scene(people + [["enemy_rifleman", 14, 18, 0]], 9, bond)
	s.mission.soldiers[5].spotted = false  # As if you had never seen him.
	s.mission.soldiers[5].last_hex = -1
	s._sync()
	s._refresh()
	await choose(0)
	await f.press(s.bar.actions["takedown"])
	await f.wait(0.4)
	await f.tap(f.body(3))
	await f.wait(0.4)
	check(s._pair.is_as_one(), "he stands in the way, but you don't know him: " + s.bar.line)
	await f.tap(f.body(3))
	await done()
	check(not s.mission.soldiers[0].struck and not s.mission.soldiers[1].moved and "didn't strike" in s.bar.line, "stopped on the way: " + s.bar.line)
	await picture("as-one-stopped")


## Two in one turn, in silence, from a few steps away and without choosing a place first.
func _knock_out() -> void:
	await scene([["rifleman", 10, 18, 0, "Harker"], ["engineer", 10, 20, 0, "Marek"], ["enemy_rifleman", 14, 18, 0]], 3)
	await choose(0)
	var card: BarCard = s.bar.actions["knock_out"]
	check(card.below == "goes there" and not card.pale, "he can go there and do it: " + card.below)
	await f.press(card)
	check(s.target == 2 and s.ghost != MissionScreen.NONE and s.big.ask.noise == "{silent} Silent, if nobody sees him", "one tap shows it all, and it is silent")
	await f.wait(0.4)
	await picture("knock-out")
	await f.tap(s.big.get_global_rect().get_center())
	await done()
	check(s.mission.soldiers[2].is_cold() and s.mission.is_hidden(0), "he is out cold, and nobody knows")
	await picture("out-cold")
	await choose(1)
	await f.press(s.bar.actions["knock_out"])
	check(s.big.ask.action == "FINISH HIM", "the next one finishes him")
	await f.wait(0.4)
	await picture("finish")
	await f.tap(s.big.get_global_rect().get_center())
	await done()
	check(s.mission.soldiers[2].is_out() and s.mission.over == "won", "in silence")
