extends TestSuite
## Two who saved each other strike as one: once in a mission both may go there first (design, section 9).

const Pair := preload("res://tests/test_mission_together.gd")
const Way := preload("res://tests/test_campaign.gd")
const Gone := preload("res://tests/test_campaign_missing.gd")


# --- In a mission ---


## The two guards of test_mission_together, who see each other, at (12,5) and (20,5). Corin and Harker have a bond, and each is four hexes behind one.
static func fresh() -> Mission:
	var m := Pair.fresh()
	m.soldiers[0].hex = m.level.at(8, 5)
	m.soldiers[1].hex = m.level.at(25, 5)
	bind(m, 0, 1)
	return m


static func bind(m: Mission, a: int, b: int) -> void:
	m.soldiers[a].bond = m.soldiers[b].name
	m.soldiers[b].bond = m.soldiers[a].name


## The hex next to the first guard that Corin takes by himself.
static func near(m: Mission) -> int:
	return m.within_reach(0, "takedown")[2]


## The first way they could, with a plain blow for Harker.
static func way(m: Mission) -> Dictionary:
	var all := m.pairs_as_one(0, "takedown", 2, near(m))
	return all[0] if not all.is_empty() else {}


static func ours(m: Mission) -> Array:
	return m.soldiers.slice(0, 2).map(func(s: Squad) -> Array: return [s.moved, s.acted, s.struck])


func test_both_go_there_and_strike() -> void:
	var m := fresh()
	yes(m.pairs(0, "takedown", 2).is_empty(), "neither is in place")
	var with := way(m)
	same([with.get("id"), with.get("action"), with.get("target"), with.get("mine")], [1, "knock_out", 3, near(m)], "but Harker can go there too")
	yes(m.level.is_next(with.from, m.soldiers[3].hex), "next to the other")
	var before := JSON.stringify(m.to_dict())
	var shown := m.preview_as_one(0, "takedown", 2, with)
	same([shown.problem, shown.seen_by, shown.first.path[-1], shown.second.path[-1], shown.first.chance, shown.second.chance], ["", [], with.mine, with.from, 100, 100], "both ways and both blows")
	same(JSON.stringify(m.to_dict()), before, "a preview changes nothing")
	var events := m.act_as_one(0, "takedown", 2, with)
	same(Pair.kinds(events), ["move", "move", "together", "takedown", "hurt", "out", "knock_out", "pinned", "cold"], "first the one goes, then the other, then both strike")
	same([Array(events[0].path), Array(events[1].path)], [Array(shown.first.path), Array(shown.second.path)], "by the ways that were shown")
	same([Pair.marks(m), ours(m)], [["", ""], [[true, true, true], [true, true, true]]], "nobody knows, and it took all they had")


## Harker has gone away from his guard, as someone does who had something else in mind.
static func gone(from: int = 23) -> Mission:
	var m := fresh()
	m.soldiers[1].hex = m.level.at(from, 5)
	m.move(1, m.level.at(25, 5))
	return m


func test_he_comes_even_if_he_has_moved() -> void:
	var m := gone()
	same([m.soldiers[1].hex, m.soldiers[1].moved, m.soldiers[1].steps], [m.level.at(25, 5), true, 2], "he has moved")
	var with := way(m)
	same([with.get("id"), with.get("again"), way(fresh()).again], [1, true, false], "and comes once more")
	var before := JSON.stringify(m.to_dict())
	var shown := m.preview_as_one(0, "takedown", 2, with)
	same([shown.problem, shown.second.path[0], shown.second.path[-1], shown.second.pace], ["", m.level.at(25, 5), with.from, "sneak"], "the preview shows that way")
	same(JSON.stringify(m.to_dict()), before, "and changes nothing")
	var events := m.act_as_one(0, "takedown", 2, with)
	same(Pair.kinds(events).slice(0, 3), ["move", "move", "together"], "both go, and strike")
	same([m.soldiers[2].is_out(), m.soldiers[3].is_cold(), Pair.marks(m), ours(m)], [true, true, ["", ""], [[true, true, true], [true, true, true]]], "in silence, and that was it")


