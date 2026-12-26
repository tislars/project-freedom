class_name CampaignTour
extends RefCounted
## The tour's part `campaign`: from Begin through the mill, its result, the road, choosing who goes and from where, and Halden bridge, with the app left halfway. With real touches, and the written ways of tests/routes.

var tour: SceneTree  ## tools/tour.gd
var start: Control  ## The game.
var hand: MissionTour  ## Plays the missions.
var f: Fingers


func _init(tour_: SceneTree, start_: Control) -> void:
	tour = tour_
	start = start_
	hand = MissionTour.new(tour_, start_)
	f = hand.f
	f.out = "res://../out/tour-21-"


func check(ok: bool, what: String) -> void:
	tour.check(ok, what)


func play() -> void:
	CampaignSave.erase()
	await _begin()
	await _the_mill()
	await _the_road()
	await _halden()
	await _skill_and_call()
	await _another_way()
	await _again_from_the_start()
	hand._limits()
	CampaignSave.erase()


func press(text: String) -> void:
	var buttons: Dictionary = start._screen.buttons if not start._screen is MissionScreen else hand.s._sheet.buttons
	check(buttons.has(text), "there is a button: " + text)
	await f.press(buttons[text])
	await f.wait(0.3)


## The mission that is on the screen now.
func in_mission() -> void:
	await f.wait(0.4)
	check(start._screen is MissionScreen, "a mission is on the screen")
	hand.s = start._screen
	f.screen = hand.s


## The same state for the player: what the save says, without the number of the save.
func kept() -> String:
	return JSON.stringify(CampaignSave.read().to_dict())


func _begin() -> void:
	start.home()
	await f.wait(0.3)
	await hand.picture("first")
	check(start._screen.buttons.keys() == ["Begin", Home.OLD], "the first time there is only Begin, and the old battles: %s" % [start._screen.buttons.keys()])
	for n in 1000:  # Chance decides which routes they walk. The written ways are for the first set of both missions.
		seed(n)
		var number := randi()
		if posmod(Odds.draw(number, 1), 2) == 0 and posmod(Odds.draw(number, 2), 2) == 0:
			seed(n)
			break
	await press("Begin")
	await in_mission()
	check(hand.s.mission.id == "millbrook" and not is_instance_valid(hand.s._sheet), "one tap, and you are in the mill")
	check(CampaignSave.read().mission != null, "and it is saved already")
	await hand.picture("mill")


func _the_mill() -> void:
	await hand.follow("millbrook_quiet")
	await f.wait(0.5)
	check(hand.s.mission.over == "won" and is_instance_valid(hand.s._sheet), "the mill is won, with a page")
	check(CampaignSave.read().history.size() == 1, "which was saved before it was shown")
	await hand.picture("mill-won")
	await press("Go on")


func _the_road() -> void:
	var it: CampaignScreen = start._screen
	await hand.picture("road")
	check(it.buttons.has("Choose who goes") and it.campaign.at == "halden", "the road goes to Halden")
	await f.press(it.map.pin("millbrook"))
	check(it.buttons.has("Play another way"), "a tap on the mill tells how it went")
	await hand.picture("road-mill")
	await press("Back")
	await f.press(it.cards["Marek"])
	check(it._about == "Marek", "a tap on a soldier tells about him")
	await press("Back")
	await press("Choose who goes")
	check(it.chosen == ["Corin", "Harker", "Vale", "Brandt", "Marek"], "a good team is proposed: %s" % [it.chosen])
	for name: String in ["Corin", "Harker", "Vale"]:
		await f.press(it.cards[name])
	check(it.chosen.size() == 2 and it.buttons["Start"].disabled, "two is too few: " + it.campaign.problem(it.chosen))
	await hand.picture("too-few")
	for name: String in ["Corin", "Harker", "Vale"]:
		await f.press(it.cards[name])
	check(not it.buttons["Start"].disabled, "five can go")
	await press("The north wood")
	check(it.from == "north", "there are two places to start from")
	await hand.picture("choose")
	await press("The south wood")
	await press("Start")
	await in_mission()
	check(hand.s.mission.setup.start == "south" and hand.s.mission.soldiers.filter(func(one: Squad) -> bool: return one.side == Squad.OURS).size() == 5, "five start from the south wood")


func _halden() -> void:
	await hand.picture("halden")
	await hand.follow("halden_quiet", 4)
	var before := hand.state()
	check(kept() == JSON.stringify(start._campaign.to_dict()), "everything up to now is saved")
	await f.press(hand.s.menu)
	await hand.picture("menu")
	await press("Leave")
	check(start._screen is Home, "leaving goes home")
	await hand.picture("home")
	await press("Continue")
	await in_mission()
	check(hand.state() == before, "Continue goes on exactly where it was, in turn %d" % hand.s.mission.turn)
	await hand.follow("halden_quiet", 0, 4)
	await f.wait(0.5)
	check(hand.s.mission.over == "won", "the bridge is blown up and everyone is away: %s, turn %d" % [hand.s.mission.over, hand.s.mission.turn])
	await hand.picture("halden-won")
	await press("Go on")
	await hand.picture("road-2")
	check(start._campaign.at == "ostrel" and start._campaign.history.size() == 2, "the road goes on to Ostrel")


func _skill_and_call() -> void:
	var it: CampaignScreen = start._screen
	await f.press(it.cards["Corin"])
	await press("Knife")
	check(it.campaign.roster()[0].skill == "", "one tap on a skill only chooses it")
	await hand.picture("skill")
	await press("Corin learns this")
	check(CampaignSave.read().roster()[0].skill == "knife", "the second gives it, for good")
	await press("Back")
	it.campaign.lost.append({"name": "Vale", "type": "rifleman", "mission": "halden"})  # As if he had stayed behind.
	it.campaign.team = it.campaign.team.filter(func(one: Soldier) -> bool: return one.name != "Vale")
	it.refresh()
	await f.press(it.call_card)
	await press("Rifleman")
	check(it.campaign.replacements == 4, "one tap on a type only chooses it")
	await hand.picture("call")
	await press("Send the rifleman")
	check(CampaignSave.read().team.size() == 6 and it.campaign.replacements == 3 and it.cards.has("Tully"), "Tully comes in the place of Vale")
	await hand.picture("called")
	await press("Back")


## A mission of before, with who you had then. It is broken off, and nothing changes.
func _another_way() -> void:
	var it: CampaignScreen = start._screen
	var before := it.campaign.road()
	await f.press(it.map.pin("halden"))
	await press("Play another way")
	check(it.cards.has("Vale") and not it.cards.has("Tully"), "with who you had then")
	await press("Start")
	await in_mission()
	await f.press(hand.s.menu)
	await press("Break off")
	await hand.picture("break-off")
	await press("Break off")
	await hand.picture("broken-off")
	await press("Go on")
	check(start._campaign.road() == before and start._campaign.history.size() == 2, "another way changes nothing on the road")


func _again_from_the_start() -> void:
	start._screen.closed.emit()
	await f.wait(0.2)
	await press("New campaign")
	check(is_instance_valid(start._screen._sheet) and CampaignSave.read() != null, "a new campaign asks before the old one goes")
	await hand.picture("again")
	start.back()
	await f.wait(0.1)
	check(start._screen is Home and not is_instance_valid(start._screen._sheet), "back keeps it")
