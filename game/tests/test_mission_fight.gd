extends TestSuite
## Pinned and the actions of the village fight (design, sections 5 and 6): Suppress, Storm, Grenades, Fire lane, watching, and the end.

const WALL := {"lines": [{"kind": "low_wall", "points": [[1600, 500], [1600, 780]]}]}


static func fresh(parts: Dictionary = {}) -> Mission:
	var data := {"name": "Test", "cols": 24, "rows": 12}
	data.merge(parts)
	var m := Mission.on(Level.from_data(data), 1)
	m.win = {"kind": "all_out"}
	m.is_open = true
	return m


static func ours(m: Mission, type: String, c: int, r: int, called: String = "") -> Squad:
	return m.add(Squad.OURS, type, m.level.at(c, r), 0, called)


static func theirs(m: Mission, type: String, c: int, r: int, facing: int = 3) -> Squad:
	return m.add(Squad.THEIRS, type, m.level.at(c, r), facing)


static func kinds(events: Array[Dictionary]) -> Array:
	return events.map(func(e: Dictionary) -> String: return e.kind)


## Everyone's next turn, without the enemy doing anything.
static func pass_turns(m: Mission, sides: int) -> void:
	for i in sides:
		m._end_side()
		m._start_side(1 - m.side)


# Pinned


func test_the_rows_of_the_shot_table_with_a_pin() -> void:
	var m := fresh(WALL)
	var front := ours(m, "rifleman", 2, 4)
	var flank := ours(m, "rifleman", 10, 0)
	var enemy := theirs(m, "enemy_rifleman", 10, 4)
	var chances := func() -> Array: return [m.preview(front.id, "shoot", enemy.id).chance, m.preview(flank.id, "shoot", enemy.id).chance]
	same(chances.call(), [45, 75], "over the wall, and from the side")
	enemy.pinned = Squad.PINNED
	same(chances.call(), [70, 100], "pinned: from the side it is sure")
	front.pinned = Squad.LAST_TURN
	flank.pinned = Squad.LAST_TURN
	same(chances.call(), [20, 50], "the shooter is pinned too")
	enemy.pinned = Squad.FREE
	same(chances.call(), [5, 25], "never below 5")


func test_pinned_crawls_and_cant_turn() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 5, 5)
	s.pinned = Squad.LAST_TURN
	same([m.reach(s.id).has(m.level.at(7, 5)), m.reach(s.id).has(m.level.at(8, 5))], [true, false], "2 hexes")
	m.move(s.id, m.level.at(4, 5))
	same(s.facing, 0, "and doesn't turn")


func test_pinned_ends_with_the_first_turn_it_began_pinned() -> void:
	var m := fresh()
	var gun := ours(m, "gunner", 2, 5)
	var enemy := theirs(m, "enemy_rifleman", 10, 5)
	m.act(gun.id, "suppress", enemy.id)
	same(enemy.pinned, Squad.PINNED, "in your turn")
	pass_turns(m, 1)
	yes(enemy.pinned != Squad.FREE, "in its own turn")
	pass_turns(m, 1)
	same(enemy.pinned, Squad.FREE, "up again in your next")
	# Pinned in its own turn, by a lane: it stays through your turn and all of its own next one.
	pass_turns(m, 1)
	m._pin(enemy)
	pass_turns(m, 1)
	yes(enemy.pinned != Squad.FREE, "still down in your turn")
	pass_turns(m, 1)
	yes(enemy.pinned != Squad.FREE, "and in its own")
	m._pin(enemy)
	pass_turns(m, 1)
	same(enemy.pinned, Squad.FREE, "a second pin adds nothing")


func test_a_pinned_enemy_doesnt_turn_to_a_second_attacker() -> void:
	var m := fresh()
	var gun := ours(m, "gunner", 2, 5)
	var other := ours(m, "rifleman", 10, 0)
	var enemy := theirs(m, "enemy_rifleman", 10, 5)
	enemy.strength = 50
	m.act(gun.id, "suppress", enemy.id)
	yes("turn" not in kinds(m.act(other.id, "shoot", enemy.id)), "it doesn't turn")
	same(enemy.facing, 3, "it still looks at the gun")


# The actions