## What a bond is worth: nobody gets there by hand.
func test_by_hand_he_cant() -> void:
	var m := gone()
	var with := way(m)
	yes(m.move(1, with.from).is_empty(), "he has moved")
	m.move(0, with.mine)
	yes(m.pairs(0, "takedown", 2).is_empty(), "so they can't strike together")
	m = gone()
	bind(m, 0, 0)
	yes(way(m).is_empty(), "nor without a bond")


## Only the friend: who begins has to have his own move.
func test_who_begins_doesnt_move_twice() -> void:
	var m := fresh()
	m.soldiers[0].hex = m.level.at(7, 5)
	m.move(0, m.level.at(8, 5))
	yes(way_to(m, m.level.at(11, 5)).is_empty(), "he has moved")
	yes(not m.pairs_as_one(1, "knock_out", 3, m.within_reach(1, "knock_out")[3]).is_empty(), "but he comes when Harker begins")


static func way_to(m: Mission, hex: int) -> Array[Dictionary]:
	return m.pairs_as_one(0, "takedown", 2, hex)


func test_a_second_move_is_like_go() -> void:
	var m := gone(24)
	m.soldiers[1].pinned = Squad.PINNED
	yes(way(m).is_empty(), "not when he is pinned")
	m = gone()
	m.soldiers[1].acted = true
	yes(way(m).is_empty(), "not without his action")
	m = gone()
	m.soldiers[1].again = 1
	yes(way(m).is_empty(), "nobody goes three times")
	m = gone()
	m.soldiers[1].pace = "walk"
	yes(way(m).is_empty(), "after a walk he walks, and they would hear him")
	m = gone()
	m.soldiers[1].hex = m.level.at(21, 5)
	same(way(m).again, false, "in place already he needs no second move")


func test_a_gunner_too() -> void:
	var m := fresh()
	m.soldiers[1].type = SquadType.all.gunner
	m.soldiers[1].hex = m.level.at(23, 5)
	m.move(1, m.level.at(24, 5))
	var with := way(m)
	same([with.get("action"), with.get("again")], ["knock_out", true], "he comes once more")
	m.act_as_one(0, "takedown", 2, with)
	yes(m.soldiers[2].is_out() and m.soldiers[3].is_cold(), "and it works")


func test_stopped_on_his_second_move() -> void:
	var m := gone()
	var with := way(m)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(23, 5), 0)
	m.level.ground[m.level.at(23, 5)] = "bushes"  # So Corin doesn't see him.
	var kinds := Pair.kinds(m.act_as_one(0, "takedown", 2, with))
	yes("together" not in kinds, "they don't strike: %s" % [kinds])
	same(ours(m).map(func(one: Array) -> Array: return one.slice(1)), [[false, true], [false, true]], "both keep their action, but it is spent")
	same([m.preview(0, "takedown", 2).problem, Pair.again(m).soldiers[1].struck], ["", true], "Corin can still do it alone, and it is saved")


## Before the friend has set out nothing is spent.
func test_the_first_is_stopped_and_he_has_moved() -> void:
	var m := gone()
	var with := way(m)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(9, 5), 0)
	m.act_as_one(0, "takedown", 2, with)
	same([m.soldiers[0].struck, m.soldiers[1].struck, m.soldiers[1].again, m.soldiers[1].moved], [false, false, 0, true], "Harker didn't go, so they still can")


func test_one_may_stand_there_already() -> void:
	var m := fresh()
	m.soldiers[1].hex = m.level.at(21, 5)
	m.soldiers[1].moved = true
	same(way(m).get("from"), m.level.at(21, 5), "Harker, who has moved")
	m.act_as_one(0, "takedown", 2, way(m))
	same([m.soldiers[2].is_out(), m.soldiers[3].is_cold(), Pair.marks(m)], [true, true, ["", ""]], "and it works")
	m = fresh()
	m.soldiers[0].hex = m.level.at(11, 5)
	m.soldiers[0].moved = true
	var with: Dictionary = m.pairs_as_one(0, "takedown", 2)[0]
	same(with.mine, m.level.at(11, 5), "or Corin")
	m.act_as_one(0, "takedown", 2, with)
	same([m.soldiers[2].is_out(), m.soldiers[3].is_cold(), ours(m)], [true, true, [[true, true, true], [true, true, true]]], "that too")


