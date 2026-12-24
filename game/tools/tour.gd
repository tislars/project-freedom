extends SceneTree
## Plays a scripted battle through the real screen with real touches, and saves pictures to out/.

var main: Control
var out := "res://../out/"


func _initialize() -> void:
	DirAccess.remove_absolute("user://battle.json")
	Weather.set_calm(false)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_tour()


func shot(name: String) -> void:
	await wait(0.1)
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + "tour-" + name + ".png"))


func wait(t: float) -> void:
	await create_timer(t).timeout
	await process_frame


func mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e)


func drag(b: BattleScreen, cells: Array) -> void:
	var points: Array = cells.map(func(v: Vector2i) -> Vector2: return b.board.get_global_transform() * b.board.at(b.battle.map.at(v.x, v.y)))
	mouse(points[0], true)
	for i in range(1, points.size()):
		for s in range(1, 9):
			var m := InputEventMouseMotion.new()
			m.position = (points[i - 1] as Vector2).lerp(points[i], s / 8.0)
			m.global_position = m.position
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(m)
	mouse(points[-1], false)
	await process_frame


func tap(p: Vector2) -> void:
	mouse(p, true)
	mouse(p, false)
	await process_frame


func at(b: BattleScreen, c: int, r: int) -> Vector2:
	return b.board.get_global_transform() * b.board.at(b.battle.map.at(c, r))


func press(c: Control) -> void:
	await process_frame  # A new page has no places for its buttons yet.
	await tap(c.get_global_rect().get_center())


func ready_to_plan(b: BattleScreen) -> void:
	while b._state != "plan":
		await wait(0.1)


func execute(b: BattleScreen) -> void:
	mouse(b._go.get_global_rect().get_center(), true)
	await wait(0.6)
	mouse(b._go.get_global_rect().get_center(), false)


func touch(index: int, p: Vector2, down: bool) -> void:
	# A tablet sends the first finger as a mouse too, and that comes first.
	if index == 0:
		mouse(p, down)
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = p
	e.pressed = down
	root.push_input(e)


func slide(index: int, p: Vector2, moved: Vector2 = Vector2.ZERO) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = p
	e.relative = moved
	root.push_input(e)


## Looking closer with two fingers, and giving orders there.
func _zoom(b: BattleScreen) -> void:
	var unit := b.battle.unit(0)
	var orders := b.orders.duplicate()
	var p := at(b, unit.hex % 24, unit.hex / 24)
	touch(0, p, true)
	var m := InputEventMouseMotion.new()
	m.position = p + Vector2(70, 0)
	m.global_position = m.position
	root.push_input(m)
	check(b.orders != orders, "one finger draws an arrow")
	touch(1, p + Vector2(100, 0), true)
	check(b.orders == orders, "a second finger takes that arrow back")
	slide(1, p + Vector2(400, 0))
	touch(1, p + Vector2(400, 0), false)
	touch(0, p, false)
	await process_frame
	check(b.lens.zoom == Lens.MOST, "pinching zooms in, up to a limit")
	check(b.orders == orders, "pinching gives no order")
	var screen := b.get_global_rect()
	check(screen.encloses(Rect2(at(b, unit.hex % 24, unit.hex / 24), Vector2.ZERO)), "the unit under the fingers stays in view")
	await tap(at(b, unit.hex % 24, unit.hex / 24))
	await drag(b, [Vector2i(unit.hex % 24, unit.hex / 24), Vector2i(unit.hex % 24 + 1, unit.hex / 24)])
	check(b.orders.has(0) and b.orders[0].path == PackedInt32Array([unit.hex + 1]), "orders work while zoomed in")
	await wait(0.6)
	await shot("0-zoom")
	await _pan(b)
	b.lens.move(2.0, Vector2.ZERO, Vector2(5000, 5000))
	var land := Rect2(b.lens.field.position, screen.size * 2)
	check(land.position.x < 1 and land.position.y < 1, "the edge of the map stays out of view")
	var ground := at(b, 3, 3)
	for i in 2:  # Without a frame in between: here one can take longer than a double tap.
		mouse(ground, true)
		mouse(ground, false)
	check(b.lens.zoom == 1.0, "a double tap shows the whole map")
	b.orders = orders
	b._refresh()


