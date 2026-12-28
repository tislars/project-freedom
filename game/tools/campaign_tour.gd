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
	await _rest_or_march()
	await _skill_and_call()
	await _another_way()
	await _again_from_the_start()
	hand._limits()
	CampaignSave.erase()


## The part `ending`: a man who is missing and is freed, the last mission, won and then the whole campaign is, and a campaign that is lost.
func play_ending() -> void:
	await _held()
	await _bond()
	await _home_again()
	await _too_few()
	hand._limits()
	CampaignSave.erase()


## The part `finds`: grenades that Corin takes along at Orrin and what they do, and the medical chest of Wendrel, also with larger text.
func play_finds() -> void:
	await _in_the_barn()
	await _grenades()
	await _chest()
	for what: String in SettingsPage.CHOICES:
		Comfort.turn(what, true)
	await _chest_fits("finds-large")
	for what: String in SettingsPage.CHOICES:
		Comfort.turn(what, false)
	hand._limits()
	CampaignSave.erase()


func _grenades() -> void:
	var c := Campaign.fresh(1)
	c.at = "orrin"
	c.echo = {"from": "sorrel", "won": true, "habit": Habits.OLD_HAND}
	c.missing = Soldier.make("Tully", "rifleman").to_dict().merged({"mission": "sorrel"})
	for i in 3:
		c.team[i].is_wounded = true
	await _open(c)
	check(_says(c.briefing().find), "the page before the mission says what lies there")
	_page_is_whole("the fullest page with something to find")
	await hand.picture("finds-road")
	await press("Choose who goes")
	_page_is_whole("and the one to choose")
	await hand.picture("finds-choose-full")
	c = Campaign.fresh(1)
	c.at = "orrin"
	c.team = c.team.filter(func(one: Soldier) -> bool: return one.name != "Ansel")
	c.history.append({"id": "sorrel", "won": true, "setup": {}, "team": [], "came": [], "soldiers": [], "joined": ""})
	while posmod(Odds.draw(c.seed_number, c.history.size() + 1), Setup.sets(c.at)) != 0:
		c.seed_number += 1
	await _open(c)
	await press("Choose who goes")
	await press("The bushes in the west")
	check(_says(c.briefing().find), "the page to choose too")
	await hand.picture("finds-choose")
	await press("Start")
	await in_mission()
	var it := hand.s
	check(it.signs.notes.any(func(note: Dictionary) -> bool: return note.text == "Grenades") and it.ink.things.any(func(one: Dictionary) -> bool: return one.kind == "grenades"), "it is on the map")
	await hand.follow("orrin_find", 4)
	var at := Finds.hex(it.mission)
	await f.show(at)
	await hand.picture("finds-there")
	await hand.choose(f.called("Corin"))
	await hand.go(f.called("Corin"), it.mission.level.column(at), it.mission.level.row(at))
	check(it.mission.loose_end().state == Finds.CARRIED and it.ink.things.is_empty(), "Corin takes them along: %s" % [it.mission.loose_end()])
	await hand.picture("finds-carried")
	check(Mission.from_dict(CampaignSave.read().mission.to_dict(), it.mission.level).loose_end() == it.mission.loose_end(), "and that is saved")
	for s in it.mission.soldiers:  # As if they had got clear, and the job was not done.
		if s.side == Squad.OURS:
			s.fate = "home"
	await f.press(it.menu)
	await press("Break off")
	await press("Break off")
	check(_says("Corin brought the grenades."), "the result says so")
	await hand.picture("finds-result")
	await press("Go on")
	check(_says(Finds.all.grenades.text) and Array(CampaignSave.read().finds) == ["grenades"], "and so does the road, also after a failure")
	await hand.picture("finds-after")
	await press("Choose who goes")
	await press("Start")
	await in_mission()
	check(hand.s.mission.soldiers[f.called("Vale")].left("grenades") == 3, "a third grenade for Vale")
	hand.s.closed.emit()
	await f.wait(0.3)


## The chest itself, with Corin already in the barn and the reserve out of the fight.
func _in_the_barn() -> void:
	var m := Mission.start("wendrel", 1, {"set": 1})
	for s in m.soldiers:
		if s.group and s.group.role == "reserve":
			s.strength = 0
	m.soldiers[0].hex = m.level.at(27, 13)
	m.look_round()
	hand._open(m)
	await f.wait(0.5)
	await f.show(Finds.hex(m))
	await hand.choose(0)
	await f.tap(await hand.clear_of(Finds.hex(m)))
	check("He takes the medical chest along" in hand.s.bar.line, "the preview says that he takes it: %s" % hand.s.bar.line)
	await hand.picture("finds-barn")


