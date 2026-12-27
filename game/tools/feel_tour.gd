class_name FeelTour
extends RefCounted
## The tour's part `feel`: a still screen isn't drawn (ADR-086), what a shot sounds like, soot on the ground, and motions that end where they should.

var tour: SceneTree  ## tools/tour.gd
var hand: MissionTour
var f: Fingers


func _init(tour_: SceneTree, main: Control) -> void:
	tour = tour_
	hand = MissionTour.new(tour_, main)
	f = hand.f
	f.out = "res://../out/tour-23-"


func check(ok: bool, what: String) -> void:
	tour.check(ok, what)


func play() -> void:
	check(Engine.max_fps == 30 and OS.low_processor_usage_mode, "at most 30 frames a second, and none while nothing moves")
	check(not DisplayServer.screen_is_kept_on(), "the tablet may turn its screen off")
	await _still("the home page")
	await _still_in_a_mission()
	await _sounds()
	await _strength()
	await _crawl()
	await _steps()
	await _soot()
	await _a_wreck()
	await _leave_halfway()
	hand._limits()


func _still(where: String) -> void:
	var drawn := await f.drawn_in(3.0)
	check(drawn <= 2, "%s stands still: drawn %d times in 3 s" % [where, drawn])


func _still_in_a_mission() -> void:
	hand.trial("village_fight", 7)
	await f.wait(0.4)
	await _still("the briefing")
	await f.press(hand.s._sheet.buttons["Start"])
	await _still("a mission that waits")
	await hand.choose(f.called("Harker"))
	await _still("a chosen soldier")
	check(hand.s.map.visible, "the areas are drawn while there are some")
	await _roofs()
	check(hand.s._steady.slowest_tap > 0.0, "a tap is measured: %s" % hand.s._steady.words())
	await f.press(hand.s.bar.end)
	await f.wait(0.35)
	await f.press(hand.s.bar.end)
	check(hand.s.busy and DisplayServer.screen_is_kept_on(), "the screen stays on while the enemy has his turn")
	check(not hand.s.map.visible and range(4).all(func(i: int) -> bool: return hand.s.map.shown(i).values().all(func(hexes: PackedInt32Array) -> bool: return hexes.is_empty())), "and the sheet of the areas isn't drawn: by day it is empty then")
	await hand.picture("their-turn")
	await f.ready()
	check(not DisplayServer.screen_is_kept_on(), "and may go off after it")
	check(hand.s._steady.frames > 10 and hand.s._steady.slowest >= hand.s._steady.thinking, "that turn is measured, with the thinking: %s" % hand.s._steady.words())
	await _still("the turn after it")
	await f.press(hand.s.menu)
	await f.wait(0.1)
	await hand.picture("menu")
	hand.s._close_sheet()


## All the roofs change in one frame, and the heights go to the graphics chip once.
func _roofs() -> void:
	var view := hand.s.view
	await tour.process_frame
	var before := view.lifts
	for open: bool in [true, false, true]:
		for house in hand.s.mission.level.houses:
			view.open_roof(house, open)
	await tour.process_frame
	check(view.lifts == before + 1 and hand.s.mission.level.houses.size() > 1, "%d roofs that open, close and open in one frame are one update" % hand.s.mission.level.houses.size())
	for house in hand.s.mission.level.houses:
		view.open_roof(house, false)
	hand.s.open_roofs()
	await tour.process_frame
	check(view.lifts == before + 2, "and one more when they close")


