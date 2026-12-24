extends TestSuite
## Section 5 of the design: the enemy's word for its plan, and the player's codebook (ADR-042).

const PATH := "user://test_codebook.json"


func test_scouts_that_stand_still_listen() -> void:
	var b := field()
	var scouts := put(b, 0, "scouts", 2, 5)
	put(b, 0, "rifles", 2, 8)
	yes(not Codewords.listens(b, 0), "nobody stood still before the first turn")
	b.resolve({})
	yes(Codewords.listens(b, 0), "after a quiet turn")
	yes(not Codewords.listens(b, 1), "the enemy has nobody")
	b.resolve({scouts.id: Order.along(way(b, [Vector2i(3, 5)]))})
	yes(not Codewords.listens(b, 0), "they moved one hex, early in the turn")
	b.resolve({})
	yes(Codewords.listens(b, 0), "and stood still again")
	scouts.broken = true
	yes(not Codewords.listens(b, 0), "broken")
	scouts.broken = false
	scouts.alive = false
	yes(not Codewords.listens(b, 0), "gone")


func test_any_unit_on_a_hill_listens() -> void:
	var b := field({Vector2i(3, 5): "h"})
	var rifles := put(b, 0, "rifles", 2, 5)
	b.resolve({rifles.id: Order.along(way(b, [Vector2i(3, 5)]))})
	yes(rifles.hex == b.map.at(3, 5) and not Codewords.listens(b, 0), "on its way up")
	b.resolve({})
	yes(Codewords.listens(b, 0), "after a turn on the hill")


func test_a_new_arrival_has_not_listened() -> void:
	var b := field()
	put(b, 0, "rifles", 2, 8)
	put(b, 1, "rifles", 15, 11)
	var late := Battle._make(9, 0, UnitType.index("scouts"))
	b.coming.append({"side": 0, "turn": 2, "from": "the west", "area": PackedInt32Array([b.map.at(0, 5)]), "units": [late] as Array[Unit]})
	b.resolve({})
	yes(b.unit(9) != null and not Codewords.listens(b, 0), "it came in at the end of the turn")
	b.resolve({})
	yes(Codewords.listens(b, 0), "a turn later")


func test_every_commander_has_own_words() -> void:
	var all := []
	for leader in _leaders():
		all.append_array(leader.words.values())
	for w: String in all:
		same(all.count(w), 1, w)
	var varrick: Dictionary = _leaders()[0]
	same(Codewords.word(varrick, "Storm 3rd Rifles", 2, 8, 0), "ANVIL", "says the plan, not the unit")
	same(Codewords.word(varrick, "Storm 1st Scouts", 7, 8, 55), "ANVIL", "always the same")
	same(Codewords.word(varrick, "", 2, 8, 0), "", "no plan, no word")


## When this fails, the AI has a new kind of plan: give every commander in data/commanders.json a word for it.
func test_every_plan_of_the_ai_has_a_word() -> void:
	var names := {}
	var quoted := RegEx.create_from_string("\\[\"([A-Z][^\"%]*)")
	for m in quoted.search_all(FileAccess.get_file_as_string("res://sim/ai.gd")):
		names[m.get_string(1)] = true
	yes(names.has("Hold") and names.has("Advance") and names.has("All out on "), "finds the plans in the code: %s" % [names.keys()])
	for id: String in Battle.all():
		var b := Battle.create(Battle.load_data(id), 2)
		for t in 2:
			var orders := {}
			for side in 2:
				var ai := AI.new()
				orders.merge(ai.plan(b.view(side), side, 2, "", b.commander))
				for d: Array in ai._drafts():
					names[d[0]] = true
			b.resolve(orders)
	for leader in _leaders():
		for plan: String in names:
			yes(Codewords.kind(leader, plan) != "", "%s has no word for the plan '%s'" % [leader.name, plan])


func test_threll_lies_on_one_turn() -> void:
	var threll: Dictionary = _leaders()[2]
	var turns := {}
	for s in 60:
		var lies := range(1, 9).filter(func(t: int) -> bool: return Codewords.word(threll, "Hold", t, 8, s) != "MARBLE")
		same(lies.size(), 1, "one lie with seed %d" % s)
		same(lies[0], Codewords.lie(threll, 8, s), "on that turn")
		yes(lies[0] > 1, "never on the first turn, when nobody can hear it")
		var said := Codewords.word(threll, "Hold", lies[0], 8, s)
		yes(said in threll.words.values(), "a word of his own")
		same(said, Codewords.word(threll, "Hold", lies[0], 8, s), "the same after loading")
		turns[lies[0]] = true
	same(turns.size(), 7, "it can be on any turn")
	for i in 2:
		same(Codewords.lie(_leaders()[i], 8, 3), -1, "the others don't lie")


func test_codebook_keeps_what_you_wrote() -> void:
	_clean()
	var book := Codebook.new(PATH)
	book.hear("Maj. Oslin", "HERON")
	book.pencil("Maj. Oslin", "HERON", "Flank")
	book.hear("Maj. Oslin", "HERON")
	book.hear("Maj. Oslin", "CANDLE")
	book.hear("Col. Varrick", "ANVIL")
	book = Codebook.new(PATH)
	same(book.of("Maj. Oslin"), {"HERON": "Flank", "CANDLE": ""}, "after a restart")
	same(book.of("Maj. Oslin").keys(), ["HERON", "CANDLE"], "in the order you heard them")
	same(book.of("Capt. Threll"), {}, "nothing about the others")
	_clean()


func test_a_broken_codebook_is_kept_aside() -> void:
	for text: String in ["", "{\"Maj. Os", "[1, 2]", "{\"Maj. Oslin\": 3, \"Col. Varrick\": {\"ANVIL\": \"Storm\", \"OTTER\": 5}}"]:
		_clean()
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var book := Codebook.new(PATH)
		if text.length() > 20:
			same(book.of("Col. Varrick"), {"ANVIL": "Storm"}, "what can be read stays")
		book.hear("Maj. Oslin", "HERON")
		same(Codebook.new(PATH).of("Maj. Oslin"), {"HERON": ""}, "it works on after: " + text)
		var aside := _asides()
		same(aside.size(), 1, "the old file is kept")
		same(FileAccess.get_file_as_string("user://" + aside[0]), text, "as it was")
	_clean()


static func _leaders() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))


static func _asides() -> Array:
	return Array(DirAccess.get_files_at("user://")).filter(func(f: String) -> bool: return f.begins_with("test_codebook.json.broken"))


static func _clean() -> void:
	DirAccess.remove_absolute(PATH)
	for f: String in _asides():
		DirAccess.remove_absolute("user://" + f)
