class_name DayTour
extends RefCounted
## The tour's part `day`: rain and fog (ADR-096). A track in the crops that is left, warned for and found, a guard in the fog, the page that tells it, and that the picture stands still.

var tour: SceneTree  ## tools/tour.gd
var start: Control  ## The game.
var way: CampaignTour
var hand: MissionTour
var f: Fingers


func _init(tour_: SceneTree, start_: Control) -> void:
	tour = tour_
	start = start_
	way = CampaignTour.new(tour_, start_)
	hand = way.hand
	f = hand.f
	f.out = "res://../out/tour-24-"


func check(ok: bool, what: String) -> void:
	tour.check(ok, what)


func play() -> void:
	await _rain()
	await _fog()
	await _on_the_road()
	await _fits()
	await _by_night()
	hand._limits()
	CampaignSave.erase()


func _still(where: String) -> void:
	var drawn := await f.drawn_in(3.0)
	check(drawn <= 2, "%s stands still: drawn %d times in 3 s" % [where, drawn])


## Corin sneaks through the corn before a guard who can't see him there, but sees the track.
func _rain() -> void:
	await hand.scene([["scout", 3, 23, 0, "Corin"], ["enemy_rifleman", 13, 23, 3]], 1, func(m: Mission) -> void: m.day = Day.named("rain"))
	var s := hand.s
	check(s.lamp.day == "{rain} Rain", "the lamp says that it rains")
	check(s.bar.line == s.mission.day.words, "and so does the line: " + s.bar.line)
	await hand.picture("rain")
	await _still("the rain")
	await hand.choose(0)
	await f.tap(f.hex_at(hand.spot(7, 23)))
	check(s.ghost == hand.spot(7, 23) and "will see his track" in s.bar.line, "the preview warns: " + s.bar.line)
	await hand.picture("rain-warning")
	await f.wait(0.4)
	await f.tap(f.hex_at(hand.spot(7, 23)))
	await hand.done()
	check(s.tracks.tracks.size() == 1 and s.tracks.tracks[0].size() == 4, "a track of four hexes lies in the corn")
	await hand.picture("rain-track")
	await f.press(s.menu)
	check(way._says(s.mission.day.help), "the menu says what the rain does")
	await hand.picture("rain-menu")
	await way.press("Symbols")
	check(Rect2(Vector2.ZERO, s.size).encloses((s._sheet._box.get_parent() as Control).get_global_rect()), "the symbols fit, with that of the track")
	await hand.picture("rain-symbols")
	await way.press("Continue")
	await f.press(s.bar.end)
	check(s.bar.line.begins_with("One will see the track of Corin"), "End turn warns too: " + s.bar.line)
	await f.wait(0.35)
	await f.press(s.bar.end)
	await f.ready()
	check("track" in s.playback.kinds and s.shown[1].mark == "?" and s.tracks.tracks.is_empty(), "he has seen it and comes to look, and it has rained away")
	await hand.picture("rain-found")


## A guard 6 hexes away is in view, one at 8 isn't, and going back a step loses him.
func _fog() -> void:
	await hand.scene([["scout", 22, 17, 0, "Corin"], ["gunner", 19, 20, 0, "Brandt"], ["enemy_rifleman", 27, 17, 0]], 1, func(m: Mission) -> void: m.day = Day.named("fog"))
	var s := hand.s
	check(s.lamp.day == "{fog} Fog", "the lamp says that there is fog")
	check(s.weather.eyes.size() == 2 and s.weather._places.size() == 2, "it is clear round both of yours")
	await hand.picture("fog")
	await _still("the fog")
	s.view.zoom_to(s.view.far())
	await f.wait(0.2)
	await hand.picture("fog-far")
	var before := s.weather._places
	await hand.go(0, 20, 17)
	check(s.weather._places != before, "the clear part goes along with him")
	await hand.picture("fog-moved")
	await _still("the fog after a move")


## A campaign that comes at this mission, on this kind of day.
func _at(id: String, day: String, before: String) -> void:
	var c := Campaign.fresh(1)
	c.at = id
	c.history.append({"id": before, "won": true, "setup": {}, "team": [], "came": [], "soldiers": [], "joined": ""})
	while c.day_of() != day:
		c.seed_number += 1
	CampaignSave.erase()
	CampaignSave.write(c)
	start.home()
	await f.wait(0.3)
	await way.press("Continue")