## As if the chest had come home from Wendrel, and two are wounded.
func _chest() -> void:
	var c := Campaign.fresh(1)
	c.at = "brannock"
	c.finds.assign(["chest"])
	for i in 2:
		c.team[i].is_wounded = true
	await _open(c)
	var it: CampaignScreen = start._screen
	check(_says("We have a medical chest. Tap a wounded soldier to use it."), "the page says that there is a chest")
	await hand.picture("finds-chest")
	await f.press(it.cards["Corin"])
	await hand.picture("finds-chest-him")
	await press("Use the chest")
	check(CampaignSave.read().treats == "Corin" and it.cards["Corin"].strength == 8, "it is for Corin, his card shows it, and it is saved")
	await hand.picture("finds-chest-used")
	await press("Keep the chest")
	check(CampaignSave.read().treats == "" and it.cards["Corin"].strength == 4, "until it begins that can be undone")
	await press("Use the chest")
	await press("Back")
	check(_says("The medical chest is for Corin.") and it.buttons.has("Rest"), "and the other can still rest")
	await hand.picture("finds-chest-road")
	await press("Choose who goes")
	await press("Start")
	await in_mission()
	check(hand.s.mission.soldiers[f.called("Corin")].strength == 8 and CampaignSave.read().finds.is_empty(), "he begins well, and the chest is used")
	hand.s.closed.emit()
	await f.wait(0.3)
	await _chest_fits("finds-full")


## The fullest pages: before Brannock with the chest, of a veteran who can choose a skill, and before Orrin with something to find.
func _chest_fits(name_: String) -> void:
	for id: String in ["brannock", "orrin"]:
		var c := Campaign.from_dict(Campaign.fresh(1).to_dict(), Campaign.story.duplicate(true))
		c.at = id
		c.finds.assign(["chest"] if id == "brannock" else [])
		c.echo = {"from": "wendrel" if id == "brannock" else "sorrel", "won": false, "habit": ""}
		var echo: Dictionary = c.node(c.echo.from).echo.failed
		echo.text += "\n" + Habits.words(Habits.OLD_HAND)
		c.missing = Soldier.make("Tully", "rifleman").to_dict().merged({"mission": c.echo.from})
		for i in 3:
			c.team[i].is_wounded = true
			c.team[i].missions = 3
		_bind(c, "Corin", "Vale")
		await _open(c)
		(start._screen as CampaignScreen).campaign = c  # With the longer echo.
		(start._screen as CampaignScreen).refresh()
		await f.wait(0.2)
		_page_is_whole("%s: %s, all of it fits" % [name_, id])
		await hand.picture("%s-%s" % [name_, id])
		await press("Choose who goes")
		_page_is_whole("%s: %s, and the page to choose" % [name_, id])
		await hand.picture("%s-%s-choose" % [name_, id])
		await press("Back")
		await f.press((start._screen as CampaignScreen).cards["Corin"])
		await press("Knife")
		_page_is_whole("%s: a veteran who is wounded" % name_)
		await hand.picture("%s-%s-him" % [name_, id])
		await press("Back")
		await f.press((start._screen as CampaignScreen).cards["Vale"])
		_page_is_whole("%s: a rifleman, with three skills to choose from" % name_)
		await press("Smoke")
		_page_is_whole("%s: and with one chosen" % name_)
		await hand.picture("%s-%s-rifleman" % [name_, id])


func _open(c: Campaign) -> void:
	CampaignSave.erase()
	CampaignSave.write(c)
	start.home()
	await f.wait(0.3)
	await press("Continue")


func _page_is_whole(what: String) -> void:
	var it: CampaignScreen = start._screen
	check(it._panel.get_global_rect().end.y <= it._bottom.get_global_rect().position.y and it._panel.get_global_rect().end.x <= it.size.x, "%s: %s above %s" % [what, it._panel.get_global_rect(), it._bottom.get_global_rect()])


