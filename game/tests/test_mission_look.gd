extends TestSuite
## The same random missions, with your soldiers looking another way. A file of its own, so that it runs beside the other one.


const Whole := preload("res://tests/test_mission_whole.gd")


## So nobody has to turn a soldier.
func test_where_yours_look_changes_nothing() -> void:
	for i in 16:
		var m := Whole.some_mission(i)
		for t in 4:
			var other := Mission.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
			for s in other.soldiers:
				if s.side == Squad.OURS:
					s.facing = (s.facing + 1 + Odds.draw(i, t * 10 + s.id) % 5) % 6
			same(Whole.questions(other) == Whole.questions(m), true, "%d, turn %d: the same answers" % [i, t])
			var told: Array[String] = []
			for one: Mission in [m, other]:
				var events: Array[Dictionary] = []
				for s: Squad in one.soldiers.duplicate():
					if s.side == Squad.OURS and not s.is_out() and one.over == "":
						events += Whole.do_something(one, s, i * 10000 + t * 100 + s.id)
				events += one.end_turn()
				var ours := func(e: Dictionary) -> bool: return int(e.get("id", -1)) >= 0 and one.soldiers[e.id].side == Squad.OURS
				events = events.filter(func(e: Dictionary) -> bool: return e.kind != "turn" or not ours.call(e))  # That is only for the eye.
				for e in events:
					if ours.call(e):
						e.erase("facing")
				told.append(JSON.stringify(events))
			same(told[0] == told[1], true, "%d, turn %d: and the same turn" % [i, t])
			if m.over != "":
				break