## One finger from here to there, as a tablet sends it.
func swipe(from: Vector2, to: Vector2) -> void:
	touch(0, from, true)
	for s in range(1, 11):
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, s / 10.0)
		m.global_position = m.position
		root.push_input(m)
		slide(0, m.position, (to - from) / 10)
	touch(0, to, false)
	await process_frame


## A hex without a unit in the middle of the screen.
func bare(b: BattleScreen) -> Vector2:
	for h in b.battle.map.count:
		var p := b.board.get_global_transform() * b.board.at(h)
		if b.board.token_at(h) < 0 and Rect2(500, 300, 600, 350).has_point(p):
			return p
	return Vector2.ZERO


## Moving the map with one finger, without ever giving an order by accident.
func _pan(b: BattleScreen) -> void:
	var unit := b.battle.unit(0)
	var here := func() -> Vector2: return b.board.get_global_transform() * b.board.at(unit.hex)
	var look := func() -> void:
		b.lens.reset()
		b.lens.move(2.0, here.call(), Vector2(800, 450))
		b.lens.rest()
	b.orders = {}
	b.board.selected = -1
	b._refresh()
	look.call()
	var was := b.lens.field.position
	await swipe(bare(b), bare(b) + Vector2(-200, -80))
	var went := (b.lens.field.position - was).distance_to(Vector2(-200, -80))
	check(went <= Board.SLOP + 1 and b.orders.is_empty() and b.board.selected < 0, "one finger on the ground moves the map: %.0f px off" % went)
	await swipe(here.call(), here.call() + Vector2(150, 0))
	check(b.orders.is_empty(), "a drag from a unit that isn't selected gives no order")
	look.call()
	await tap(here.call())
	was = b.lens.field.position
	await swipe(here.call(), here.call() + Vector2(200, 0))
	check(b.orders.has(0) and b.lens.field.position == was, "a drag from the selected unit gives an order")
	b.orders = {}
	b.board.selected = -1
	b._refresh()
	var p := bare(b)
	touch(0, p, true)
	touch(1, p + Vector2(200, 0), true)
	touch(1, p + Vector2(200, 0), false)
	was = b.lens.field.position
	slide(0, p + Vector2(-50, 30))
	check(b.lens.field.position.distance_to(was + Vector2(-50, 30)) < 1, "after a pinch, the finger that stays moves the map")
	touch(0, p + Vector2(-50, 30), false)
	await process_frame
	check(b.orders.is_empty() and b.board.selected < 0, "a pinch ends without a tap")
	look.call()
	b._last_tap = -1000
	p = bare(b)
	for q: Vector2 in [p, p + Vector2(400, 0)]:
		mouse(q, true)
		mouse(q, false)
	check(b.lens.zoom > 1, "two quick taps far apart are no double tap")
	await wait(0.4)
	var sharp := await _sharpness()
	p = bare(b)
	touch(0, p, true)
	touch(0, p, false)
	b.lens.rest()
	var after := await _sharpness()
	check(after > sharp * 0.95, "the map stays sharp when the finger lifts: %.4f, then %.4f" % [sharp, after])


## How much neighbouring pixels differ in the middle of the next frame.
func _sharpness() -> float:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var sum := 0.0
	for y in range(300, 800, 3):
		for x in range(300, 1300, 3):
			sum += absf(image.get_pixel(x, y).get_luminance() - image.get_pixel(x + 1, y).get_luminance())
	return sum / (167 * 334)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)


## The lowest contrast between the edge of a unit and the ground around it, measured in the picture.
func contrast(b: BattleScreen) -> float:
	var image := root.get_texture().get_image()
	var to_screen := b.board.get_global_transform()
	var places: Array = b.board.tokens.values().filter(func(t: Dictionary) -> bool: return t.seen).map(func(t: Dictionary) -> Vector2: return b.board.at(t.hex))
	var ring := func(p: Vector2, radius: float) -> float:
		var sum := 0.0
		var n := 0
		for i in 48:
			var q := p + Vector2.from_angle(i * TAU / 48) * radius
			var s := Vector2i(to_screen * q)
			if places.all(func(o: Vector2) -> bool: return o == p or o.distance_to(q) > 42) and Rect2i(Vector2i.ZERO, image.get_size()).has_point(s):
				sum += image.get_pixelv(s).srgb_to_linear().get_luminance()
				n += 1
		return sum / n + 0.05
	var least := 99.0
	for p: Vector2 in places:
		var ground: float = (ring.call(p, 43) + ring.call(p, 46)) / 2
		var best := 0.0
		for radius: float in [24.0, 26.0, 28.0]:
			var edge: float = ring.call(p, radius)
			best = maxf(best, maxf(edge / ground, ground / edge))
		least = minf(least, best)
	return least