func test_in_place_it_is_plain_together() -> void:
	var m := Pair.fresh()
	bind(m, 0, 1)
	yes(m.pairs_as_one(0, "takedown", 2).is_empty(), "nobody has to go anywhere")
	m.act_together(0, "takedown", 2, Pair.HARKER)
	same(ours(m), [[false, true, false], [false, true, false]], "so they can still strike as one later")


func test_once_in_a_mission() -> void:
	var m := fresh()
	m.act_as_one(0, "takedown", 2, way(m))
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(12, 9), 0)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(20, 9), 3)
	for i in 2:
		m.soldiers[i].hex = m.level.at([8, 25][i], 9)
		m.soldiers[i].start_turn()
	m.look_round()
	yes(m.within_reach(0, "takedown").has(4), "he can go to the next one")
	yes(m.pairs_as_one(0, "takedown", 4, m.within_reach(0, "takedown")[4]).is_empty(), "but not the two of them")
	for i in 2:
		m.soldiers[i].struck = false
	yes(not m.pairs_as_one(0, "takedown", 4, m.within_reach(0, "takedown")[4]).is_empty(), "only because they did it before")


func test_when_it_isnt_offered() -> void:
	var cases := {
		"there is no bond": func(m: Mission) -> void: m.soldiers[0].bond = "",
		"it is only from one side": func(m: Mission) -> void: m.soldiers[1].bond = "",
		"Harker has acted": func(m: Mission) -> void: m.soldiers[1].acted = true,
		"Harker is down": func(m: Mission) -> void: m.soldiers[1].strength = 0,
		"Harker got away": func(m: Mission) -> void: m.soldiers[1].fate = "home",
		"they know of Harker": func(m: Mission) -> void:
			m.soldiers[1].exposed = true
			m.soldiers[3].group.knows[1] = m.soldiers[1].hex
			m.soldiers[3].group.mark = "!"
			m.soldiers[3].facing = 0,
		"it is too far": func(m: Mission) -> void: m.soldiers[1].hex = m.level.at(29, 13),
		"you don't know of the other": func(m: Mission) -> void: m.soldiers[3].spotted = false,
		"the other looks his way": func(m: Mission) -> void: m.soldiers[3].facing = 0,
		"everyone knows everyone": func(m: Mission) -> void: m.is_open = true,
		"it is their turn": func(m: Mission) -> void: m.side = Squad.THEIRS,
	}
	for why: String in cases:
		var m := fresh()
		var with := way(m)
		var from := near(m)
		(cases[why] as Callable).call(m)
		var before := JSON.stringify(m.to_dict())
		yes(m.pairs_as_one(0, "takedown", 2, from).is_empty(), why)
		yes(m.preview_as_one(0, "takedown", 2, with).problem != "", why + ": the preview")
		yes(m.act_as_one(0, "takedown", 2, with).is_empty(), why + ": nothing happens")
		same(JSON.stringify(m.to_dict()), before, why + ": and nothing changes")
	var m := fresh()
	yes(m.act_as_one(0, "takedown", 2, {}).is_empty() and m.act_as_one(0, "storm", 2, way(m)).is_empty(), "nor anything else that is asked")


## They walk where someone listens: that is not unnoticed.
func test_not_when_someone_would_notice_them() -> void:
	var m := fresh()
	m.soldiers[1].hex = m.level.at(28, 5)
	yes(m.reach(1).has(m.level.at(21, 5)) and m.reach(1).pace(m.level.at(21, 5)) == "walk", "he could walk there")
	yes(m.pairs_as_one(0, "takedown", 2, near(m)).is_empty(), "but they would hear him")
	m = fresh()
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(26, 11), 5)
	m.look_round()
	yes(not m.preview(1, "move", m.level.at(21, 5)).eyes.is_empty() and m.pairs_as_one(0, "takedown", 2, near(m)).is_empty(), "nor through the red of a third")