## The part `comfort`: larger text, a calm picture and the bar for a left hand, all three at once, and somebody lost and somebody scarred.
func play_comfort() -> void:
	CampaignSave.write(Campaign.fresh(1))
	start.home()
	await f.wait(0.3)
	await press("Settings")
	for what: String in SettingsPage.CHOICES.values():
		await press(what + ": off")
	await hand.picture("comfort-settings")
	check(SettingsPage.CHOICES.keys().all(Comfort.is_on), "the three settings are on")
	await press("Done")
	await _at("ostrel", ["Corin", "Harker", "Vale", "Brandt", "Marek"], 6, "halden", {"Corin": "wounded", "Ansel": "lost"})
	var bar: MissionBar = hand.s.bar
	check(bar.end.get_global_rect().end.x < bar.soldiers[0].get_global_rect().position.x, "End turn is on the left, the soldiers are on the right")
	check(hand.s.room().encloses(hand.s.signs.panels[0]) and bar.get_global_rect().end.y <= hand.s.size.y + 1, "and everything is on the screen")
	await f.press(hand.s.menu)
	await press("Symbols")
	var page: Control = hand.s._sheet._box.get_parent()
	check(Rect2(Vector2.ZERO, hand.s.size).encloses(page.get_global_rect()), "the symbols fit on one page, also with larger text: %s" % page.get_global_rect())
	await hand.picture("comfort-symbols")
	await press("Continue")
	await hand.choose(0)
	await hand.picture("comfort-chosen")
	var lamp: Lamp = hand.s.lamp
	var facts := lamp.facts
	lamp.facts = MissionWords.lamp({"state": Alarm.ALARM, "unseen": 1, "unseen_most": 3, "wave": 5, "cut": 0, "from": ["north", "south"]})[1]
	await hand.picture("comfort-lamp")
	check(lamp.get_global_rect().end.x < hand.s.menu.get_global_rect().position.x - 20, "the longest lamp fits beside Menu: %s" % lamp.get_global_rect())
	lamp.facts = facts
	await hand.follow("ostrel_quiet")
	await hand.picture("comfort-after")
	check(hand.s.mission.over == "won", "and it can be played: %s, turn %d" % [hand.s.mission.over, hand.s.mission.turn])
	await press("Go on")
	await press("Lost: 1")
	await hand.picture("comfort-lost")
	await press("Back")
	await f.press(start._screen.cards["Corin"])
	await hand.picture("comfort-scars")
	await press("Back")
	var it: CampaignScreen = start._screen
	var next := it.campaign.at
	it.campaign.at = "sorrel"  # It has the longest text.
	for i in 3:
		it.campaign.team[i].is_wounded = true  # As if they had been down.
	it.refresh()
	await f.wait(0.2)
	await hand.picture("comfort-rest")
	for one: Array in [["Lena", "gunner"], ["Ivo", "rifleman"], ["Edda", "engineer"], ["Wren", "rifleman"]]:
		if it.campaign.team.size() < int(Campaign.story.most):
			it.campaign.team.append(Soldier.make(one[0], one[1]))
	it.refresh()
	await f.wait(0.2)
	await hand.picture("comfort-nine")
	it.campaign.at = "orrin"
	it.refresh()
	await f.wait(0.2)
	await hand.picture("comfort-road")
	check(it._bottom.get_combined_minimum_size().x <= it._bottom.size.x + 1, "nine soldiers fit in large letters: %d" % it.campaign.team.size())
	check(it._box.get_combined_minimum_size().y <= it._panel.size.y and it._panel.get_global_rect().end.y <= it.size.y, "rest or march fits in large letters")
	it.campaign.at = "corvane"
	it.campaign.team.pop_back()
	it.campaign.missing = Soldier.make("Tully", "rifleman").to_dict().merged({"mission": "orrin"})
	it.refresh()
	await f.wait(0.2)
	await hand.picture("comfort-missing")
	check(it._panel.get_global_rect().end.y <= it._bottom.get_global_rect().position.y and it._bottom.get_combined_minimum_size().x <= it._bottom.size.x + 1, "somebody who is missing fits in large letters")
	it.campaign.missing = {}
	it.campaign.team.append(Soldier.make("Moss", "rifleman"))
	await _echo_fits("comfort-echo")
	await _fork_fits("comfort-fork")
	for what: String in SettingsPage.CHOICES:
		Comfort.turn(what, false)
	for one in it.campaign.team:
		one.is_wounded = false
	it.campaign.at = next
	it.refresh()
	await hand.picture("scars")
	hand._limits()


## The part `hold`: at Halden one stays behind so that the others get home (ADR-106), what it says before and after, in larger text too. Then the same in a trial.
func play_hold() -> void:
	await _at("halden", ["Corin", "Harker", "Vale", "Brandt", "Marek", "Ansel"])
	var s := hand.s
	var m := s.mission
	for at: Array in [[1, 0, -1], [2, 0, 1]]:  # Close together, one of them down.
		m.soldiers[at[0]].hex = m.free_hex(m.level.at(m.level.column(m.soldiers[0].hex) + at[1], m.level.row(m.soldiers[0].hex) + at[2]))
	_as_if_done(m)
	m._hurt(m.soldiers[2], 20)
	s._sync()
	await hand.choose(1)
	check(s.bar._names[5] == "hold" and s.bar.actions.size() <= MissionBar.ACTIONS and "rescue" in s.bar.actions, "it has the sixth place, and Rescue is there too: %s" % [s.bar._names])
	await hand.picture("hold-1-bar")
	await f.press(s.bar.actions["hold"])
	await f.wait(0.4)
	check(s.big.visible and "The others get home. %s stays, and is missing" % m.soldiers[1].name in s.bar.line and hand.apart(), "it says who gets home, and what becomes of him: " + s.bar.line)
	await hand.picture("hold-2-first-tap")
	var before := hand.state()
	await f.tap(s.big.get_global_rect().get_center())
	check(hand.state() == before, "a tap isn't enough")
	for what: String in ["larger", "gone"]:
		if what == "larger":
			Comfort.turn(SettingsPage.CHOICES.keys()[0], true)
		else:
			s.campaign.taken = 1
		s._place()
		s._refresh()
		await f.wait(0.3)
		check(s.room().encloses(s.big.get_global_rect()) and hand.apart(), "the tag fits: " + s.bar.line)
		await hand.picture("hold-3-" + what)
	check("is lost for good" in s.bar.line, "the second time it says so")
	Comfort.turn(SettingsPage.CHOICES.keys()[0], false)
	s.campaign.taken = 0
	s._place()
	s._refresh()
	await f.wait(0.3)
	f.touch(0, s.big.get_global_rect().get_center(), true)
	await f.wait(0.7)
	f.touch(0, s.big.get_global_rect().get_center(), false)
	await f.wait(0.9)
	await hand.picture("hold-4-stays")
	await f.wait(3.0)
	check(m.over == "won" and m.holder == 1 and s.sound.made.has("rifles") and s.sound.made.has("drum"), "won, with one shot and the drum")
	await f.unfolded(start)
	await hand.picture("hold-5-result")
	await press("Go on")
	var c: Campaign = start._campaign
	check(c.missing.get("name", "") == m.soldiers[1].name and c.lost.is_empty(), "he is missing")
	await f.press(start._screen.cards[c.missing.name])
	await hand.picture("hold-6-missing")
	await press("Back")
	await press("Diary")
	await hand.picture("hold-7-diary")
	await press("Close")
	hand.trial("halden")
	await f.wait(0.4)
	await f.press(hand.s._sheet.buttons["Start"])
	_as_if_done(hand.s.mission)
	hand.s._sync()
	await hand.choose(0)
	await f.press(hand.s.bar.actions["hold"])
	await f.wait(0.4)
	check("stays behind" in hand.s.bar.line, "on its own nothing comes after it: " + hand.s.bar.line)
	hand.s._act()
	await f.wait(4.0)
	await hand.picture("hold-8-trial")
	hand._limits()
	for large: bool in [false, true]:
		await _held_and_bond(large)
	CampaignSave.erase()