## A battle in every kind of weather, building a bridge, and studying the battle afterwards.
func _conditions() -> void:
	main.open("halden", 300)
	var draws := 0
	for i in 8:
		await RenderingServer.frame_post_draw
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	check(draws > 300 and draws < 3000, "painting a map stays light for a tablet: %d draw calls" % draws)
	for i in Conditions.all.size():
		main.open(["halden", "kestrel", "orrin"][i % 3], i * 100 + i)
		await ready_to_plan(main._screen)
		check((main._screen as BattleScreen)._weather.text.begins_with(Conditions.all[i].name), "the screen names the conditions: " + Conditions.all[i].id)
		await shot("8-" + Conditions.all[i].id)
		var least := contrast(main._screen)
		check(least >= 3.0, "every unit stands out from the ground: contrast %.1f" % least)
	main.open("orrin", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var crew := b.battle.units.filter(func(u: Unit) -> bool: return u.type.builds)[0] as Unit
	await tap(at(b, crew.hex % 24, crew.hex / 24))
	check(not b._order_buttons[Order.BRIDGE].visible, "no bridge button away from the river")
	await drag(b, [Vector2i(9, 7), Vector2i(10, 7)])
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	await tap(at(b, 10, 7))
	await press(b._order_buttons[Order.BRIDGE])
	await shot("9-bridge-aim")
	await tap(at(b, 11, 7))
	check(b.orders.has(crew.id) and b.orders[crew.id].type == Order.BRIDGE, "bridge: button, then river")
	await shot("9-bridge-plan")
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.battle.bridges.size() == 1 and b.board.bridges.size() == 1, "the bridge is there")
	b._on_menu()
	await shot("9-menu")
	b._on_menu()
	Weather.set_calm(true)
	await wait(0.2)
	check(not b._sky.visible and Weather.setting("calm", false), "calm effects are remembered")
	await shot("9-calm")
	b._on_menu()
	await wait(0.1)
	await press(b._volumes[1])
	check(Sound.volume == 0.25 and Weather.setting("volume", 0.0) == 0.25 and Weather.setting("calm", false), "the volume is remembered, next to the other settings")
	await press(b._volumes[0])
	check(AudioServer.is_bus_mute(0) and Sound.volume == 0.25, "mute keeps the volume")
	await shot("9-sound")
	b._on_menu()
	Weather.set_calm(false)
	# The end comes at once, from a loaded save.
	var save := BattleScreen.saved_game()
	main.open(save.map, int(save.seed), save)
	b = main._screen
	await ready_to_plan(b)
	check(b.battle.bridges.size() == 1 and b.plans.size() == 2, "the bridge and the enemy plans are in the save")
	while b._state != "over":
		if b._state == "plan":
			b.orders = AI.new().plan(b.battle.view(0), 0, b.battle.turn)
			b._execute()
			b.board.clock = 99
		await process_frame
	b._menu.hide()
	b._study()
	check(b._state == "study" and b._chapters.size() == b.battle.turn - 1, "every turn can be studied")
	var last: Dictionary = b._chapters[-1].frames[-1]
	check(b.battle.units.all(func(u: Unit) -> bool: return u.alive == last.has(u.id) and (not u.alive or last[u.id].hex == u.hex)), "studying shows the same battle")
	b._open_chapter(3)
	await wait(1.0)
	await shot("9-study")
	await press(b._close)
	check(b._state == "over", "studying can be closed")


func button(from: Node, text: String) -> Button:
	for b: Button in from.find_children("*", "Button", true, false):
		if b.text.begins_with(text) and not b.is_queued_for_deletion():
			return b
	return null