func test_not_past_geese() -> void:
	var plain: int = way(fresh()).from
	var m := fresh()
	Geese.from_data(m, [[22, 6]])
	yes(not m.preview(1, "move", plain).cackles.is_empty(), "they would cackle at him there")
	yes(way(m).from != plain and m.preview(1, "move", way(m).from).cackles.is_empty(), "so he comes from the other side")
	m = fresh()
	Geese.from_data(m, [[22, 5]])
	yes(way(m).is_empty(), "and not at all when there is no way round them")


## Two guards one hex apart, so that both of yours would want the same place.
func test_never_the_same_hex() -> void:
	var m := fresh()
	m.soldiers[3].hex = m.level.at(12, 6)
	m.soldiers[3].facing = 0
	m.soldiers[1].hex = m.level.at(8, 6)
	var all := m.pairs_as_one(0, "takedown", 2, near(m))
	yes(not all.is_empty(), "they can")
	for one in all:
		yes(one.from != one.mine and one.from not in [m.soldiers[2].hex, m.soldiers[3].hex], "each on a hex of his own")
	m.act_as_one(0, "takedown", 2, all[0])
	yes(m.soldiers[2].is_out() and m.soldiers[3].is_cold() and m.soldiers[0].hex != m.soldiers[1].hex, "and so it goes")


func test_a_third_who_looks_sees_it() -> void:
	var m := fresh()
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(10, 8), 0)
	m.look_round()
	same(m.preview_as_one(0, "takedown", 2, way(m)).seen_by, [4], "the preview names him")
	m.act_as_one(0, "takedown", 2, way(m))
	same([m.soldiers[2].is_out(), m.soldiers[4].group.mark], [true, "!"], "it may be done all the same, and then he knows")


## Whoever you don't know changes nothing in what is offered (ADR-006), and is what can come in between.
func test_someone_you_dont_know() -> void:
	var m := fresh()
	var want := m.pairs_as_one(0, "takedown", 2, near(m))
	var shown := JSON.stringify(m.preview_as_one(0, "takedown", 2, want[0]))
	for hex: int in [want[0].from, want[0].mine, m.level.at(9, 7), m.level.at(23, 3)]:
		for facing in 6:
			var other := fresh()
			other.add(Squad.THEIRS, "enemy_rifleman", hex, facing)
			same(other.pairs_as_one(0, "takedown", 2, near(other)), want, "the same offer")
			same(JSON.stringify(other.preview_as_one(0, "takedown", 2, want[0])), shown, "and the same preview")


## A wall keeps someone out of sight until the first comes round it.
func test_the_first_is_stopped() -> void:
	var m := fresh()
	var with := way(m)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(9, 5), 0)  # In his way, and you never saw him.
	var events := m.act_as_one(0, "takedown", 2, with)
	yes("together" not in Pair.kinds(events), "no blow: %s" % [Pair.kinds(events)])
	yes(m.soldiers[0].hex != with.mine and not m.soldiers[0].acted and not m.soldiers[1].acted, "Corin stands elsewhere, with his action")
	same([m.soldiers[1].hex, m.soldiers[1].moved], [m.level.at(25, 5), false], "Harker hasn't gone")
	same([m.soldiers[0].struck, m.soldiers[1].struck], [false, false], "and they can still do it later")


func test_the_first_is_seen() -> void:
	var m := fresh()
	var with := way(m)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(11, 9), 5)
	m.soldiers[4].last_hex = 0  # You saw him once, so he doesn't stop you.
	for d in 6:
		m.soldiers[4].facing = d
		if Senses.perceives(m, m.soldiers[4], with.mine, false, true) == Senses.SEEN:
			break
	var events := m.act_as_one(0, "takedown", 2, with)
	yes("exposed" in Pair.kinds(events) and "together" not in Pair.kinds(events), "seen, so nobody strikes: %s" % [Pair.kinds(events)])
	same([m.soldiers[1].moved, m.soldiers[0].acted, m.soldiers[0].struck], [false, false, false], "Harker waits, and nothing is spent")