## One stays, and two of the others have a bond from it: the fullest result page.
func _held_and_bond(large: bool) -> void:
	Comfort.turn("larger_text", large)
	await _at("halden", ["Corin", "Harker", "Vale", "Brandt", "Marek", "Ansel"])
	for one in start._campaign.team:
		one.missions = 2
	var m := hand.s.mission
	m.saved.assign([{"by": m.soldiers[1].name, "who": m.soldiers[2].name, "how": "rescued"}])
	m.soldiers[2].fallen = true
	_as_if_done(m)
	hand.s._sync()
	await hand.choose(0)
	await f.press(hand.s.bar.actions["hold"])
	await f.wait(0.4)
	hand.s._act()
	await f.wait(4.0)
	await f.unfolded(start)
	check(_says("%s got %s out. From now on they strike as one." % [m.soldiers[1].name, m.soldiers[2].name]) and _says(ResultPage.stayed(m.soldiers[0].name, "missing")), "who stayed, and who has a bond from it")
	await hand.picture("hold-9-bond" + ("-large" if large else ""))
	await press("Go on")
	Comfort.turn("larger_text", false)


## The job is done, and everyone knows it.
func _as_if_done(m: Mission) -> void:
	m.job.state = "done"
	m.alarm.state = Alarm.ALARM
	m.alarm.heard = m.turn


## A campaign that has come as far as this mission, with these soldiers. Chosen so that they walk the routes of the written way.
func _at(id: String, names: Array, replacements: int = 6, before: String = "", fates: Dictionary = {}) -> void:
	var c := Campaign.fresh(1)
	c.at = id
	c.replacements = replacements
	if before != "":  # What happened there.
		var who: Array = fates.keys().map(func(one: String) -> Dictionary: return {"name": one, "fate": fates[one]})
		var team: Array = c.team.map(func(one: Soldier) -> Dictionary: return one.to_dict())
		c.history.append({"id": before, "won": true, "setup": {}, "team": team, "came": [], "soldiers": who, "joined": ""})
		for one in c.team:
			if fates.get(one.name) == "lost":
				c.lost.append({"name": one.name, "type": one.type, "mission": before})
	c.team = c.team.filter(func(one: Soldier) -> bool: return one.name in names)
	while posmod(Odds.draw(c.seed_number, c.history.size() + 1), Setup.sets(c.at)) != 0 or c.day_of() != "":  # And on an ordinary day.
		c.seed_number += 1
	CampaignSave.erase()
	CampaignSave.write(c)
	start.home()
	await f.wait(0.3)
	await press("Continue")
	await press("Choose who goes")
	await press("Start")
	await in_mission()


## Ansel stayed behind at the mill, and is held at Halden.
func _held() -> void:
	var c := _left_ansel()
	CampaignSave.erase()
	CampaignSave.write(c)
	start.home()
	await f.wait(0.3)
	await press("Continue")
	await hand.picture("held-road")
	await f.press(start._screen.cards["Ansel"])
	await hand.picture("held-him")
	await press("Back")
	await press("Choose who goes")
	await press("The north wood")
	await hand.picture("held-choose")
	await press("Start")
	await in_mission()
	await hand.picture("held-begin")
	await hand.follow("halden_held", 5)
	await f.wait(0.5)
	var him := hand.s.mission.soldiers.filter(func(one: Squad) -> bool: return one.name == "Ansel")
	check(him.size() == 1 and him[0].side == Squad.OURS and hand.s.mission.alarm.state == Alarm.QUIET, "Ansel is one of yours again, and nobody noticed")
	check(him[0].strength == 5, "with half his strength")
	await hand.choose(him[0].id)
	await hand.picture("held-free")
	await f.press(hand.s.menu)
	await press("Break off")
	await press("Break off")
	await hand.picture("held-result")
	await press("Go on")
	check(start._campaign.missing.is_empty() and start._screen.cards.has("Ansel"), "and he is in the team")
	await hand.picture("held-after")