func saved_text() -> String:
	return FileAccess.get_file_as_string(BattleScreen.SAVE)


## The pages of the start screen, and the way in and out of a battle.
func _menu() -> void:
	check(button(main, "Continue") == null, "nothing to continue at first")
	await shot("0-start")
	await press(button(main, "How to play"))
	await shot("0-help")
	main.back()
	await press(button(main, "Settings"))
	await press(button(main, "50%"))
	check(Sound.volume == 0.5, "the volume can be set outside a battle")
	await shot("0-settings")
	main.back()
	check(main._page == "home", "back goes to the first page")
	await press(button(main, "Battles"))
	check(main.find_children("*", "SubViewport", true, false).is_empty(), "the menu paints no land itself")
	check(main._choices.size() == 1, "the practice battle has one kind of weather")
	await press(main._rows[4])
	await shot("8-two-places")
	await press(main._rows[5])
	await shot("8-reinforcements")
	await press(main._rows[1])
	await press(main._choices["night"])
	check(main._picture.texture == MapPicture.of("halden", "night"), "the picture shows the chosen conditions")
	check(Battle.create(Battle.load_data("halden"), main._seed("halden")).conditions.id == "night", "the start screen chooses the conditions")
	await shot("8-start")
	await press(main._choices["winter"])
	await shot("8-start-winter")
	var small := main.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.size.y < Look.TOUCH)
	check(small.is_empty(), "every button is high enough for a finger")
	await press(button(main, "Play"))
	check(main._screen is BattleScreen and main._screen.map_id == "halden", "Play starts the chosen battle")
	await ready_to_plan(main._screen)
	main._screen.closed.emit()
	await press(button(main, "Play"))
	check(main._screen is BattleScreen, "a battle in which nothing was done is given up without asking")
	await ready_to_plan(main._screen)
	main._screen.give(main._screen.battle.unit(0), Order.hold(0))
	main.back()
	await shot("8-back")
	check(main._screen is BattleScreen and main._screen._menu.visible, "back opens the menu of a battle")
	main._screen.closed.emit()
	await process_frame
	check(main._page == "battles" and main._battle == "halden", "leaving a battle goes back to its page")
	var save := saved_text()
	await press(main._rows[2])
	await press(button(main, "Play"))
	await shot("8-ask")
	check(not main._screen is BattleScreen, "a new battle asks before it gives up the saved one")
	await press(button(main._ask, "Cancel"))
	check(saved_text() == save and not save.is_empty() and main._page == "battles", "cancelling keeps the saved battle")
	await press(button(main, "Play"))
	main.back()
	await process_frame
	check(not is_instance_valid(main._ask) and main._page == "battles", "back cancels too")
	await press(button(main, "Play"))
	await press(button(main._ask, "Give it up"))
	await ready_to_plan(main._screen)
	main._screen.give(main._screen.battle.unit(0), Order.hold(0))
	check(main._screen.map_id == "kestrel" and BattleScreen.saved_game().map == "kestrel", "giving it up starts the new one")
	main.home()
	await process_frame
	await shot("0-continue")
	await press(button(main, "Continue"))
	check(main._screen is BattleScreen and main._screen.map_id == "kestrel", "Continue opens the saved battle")
	await ready_to_plan(main._screen)
	# Many more battles than there are now.
	var many: Array = []
	for i in 25:
		many.append(Battle.all()[i % 4])
	main._battles = many
	main.battles()
	await wait(0.1)
	Input.emulate_touch_from_mouse = true  # Otherwise a computer without a touch screen doesn't scroll this way.
	var chosen: String = main._battle
	var scroll := main.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var before := scroll.scroll_vertical
	var p: Vector2 = main._rows[1].get_global_rect().get_center() + Vector2(0, 300)
	await swipe(p, p + Vector2(0, -400))
	await wait(0.1)
	Input.emulate_touch_from_mouse = false
	check(scroll.scroll_vertical > before + 200, "a long list scrolls with a finger on a battle: %d to %d" % [before, scroll.scroll_vertical])
	check(main._battle == chosen, "scrolling chooses nothing")
	await shot("8-many")