func test_suppress() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1880, 0], [1880, 1700]]}]})
	var gun := ours(m, "gunner", 2, 5)
	var friend := ours(m, "rifleman", 9, 5)
	var target := theirs(m, "enemy_rifleman", 10, 5)
	var near := theirs(m, "enemy_rifleman", 10, 7)
	var far := theirs(m, "enemy_rifleman", 10, 8)
	var behind_wall := theirs(m, "enemy_rifleman", 11, 5)
	same(m.preview(gun.id, "suppress", target.id).hits.map(func(h: Dictionary) -> int: return h.id), [target.id, near.id], "the preview names both")
	same(kinds(m.act(gun.id, "suppress", target.id)), ["suppress", "pinned", "pinned"], "two pinned")
	same([target, near, far, behind_wall, friend].map(func(s: Squad) -> bool: return s.pinned != Squad.FREE), [true, true, false, false, false], "within 2 hexes, no friends, not behind a wall")
	same([target.strength, m.drawn], [6, 0], "no damage, no luck")
	var second := ours(m, "gunner", 2, 7, "Brandt")
	m.move(second.id, m.level.at(2, 8))
	var shown := m.preview(second.id, "suppress", far.id)
	same(shown.problem, "Has moved", "not after moving")
	yes("Brandt" in shown.tip, "and says when")


func test_the_tip_for_storm_names_a_gunner_who_sees_him() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1000, 0], [1000, 1300]]}]})
	var harker := ours(m, "rifleman", 9, 5, "Harker")
	var gun := ours(m, "gunner", 2, 6, "Brandt")
	var enemy := theirs(m, "enemy_rifleman", 11, 5)
	same(m.preview(harker.id, "storm", enemy.id).tip, "Storm needs a pinned enemy. Nobody here can pin him now.", "not Brandt, behind a wall")
	gun.hex = m.level.at(8, 5)
	same(m.preview(harker.id, "storm", enemy.id).tip, "Storm needs a pinned enemy. Brandt can pin him.", "until he sees him")
	gun.acted = true
	same(m.preview(harker.id, "storm", enemy.id).tip, "Storm needs a pinned enemy. Brandt can pin him next turn.", "and when he has acted")


func test_pin_and_storm_without_luck() -> void:
	var m := fresh()
	var harker := ours(m, "rifleman", 9, 5, "Harker")
	var gun := ours(m, "gunner", 2, 6, "Brandt")
	var enemy := theirs(m, "enemy_rifleman", 11, 5)
	same(m.preview(harker.id, "storm", enemy.id).problem, "Not pinned", "why not")
	same(m.preview(harker.id, "storm", enemy.id).tip, "Storm needs a pinned enemy. Brandt can pin him.", "and what would help")
	m.act(gun.id, "suppress", enemy.id)
	same(m.preview(harker.id, "storm", enemy.id).problem, "Not near", "pinned, but too far")
	var shown := m.preview(harker.id, "storm", enemy.id, m.level.at(10, 5))
	same([shown.problem, shown.chance, shown.min, shown.max], ["", 100, 6, 6], "sure, from the next hex")
	m.move(harker.id, m.level.at(10, 5))
	var events := m.act(harker.id, "storm", enemy.id)
	same(kinds(events), ["storm", "hurt", "out", "move", "end"], "he falls, and you stand on his hex")
	same([harker.hex, m.drawn, m.over, events[-1].won], [m.level.at(11, 5), 0, "won", 1], "without drawing a number")
	same([m.end_turn().size(), m.move(gun.id, m.level.at(3, 6)).size()], [0, 0], "it's over")


func test_no_storm_across_a_wall() -> void:
	var m := fresh(WALL)
	var s := ours(m, "rifleman", 9, 4)
	var enemy := theirs(m, "enemy_rifleman", 10, 4)
	enemy.pinned = Squad.PINNED
	same(m.preview(s.id, "storm", enemy.id).problem, "Not near", "next to it, but the wall is in between")


func test_grenades() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1240, 0], [1240, 1700]]}]})
	var s := ours(m, "rifleman", 2, 5)
	var friend := ours(m, "scout", 5, 5)
	var a := theirs(m, "enemy_rifleman", 6, 5)
	var b := theirs(m, "enemy_rifleman", 6, 4)
	var safe := theirs(m, "enemy_rifleman", 7, 5)
	var at := m.level.at(6, 5)
	same(m.preview(s.id, "grenades", at).hits.map(func(h: Dictionary) -> int: return h.id), [friend.id, a.id, b.id], "friends too, not behind the wall")
	yes(at in m.places(s.id, "grenades") and at in m.touching(s.id, "grenades"), "a place where it hits someone")
	yes(m.level.at(1, 1) in m.places(s.id, "grenades") and m.level.at(1, 1) not in m.touching(s.id, "grenades"), "and one where it hits nobody you know")
	m.act(s.id, "grenades", at)
	same([friend.strength, a.strength, b.strength, safe.strength, m.drawn], [5, 3, 3, 6, 0], "always 3, cover doesn't help")
	same(m.preview(s.id, "grenades", at).problem, "Has acted", "one action")
	pass_turns(m, 2)
	same(m.preview(s.id, "grenades", m.level.at(9, 5)).problem, "Too far", "7 hexes")
	same(m.preview(s.id, "grenades", m.level.at(8, 5)).problem, "No view", "not through a wall")
	m.act(s.id, "grenades", at)
	yes(a.is_out() and b.is_out(), "the second one")
	pass_turns(m, 2)
	same(m.preview(s.id, "grenades", at).problem, "None left", "2 per mission")