static func _bind(c: Campaign, by: String, who: String) -> void:
	c._named(by, c.team).bond = {"with": who, "saved": true, "how": "rescued", "mission": "halden"}
	c._named(who, c.team).bond = {"with": by, "saved": false, "how": "rescued", "mission": "halden"}


## Harker gets Vale up again: what the result says, and where you see from then on who has a bond with whom. Also with nine soldiers and larger text, and after a loss.
func _bond() -> void:
	var c := Campaign.fresh(1)
	c.at = "halden"
	CampaignSave.erase()
	c.begin(["Corin", "Harker", "Vale", "Marek"])
	c.mission.saved.assign([{"by": "Harker", "who": "Vale", "how": "rescued"}])
	c.mission.soldiers[2].fallen = true
	await _open(c)
	await in_mission()
	await f.press(hand.s.menu)
	await press("Break off")
	await press("Break off")
	check(_says("Harker got Vale out. From now on they strike as one."), "the result tells of it")
	await hand.picture("bond-result")
	await press("Go on")
	var it: CampaignScreen = start._screen
	for large: bool in [false, true]:
		Comfort.turn("larger_text", large)
		for one: Array in [["Lena", "gunner"], ["Ivo", "rifleman"], ["Edda", "engineer"]] if large else []:
			it.campaign.team.append(Soldier.make(one[0], one[1]))
		if large:
			_bind(it.campaign, "Marek", "Edda")
		it._place()
		it.refresh()
		await f.wait(0.2)
		var end := "-large" if large else ""
		check(it.cards["Harker"].bond and it.cards["Vale"].bond and not it.cards["Corin"].bond, "both cards have the sign")
		await hand.picture("bond-road" + end)
		await f.press(it.cards["Harker"])
		check(_says("He carried Vale home from Halden. " + it.campaign.roster()[1].bond.does), "his page says with whom, and what it does")
		_page_is_whole("the page of who has a bond")
		await hand.picture("bond-him" + end)
		await press("Back")
		await press("Choose who goes")
		check(it.cards["Harker"].below == "{bond} Vale" and it.cards["Vale"].below == "{bond} Harker", "where you choose, each card names the other")
		await hand.picture("bond-choose" + end)
		await press("Back")
	Comfort.turn("larger_text", false)
	it.campaign._named("Harker", it.campaign.team).once.assign([it.campaign._named("Harker", it.campaign.team).bond])
	it.campaign._named("Harker", it.campaign.team).bond = {}
	it._place()
	it.refresh()
	await f.press(it.cards["Harker"])
	check(_says("He carried Vale home from Halden."), "and after a loss he remembers")
	await hand.picture("bond-once")


func _left_ansel() -> Campaign:
	var c := Campaign.fresh(1)
	c.at = "halden"
	var him: Soldier = c.team.filter(func(one: Soldier) -> bool: return one.name == "Ansel")[0]
	var team: Array = c.team.map(func(one: Soldier) -> Dictionary: return one.to_dict())
	c.history.append({"id": "millbrook", "won": true, "setup": {}, "team": team, "came": [], "soldiers": [{"name": "Ansel", "fate": "missing"}], "joined": ""})
	c.missing = him.to_dict().merged({"mission": "millbrook", "wounded": true}, true)
	c.taken = 1
	c.team.erase(him)
	while posmod(Odds.draw(c.seed_number, 2), Setup.sets(c.at)) != 0:
		c.seed_number += 1
	return c


func _home_again() -> void:
	await _at("brannock", ["Corin", "Harker", "Vale", "Brandt", "Marek", "Ansel"])
	await hand.picture("last")
	await hand.follow("brannock_quiet")
	await f.wait(0.5)
	check(hand.s.mission.over == "won", "the last mission is won: %s, turn %d" % [hand.s.mission.over, hand.s.mission.turn])
	await hand.picture("last-won")
	await press("Go on")
	await hand.picture("over-won")
	check(start._campaign.over == "won" and start._screen.buttons.keys() == ["Diary", "Home"], "and they are home")
	await _read_it_all()
	await press("Home")
	await hand.picture("home-over")
	check(start._screen is Home and start._screen.buttons.has("The road you took") and not start._screen.buttons.has("Continue"), "the home page says so")