## Two shots with a seed for a miss first and then a hit.
func _sounds() -> void:
	var people := [["rifleman", 12, 17, 0, "Harker"], ["rifleman", 12, 18, 0, "Vale"], ["enemy_rifleman", 18, 17, 3]]
	for with_seed in range(1, 30):
		var probe := Mission.on(Level.named(MissionTour.LEVEL), with_seed)
		probe.is_open = true
		probe.win = {}
		for one: Array in people:
			probe.add(Squad.OURS if one.size() > 4 else Squad.THEIRS, one[0], probe.level.at(one[1], one[2]), one[3], one[4] if one.size() > 4 else "")
		if probe.act(0, "shoot", 2)[0].get("hit", -1) == 0 and probe.act(1, "shoot", 2).any(func(e: Dictionary) -> bool: return e.kind == "shot" and e.hit == 1):
			await hand.scene(people, with_seed, func(m: Mission) -> void: m.is_open = true)
			break
	var made := hand.s.sound.made
	made.clear()
	await _shoot(0, 2)
	made = hand.s.sound.made
	check("bolt" in made and "ricochet" in made and "thud" not in made, "a miss: the bolt, the shot and a ricochet: %s" % [made])
	hand.s.sound.made.clear()
	await _shoot(1, 2)
	made = hand.s.sound.made
	check("bolt" in made and "thud" in made and "ricochet" not in made and "drum" not in made, "a hit: the bolt, the shot and a thud: %s" % [made])


func _shoot(id: int, at: int) -> void:
	await hand.choose(id)
	await f.tap(f.body(at))
	await f.tap_again(f.body(at))
	await hand.done()


## From hiding it is sure, so there is no bolt. And his strength falls off one by one.
func _strength() -> void:
	for calm: bool in [false, true]:
		Comfort.turn("calm_picture", calm)
		await hand.scene([["rifleman", 12, 18, 0, "Harker"], ["enemy_rifleman", 17, 18, 0]], 9)
		var seen: Array[int] = []
		hand.s.playback.changed.connect(func() -> void:
			if hand.s.shown[1].strength != (6 if seen.is_empty() else seen[-1]):
				seen.append(hand.s.shown[1].strength))
		hand.s.sound.made.clear()
		await _shoot(0, 1)
		var left := hand.s.mission.soldiers[1].strength
		check("bolt" not in hand.s.sound.made and "thud" in hand.s.sound.made, "a sure shot has no bolt")
		check(seen[-1] == left and (seen.size() == 6 - left if not calm else seen == [left]), "his strength goes %s: %s" % ["at once in a calm picture" if calm else "one by one", seen])
	Comfort.turn("calm_picture", false)


func _crawl() -> void:
	for hurried: bool in [false, true]:
		await hand.scene([["rifleman", 12, 18, 0, "Harker"], ["enemy_rifleman", 34, 5, 3]], 9, func(m: Mission) -> void: m.soldiers[0].pinned = Squad.PINNED)
		await hand.choose(0)
		var who: SoldierView = hand.s.views[0]
		var from := who.ground
		var to: int = Array(hand.s.mission.reach(0).hexes).filter(func(hex: int) -> bool: return hex != hand.s.mission.soldiers[0].hex)[0]
		await f.tap(f.hex_at(to))
		await f.wait(0.4)
		await f.tap(f.hex_at(to))
		var between := 0
		while hand.s.busy:
			if hurried:
				hand.s.playback.hurry()
			var there := Vector2(hand.s.mission.level.centre(to))
			between += int(who.ground.distance_to(from) > 5.0 and who.ground.distance_to(there) > 5.0)
			await tour.process_frame
		check(between >= (2 if hurried else 8) and who.ground == Vector2(hand.s.mission.level.centre(to)), "who is pinned glides to his hex%s: %d pictures on the way" % [", also when hurried" if hurried else "", between])