func test_the_second_is_stopped() -> void:
	var m := fresh()
	var with := way(m)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(23, 5), 0)
	m.level.ground[m.level.at(23, 5)] = "bushes"  # So Corin doesn't see him.
	m.act_as_one(0, "takedown", 2, with)
	same([m.soldiers[0].hex, m.soldiers[0].moved, m.soldiers[0].acted], [with.mine, true, false], "Corin is there, and can still strike alone")
	yes(m.soldiers[1].hex != with.from and not m.soldiers[1].acted and not m.soldiers[0].struck, "Harker isn't")
	same(m.preview(0, "takedown", 2).problem, "", "if he wants")


## The way is free, but now you know of one who would see it. That isn't what was shown.
func test_a_witness_who_wasnt_shown() -> void:
	var m := fresh()
	var with := way(m)
	m.add(Squad.THEIRS, "enemy_rifleman", m.level.at(10, 8), 0)
	m.soldiers[4].last_hex = 0  # You saw him once, so he doesn't stop Corin.
	same(m.preview_as_one(0, "takedown", 2, with).seen_by, [], "the preview knows of nobody")
	var events := m.act_as_one(0, "takedown", 2, with)
	yes("spotted" in Pair.kinds(events) and "together" not in Pair.kinds(events), "he comes into view, and they wait: %s" % [Pair.kinds(events)])


func test_who_cant_knock_out() -> void:
	var m := fresh()
	m.soldiers[1].type = SquadType.all.engineer
	yes(not way(m).is_empty(), "an engineer can")
	m.soldiers[1].quirk = "sapper"
	yes(not m.soldiers[1].can("knock_out") and way(m).is_empty(), "but not Petra")


## Joss sneaks further, so he gets there where another would be heard.
func test_who_sneaks_further() -> void:
	var m := fresh()
	m.soldiers[1].hex = m.level.at(21 + m.soldiers[1].sneak() + 1, 5)
	yes(way(m).is_empty(), "one hex too far")
	for quirk: String in Quirks.all:
		if int(Quirks.of(quirk).get("sneak", 0)) > 0:
			m.soldiers[1].quirk = quirk
			yes(not way(m).is_empty(), "not for " + quirk)


func test_a_coat_goes_before_the_blow() -> void:
	var m := fresh()
	m.soldiers[0].coat = true
	m.soldiers[0].hex = m.level.at(11, 5)
	var all := m.pairs_as_one(0, "takedown", 2)
	var kinds := Pair.kinds(m.act_as_one(0, "takedown", 2, all[0]))
	same([kinds.count("coat"), kinds.find("coat") < kinds.find("together"), m.soldiers[0].coat, m.soldiers[2].is_out()], [1, true, false, true], "off, and then both blows side by side")


func test_a_knife_only_from_where_he_stands() -> void:
	var m := fresh()
	m.soldiers[0].learn("knife")
	same(m.pairs_as_one(1, "knock_out", 3, m.within_reach(1, "knock_out")[3]).map(func(one: Dictionary) -> Array: return [one.action, one.from == m.soldiers[0].hex]), [["takedown", false], ["knife", true]], "he goes for a takedown, and throws from here")


func test_save_and_seed() -> void:
	var a := fresh()
	var b := Pair.again(a)
	same(way(b), way(a), "the same after loading")
	for m: Mission in [a, b]:
		m.act_as_one(0, "takedown", 2, way(m))
	same(JSON.stringify(a.to_dict()), JSON.stringify(b.to_dict()), "the same start, the same end")
	same([a.drawn, Pair.again(a).soldiers[0].struck], [0, true], "without chance, and it is remembered that it was done")
	var old := fresh().to_dict()
	old.erase("saved")
	for one: Dictionary in old.soldiers:
		one.erase("bond")
		one.erase("struck")
	var m := Mission.from_dict(JSON.parse_string(JSON.stringify(old)), a.level)
	yes(m.saved.is_empty() and m.soldiers[0].bond == "" and way(m).is_empty(), "an older save has no bond")