## The diary of a whole campaign, from the first page on: each written way is played by the rules, so it has something of everything. Then in larger text.
func _read_it_all() -> void:
	var it: CampaignScreen = start._screen
	var c := it.campaign
	it.campaign = Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	it.campaign.history.clear()
	for file: String in ["millbrook_quiet", "halden_phone", "ostrel_quiet", "orrin_open", "corvane_b_open", "kestrane_b_open", "brannock_quiet"]:
		var m := Route.play("res://tests/routes/%s.txt" % file).m
		var fates := m.fates().map(func(one: Dictionary) -> Dictionary: return {"name": m.soldiers[one.id].name, "fate": one.fate})
		it.campaign.history.append({"id": m.id, "won": m.over == "won", "setup": {}, "team": [], "came": [], "soldiers": fates, "joined": "", "diary": m.diary.to_dict(), "theirs": m.hearsay.facts(m)})
	for large: bool in [false, true]:
		Comfort.turn("larger_text", large)
		await press("Diary")
		var page: DiaryPage = it._sheet
		check(page.at == 0 and page.buttons["Earlier"].disabled, "at the end the diary begins at the first page")
		for i in it.campaign.history.size():
			while not page.map.is_ready():
				await tour.process_frame
			await hand.picture("diary%s-%d" % ["-large" if large else "", i + 1])
			if i in [1, 3]:
				await _read_theirs("%s%d" % ["large-" if large else "", i + 1], page)
			var words := page._words.get_combined_minimum_size()
			check(words.y <= page._words.size.y + 1 and Rect2(Vector2.ZERO, it.size).encloses((page.get_child(0).get_child(0) as Control).get_global_rect()), "page %d fits: %s in %s" % [i + 1, words, page._words.size])
			check(not page.map._ways.is_empty() and page.map._ways.all(func(way: Dictionary) -> bool: return way.hexes.all(func(hex: int) -> bool: return Rect2(Vector2.ZERO, page.map.size).has_point(page.map.spot(hex)))), "and every way is on the drawing")
			if i % 2 == 0 and not page.buttons["Later"].disabled:
				await press("Later")
			elif not page.buttons["Later"].disabled:  # Or a tap on the drawing.
				await f.tap(page.map.global_position + page.map.size * Vector2(0.8, 0.5))
				await f.wait(0.2)
			check(page.at == mini(i + 1, it.campaign.history.size() - 1), "the next page")
		var map: WeakRef = weakref(page.map)
		await press("Close")
		check(it._sheet == null and map.get_ref() == null, "and it is closed, with its picture")
	Comfort.turn("larger_text", false)
	it.campaign = c
	it.refresh()


## Three are left and nobody can be sent: one more lost, and it ends.
func _too_few() -> void:
	await _at("brannock", ["Corin", "Harker", "Marek"], 0)
	hand.s.mission.soldiers[1].strength = 0  # Down, as if he had been hit.
	hand.s.mission.soldiers[1].down_till = 4
	hand.s._sync()
	hand.s._refresh()
	await f.press(hand.s.menu)
	await press("Break off")
	await press("Break off")
	await hand.picture("last-lost")
	await press("Go on")
	await hand.picture("over-lost")
	check(start._campaign.over == "lost" and start._campaign.lost.size() == 1, "with two left it is over: %s" % [start._campaign.lost])
	await press("Home")
	await press("New campaign")
	check(start._screen is SixPage, "the next can begin with other people")
	await press("Start")
	check(start._screen is MissionScreen and start._campaign.history.is_empty(), "with the six that are proposed it begins at once")


func press(text: String) -> void:
	var found := start.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text and b.is_visible_in_tree())
	check(not found.is_empty(), "there is a button: " + text)
	await f.press(found.back())  # A page lies over what was there before.
	await f.wait(0.3)
	await f.unfolded(start)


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
	check(start._screen.buttons.keys() == ["Begin", Home.TRIALS], "the first time there is only Begin, and the trials: %s" % [start._screen.buttons.keys()])
	for n in 1000:  # Chance decides which routes they walk. The written ways are for the first set of both missions.
		seed(n)
		var number := randi()
		if posmod(Odds.draw(number, 1), Setup.sets("millbrook")) == 0 and posmod(Odds.draw(number, 2), Setup.sets("halden")) == 0 and Odds.draw(number, 502) % 100 >= int(Campaign.story.other_days):  # And an ordinary day in the third.
			seed(n)
			break
	await press("Begin")
	await in_mission()
	check(hand.s.mission.id == "millbrook" and hand.s._sheet.buttons.keys() == ["Start"], "one tap, and you are in the mill, with the job on one page")
	check(CampaignSave.read().mission != null, "and it is saved already")
	await hand.picture("first-job")
	await press("Start")
	check(not is_instance_valid(hand.s._sheet) and hand.s.signs.hint.has("text"), "one more, and you can play")
	await hand.picture("mill")


func _the_mill() -> void:
	await hand.follow("millbrook_quiet")
	await f.wait(0.5)
	check(hand.s.mission.over == "won" and is_instance_valid(hand.s._sheet), "the mill is won, with a page")
	check(CampaignSave.read().history.size() == 1, "which was saved before it was shown")
	await hand.picture("mill-won")
	await _read_theirs("mill", hand.s._sheet)
	for large: bool in [false, true]:  # The bar goes to the other side with it, the page stays as it is.
		Comfort.turn("larger_text", large)
		Comfort.turn("left_handed", large)
	await _read_theirs("mill-large", hand.s._sheet)
	Comfort.turn("larger_text", false)
	Comfort.turn("left_handed", false)
	await press("Go on")