func _on_the_road() -> void:
	for one: Array in [["orrin", "rain", "ostrel"], ["ostrel", "fog", "halden"]]:
		await _at(one[0], one[1], one[2])
		check(way._says(Day.named(one[1]).words), "the page says it: " + Day.named(one[1]).words)
		await hand.picture("road-" + one[1])
		await way.press("Choose who goes")
		await hand.picture("choose-" + one[1])
		await way.press("Start")
		await way.in_mission()
		check(hand.s.mission.day.id == one[1] and hand.s.weather != null, "and so it is")
		await hand.picture("begin-" + one[1])
		hand.s.closed.emit()
		await f.wait(0.3)


## Every page there can be with the day on it, up to the fullest: a find or the chest, an echo with a habit, someone missing and three wounded. Also in large letters.
func _fits() -> void:
	for large: bool in [false, true]:
		Comfort.turn("larger_text", large)
		var name_ := "full-large" if large else "full"
		for one: Array in [["orrin", "rain", "sorrel"], ["orrin", "fog", "sorrel"], ["wendrel", "rain", "keldrow"], ["wendrel", "fog", "keldrow"], ["brannock", "rain", "wendrel"], ["brannock", "fog", "wendrel"]]:
			await _at(one[0], one[1], one[2])
			var it: CampaignScreen = start._screen
			var c := it.campaign.to_dict()
			var story := Campaign.story.duplicate(true)
			for echo: Dictionary in Campaign.from_dict(c, story).node(one[2]).echo.values():
				echo.text += "\n" + Habits.words(Habits.OLD_HAND)  # The longest habit.
			for full in 16 if one[0] == "brannock" else 8:  # The chest comes from Wendrel, so there it is.
				it.campaign = Campaign.from_dict(c, story)
				if full & 1:
					it.campaign.echo = {"from": one[2], "won": full & 2 == 0, "habit": ""}
				if full & 2:
					it.campaign.missing = Soldier.make("Tully", "rifleman").to_dict().merged({"mission": one[2]})
				for i in 3 if full & 4 else 0:
					it.campaign.team[i].is_wounded = true
				it.campaign.finds.assign(["chest"] if full & 8 else [])
				it.refresh()
				await f.wait(0.1)
				var what := "%s in the %s, %s%s%s%s%s" % [one[0], one[1], name_, ", echo" if full & 1 else "", ", missing" if full & 2 else "", ", wounded" if full & 4 else "", ", chest" if full & 8 else ""]
				_is_whole(what, one[1])
				if full in [7, 15] and one[1] == "rain":
					await hand.picture("%s-%s-%s-%d" % [name_, one[0], one[1], full])
				await way.press("Choose who goes")
				_is_whole(what + ", who goes", one[1])
				if full == 15 and one[1] == "rain":
					await hand.picture("%s-%s-%s-choose" % [name_, one[0], one[1]])
				await way.press("Back")
		await _at_the_fork(name_)
	Comfort.turn("larger_text", false)


func _is_whole(what: String, day: String) -> void:
	var it: CampaignScreen = start._screen
	var said := it.find_children("*", "Label", true, false).any(func(one: Label) -> bool: return Day.named(day).name in one.text)
	check(said and it._panel.get_global_rect().end.y <= it._bottom.get_global_rect().position.y and it._panel.get_global_rect().end.x <= it.size.x, "%s: %s%s above %s" % [what, "" if said else "NO DAY ", it._panel.get_global_rect(), it._bottom.get_global_rect()])


## Where the road forks each way says what day it is there.
func _at_the_fork(name_: String) -> void:
	await _at("ostrel", "fog", "halden")
	var it: CampaignScreen = start._screen
	it.campaign.echo = {"from": "halden", "won": true, "habit": Habits.OLD_HAND}
	for hurt: bool in [false, true]:
		for i in 3 if hurt else 0:
			it.campaign.team[i].is_wounded = true
		it.refresh()
		await f.wait(0.2)
		await hand.picture(name_ + "-fork" + ("-hurt" if hurt else ""))
		check(not it.campaign.choices().is_empty() and it.find_children("*", "Label", true, false).any(func(one: Label) -> bool: return one.text.begins_with("Fog. ")) and it._panel.get_global_rect().end.y <= it._bottom.get_global_rect().position.y, "the fork fits, with the fog: %s" % it._panel.get_global_rect())


func _by_night() -> void:
	await _at("sorrel", "rain", "halden")  # No mission has fog at night.
	await way.press("Choose who goes")
	await way.press("Start")
	await way.in_mission()
	await hand.picture("night-rain")
