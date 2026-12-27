extends SceneTree
## Plays the written ways (tests/routes/) on the real screen, taps about after each step without doing anything, and tells how long the taps took and what they showed.
##   godot --headless --path game -s res://tools/taps.gd -- halden brannock      how long: every way whose name begins so
##   ... -- each halden_quiet                                                    a line for each tap. The least of a few runs leaves out what else the machine did
##   ... --fixed-fps 60 ... -- answers halden_quiet           a line for each step, with the sum of all that the screen and the rules said
## Two versions of the game that say the same print the same lines after "answers" (#227). The rules and the screen must not change what they say when they get faster.

const PLACES := 4  ## So many places to go are tapped for each soldier.
const EVERY := 3  ## It taps about after one in so many steps.
const SOME := 27  ## After every step the rules are asked about one in so many places where someone can go, each step others.

var answers: bool = false
var home := Control.new()
var s: MissionScreen
var said: Array = []  ## Everything that was shown or answered since the last step.
var took: Array[Dictionary] = []  ## {"ms", "what", "where"}
var step: String = ""
var steps: int = 0

signal done


func _initialize() -> void:
	root.add_child(home)
	home.set_anchors_preset(Control.PRESET_FULL_RECT)
	_run()


func _run() -> void:
	await process_frame
	var names := OS.get_cmdline_user_args()
	var each := false
	if not names.is_empty() and names[0] in ["answers", "each"]:
		answers = names[0] == "answers"
		each = not answers
		names.remove_at(0)
	for file in DirAccess.get_files_at("res://tests/routes"):
		if file.ends_with(".txt") and Array(names).any(func(name: String) -> bool: return file.begins_with(name)):
			await _play(file)
	if each:
		for one in took:
			print("%.2f %s at %s" % [one.ms, one.what, one.where])
	elif not answers:
		_tell()
	quit()


func _play(file: String) -> void:
	var text := FileAccess.get_file_as_string("res://tests/routes/" + file)
	var it := Route.new()
	it.m = Route.begin(text)
	it._note([])
	s = MissionScreen.new()
	s.open(it.m)
	home.add_child(s)
	await process_frame
	s._close_sheet()
	var before := 0
	var number := 0
	for line in text.split("\n"):
		number += 1
		it._read((" " + line.strip_edges()).replace("\t", " ").get_slice(" # ", 0).strip_edges())
		var now := hash(it.m.to_dict())
		if now == before or it.m.over != "":
			continue
		before = now
		steps += 1
		if not answers and steps % EVERY != 1:
			continue
		step = "%s:%d" % [file.trim_suffix(".txt"), number]
		for one in it.m.soldiers:  # Who came during this.
			if not s.shown.has(one.id):
				s._remember(one)
				if one.side == Squad.OURS:
					s._welcome(one)
		s.selected = s.NONE
		s._forget()
		s._sync()
		s._refresh()
		if steps % EVERY == 1:
			await _tap_about()
		await process_frame
		if answers:
			_ask_all()
			print("%s %d %x" % [step, said.size(), hash(said)])
			said.clear()
		if it.m.to_dict().hash() != it.m.to_dict().hash() or hash(it.m.to_dict()) != before:
			print("FAIL %s: a tap changed the mission" % step)
	s.queue_free()
	await process_frame


## The first tap everywhere, never the second.
func _tap_about() -> void:
	var m := s.mission
	for foe in s._foes():
		await _time("study", s._tap_enemy.bind(foe.id))
	for who in m.soldiers:
		if who.side != Squad.OURS or who.is_out() or who.acted and who.moved:
			continue
		await _time("choose", s.select.bind(who.id))
		var hexes := m.reach(who.id).hexes
		for place in PLACES if not hexes.is_empty() else 1:
			var hex: int = hexes[(place + 1) * hexes.size() / PLACES - 1] if not hexes.is_empty() else who.hex
			s.select(who.id)
			if hex != who.hex:
				await _time("place", _tap_place.bind(hex))
			if place % 2 == 1 and not hexes.is_empty():  # Half of the places with an action after it, and once from where he stands.
				await _actions(who, hex)
		s.select(who.id)
		await _actions(who, -1)
	s.selected = s.NONE
	await _time("end turn", s._on_end_turn)
	s._forget()


func _actions(who: Squad, from: int) -> void:
	var m := s.mission
	for one in m.actions(who.id, from):
		await _time("action " + one.action, s._on_action.bind(one.action))
		if s.action != one.action:  # A second time shoot, or it can't be done.
			continue
		if one.action in Plans.ON_GROUND:
			var places := s._places
			if not places.is_empty():
				var place := places[places.size() / 2]
				s.target = s.NONE
				@warning_ignore("integer_division")
				await _time("aim " + one.action, s._tap_ground.bind(place / 6 if one.action == "lane" else place))
		else:
			for tag in m.targets(who.id, from, one.action):
				if tag.id != s.target:
					await _time("at " + one.action, s._tap_enemy.bind(tag.id))
		s.ghost = from if from >= 0 else s.NONE
		s.target = s.NONE