## Steps for a walk, none for a sneak, and none for an enemy who isn't on the map.
func _steps() -> void:
	await hand.scene([["rifleman", 8, 18, 0, "Harker"], ["rifleman", 8, 20, 0, "Vale"], ["enemy_rifleman", 34, 5, 3]], 9, func(m: Mission) -> void: m.is_open = true)
	for paces: Array in [["walk", 0], ["sneak", 1]]:
		var id: int = paces[1]
		await hand.choose(id)
		var level := hand.s.mission.level
		var from := hand.s.mission.soldiers[id].hex
		var hexes: Array = Array(hand.s.mission.reach(id).hexes)
		hexes.sort_custom(func(a: int, b: int) -> bool: return level.distance(a, from) < level.distance(b, from))
		var to: int = hexes[-1] if paces[0] == "walk" else hexes.filter(func(hex: int) -> bool: return level.distance(hex, from) == 2)[0]
		hand.s.sound.made.clear()
		await hand.go(id, level.column(to), level.row(to))
		var steps := hand.s.sound.made.count("step")
		check(steps >= 3 if paces[0] == "walk" else steps == 0, "a %s makes %d steps" % [paces[0], steps])
	var foe := hand.s._view_of(hand.s.mission.soldiers[2])
	for known: bool in [true, false]:
		hand.s.shown[2].known = known
		hand.s.sound.made.clear()
		foe.place(Vector2(3000, 2500), 0)
		foe.walk(PackedVector2Array([Vector2(3800, 2500)]))
		hand.s.playback.playing = true
		await f.wait(1.0)
		var early := hand.s.sound.made.count("step")
		hand.s.shown[2].known = false  # Out of sight halfway.
		await f.wait(1.0)
		check(hand.s.sound.made.count("step") == early, "and not once he is out of sight")
		hand.s.playback.playing = false
		foe.finish()
		check(("step" in hand.s.sound.made) == known, "an enemy who is %s" % ("on the map is heard walking" if known else "not on the map isn't heard"))


func _soot() -> void:
	await hand.scene([["rifleman", 12, 18, 0, "Harker"], ["enemy_rifleman", 16, 18, 3]], 5)
	check(hand.s.marks.soot.is_empty(), "no marks before a fight")
	await hand.choose(0)
	await f.press(hand.s.bar.actions["grenades"])
	await f.tap(f.hex_at(hand.spot(16, 18)))
	await f.tap_again(f.hex_at(hand.spot(16, 18)))
	await hand.done()
	check(hand.s.marks.soot == [Vector2(hand.s.mission.level.centre(hand.spot(16, 18)))], "a grenade leaves soot where it landed")
	hand.s._close_sheet()
	hand.s.marks.add(Vector2(hand.s.mission.level.centre(hand.spot(20, 17))))
	hand.s.ink.things.append({"kind": "crater", "at": Vector2(hand.s.mission.level.centre(hand.spot(23, 17)))})  # To compare.
	hand.s.ink.queue_redraw()
	hand.s.view.zoom_to(1.0)
	await f.show(hand.spot(21, 17))
	await f.wait(1.5)
	await hand.picture("soot-day")
	for i in 70:
		hand.s.marks.add(Vector2(1000 + i * 60, 1500 + (i % 7) * 200))
	check(hand.s.marks.soot.size() == GroundMarks.MOST, "never more than %d marks" % GroundMarks.MOST)
	await f.wait(0.3)
	await hand.picture("soot-many")
	hand.trial("kestrane", 1)
	await f.wait(0.4)
	await f.press(hand.s._sheet.buttons["Start"])
	var near := Vector2(hand.s.mission.level.centre(hand.s.mission.soldiers[0].hex))
	hand.s.marks.add(near + Vector2(320, 0))
	hand.s.ink.things.append({"kind": "crater", "at": near + Vector2(320, 420)})
	hand.s.ink.queue_redraw()
	hand.s.view.zoom_to(1.0)
	hand.s.view.look_at_ground(near)
	await f.wait(0.3)
	await hand.picture("soot-night")


func _leave_halfway() -> void:
	await f.press(hand.s.bar.end)
	await f.wait(0.35)
	await f.press(hand.s.bar.end)
	check(DisplayServer.screen_is_kept_on(), "the enemy has his turn")
	hand.main.home()
	await f.wait(0.2)
	check(not DisplayServer.screen_is_kept_on(), "who leaves then doesn't keep the screen on")


## A burning tank has six pictures a second, so that is how often it is drawn.
func _a_wreck() -> void:
	hand.trial("brannock", 1, {"start": "west", "set": 1})
	await f.wait(0.4)
	await f.press(hand.s._sheet.buttons["Start"])
	var tank: SoldierView = hand.s.views[hand.s.mission.tanks[0].id]
	tank.take("fallen")
	var drawn := await f.drawn_in(3.0)
	check(drawn >= 15 and drawn <= 20, "a burning tank is drawn %d times in 3 s" % drawn)