func _tour() -> void:
	await wait(0.5)
	if "menu" in OS.get_cmdline_user_args():
		await _menu()
		quit()
		return
	if "conditions" in OS.get_cmdline_user_args():
		await _conditions()
		quit()
		return
	Weather.set_calm(true)  # Faster without a graphics card. The other part shows all effects.
	main.open("millbrook", 0)
	await ready_to_plan(main._screen)
	await tap(at(main._screen, 9, 7))
	check(main._screen.board.tokens[3].get("word", "") == "Pins", "a selected unit shows its match-ups")
	await shot("0-practice")
	var p: BattleScreen = main._screen
	await tap(at(p, 12, 7))
	check(p.board.selected == 0 and p._aim_of(p.battle.unit(0)) == 3, "a tap on an enemy in range aims at it")
	await shot("0-aim")
	await tap(at(p, 12, 7))
	check(p.board.selected == 3 and p._aim_of(p.battle.unit(0)) == -1, "a second tap lets go and selects it")
	await tap(at(p, 9, 7))
	await tap(at(p, 12, 7))
	p.give(p.battle.unit(0), Order.hold(3))
	await tap(at(p, 12, 7))
	check(p._aim_of(p.battle.unit(0)) == -1, "it lets go of a target it can no longer hit")
	await drag(p, [Vector2i(9, 9), Vector2i(8, 9), Vector2i(7, 9)])
	await press(p._order_buttons[Order.FALL_BACK])
	check(p.orders[1].type == Order.FALL_BACK, "the fall back button works")
	await shot("0-fall-back")
	await tap(at(p, 9, 7))
	main.open("halden", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	await _zoom(b)
	await drag(b, [Vector2i(7, 6), Vector2i(9, 6), Vector2i(12, 6)])
	check(b.orders.has(0) and b.orders[0].moves(), "drag gives a move order")
	await drag(b, [Vector2i(6, 7), Vector2i(9, 7)])
	await drag(b, [Vector2i(9, 6), Vector2i(11, 6)])
	await drag(b, [Vector2i(8, 11), Vector2i(10, 11), Vector2i(12, 9)])
	await drag(b, [Vector2i(9, 4), Vector2i(9, 5), Vector2i(11, 6)])
	await shot("0b")
	await press(b._order_buttons[Order.RUSH])
	check(b.orders[5].type == Order.RUSH, "the rush button works")
	check(not b._order_buttons[Order.AMBUSH].visible, "a moving unit has no ambush button")
	await tap(at(b, 9, 9))
	await press(b._order_buttons[Order.AMBUSH])
	check(b.orders[4].type == Order.AMBUSH, "the ambush button works")
	await tap(at(b, 9, 9) + Vector2(20, 34))
	check(b.orders[4].facing == 5, "a handle turns the unit")
	await shot("1-first-plan")
	await press(b._go)
	check(b._state == "plan" and b._said.text.begins_with("Keep Execute"), "a short tap on Execute explains itself")
	await shot("1-tap")
	await execute(b)
	check(b._state == "watch", "holding Execute starts the turn")
	await wait(2.4)
	b._sound.make("mg")
	await press(b._pause)
	check(not b.board.running and b._sound._players.mg.stream_paused, "pause also pauses the sound")
	await press(b._pause)
	b.lens.move(2.0, Vector2(800, 450), Vector2(800, 450))
	var was := b.lens.field.position
	await swipe(Vector2(900, 500), Vector2(700, 500))
	check(b._state == "watch" and b.lens.field.position != was, "one finger moves the map during the playback")
	b.lens.reset()
	await shot("2-watch")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.battle.turn == 2, "turn 2")
	check(FileAccess.file_exists("user://battle.json"), "saved")
	for t in 5:
		if b.battle.winner >= 0:
			break
		# From here an AI plays the player's side, through the same orders.
		b.orders = AI.new().plan(b.battle.view(0), 0, t)
		var foes := b.battle.known[0].values().filter(func(s: Sighting) -> bool: return s.seen)
		b._refresh()
		if t == 1:
			if not foes.is_empty():
				b.board.selected = foes[0].id
				b._refresh()
			await shot("3-plan-contact")
		if t == 2:
			for u in b.battle.units:
				if u.side == 0 and u.alive and b.order_of(u).moves():
					b.board.selected = u.id
			b._refresh()
			await shot("4-plan-later")
			for id: int in b.forecast.reasons:
				if b.board.tokens[id].side == 0:
					b.board.selected = id
			b._refresh()
			await shot("4-reason")
			var save := BattleScreen.saved_game()
			var copy := BattleScreen.new()
			main.add_child(copy)
			copy.hide()
			copy.start(save.map, int(save.seed), save)
			var same := true
			for u in b.battle.units:
				var v := copy.battle.unit(u.id)
				same = same and v.hex == u.hex and v.strength == u.strength and v.suppression == u.suppression
			check(same, "a loaded save is the same battle")
			while copy._state == "wait":
				await wait(0.05)
			check(str(copy.enemy_orders.keys()) == str(b.enemy_orders.keys()) and copy.enemy_orders.keys().all(func(id: int) -> bool: return copy.enemy_orders[id].to_dict() == b.enemy_orders[id].to_dict()), "the enemy keeps its plan after loading")
			copy.queue_free()
		await execute(b)
		if t < 3:
			while b._state == "watch" and (b.board.beat() < 4 or b.board.part() < 0.4):
				await process_frame
			await shot("5-watch-%d" % t)
		b.board.clock = 99
		await wait(0.2)
		while b._state != "plan" and b._state != "over":
			await wait(0.1)
	main.open("kestrel", 0)
	await ready_to_plan(main._screen)
	b = main._screen
	var foe := -1
	for id: int in b.board.tokens:
		if b.board.tokens[id].side == 1 and b.board.tokens[id].seen and b.board.tokens[id].kind == UnitType.TANK:
			foe = id
	var from: int = b.board.tokens[foe].hex
	var spot := Vector2i(from % b.battle.map.width, from / b.battle.map.width)
	await drag(b, [spot, spot + Vector2i(-5, 0)])
	check(b.assumed.has(foe) and not b.orders.has(foe), "dragging an enemy only tests an idea")
	for u in b.battle.units:
		if u.side == 0 and u.type.barrage > 0:
			await tap(b.board.get_global_transform() * b.board.at(u.hex))
			await press(b._order_buttons[Order.BARRAGE])
			await tap(b.board.get_global_transform() * b.board.at(b.battle.map.at(9, 8)))
			check(b.orders.has(u.id) and b.orders[u.id].type == Order.BARRAGE, "barrage: button, then target")
			await press(b._order_buttons[Order.SMOKE])
			await tap(b.board.get_global_transform() * b.board.at(b.battle.map.at(10, 7)))
			check(b.orders[u.id].type == Order.SMOKE, "smoke: button, then target")
	await shot("6-kestrel")
	b._execute()
	await wait(3.0)
	await shot("6-smoke-watch")
	b.board.clock = 99
	await ready_to_plan(b)
	await shot("6-smoke")
	main.open("halden", 0)
	await ready_to_plan(main._screen)
	var h: BattleScreen = main._screen
	h.battle.owners[0] = 0
	h.battle.held = 1
	h._plan()
	await ready_to_plan(h)
	check(h._turn.text.ends_with("Hold it one more turn"), "it says to hold on")
	await shot("6-hold-on")
	main.open("kestrel", 0)
	b = main._screen
	await ready_to_plan(b)
	# Play it to the end without orders, to see the last screen.
	b = main._screen
	while b._state != "over":
		if b._state == "plan":
			b._execute()
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	var panel := b._menu.get_global_rect()
	check(b.get_global_rect().encloses(panel), "the result fits on the screen")
	check(Array(b.battle.zone).all(func(z: int) -> bool: return not panel.grow(33).has_point(b.board.get_global_transform() * b.board.at(z))), "the objective is in view behind the result")
	await shot("7-end")
	await _two_places()
	await _reinforcements()
	quit()


