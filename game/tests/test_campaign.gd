extends TestSuite
## The save of a campaign, and what the player plans in a week (issue 109).

const CORVANE := 1
const BRANNOCK := 3
const OSTREL := 4


func _way(list: Array) -> PackedInt32Array:
	return PackedInt32Array(list)


func _dump(c: Campaign) -> Array:
	return [c.front.to_dict(), c.mine.to_dict(), c.orders, c.led, c.told, c.phase()]


func _saved(c: Campaign, what: String) -> void:
	same(_dump(Campaign.resume()), _dump(c), "the save has everything: " + what)


func test_a_campaign_can_be_left_at_any_moment() -> void:
	var c := Campaign.begin(12)
	_saved(c, "at the start")
	same(c.send(1, _way([CORVANE])), "", "an order")
	same(c.send(0, _way([CORVANE, OSTREL])), "Too far for one week", "one that can't be")
	same(c.regroup(2, ["1st Tanks"], 0), "A column has at least 2 units", "nor this one")
	c.send(0, _way([OSTREL]))
	_saved(c, "with orders")
	c.march({100: _way([OSTREL]), 101: _way([CORVANE])})
	same([c.phase(), Array(c.front.fights), c.orders], ["battles", [CORVANE, OSTREL], {}], "two battles")
	_saved(c, "after the march")
	c.lead(OSTREL)
	_saved(c, "with a battle to lead")
	for r: int in [OSTREL, CORVANE]:
		var end := FrontAI.guess(c.front, r, 30)
		c.settle(r, end.won, end.left)
		_saved(c, "after a battle")
	same([c.phase(), c.front.week], ["report", 2], "the week is over")
	c.read_report()
	same(c.phase(), "plan", "and the next begins")
	_saved(c, "in week 2")
	Campaign.forget()
	same(Campaign.resume(), null, "given up")


func test_an_old_campaign_is_not_continued() -> void:
	Campaign.begin(1)
	same(Campaign.outdated(), false, "this version")
	var d := BattleScreen.stored(Campaign.SAVE)
	d.version = 0
	BattleScreen.store(Campaign.SAVE, d)
	same([Campaign.resume(), Campaign.outdated()], [null, true], "another version")
	Campaign.forget()


func test_the_enemy_does_not_see_how_you_regroup() -> void:
	var c := Campaign.begin(3)
	c.send(0, _way([OSTREL]))
	c.send(2, _way([OSTREL, CORVANE]))
	var before := c.front.view(1).to_dict()
	same(c.regroup(0, ["1st Rifles"], 2), "", "one unit joins the tanks")
	same(c.front.view(1).to_dict(), before, "that is a secret until the march")
	same(c.orders, {0: _way([OSTREL])}, "with foot units the tanks can't go two links, so their order is gone")
	c.march({})
	same((c.front.column(2).units as Array).size(), 3, "then it is so")
	Campaign.forget()


func test_the_painted_map_shows_the_regions() -> void:
	var f := Front.create(Front.load_data(), 0)
	var land := Battle.load_data("theatre")
	same((land.places as Array).map(func(p: Dictionary) -> String: return p.name), range(6).map(f.region_name), "in the same order")
	for p: Dictionary in land.places:
		same((land.rows[int(p.hexes[0][1])] as String)[int(p.hexes[0][0])], "v", p.name + " is a village")


func test_his_file_goes_on_in_the_next_campaign() -> void:
	var kept := BattleScreen.stored(Campaign.FILES)
	DirAccess.remove_absolute(Campaign.FILES)
	var c := Campaign.begin(3)
	for i in 4:
		c.write_down({"lead": "tanks"})
	same(Campaign.resume().file.pages, c.file.pages, "a continued campaign has it")
	Campaign.forget()
	same(Campaign.begin(12).file.conviction("lead"), "tanks", "another campaign against him")
	same(Campaign.begin(0).file.convictions(), {}, "another commander knows nothing")
	BattleScreen.store(Campaign.FILES, {"Col. Varrick": 5.0})
	same(Campaign.begin(0).file.convictions(), {}, "nor does a damaged save")
	Campaign.forget()
	BattleScreen.store(Campaign.FILES, kept)