## What is kept between two taps isn't mixed with how it would be.
func test_asking_twice() -> void:
	var m := fresh()
	var want := [m.pairs_as_one(0, "takedown", 2, near(m)), m.reach(1).steps, m.preview(1, "knock_out", 3), m.red(3)]
	for i in 2:
		same(m.kept(func() -> Array: return [m.pairs_as_one(0, "takedown", 2, near(m)), m.reach(1).steps, m.preview(1, "knock_out", 3), m.red(3)]), want, "the same answers")


# --- In the campaign ---


static func bond(c: Campaign, name: String) -> String:
	return c._named(name, c.team).bond.get("with", "")


## In the mission that is going on one goes down and another gets him up again.
static func rescue(c: Campaign, by: String, who: String) -> void:
	var m := c.mission
	var a: Squad = m.soldiers.filter(func(s: Squad) -> bool: return s.name == by)[0]
	var b: Squad = m.soldiers.filter(func(s: Squad) -> bool: return s.name == who)[0]
	m._hurt(b, 20)
	for hex in m.level.count:
		if m.level.is_next(hex, b.hex) and not m.soldiers.any(func(s: Squad) -> bool: return s.hex == hex):
			a.hex = hex
			break
	a.acted = false
	m.act(a.id, "rescue", b.id)


func begin(who: Array = ["Corin", "Vale", "Marek"]) -> Campaign:
	var c := Way.fresh()
	c.at = "halden"
	same(c.begin(who), "", "it begins")
	return c


func back(c: Campaign) -> Campaign:
	var it := Campaign.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())), c.data)
	same(JSON.stringify(it.to_dict()), JSON.stringify(c.to_dict()), "the same after saving")
	return it


func made(won: bool = true) -> Campaign:
	var c := begin()
	rescue(c, "Corin", "Vale")
	same(Way.end(c, won, {"Vale": "wounded"}).bonds, [{"by": "Corin", "who": "Vale", "how": "rescued"}], "what the result says")
	return c


func test_a_rescue_makes_a_bond() -> void:
	for won: bool in [true, false]:
		var c := made(won)
		same([bond(c, "Corin"), bond(c, "Vale"), bond(c, "Marek")], ["Vale", "Corin", ""], "the two of them, won or not")
		c = back(c)
		var page: Dictionary = c.roster()[0]
		same([page.name, page.bond.with, page.bond.story, page.bond.sleeps, page.once], ["Corin", "Vale", "He carried Vale home from Halden.", false, []], "on his page")
		same(c.roster().filter(func(s: Dictionary) -> bool: return s.name == "Vale")[0].bond.story, "Corin carried him home from Halden.", "and on the other")
		same(c.history[-1].bonds.size(), 1, "and it is written down")


func test_the_next_mission_knows_it() -> void:
	var c := made()
	c.begin(["Corin", "Harker", "Vale"])
	var m := back(c).mission
	same([m.soldiers[0].bond, m.soldiers[1].bond, m.soldiers[2].bond, Bond.friend(m, m.soldiers[0])], ["Vale", "", "Corin", m.soldiers[2]], "both along")
	c.mission.give_up()
	c.close()
	same(bond(c, "Corin"), "Vale", "it stays")
	c.begin(["Corin", "Harker", "Marek"])
	same(Bond.friend(c.mission, c.mission.soldiers[0]), null, "without Vale there is nobody to do it with")


func test_who_isnt_home_has_none() -> void:
	for gone: String in ["Corin", "Vale"]:
		var c := begin()
		rescue(c, "Corin", "Vale")
		same(Way.end(c, false, {gone: "lost"}).bonds, [], gone + " is lost")
		yes(c.team.all(func(s: Soldier) -> bool: return s.bond.is_empty() and s.once.is_empty()), "nothing to remember")
	var c := begin()
	rescue(c, "Corin", "Vale")
	Gone.fell(c, "Corin")
	c.mission.give_up()
	same([c.close().bonds, c.missing.name], [[], "Corin"], "nor when he was left behind")


