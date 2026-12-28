class_name WatchTour
extends RefCounted
## The tour's part `watch`: a finger held on a place shows who watches it, and never chooses, moves or shoots.

var tour: SceneTree  ## tools/tour.gd
var hand: MissionTour
var f: Fingers
var s: MissionScreen


func _init(tour_: SceneTree, main: Control) -> void:
	tour = tour_
	hand = MissionTour.new(tour_, main)
	f = hand.f
	f.out = "res://../out/tour-24-"


func check(ok: bool, what: String) -> void:
	tour.check(ok, what)


func play() -> void:
	await _anywhere()
	await _finger()
	await _then_a_tap()
	await _their_turn()
	await _hint()
	await _by_night()
	hand._limits()


func _scene() -> void:
	await hand.scene([["scout", 9, 18, 0, "Corin"], ["rifleman", 8, 17, 0, "Harker"], ["enemy_rifleman", 17, 18, 3], ["enemy_gunner", 19, 16, 3], ["enemy_rifleman", 14, 20, 0], ["enemy_rifleman", 28, 22, 3]], 3)
	s = hand.s
	await f.show(hand.spot(14, 18))


## Puts a finger down and lifts it after a while.
func _hold(at: Vector2, seconds: float = 0.6) -> void:
	f.touch(0, at, true)
	await f.wait(seconds)
	f.touch(0, at, false)
	await tour.process_frame


## Whether the lines and the sentence say what the rules say, about everyone they name and nobody else.
func _honest() -> bool:
	var it := s.mission.danger(s.watch.hex, s.selected)
	var ids := {}
	for one: Dictionary in it.eyes + it.threats:
		ids[one.id] = true
	for id: int in Array(it.hears) + Array(it.smelled_by):
		ids[id] = true
	var shown := s.watch.marks.map(func(mark: Dictionary) -> SoldierView: return mark.view)
	return shown.size() == ids.size() and ids.keys().all(func(id: int) -> bool: return s.views[id] in shown and s.shown[id].known) \
			and it.threats.all(func(one: Dictionary) -> bool: return s.watch.marks[shown.find(s.views[one.id])].text.ends_with("%d%%" % one.chance)) \
			and s.bar.line == MissionWords.danger(s.mission, it, s.called)


func _anywhere() -> void:
	await _scene()
	var before := hand.state()
	var hex := hand.spot(13, 18)
	f.touch(0, f.hex_at(hex), true)
	await f.wait(0.3)
	check(s.watch.hex == -1, "after 0.3 s nothing is asked yet")
	await f.wait(0.2)
	check(s.watch.hex == hex, "after 0.4 s it shows, while the finger is still there")
	f.touch(0, f.hex_at(hex), false)
	await f.wait(1.0)
	check(s.watch.hex == hex and s.selected == -1, "and stays when it lifts, with nobody chosen")
	check(_honest() and s.watch.marks.size() >= 2, "as the rules have it: " + s.bar.line)
	await hand.picture("anyone")
	_apart()
	await hand.choose(f.called("Corin"))
	check(s.watch.hex == -1 and s.watch.marks.is_empty() and s.selected == 0, "choosing somebody puts it away")
	hex = hand.spot(22, 18)
	check(not s.mission.reach(0).has(hex), "a place that Corin can't reach this turn")
	await _hold(f.hex_at(hex))
	check(s.watch.hex == hex and s.selected == 0 and _honest(), "can be asked about too: " + s.bar.line)
	await hand.picture("far")
	hex = hand.spot(13, 18)
	await _hold(f.hex_at(hex))
	check(s.watch.hex == hex and _honest() and "Corin" in s.bar.line, "holding somewhere else asks about that, and it is about Corin: " + s.bar.line)
	await hand.picture("corin")
	Comfort.turn("larger_text", true)
	s._place()
	s._refresh()
	await hand.picture("larger-text")
	_apart()
	Comfort.turn("larger_text", false)
	s._place()
	s._refresh()
	await f.press(s.menu)
	s._close_sheet()
	var drawn := await f.drawn_in(3.0)
	check(drawn <= 2, "it stands still: drawn %d times in 3 s" % drawn)
	check(hand.state() == before, "and nothing has happened")


## The notes with what each does cover nobody and not each other.
func _apart() -> void:
	var rects := s.watch.marks.map(func(mark: Dictionary) -> Rect2: return mark.rect)
	var fine := true
	for i in rects.size():
		for other: Rect2 in s.signs.bodies() + s.signs.mark_rects() + s.signs.panels + rects.slice(i + 1):
			fine = fine and not (rects[i] as Rect2).grow(-2).intersects(other)
	check(fine and rects.all(func(rect: Rect2) -> bool: return s.room().encloses(rect)), "%d notes on the screen that cover nobody and not each other" % rects.size())


