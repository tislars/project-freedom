extends TestSuite
## The player hears only what the rules let them see or hear (ADR-006).


func test_only_what_the_player_knows_makes_a_sound() -> void:
	for seen: bool in [true, false]:
		var b := field()
		var mine := put(b, 0, "rifles", 1, 5)
		var mg := put(b, 1, "mg", 4, 5)
		var mortar := put(b, 1, "mortar", 7, 5)
		var frame := {mine.id: {"side": 0, "seen": true, "hex": mine.hex}, mg.id: {"side": 1, "seen": seen, "hex": mg.hex}, mortar.id: {"side": 1, "seen": seen, "hex": mortar.hex}}
		same(_heard({"t": "fire", "unit": mg.id}, b, frame), ["mg"] if seen else [], "machine gun, seen: %s" % seen)
		same(_heard({"t": "state", "unit": mg.id, "state": "Broken"}, b, frame), ["drum"] if seen else [], "breaks, seen: %s" % seen)
		same(_heard({"t": "destroyed", "unit": mg.id}, b, frame), ["drum"] if seen else [], "destroyed, seen: %s" % seen)
		same(_heard({"t": "barrage", "unit": mortar.id}, b, frame), ["launch", "shells"] if seen else ["shells"], "mortars, seen: %s" % seen)
		same(_heard({"t": "fire", "unit": mg.id}, b, {mine.id: frame[mine.id]}), [], "an enemy nobody knows of")
		same(_heard({"t": "fire", "unit": mine.id}, b, frame), ["rifles"], "our own fire")


func test_who_mans_a_gun_later_fired_what_it_had_then() -> void:
	var b := field()
	var mine := put(b, 0, "rifles", 1, 5)
	var frame := {mine.id: {"side": 0, "seen": true, "hex": mine.hex, "kind": UnitType.RIFLES}}
	b._become(mine, UnitType.MORTAR)
	same(_heard({"t": "fire", "unit": mine.id}, b, frame), ["rifles"], "rifles that have mortars by the end of the turn")


func test_engines_follow_the_hearing_rule() -> void:
	for weather: String in ["summer", "rain"]:
		for c in [7, 9, 13]:
			var b := field({}, {}, weather)
			put(b, 0, "rifles", 1, 5)
			var tank := put(b, 1, "tank", c + 1, 5)
			tank.hex = b.map.at(c, 5)
			tank.moved = true
			for r in 12:  # A wall of trees, so it can only be heard.
				b.map.blocks[b.map.at(3, r)] = 1
			b.look()
			var now := {0: {"side": 0, "seen": true, "hex": b.units[0].hex}}
			for id: int in b.known[0]:
				now[id] = {"side": 1, "seen": b.known[0][id].seen, "hex": b.known[0][id].hex}
			yes(not now.has(tank.id) or not now[tank.id].seen, "not in sight")
			var e := {"t": "move", "unit": tank.id, "from": tank.hex + 1, "to": tank.hex}
			same(_heard(e, b, now), ["tank"] if b.known[0].has(tank.id) else [], "%s, %d hexes away" % [weather, c - 1])
			now[tank.id] = {"side": 1, "seen": false, "hex": tank.hex + 1}
			same(_heard(e, b, now), [], "an old contact somewhere else")


func test_every_unit_and_sound_has_its_files() -> void:
	for t in UnitType.all:
		yes(t.barrage > 0 or Sound.MIX.has(Sound.WEAPON.get(t.id, "")), t.id + " has a weapon sound")
		yes(not t.engine or Sound.MIX.has(t.id), t.id + " has an engine sound")
	for key: String in Sound.MIX:
		for i: int in Sound.MIX[key][0]:
			yes(ResourceLoader.exists("res://view/sounds/%s_%d.ogg" % [Sound.FILES.get(key, key), i + 1]), "%s %d" % [key, i + 1])


func _heard(e: Dictionary, b: Battle, frame: Dictionary) -> Array:
	return Array(Sound.heard(e, b, frame, frame))


func test_new_orders_halfway_are_heard() -> void:
	var b := field()
	var foe := put(b, 1, "rifles", 9, 5)
	same(_heard({"t": "radio", "unit": foe.id, "side": 1, "hex": foe.hex}, b, {}), ["radio"], "also of an enemy nobody knows of")