## Their report over a page, and back again.
func _read_theirs(called: String, under: Control) -> void:
	await press("Their report")
	var page: ReportPage = ReportPage._now
	check(is_instance_valid(page) and page.get_parent() == under and Rect2(Vector2.ZERO, start.size).encloses(page.sheet.get_global_rect()), "their report fits: %s" % page.sheet.get_global_rect())
	await hand.picture("report-" + called)
	start.back()
	await f.wait(0.2)
	check(not is_instance_valid(page) and is_instance_valid(under), "back closes only the report")


func _the_road() -> void:
	var it: CampaignScreen = start._screen
	await hand.picture("road")
	check(it.buttons.has("Choose who goes") and it.campaign.at == "halden", "the road goes to Halden")
	await f.press(it.map.pin("millbrook"))
	check(it.buttons.has("Play another way"), "a tap on the mill tells how it went")
	await hand.picture("road-mill")
	await press("Back")
	await press("Diary")
	check(it._sheet is DiaryPage and it._sheet._pages.size() == 1 and it._sheet._pages[0].ways.size() == 3, "the diary has a page of the mill, with three ways")
	while not it._sheet.map.is_ready():
		await tour.process_frame
	await hand.picture("diary-road")
	await _read_theirs("diary", it._sheet)
	start.back()
	await f.wait(0.2)
	check(it._sheet == null and start._screen == it, "back closes it")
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
	check(_says(Campaign.story.missions[1].echo.won.text), "and the page says what the bridge changes there")
	await press("Choose who goes")
	check(_says(Campaign.story.missions[1].echo.won.text), "the page to choose too")
	await hand.picture("echo-choose")
	await press("Back")
	await _echo_fits("echo-full")
	await _fork()


func _says(text: String) -> bool:
	return start.find_children("*", "Label", true, false).any(func(one: Label) -> bool: return one.text == text and one.is_visible_in_tree())


## Halden is won, so the road forks: a tap on the map or in the panel chooses.
func _fork() -> void:
	var it: CampaignScreen = start._screen
	check(it.buttons.has("Two villages") and it.buttons.has("The gap"), "two ways to choose from")
	await f.press(it.map.pin("sorrel"))
	check(it.campaign.at == "sorrel" and CampaignSave.read().at == "sorrel" and _says(it.campaign.briefing().text), "a tap on the map chooses the gap, and it is saved")
	await hand.picture("fork")
	await press("Choose who goes")
	check(it.choosing and _says("Break out with three"), "and that is where they go")
	await press("Back")
	await press("Two villages")
	check(it.campaign.at == "ostrel" and CampaignSave.read().at == "ostrel", "a button in the panel changes it back")
	await _fork_fits("fork-full")


## The fullest page with a fork: an echo of two sentences, three who are wounded, and somebody held on one of the ways.
func _fork_fits(name_: String) -> void:
	var it: CampaignScreen = start._screen
	var c := it.campaign
	for from: String in ["halden", "orrin", "corvane", "keldrow"]:
		it.campaign = Campaign.from_dict(c.to_dict(), Campaign.story.duplicate(true))
		var ways := it.campaign.ways(from)
		it.campaign.history.append({"id": from, "won": true, "setup": {}, "team": [], "came": [], "soldiers": [], "joined": ""})
		it.campaign.echo = {"from": from, "won": true, "habit": ""}
		var echoes: Dictionary = it.campaign.node(from).echo
		for one: String in echoes:
			echoes[one].text += "\n" + Habits.words(Habits.OLD_HAND)  # The longest habit.
		it.campaign.missing = Soldier.make("Tully", "rifleman").to_dict().merged({"mission": from})
		for i in 3:
			it.campaign.team[i].is_wounded = true
		for way: String in ways:
			it.campaign.at = way
			it.refresh()
			await f.wait(0.2)
			await hand.picture("%s-%s-%s" % [name_, from, way])
			_fork_is_whole("%s to %s, all of it fits" % [from, way])
			var team := it.campaign.team
			it.campaign.team = [] as Array[Soldier]
			for one in team:
				it.campaign.team.append(Soldier.make(one.name, one.type))
			it.refresh()
			await f.wait(0.2)
			_fork_is_whole("and when nobody is wounded")
			var him := it.campaign.missing
			it.campaign.missing = {}
			it.refresh()
			await f.wait(0.2)
			_fork_is_whole("nor missing")
			check(_says(it.campaign.briefing().text), "then the story is there too")
			it.campaign.missing = him
			it.campaign.team = team
	it.campaign = c
	it.refresh()


func _fork_is_whole(what: String) -> void:
	var it: CampaignScreen = start._screen
	check(_says(it.campaign.briefing().echo[0]) and it._panel.get_global_rect().end.y <= it._bottom.get_global_rect().position.y and it._panel.get_global_rect().end.x <= it.size.x, "%s: %s above %s" % [what, it._panel.get_global_rect(), it._bottom.get_global_rect()])