## A long battle in which both sides get more units, played to the end by an AI through the same screen.
func _reinforcements() -> void:
	main.open("brannock", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var ours: Dictionary = b.battle.coming.filter(func(g: Dictionary) -> bool: return g.side == 0)[0]
	var theirs: Dictionary = b.battle.coming.filter(func(g: Dictionary) -> bool: return g.side == 1)[0]
	check(b._turn.text.contains("Enemy help comes on turn %d" % theirs.turn) and b._turn.text.contains("Your help comes on turn %d" % ours.turn), "the panel says when help comes: " + b._turn.text.replace("\n", ", "))
	check(b.board.entries.size() == 2, "both entries are marked on the map")
	await shot("10-help-comes")
	for g: Dictionary in [theirs, ours]:
		await wait(0.4)
		await tap(b.board.get_global_transform() * b.board.at(g.area[0]))
		check(b._what.text.begins_with("Your help comes in here" if g.side == 0 else "Enemy help comes in here"), "a tap on an entry explains it: " + b._what.text)
	await shot("10-entry")
	var plan := ""
	while b._state != "over":
		if b._state == "plan":
			if b.battle.turn == theirs.turn:
				check(b._report.contains("enemy help was due") and b.board.entries.size() == 1, "the enemy's arrival is announced: " + b._report)
				check(theirs.units.all(func(u: Unit) -> bool: return not b.board.tokens.has(u.id) or b.battle.known[0].has(u.id)), "but not shown out of sight")
				await shot("10-enemy-help")
			if b.battle.turn == ours.turn:
				check(b._report.contains("%d of your units came in" % ours.units.size()) and b.board.entries.is_empty(), "our arrival is announced: " + b._report)
				check(ours.units.all(func(u: Unit) -> bool: return b.board.tokens.has(u.id)), "and the new units are on the map")
				await shot("10-our-help")
				var save := BattleScreen.saved_game()
				var copy := BattleScreen.new()
				main.add_child(copy)
				copy.hide()
				copy.start(save.map, int(save.seed), save)
				var state := func(x: BattleScreen) -> Array: return x.battle.units.map(func(u: Unit) -> Array: return [u.id, u.name, u.hex, u.strength])
				check(state.call(copy) == state.call(b), "a loaded save has the same units")
				while copy._state == "wait":
					await wait(0.05)
				copy.queue_free()
			var ai := AI.new()
			b.orders = ai.plan(b.battle.view(0), 0, 7, plan)
			plan = ai.name
			b._execute()
			if b.battle.turn == ours.turn + 2:
				await wait(1.5)
				await shot("10-later")
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	await shot("10-end")
	b._menu.hide()
	b._study()
	b._open_chapter(ours.turn - 1)
	check(ours.units.all(func(u: Unit) -> bool: return b.board.frames[0].has(u.id)), "studying shows them from their first turn")
	await wait(1.0)
	await shot("10-study")


## A battle over two villages, played to the end by an AI through the same screen.
func _two_places() -> void:
	main.open("ostrel", 1)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	check(b._turn.text.ends_with("You still need Ostrel and Wickmoor"), "it says which places to take")
	check(b.board._names_free == PackedByteArray([1, 1]), "both villages have their name on the map")
	await shot("7-two-places")
	var plan := ""
	var split := false
	while b._state != "over":
		if b._state == "plan":
			if not split and b.battle.owners.count(0) == 1:
				split = true
				var mine := b.battle.owners.find(0)
				check(b.board.owners == b.battle.owners and b._turn.text.contains(b.battle.place_name(1 - mine)), "one of two: " + b._turn.text.replace("\n", ", "))
				check(b._report.contains(b.battle.place_name(mine) + " is yours"), "the report names the place")
				await shot("7-one-of-two")
			var ai := AI.new()
			b.orders = ai.plan(b.battle.view(0), 0, 7, plan)
			plan = ai.name
			b._execute()
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	check(split, "one village falls before the other")
	var panel := b._menu.get_global_rect()
	check(Array(b.battle.zone).all(func(z: int) -> bool: return not panel.grow(33).has_point(b.board.get_global_transform() * b.board.at(z))), "both places are in view behind the result")
	await shot("7-two-places-end")
	b._menu.hide()
	b._study()
	check(b.board.owners == PackedInt32Array([1, 1]), "studying starts with the first owners")
	var i := b._chapters.find_custom(func(c: Dictionary) -> bool: return c.owners.count(0) == 1)
	b._open_chapter(i)
	check(b.board.owners.count(0) == 1, "studying shows who held which place")
	await wait(1.0)
	await shot("7-two-places-study")