## What isn't a hold: a tap, a drag, two fingers. And a hold that turns into a drag.
func _finger() -> void:
	await _scene()
	var before := hand.state()
	var at := f.hex_at(hand.spot(13, 18))
	await f.tap(at)
	await f.wait(0.6)
	check(s.watch.hex == -1, "a quick tap asks nothing")
	var looked := s.view.looks_at()
	f.touch(0, at, true)
	await f.wait(0.2)
	f.slide(0, at + Vector2(-60, 0), Vector2(-60, 0))
	await f.wait(0.8)
	f.touch(0, at + Vector2(-60, 0), false)
	check(s.watch.hex == -1 and s.view.looks_at() != looked, "a finger that moved before that only moves the view, also when it then stays")
	f.touch(0, at, true)
	await f.wait(0.1)
	f.touch(1, at + Vector2(200, 0), true)
	await f.wait(0.8)
	f.touch(1, at + Vector2(200, 0), false)
	await f.wait(0.8)
	f.touch(0, at, false)
	check(s.watch.hex == -1, "nor do two fingers")
	looked = s.view.looks_at()
	f.touch(0, at, true)
	await f.wait(0.2)
	f.slide(0, at + Vector2(9, 4), Vector2(9, 4))
	await f.wait(0.4)
	var hex := s.watch.hex
	f.slide(0, at + Vector2(-5, 8), Vector2(-14, 4))
	check(hex >= 0 and s.view.looks_at() == looked, "a finger that trembles is still")
	f.slide(0, at + Vector2(-90, 0), Vector2(-85, -8))
	f.touch(0, at + Vector2(-90, 0), false)
	check(s.watch.hex == hex and s.view.looks_at() != looked, "once it shows, dragging moves the view and it stays")
	await hand.choose(0)
	for from: Vector2 in [f.body(1), f.body(2), f.hex_at(hand.spot(11, 18))]:
		await _hold(from)
	check(hand.state() == before and s.selected == 0 and s.ghost == -1 and s.target == -1 and not s.busy, "holding a friend, an enemy or the blue ground never chooses, moves or shoots")


## After holding, the first tap never carries anything out.
func _then_a_tap() -> void:
	await _scene()
	var before := hand.state()
	await hand.choose(1)
	var hex := hand.spot(9, 16)
	await f.tap(f.hex_at(hex))
	await f.wait(0.4)
	check(s.ghost == hex, "a place in the preview")
	await _hold(f.hex_at(hex))
	check(s.watch.hex == hex and s.ghost == -1, "holding it puts the preview away")
	await f.wait(0.4)
	await f.tap(f.hex_at(hex))
	check(hand.state() == before and s.ghost == hex and s.watch.hex == -1, "and a tap on it is a first tap again")
	await f.wait(0.4)
	await f.tap(f.body(2))
	check(s.target == 2 and s.big.visible, "a target in the preview")
	await f.wait(0.4)
	await _hold(f.body(2))
	check(not s.big.visible and s.target == -1, "holding him puts that away too")
	await f.wait(0.4)
	await f.tap(f.body(2))
	check(hand.state() == before and s.target == 2, "and the next tap only aims")
	await _hold(f.hex_at(hex))
	await f.tap(f.hex_at(hand.spot(22, 12)))
	check(s.watch.hex == -1 and s.selected == 1 and s.ghost == -1, "a tap beside everything only puts it away: he stays chosen")
	await f.press(s.bar.end)
	await f.wait(0.4)
	await _hold(f.hex_at(hex))
	await f.press(s.bar.end)
	check(hand.state() == before and s.ending and s.watch.hex == -1, "and End turn asks again")


func _their_turn() -> void:
	await _scene()
	await f.press(s.bar.end)
	await f.wait(0.35)
	await f.press(s.bar.end)
	check(s.busy, "the enemy's turn")
	f.touch(0, f.hex_at(hand.spot(13, 18)), true)
	for i in 40:
		await tour.process_frame
	check(s.watch.hex == -1, "nothing can be asked then")
	f.touch(0, f.hex_at(hand.spot(13, 18)), false)
	await f.ready()


func _hint() -> void:
	MissionSound.keep("hints", 3)
	MissionSound.keep("told", [])
	await hand.scene([["scout", 4, 18, 0, "Corin"], ["enemy_rifleman", 15, 18, 0]], 3)
	s = hand.s
	await hand.end_turn()
	await hand.choose(0)
	await f.show(hand.spot(9, 18))
	await hand.picture("hint")
	check("Hold any place" in s.signs.hint.get("text", ""), "once ever a hint says so: " + s.signs.hint.get("text", ""))
	hand._hint_is_apart()
	await _hold(f.hex_at(hand.spot(9, 18)))
	check("hold" in MissionSound.setting("told", []) and s.signs.hint.is_empty(), "and it is gone by doing it")


func _by_night() -> void:
	hand.trial("sorrel", 3)
	s = hand.s
	await f.wait(0.4)
	if s._sheet.buttons.has("Start"):
		await f.press(s._sheet.buttons["Start"])
	await hand.choose(0)
	var before := hand.state()
	var best := -1
	var most := 0
	for hex in s.mission.level.count:  # Where most of them do something.
		var it := s.mission.danger(hex, 0)
		var many: int = it.eyes.size() * 2 + it.hears.size() + it.threats.size()
		if many > most:
			most = many
			best = hex
	await f.show(best)
	await _hold(f.hex_at(best))
	await hand.picture("night")
	check(s.watch.hex == best and _honest() and hand.state() == before, "in a whole mission: " + s.bar.line)
	_apart()
	s.view.zoom_to(LevelView.NEAR)
	await f.show(best)
	await _hold(f.hex_at(best))
	await hand.picture("night-near")
	check(s.watch.hex == best, "and from near by, where the notes of who is out of view wait at the edge")
	_apart()