func test_the_first_counts() -> void:
	var c := begin(["Corin", "Harker", "Vale", "Marek"])
	rescue(c, "Corin", "Vale")
	rescue(c, "Corin", "Harker")
	rescue(c, "Harker", "Marek")
	same(Way.end(c, false, {"Vale": "wounded", "Harker": "wounded", "Marek": "wounded"}).bonds.map(func(one: Dictionary) -> String: return one.by + " " + one.who), ["Corin Vale", "Harker Marek"], "in the order in which it happened")
	c.begin(["Corin", "Harker", "Vale", "Marek"])
	rescue(c, "Vale", "Harker")
	same([Way.end(c, false, {"Harker": "wounded"}).bonds, bond(c, "Vale"), bond(c, "Harker")], [[], "Corin", "Marek"], "also later")


func test_another_way_makes_none() -> void:
	var c := made()
	same(c.begin(["Corin", "Harker", "Marek"], "", 0), "", "played again")
	rescue(c, "Harker", "Marek")
	same([Way.end(c, true).bonds, bond(c, "Harker")], [[], ""], "it changes nothing")
	same(c.begin(["Corin", "Harker", "Vale"], "", 0), "", "and with who had none then")
	same(c.mission.soldiers[0].bond, "", "they have none in it")


func test_it_ends_with_a_loss() -> void:
	var c := made()
	c.begin(["Corin", "Harker", "Vale"])
	rescue(c, "Corin", "Harker")
	same(Way.end(c, false, {"Vale": "lost", "Harker": "wounded"}).bonds, [], "not a new one in the same mission")
	c = back(c)
	var page: Dictionary = c.roster()[0]
	same([page.bond, page.once], [{}, ["He carried Vale home from Halden."]], "Corin remembers him")
	c.call_in("rifleman")
	c.begin(["Corin", "Harker", "Tully"])
	same([c.mission.soldiers[0].bond, c.mission.soldiers[2].bond], ["", ""], "who comes in his place has none")
	rescue(c, "Tully", "Corin")
	Way.end(c, false, {"Corin": "wounded"})
	same([bond(c, "Corin"), bond(c, "Tully"), c.roster()[0].once.size()], ["Tully", "Corin", 1], "but can get one like anyone")


func test_it_sleeps_while_he_is_missing() -> void:
	var c := made()
	c.begin(["Corin", "Harker", "Vale"])
	Gone.fell(c, "Vale")
	c.mission.give_up()
	c.close()
	c = back(c)
	same([c.missing.name, bond(c, "Corin"), c.roster()[0].bond.sleeps, c.roster()[0].once], ["Vale", "Vale", true, []], "it waits")
	c.at = "halden"
	c.begin(["Corin", "Harker", "Marek"])
	same(Bond.friend(c.mission, c.mission.soldiers[0]), null, "he isn't there")
	c.mission.soldiers[1].hex = c.mission.level.at(8, 3)
	c.mission._events = []
	c.mission._check_end()
	same([c.mission.saved, c.mission.soldiers[-1].bond], [[{"by": "Harker", "who": "Vale", "how": "freed"}], "Corin"], "Harker frees him")
	same(Bond.friend(c.mission, c.mission.soldiers[0]), c.mission.soldiers[-1], "and at once he is")
	same([Way.end(back(c), true, {"Vale": "wounded"}).bonds], [[]], "no other bond comes of it")


func test_missing_and_never_freed() -> void:
	var c := made()
	c.begin(["Corin", "Harker", "Vale"])
	Gone.fell(c, "Vale")
	c.mission.give_up()
	c.close()
	c.at = "halden"
	c.begin(["Corin", "Harker", "Marek"])
	Way.end(c, false)
	same([c.missing, bond(c, "Corin"), c.roster()[0].once.size()], [{}, "", 1], "then it is over")