func _tap_place(hex: int) -> void:
	s._who_at(LevelProjection.to_picture(Vector2(s.mission.level.centre(hex))), hex)
	s._tap_ground(hex)


## As the screen measures its slowest tap: until everything that the tap made has drawn itself again.
func _time(what: String, tap: Callable) -> void:
	s._shown_at = INF  # So no tap is ever the second.
	var began := Time.get_ticks_usec()
	tap.call()
	if answers:
		said.append(_shown())
		return
	_stop.call_deferred(began, what)
	await done


func _stop(began: int, what: String) -> void:
	took.append({"ms": (Time.get_ticks_usec() - began) / 1000.0, "what": what, "where": step})
	done.emit.call_deferred()


## All that the player reads or sees of the rules now.
func _shown() -> Array:
	var plain := func(list: Array) -> Array: return list.map(func(d: Dictionary) -> Dictionary:
		var copy := d.duplicate()
		for own: String in ["view", "rect", "spot"]:  # Where it is drawn depends on where the view glides.
			copy.erase(own)
		return copy)
	return [s.selected, s.action, s.ghost, s.target, s.studied, s.plan, s._places, s._close, s.bar.line, s.bar.soldiers.values().map(func(card: BarCard) -> Array: return _card(card)), s.bar._slots.map(func(card: BarCard) -> Array: return _card(card)), _card(s.bar.end), s.ahead.visible,
			s.big.visible, s.big.ask, plain.call(s.signs.people), plain.call(s.signs.tags), s.signs.steps, s.signs.seen, plain.call(s.signs.buttons), s.signs.wedges, s.signs.orders, s.signs.flags, plain.call(s.signs.notes), plain.call(s.ink.rings), s.ink.path, s.ink.sneaks, s.ink.noises, s.ink.routes, s.ink.noses, s.ink.prints, s.ink.clear,
			s.effects.aim, s.effects.aim_too, range(4).map(func(i: int) -> Dictionary: return s.map.shown(i)), s.lamp.words, s.lamp.facts, s.view._roofs.values().map(func(roof: Dictionary) -> Array: return [roof.open, roof.pale]), hash(s.map._bytes)]


func _card(card: BarCard) -> Array:
	return ["heading", "below", "symbol", "pale", "warn", "sure", "chosen", "strength", "hidden_now"].map(func(key: String) -> Variant: return card.get(key))


## The same questions to the rules themselves, for more places than the screen was asked for.
func _ask_all() -> void:
	var m := s.mission
	for foe in m.soldiers:
		said.append([m.red(foe.id), m.nose(foe.id), m.nose_next(foe.id), m.orders(foe.id)])
	said.append([m.ghosts(), m.told(), m.lamp(), m.rooms(), m.too_near(), m.ahead()])
	for who in m.soldiers:
		if who.side != Squad.OURS or who.is_out() or who.acted and who.moved:
			continue
		for foe in m.soldiers:
			said.append(m.red(foe.id, -1, who.id))  # In their coat it is another red.
		var reach := m.reach(who.id)
		said.append([reach.steps, m.risks(who.id), m.way_home(who.id)])
		for action in Plans.CLOSE:
			said.append(m.within_reach(who.id, action))
		for i in range(steps % SOME, reach.hexes.size(), SOME):
			var hex := reach.hexes[i]
			var plan := m.preview(who.id, "move", hex)
			said.append([plan, m.risks(who.id, plan), m.way_home(who.id, plan), m.actions(who.id, hex)])
			for action in Plans.BUILT:
				if action not in Plans.ON_GROUND:
					said.append(m.targets(who.id, hex, action))
				elif who.can(action):
					said.append([m.places(who.id, action, hex), m.touching(who.id, action, hex) if action in ["distract", "grenades"] else null])


func _tell() -> void:
	took.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ms > b.ms)
	var ms := took.map(func(one: Dictionary) -> float: return one.ms)
	print("%d taps: middle %.1f ms, 9 of 10 under %.1f, 99 of 100 under %.1f, slowest %.1f; over 33 ms: %d, over 16 ms: %d" % [ms.size(), ms[ms.size() / 2], ms[ms.size() / 10], ms[ms.size() / 100], ms[0], ms.filter(func(t: float) -> bool: return t > 33.0).size(), ms.filter(func(t: float) -> bool: return t > 16.0).size()])
	for one in took.slice(0, 10):
		print("  %5.1f ms  %s at %s" % [one.ms, one.what, one.where])
	var kinds := {}
	for one in took:
		if not kinds.has(one.what):
			kinds[one.what] = [0, 0.0, one]
		kinds[one.what][0] += 1
		kinds[one.what][1] += one.ms
	for what: String in kinds:
		var k: Array = kinds[what]
		print("  %-18s %5d, %5.1f on average, slowest %5.1f at %s" % [what, k[0], k[1] / k[0], k[2].ms, k[2].where])