## The fullest page there can be: two sentences of what the last mission changes, somebody held there, and three who are wounded.
func _echo_fits(name_: String) -> void:
	var it: CampaignScreen = start._screen
	var c := it.campaign
	it.campaign = Campaign.from_dict(c.to_dict(), Campaign.story.duplicate(true))
	it.campaign.at = "kestrane"
	it.campaign.echo = {"from": "corvane", "won": false, "habit": ""}
	var echo: Dictionary = it.campaign.node("corvane").echo.failed
	echo.text += "\n" + Habits.words(Habits.OLD_HAND)  # The longest habit.
	it.campaign.missing = Soldier.make("Tully", "rifleman").to_dict().merged({"mission": "corvane"})
	for i in 3:
		it.campaign.team[i].is_wounded = true
	it.refresh()
	await f.wait(0.2)
	await hand.picture(name_)
	check(_says(echo.text) and it._panel.get_global_rect().end.y <= it._bottom.get_global_rect().position.y and it._panel.get_global_rect().end.x <= it.size.x, "all of it fits on the page: %s above %s" % [it._panel.get_global_rect(), it._bottom.get_global_rect()])
	it.campaign.rests = true
	await press("Choose who goes")
	await hand.picture(name_ + "-choose")
	check(_says(echo.text) and it._panel.get_global_rect().end.y <= it._bottom.get_global_rect().position.y and it._panel.get_global_rect().end.x <= it.size.x, "and on the page to choose: %s" % it._panel.get_global_rect())
	await press("Back")
	it.campaign = c
	it.refresh()


## Two are wounded: march, or rest and be looked for.
func _rest_or_march() -> void:
	var it: CampaignScreen = start._screen
	check(not it.buttons.has("Rest"), "nobody is wounded, so there is nothing to choose")
	for i in 2:
		it.campaign.team[i].is_wounded = true  # As if they had been down.
	it.refresh()
	check(it.buttons.has("March") and it.buttons.has("Rest"), "march or rest")
	await hand.picture("march")
	await press("Rest")
	check(CampaignSave.read().rests and it.cards["Corin"].strength == 8, "resting makes them well, and it is saved")
	await hand.picture("rest")
	await press("Choose who goes")
	await hand.picture("rested")
	await press("Start")
	await in_mission()
	check(hand.s.mission.lamp().state == "suspicious" and hand.s.lamp.state == "wonder", "and the lamp says so on turn 1")
	await hand.picture("rested-mission")
	hand.s.closed.emit()
	await f.wait(0.3)
	start._campaign.mission = null  # As if it had not begun.
	start._campaign.rests = false
	for one: Soldier in start._campaign.team:
		one.is_wounded = false
	CampaignSave.write(start._campaign)
	await press("Continue")


func _skill_and_call() -> void:
	var it: CampaignScreen = start._screen
	await f.press(it.cards["Corin"])
	await press("Knife")
	check(it.campaign.roster()[0].skill == "", "one tap on a skill only chooses it")
	await hand.picture("skill")
	await press("Corin learns this")
	check(CampaignSave.read().roster()[0].skill == "knife", "the second gives it, for good")
	await press("Back")
	Comfort.turn("larger_text", true)
	it.refresh()
	await f.press(it.cards["Harker"])
	await hand.picture("skill-three-none")
	await press("Smoke")
	var learn: Button = start.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Harker learns this" and b.is_visible_in_tree()).back()
	check(learn.get_global_rect().end.y + 90 < (it._bottom.get_child(-1) as Control).get_global_rect().position.y, "three skills fit on the page of a rifleman, also with larger text: %s" % learn.get_global_rect())
	await hand.picture("skill-three")
	await press("Back")
	Comfort.turn("larger_text", false)
	it.refresh()
	it.campaign.lost.append({"name": "Vale", "type": "rifleman", "mission": "halden"})  # As if he had stayed behind.
	it.campaign.team = it.campaign.team.filter(func(one: Soldier) -> bool: return one.name != "Vale")
	it.refresh()
	await f.press(it.call_card)
	await press("Rifleman")
	check(it.campaign.replacements == 6, "one tap on a type only chooses it")
	await hand.picture("call")
	await press("Send the rifleman")
	check(CampaignSave.read().team.size() == 6 and it.campaign.replacements == 5 and it.cards.has("Tully"), "Tully comes in the place of Vale")
	await hand.picture("called")
	await press("Back")


## A mission of before, with who you had then. It is broken off, and nothing changes.
func _another_way() -> void:
	var it: CampaignScreen = start._screen
	var before := it.campaign.road()
	var was := int(it.campaign.history.filter(func(one: Dictionary) -> bool: return one.id == "halden")[0].setup.set)
	await f.press(it.map.pin("halden"))
	await press("Play another way")
	check(it.cards.has("Vale") and not it.cards.has("Tully"), "with who you had then")
	await press("Start")
	await in_mission()
	check(hand.s.mission.setup.set == (was + 1) % Setup.sets("halden"), "against the next of %d sets" % Setup.sets("halden"))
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