func test_fire_lane() -> void:
	var m := fresh()
	var gun := ours(m, "gunner", 2, 5)
	var enemy := theirs(m, "enemy_rifleman", 16, 5)
	enemy.strength = 50
	var lane := m.lane_target(m.level.at(8, 2), 1)
	yes(lane in m.places(gun.id, "lane"), "it can lie there")
	m.move(gun.id, m.level.at(3, 5))
	same(kinds(m.act(gun.id, "lane", lane)), ["lane"], "also after moving")
	same(gun.lane.size(), 6, "6 hexes")
	same(m.preview(gun.id, "lane", m.lane_target(m.level.at(22, 5), 0)).problem, "Has acted", "one action")
	m._end_side()
	m._start_side(Squad.THEIRS)
	m._events = []
	m.move_now(enemy, m.level.at(7, 5))
	same(kinds(m._events), ["move", "lane_fires", "pinned"], "it stops there")
	yes(enemy.hex in gun.lane and enemy.pinned != Squad.FREE, "in the lane, pinned")
	m._end_side()
	m._start_side(Squad.OURS)
	same(gun.lane.size(), 0, "until your next turn")
	var rifle := ours(m, "rifleman", 0, 0)
	rifle.hex = m.level.next[enemy.hex * 6 + 3]
	same(m.preview(rifle.id, "storm", enemy.id).problem, "", "and can be stormed")


func test_a_lane_must_be_in_range_and_in_view() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[1240, 0], [1240, 900]]}]})
	var gun := ours(m, "gunner", 2, 5)
	same(m.preview(gun.id, "lane", m.lane_target(m.level.at(14, 9), 0)).problem, "Too far", "the end is 17 away")
	same(m.preview(gun.id, "lane", m.lane_target(m.level.at(5, 5), 0)).problem, "No view", "half behind the wall")
	same(m.preview(gun.id, "lane", m.lane_target(m.level.at(20, 5), 0)).problem, "No room", "over the edge")
	m.act(gun.id, "lane", m.lane_target(m.level.at(3, 4), 0))
	m._pin(gun)
	same(gun.lane.size(), 0, "a pinned gunner holds no lane")


# The enemy


func test_an_enemy_watches_and_shoots_once() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 2, 5)
	var other := ours(m, "rifleman", 2, 8)
	var enemy := theirs(m, "enemy_rifleman", 17, 5)
	same(kinds(m.end_turn()), ["side", "watch", "side"], "nothing in range, so it watches")
	yes(enemy.watching, "it does")
	var shown := m.preview(s.id, "move", m.level.at(8, 5))
	same(shown.watchers, [{"id": enemy.id, "at": m.level.at(5, 5), "chance": 75, "why": "in the open", "min": 3, "max": 5}], "the preview warns")
	var events := m.move(s.id, m.level.at(8, 5))
	same(kinds(events).slice(0, 2), ["move", "shot"], "it shoots halfway")
	same([events[0].path[-1], events[1].watch, events[1].chance], [m.level.at(5, 5), 1, 75], "as foretold")
	same([events[-1].kind, events[-1].path[-1], s.hex], ["move", m.level.at(8, 5), m.level.at(8, 5)], "and he goes on")
	same(kinds(m.move(other.id, m.level.at(8, 8))), ["move"], "only one shot")


func test_no_watching_behind_or_pinned() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 2, 5)
	var enemy := theirs(m, "enemy_rifleman", 12, 5, 0)
	enemy.watching = true
	same(m.preview(s.id, "move", m.level.at(5, 5)).watchers.size(), 0, "not behind its back")
	enemy.facing = 3
	same(m.preview(s.id, "move", m.level.at(5, 5)).watchers.size(), 1, "in its front")
	m._pin(enemy)
	same([enemy.watching, kinds(m.move(s.id, m.level.at(5, 5)))], [false, ["move"]], "not when pinned")


func test_the_enemy_gun_pins() -> void:
	var m := fresh()
	var a := ours(m, "rifleman", 5, 5)
	var b := ours(m, "rifleman", 5, 7)
	theirs(m, "enemy_gunner", 15, 5)
	var events := m.end_turn()
	same(kinds(events).slice(0, 4), ["side", "suppress", "pinned", "pinned"], "two at once")
	same([a.pinned, b.pinned], [Squad.LAST_TURN, Squad.LAST_TURN], "for all of your turn")
	same(m.preview(a.id, "move", m.level.at(4, 5)).threats[0].chance, 75, "after which they are up again")


