class_name LoadTour
extends RefCounted
## What falls, in the part `village` of the tour (ADR-105): the logs of Orrin and the hoist of Keldrow. What a tap says, what they would hit, the fall, what lies there afterwards, and a friend underneath, also in larger text.

var hand: MissionTour


func _init(hand_: MissionTour) -> void:
	hand = hand_


func play() -> void:
	await _logs()
	await _hoist()
	Comfort.turn("larger_text", true)
	await _friend_under_it()
	Comfort.turn("larger_text", false)


## A mission with only these of its enemies, each as told, and Corin and Harker where they are put.
func _scene(id: String, enemies: Dictionary, corin: Array, harker: Array) -> void:
	var data := Setup.fill(Setup.read(id), 0, {"start": "west", "set": 0})
	for i in 2:
		var at: Array = [corin, harker][i]
		data.soldiers[i].merge({"hex": [at[0], at[1]], "facing": at[2]}, true)
	data.enemies = data.enemies.filter(func(d: Dictionary) -> bool: return enemies.has(d.name))
	for d: Dictionary in data.enemies:
		d.merge({"hex": enemies[d.name].slice(0, 2), "facing": enemies[d.name][2]}, true)
		d.erase("route")
	var m := Mission.from_data(data, 5)
	m.id = id
	await hand._open(m)


func _tap_sign(hex: int) -> void:
	var s := hand.s
	await hand.f.tap(s.view.to_screen(s.signs.uses.filter(func(one: Dictionary) -> bool: return one.hex == hex)[0].at))


func _logs() -> void:
	await _scene("orrin", {"Officer": [18, 11, 2], "Landing": [18, 15, 5]}, [16, 6, 1], [15, 4, 1])
	var s := hand.s
	var pile := hand.spot(16, 7)
	await hand.f.show(hand.spot(17, 9))
	await hand.f.wait(0.4)
	await _tap_sign(pile)
	hand.check("Logs" in s.bar.line and "4 hexes" in s.bar.line, "a tap says what they are: " + s.bar.line)
	await hand.picture("logs")
	await hand.choose(0)
	hand.check(s.bar.actions["use"].heading == "Roll", "the bar says what he does: " + s.bar.actions["use"].heading)
	await hand.aim(0, "use", pile)
	hand.check(s.map.shown(1).shown == s.mission.level.loads[pile].hits and s.plan.hits.size() == 1 and "accident" in s.big.ask.why, "it shows the hexes, and who is on them")
	hand.check("still go" in s.bar.line and hand.apart(), "who comes, and that he can still go: " + s.bar.line)
	await hand.picture("logs-tag")
	await hand.f.wait(0.4)
	await hand.f.tap(s.big.get_global_rect().get_center())
	await hand.f.wait(0.45)
	await hand.picture("logs-roll")
	await hand.done()
	hand.check(s.mission.soldiers.filter(func(one: Squad) -> bool: return one.name == "Officer")[0].is_out() and s.signs.uses.all(func(one: Dictionary) -> bool: return one.kind != "logs"), "he is out, and the sign is gone")
	hand.check(not s.mission.soldiers[0].exposed and s.mission.soldiers[-1].group.mark in ["", "?"], "and nobody knows it was him")
	await hand.picture("logs-rolled")
	var drawn := await hand.f.drawn_in(3.0)
	hand.check(drawn <= 2, "then it stands still: drawn %d times in 3 s" % drawn)
	await hand.go(0, 16, 3)
	await hand.end_turn()
	await hand.picture("logs-after")


func _hoist() -> void:
	await _scene("keldrow", {"Bread": [19, 7, 0], "Yard": [22, 11, 2]}, [15, 5, 1], [15, 3, 1])
	var s := hand.s
	var winch := hand.spot(16, 6)
	await hand.f.show(hand.spot(18, 7))
	await hand.f.wait(0.4)
	await _tap_sign(winch)
	hand.check("hoist" in s.bar.line, "a tap says what it is: " + s.bar.line)
	await hand.picture("hoist")
	await hand.aim(0, "use", winch)
	hand.check(s.bar.actions["use"].heading == "Drop" and s.plan.hits.size() == 1 and hand.apart(), "the bricks hang over him: " + s.bar.line)
	await hand.picture("hoist-tag")
	await hand.confirm()
	hand.check(s.sound.made.has("shells") and s.mission.soldiers.filter(func(one: Squad) -> bool: return one.name == "Bread")[0].is_out(), "and they fall")
	await hand.picture("hoist-dropped")


func _friend_under_it() -> void:
	await _scene("keldrow", {"Yard": [22, 11, 2]}, [15, 5, 1], [19, 7, 3])
	var s := hand.s
	await hand.f.show(hand.spot(18, 7))
	await hand.aim(0, "use", hand.spot(16, 6))
	hand.check("Harker" in s.bar.line and "Hold" in s.bar.line, "a friend is underneath, so it asks to hold: " + s.bar.line)
	await hand.picture("hoist-friend-large")
	await hand.f.wait(0.4)
	await hand.f.tap(s.big.get_global_rect().get_center())
	hand.check(s.mission.level.loads.size() == 1, "a tap is not enough")