func test_his_friend_is_lost_while_he_is_missing() -> void:
	var c := made()
	c.begin(["Corin", "Harker", "Vale"])
	Gone.fell(c, "Vale")
	c.mission.give_up()
	c.close()
	c.at = "orrin"  # Nobody is held there.
	c.data = c.data.duplicate(true)
	c.node("orrin").file = "orrin"
	c.begin(["Corin", "Harker", "Marek"])
	Way.end(c, false, {"Corin": "lost"})
	c = back(c)
	same([c.missing.get("name"), c.missing.bond, c.missing.once.size(), c.missing.mission != ""], ["Vale", {}, 1, true], "he remembers it too")


func test_freed_makes_a_bond() -> void:
	var c := Gone.without_vale()
	c.begin(["Corin", "Harker", "Marek"])
	Gone.find(c)
	same(Way.end(c, true, {"Vale": "wounded"}).bonds, [{"by": "Corin", "who": "Vale", "how": "freed"}], "who gets him out")
	same(c.roster()[0].bond.story, "He got Vale out of Sorrel.", "and that is what it says")


const Holding := preload("res://tests/test_mission_hold.gd")


## One stays behind, and the others are home at once.
func test_with_one_who_holds_them_off() -> void:
	for down: bool in [false, true]:
		var c := begin(["Corin", "Vale", "Marek"])
		rescue(c, "Marek", "Vale")
		if down:
			c.mission._hurt(c.mission.soldiers[2], 20)  # Who saved him is carried home.
		Holding.ready(c)
		var before := JSON.stringify(c.to_dict())
		var said := c.if_he_holds(0)
		same([said == "", JSON.stringify(c.to_dict())], [false, before], "asking what becomes of him makes no bond")
		Holding.hold(c.mission, 0)
		var page := c.close()
		same([page.stayed, page.bonds, bond(c, "Vale")], ["Corin", [{"by": "Marek", "who": "Vale", "how": "rescued"}], "Marek"], "Corin stays, and the two are home")


func test_who_stays_gets_none() -> void:
	var c := begin(["Corin", "Vale", "Marek"])
	rescue(c, "Corin", "Vale")
	c.mission.soldiers[0].start_turn()
	Holding.ready(c)
	Holding.hold(c.mission, 0)
	same([c.close().bonds, bond(c, "Vale")], [[], ""], "he isn't home")


func test_who_stays_had_one() -> void:
	for taken in 2:
		var c := made()
		c.taken = taken
		c.at = "halden"
		c.begin(["Corin", "Harker", "Vale"])
		Holding.ready(c)
		var before := JSON.stringify(c.to_dict())
		c.if_he_holds(0)
		same(JSON.stringify(c.to_dict()), before, "asking changes nothing")
		Holding.hold(c.mission, 0)
		c.close()
		var vale: Dictionary = c.roster().filter(func(s: Dictionary) -> bool: return s.name == "Vale")[0]
		same([bond(c, "Vale"), vale.once.size()], [["Corin", 0], ["", 1]][taken], "missing it sleeps, lost it ends")


## Lena waits at Sorrel, and the prisoners are the job.
func test_who_joins_has_none() -> void:
	var c := Way.fresh()
	c.at = "sorrel"
	c.node("sorrel").file = "sorrel"
	c.begin(["Corin", "Harker", "Marek"])
	var m := c.mission
	m.soldiers[0].hex = m.level.at(int(m.stray[0].hex[0]), int(m.stray[0].hex[1]))
	m._events = []
	m._check_end()
	same([m.soldiers[-1].name, m.saved], ["Lena", []], "Lena comes along, and that is all")
	c.at = "orrin"
	c.node("orrin").file = "orrin"
	c.mission = null
	c.begin(["Corin", "Harker", "Marek"])
	c.mission._events = []
	c.mission.job._free(c.mission)
	same(c.mission.saved, [], "nor does the job")


func test_an_older_campaign() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(made().to_dict()))
	for one: Dictionary in d.team + d.history[0].team:
		one.erase("bond")
		one.erase("once")
	d.history[0].erase("bonds")
	var c := Campaign.from_dict(d, Way.fresh().data)
	same([c.roster()[0].bond, c.roster()[0].once, c.diary().size()], [{}, [], 1], "goes on without")
	c.begin(["Corin", "Harker", "Vale"])
	same(c.mission.soldiers[0].bond, "", "also into a mission")