func test_a_pinned_enemy_in_the_open_crawls_to_cover() -> void:
	var m := fresh({"lines": [{"kind": "low_wall", "points": [[1640, 500], [1640, 900]]}]})
	ours(m, "rifleman", 2, 5)
	var enemy := theirs(m, "enemy_rifleman", 8, 5)
	enemy.hex = m.level.at(12, 5)
	enemy.pinned = Squad.PINNED
	m.end_turn()
	yes(m.level.distance(enemy.hex, m.level.at(12, 5)) in [1, 2], "it crawled")
	same(m.level.cover(enemy.hex, m.level.at(2, 5)).cover, "heavy", "behind the wall")


func test_under_fire_it_cant_answer_it_leaves() -> void:
	var m := fresh({"lines": [{"kind": "wall", "points": [[2440, 0], [2440, 700]]}]})
	var gun := ours(m, "gunner", 0, 5)
	var enemy := theirs(m, "enemy_rifleman", 15, 5)
	enemy.strength = 50
	m.act(gun.id, "shoot", enemy.id)
	m.end_turn()
	yes(enemy.hex != m.level.at(15, 5), "it goes")
	same(m.preview(gun.id, "shoot", enemy.id).problem != "", true, "to where the gun can't reach it")


# The bar and the end


func test_every_action_that_cant_be_used_has_a_reason_and_a_tip() -> void:
	var seen := {}
	for i in 300:
		var luck := [0]
		var pick := func(below: int) -> int:
			luck[0] += 1
			return Odds.draw(i, luck[0]) % below
		var m := fresh(WALL)
		for n in 6:
			var hex: int = pick.call(m.level.count)
			if m.soldiers.all(func(o: Squad) -> bool: return o.hex != hex):
				var s := m.add(n % 2, [["rifleman", "gunner", "scout"], ["enemy_rifleman", "enemy_gunner", "enemy_rifleman"]][n % 2][pick.call(3)], hex, pick.call(6))
				s.pinned = pick.call(3)
				s.acted = pick.call(5) == 0
				s.steps = pick.call(2)
				if s.uses.has("grenades"):
					s.uses.grenades = pick.call(3)
		for s in m.soldiers:
			if s.side != Squad.OURS:
				continue
			for one in m.actions(s.id):
				var words: String = one.problem
				seen[words] = true
				same((words == "") == (one.tip == ""), true, "%s: %s" % [words, one.tip])
				yes(words.split(" ").size() <= 2, words + " is at most two words")
				if words == "" and one.action not in Plans.ON_GROUND:
					yes(m.targets(s.id, -1, one.action).any(func(t: Dictionary) -> bool: return t.problem == ""), "there is a target")
	for words: String in ["", "Not pinned", "Not near", "Has moved", "Has acted", "None left", "Too far"]:
		yes(seen.has(words), "came up: " + words)


func test_losing() -> void:
	var m := fresh()
	var s := ours(m, "rifleman", 5, 5)
	s.strength = 1
	for i in 4:
		theirs(m, "enemy_rifleman", 10, 3 + i)
	var events: Array[Dictionary] = []
	while m.over == "":
		events = m.end_turn()
	same([m.over, events[-1]], ["lost", {"kind": "end", "won": 0, "soldiers": [{"id": s.id, "fate": "lost"}] as Array[Dictionary]}], "all of yours are out")


func test_the_new_state_goes_through_json() -> void:
	var m := fresh()
	var gun := ours(m, "gunner", 2, 5)
	var rifle := ours(m, "rifleman", 2, 7)
	theirs(m, "enemy_gunner", 14, 5)
	m.move(rifle.id, m.level.at(5, 7))
	m.act(rifle.id, "grenades", m.level.at(9, 7))
	m.act(gun.id, "lane", m.lane_target(m.level.at(8, 2), 1))
	var back := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())), m.level)
	same(JSON.stringify(back.to_dict()), JSON.stringify(m.to_dict()), "the same state")
	same(back.soldiers[gun.id].lane, gun.lane, "the lane")
	same(JSON.stringify(back.end_turn()), JSON.stringify(m.end_turn()), "and the same turn after it")


## Who is out cold until after their turn shoots at nobody. Who wakes in it can.
func test_who_stays_out_cold_is_no_threat() -> void:
	var m := fresh()
	var harker := ours(m, "rifleman", 5, 5)
	var guard := theirs(m, "enemy_rifleman", 9, 5)
	for till: int in [m.turn + 1, m.turn]:
		guard.cold = till
		same(m.preview(harker.id, "move", m.level.at(4, 5)).threats.size(), 0 if till > m.turn else 1, "cold until turn %d" % till)
