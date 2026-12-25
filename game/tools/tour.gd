extends SceneTree
## Plays a scripted battle through the real screen with real touches, and saves pictures to out/.

const LARGE := "veldon"
const FRONT_SEED := 1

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
	var p := at(b, unit.hex % b.battle.map.width, unit.hex / b.battle.map.width)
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
	check(screen.encloses(Rect2(at(b, unit.hex % b.battle.map.width, unit.hex / b.battle.map.width), Vector2.ZERO)), "the unit under the fingers stays in view")
	await tap(at(b, unit.hex % b.battle.map.width, unit.hex / b.battle.map.width))
	await drag(b, [Vector2i(unit.hex % b.battle.map.width, unit.hex / b.battle.map.width), Vector2i(unit.hex % b.battle.map.width + 1, unit.hex / b.battle.map.width)])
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
	# A portrait is neither edge nor ground.
	var faces: Array = b.board.tokens.values().filter(func(t: Dictionary) -> bool: return t.has("aide")).map(func(t: Dictionary) -> Vector2: return b.board.at(t.hex) + Board.FACE)
	var ring := func(p: Vector2, radius: float) -> float:
		var sum := 0.0
		var n := 0
		for i in 48:
			var q := p + Vector2.from_angle(i * TAU / 48) * radius
			var s := Vector2i(to_screen * q)
			if places.all(func(o: Vector2) -> bool: return o == p or o.distance_to(q) > 42) and faces.all(func(f: Vector2) -> bool: return f.distance_to(q) > Board.FACE_SIZE + 1) and Rect2i(Vector2i.ZERO, image.get_size()).has_point(s):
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
	await tap(at(b, crew.hex % b.battle.map.width, crew.hex / b.battle.map.width))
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
	for id: String in ["sorrel", "tessel"]:
		await press(main._rows[main._battles.find(id)])
		check(main._rows[main._battles.find(id)].text.contains("Break through" if id == "sorrel" else "Delay"), "the list names the objective: " + id)
		await shot("11-%s-menu" % id)
	await press(main._rows[main._battles.find("veldon")])
	check(main._rows[main._battles.find("veldon")].text.contains("large map") and not main._rows[4].text.contains("large map"), "the list says which battle is large")
	await shot("8-large")
	check(not main._shown.has("corvane"), "a supply battle is not among the others")
	await press(button(main, "Supply battle"))
	check(main._shown == ["corvane"] and main._battle == "corvane", "the mode filters the list")
	await shot("13-supplies-menu")
	await press(button(main, "Battle"))
	check(main._shown.size() == main._battles.size() - 1 and main._battle == main._battles[0], "and back")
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


## Where the hexes are free of the panels, with the bar at the bottom.
func free_of_panels(b: BattleScreen, h: int) -> bool:
	var p := b.board.get_global_transform() * b.board.at(h)
	if not Rect2(b.get_global_rect().position, b.size - Vector2(0, Lens.BAR)).has_point(p):
		return false
	return b.find_children("*", "PanelContainer", false, false).all(func(c: Control) -> bool: return not c.visible or not c.get_global_rect().has_point(p)) and not b._whole.get_parent().get_global_rect().has_point(p)


func move_finger(p: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(m)


## Every step of a path goes to a neighbour.
func unbroken(b: BattleScreen, from: int, path: PackedInt32Array) -> bool:
	for h in path:
		if b.battle.map.gap(from, h) != 1:
			return false
		from = h
	return not path.is_empty()


## A map that is larger than the screen, from a file that is not in the game.
func _large() -> void:
	# As sharp as the tablet, to see how large the pictures get.
	root.size = Vector2i(3200, 2136)
	main.open(LARGE, 0)
	for i in 3:
		await RenderingServer.frame_post_draw
	var sizes: Array = main._screen._ground.find_children("*", "SubViewport", true, false).map(func(v: SubViewport) -> Vector2i: return v.size)
	check(sizes.size() == 3 and sizes.all(func(v: Vector2i) -> bool: return maxi(v.x, v.y) <= Ground.MOST_PIXELS), "no picture is larger than 4096: %s" % [sizes])
	root.size = Vector2i(1600, 1068)
	await process_frame
	main.open(LARGE, 0)
	var draws := 0
	for i in 8:
		await RenderingServer.frame_post_draw
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	check(draws < 3000, "painting a large map stays light for a tablet: %d draw calls" % draws)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var map := b.battle.map
	var mine := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0)
	check(mine.all(func(u: Unit) -> bool: return free_of_panels(b, u.hex)) and b.lens.zoom * Ground.W >= Look.TOUCH, "a large battle opens on your troops, with hexes for a finger")
	await shot("10-large-open")
	draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	check(draws < 1200, "planning on a large map: %d draw calls" % draws)
	var land := b._ground._picture.get_texture().get_image()
	var bare := 0
	var hidden := 0
	for h in map.count:
		var p := (b.board.at(h) - b._ground._area.position) / b._ground._area.size * Vector2(land.get_size())
		var c := land.get_pixelv(Vector2i(p))
		bare += 1 if c.r + c.g + c.b < 0.05 else 0
		b.lens._put(1.0, b.board.at(h), Vector2(800, 465))
		hidden += 0 if free_of_panels(b, h) else 1
	check(bare == 0 and hidden == 0, "every hex is painted and can be moved clear of the panels: %d bare, %d hidden" % [bare, hidden])
	b.lens.show_place(Vector2.ZERO, 1.0)
	await wait(0.1)
	await shot("10-large-corner")
	b.lens.show_place(b.lens.field.size, 1.0)
	await wait(0.1)
	await shot("10-large-corner-2")
	await press(b._whole)
	check(b.lens.zoom == b.lens.whole and range(map.count).all(func(h: int) -> bool: return Rect2(0, 0, 1600, 1068 - Lens.BAR).has_point(b.board.get_global_transform() * b.board.at(h))), "Whole map shows all of a large map")
	await wait(0.1)
	await shot("10-large-whole")
	check(b._whole.visible and b._whole.text == "Your troops", "a button leads back to your troops")
	var here := func(u: Unit) -> Vector2: return b.board.get_global_transform() * b.board.at(u.hex)
	var tank := mine.filter(func(u: Unit) -> bool: return u.type.id == "tank")[0] as Unit
	await swipe(here.call(tank), here.call(tank) + Vector2(200, 0))
	check(b.orders.is_empty(), "on the whole of a large map a drag from an unselected unit gives no order")
	var place := map.at(28, 5)
	b._last_tap = -1000
	for i in 2:
		mouse(b.board.get_global_transform() * b.board.at(place), true)
		mouse(b.board.get_global_transform() * b.board.at(place), false)
	check(b.lens.zoom == 1.0 and free_of_panels(b, place), "a double tap on the whole of a large map goes to that place")
	await _pull(b, tank)
	await _follow(b)
	await _large_end(b)


## An arrow drawn to the edge of the screen pulls the map along.
func _pull(b: BattleScreen, tank: Unit) -> void:
	var field := b.lens.field
	var here := func() -> Vector2: return b.board.get_global_transform() * b.board.at(tank.hex)
	b._show_troops()
	await tap(here.call())
	# The unit itself close to the left edge.
	b.lens._put(1.0, b.board.at(tank.hex), Vector2(50, 465))
	var was := field.position
	mouse(here.call(), true)
	move_finger(here.call() + Vector2(60, 0))
	move_finger(here.call() + Vector2(0, 5))
	await wait(0.3)
	check(field.position == was, "a unit close to the edge pulls nothing along by itself")
	move_finger(here.call() + Vector2(-42, 0))
	await wait(0.3)
	check(field.position.x > was.x + 20, "it does once the finger goes closer to the edge")
	mouse(Vector2(8, 465), false)
	await process_frame
	b.orders = {}
	b._refresh()
	# Along the road to the other end of the map, with a finger that stays still.
	b.lens.show_place(Vector2(0, b.board.at(tank.hex).y), 1.0)
	var start: Vector2 = here.call()
	mouse(start, true)
	for s in range(1, 11):
		move_finger(start.lerp(Vector2(1580, start.y), s / 10.0))
	var shot_taken := false
	var broken := false
	var time := Time.get_ticks_msec()
	while Time.get_ticks_msec() - time < 60000:
		was = field.position
		for i in 3:
			await process_frame
		broken = broken or not unbroken(b, tank.hex, b.orders[tank.id].path)
		if not shot_taken and field.position.x < -300:
			shot_taken = true
			await shot("11-pull")
		if field.position == was:
			break
	var path: PackedInt32Array = b.orders[tank.id].path
	var tip := b.board.get_global_transform() * b.board.at(path[-1])
	check(not broken and tip.distance_to(Vector2(1580, start.y)) < Ground.W, "the arrow follows a still finger while the map moves")
	check(absf(field.position.x + field.size.x - 1600) < 1.5, "the map stops at its edge")
	mouse(Vector2(1580, start.y), false)
	await process_frame
	path = b.orders[tank.id].path
	var length := b.board.at(tank.hex).distance_to(b.board.at(path[-1]))
	check(length > 1600, "an order longer than the screen: %d hexes, %d pixels" % [path.size(), length])
	# Down, over the bar: the arrow ends above it.
	b.orders = {}
	b._refresh()
	b._show_troops()
	mouse(here.call(), true)
	move_finger(here.call() + Vector2(0, 100))
	move_finger(Vector2(here.call().x, 1000))
	await wait(0.5)
	tip = b.board.get_global_transform() * b.board.at(b.orders[tank.id].path[-1])
	check(b.lens.field.position.y < 0 and tip.y < 1068 - Lens.BAR + 40, "an arrow over the bar pulls the map up and ends in view")
	mouse(Vector2(here.call().x, 1000), false)
	was = field.position
	await wait(0.3)
	check(field.position == was, "nothing moves after the finger lifts")
	b.lens.show_place(b.board.at(path[path.size() / 2]), 1.0)


## The view during the playback of a turn.
func _follow(b: BattleScreen) -> void:
	b.orders = AI.new().plan(b.battle.view(0), 0, 0)
	b._refresh()
	var before := b.lens.view().get_center()
	for turn in 2:
		b._execute()
		await wait(1.5)
		var part := b.board.get_global_transform() * b.board.action()
		check(b.get_global_rect().grow(100).encloses(part) and b.lens.guided, "the playback shows all of the action, zoom %.2f" % b.lens.zoom)
		if turn == 0:
			await shot("12-large-watch")
			var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			check(draws < 1200, "playback on a large map: %d draw calls" % draws)
			b.board.clock = 99
			await ready_to_plan(b)
			await wait(1.0)
			check(b.lens.view().get_center().distance_to(before) < 2 and b.lens.zoom == 1.0, "after the playback you are back where you were")
			b.orders = AI.new().plan(b.battle.view(0), 0, 1)
	b.lens.move(1.5, Vector2(800, 450), Vector2(800, 450))
	var was := b.lens.view().get_center()
	b.board.clock = 99
	await ready_to_plan(b)
	await wait(1.0)
	check(b.lens.view().get_center().distance_to(was) < 2 and b.lens.zoom == 1.5, "who moves the map during the playback keeps that view")


func _large_end(b: BattleScreen) -> void:
	while b._state != "over":
		if b._state == "plan":
			b.orders = AI.new().plan(b.battle.view(0), 0, b.battle.turn)
			b._execute()
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	var panel := b._menu.get_global_rect()
	check(b.lens.zoom == b.lens.whole and Array(b.battle.zone).all(func(z: int) -> bool: return not panel.has_point(b.board.get_global_transform() * b.board.at(z))), "a large battle ends on the whole map, with the objective in view")
	await shot("12-large-end")


func _tour() -> void:
	await wait(0.5)
	if "large" in OS.get_cmdline_user_args():
		Weather.set_calm(true)
		await _large()
		quit()
		return
	if "papers" in OS.get_cmdline_user_args():
		Weather.set_calm(true)
		await _satchel()
		quit()
		return
	if "veterans" in OS.get_cmdline_user_args():
		Weather.set_calm(true)
		await _veterans()
		await _full_bar()
		await _scouts_and_tanks()
		await _hidden_veterans()
		await _only_an_engine()
		await _nobody_there()
		quit()
		return
	if "telegram" in OS.get_cmdline_user_args():
		await _telegram()
		await _radio_post()
		quit()
		return
	if "specialists" in OS.get_cmdline_user_args():
		Weather.set_calm(true)
		await _specialists()
		await _whose_unit()
		quit()
		return
	if "front" in OS.get_cmdline_user_args():
		Weather.set_calm(true)
		await _front()
		quit()
		return
	if "menu" in OS.get_cmdline_user_args():
		await _menu()
		await _exits("sorrel", 1)
		await _exits("tessel", 2)
		await _long_fuse()
		await _codewords()
		quit()
		return
	if "conditions" in OS.get_cmdline_user_args():
		await _conditions()
		await _supplies()
		quit()
		return
	if "force" in OS.get_cmdline_user_args():
		Weather.set_calm(true)
		await _force()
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
	await _blind_side()
	await _fire_lane()
	await _signals()
	await _combined_arms()
	await _stopwatch()
	await _guns()
	await _planes()
	await _survivors()
	await _two_places()
	await _reinforcements()
	await _cut_off()
	quit()


## Storming an enemy from behind, what it sees, and how far a lost one can be.
func _blind_side() -> void:
	main.open("millbrook", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	check(b._turn.text.contains("you know of 1 of at most 1"), "the panel counts the enemies: " + b._turn.text.replace("\n", ", "))
	var foe := b.battle.unit(3)
	var mine := b.battle.unit(1)
	mine.hex = b.battle.map.at(15, 7)
	mine.facing = 3
	b.battle.known[1].clear()
	b.battle.look()
	for id: int in [0, 2]:  # Or they would pin it first.
		b.orders[id] = Order.hold(3)
	b._refresh()
	check(not b.battle.known[1].has(mine.id), "nobody noticed the unit behind the enemy")
	await tap(at(b, 12, 7))
	check(b.board.selected == foe.id and b.board.pale.size() > 20 and not mine.hex in b.board.pale and b.battle.map.at(9, 7) in b.board.pale, "a tap on an enemy shows what it sees: %d hexes" % b.board.pale.size())
	await shot("14-its-view")
	await tap(at(b, 15, 7))
	await drag(b, [Vector2i(15, 7), Vector2i(14, 7), Vector2i(13, 7), Vector2i(12, 7)])
	check(b.orders[mine.id].type == Order.ASSAULT and not b.board.eyes.is_empty() and b.board.eyes.size() < 3, "eyes on the steps close to it: %d" % b.board.eyes.size())
	check(b.forecast.outcomes.get(foe.id, "").begins_with("Surprised"), "the forecast: %s" % b.forecast.reasons.get(foe.id))
	await shot("14-creep")
	b.board.selected = -1
	b._refresh()
	await shot("14-creep-forecast")
	b._execute()
	var storm: Array = b._story.filter(func(e: Dictionary) -> bool: return e.t == "stormed")
	check(storm.size() == 1 and storm[0].surprise, "it is stormed from behind")
	b.board.running = false
	b.board.clock = Sound.when(b.board, storm[0]) + 0.5
	b.board.queue_redraw()
	await wait(0.1)
	await shot("14-surprise")
	main.open("kestrel", 0)
	b = main._screen
	await ready_to_plan(b)
	var tank: Sighting = b.battle.known[0].values().filter(func(s: Sighting) -> bool: return s.kind == UnitType.TANK)[0]
	var sizes: Array[int] = []
	b.read = {}
	for i in 2:
		b.battle.turn += 1
		tank.seen = false
		b._refresh()
		b.board.selected = -1
		b._last_tap = -1000
		await tap(b.board.get_global_transform() * b.board.at(tank.hex))
		check(b._what.text.begins_with("It can be anywhere on the pale ground"), "an old contact explains itself: " + b._what.text)
		sizes.append(b.board.pale.size())
		await shot("14-old-contact-%d" % (i + 1))
	check(sizes[0] > 1 and sizes[1] > sizes[0], "the stain grows: %s" % [sizes])


## A machine gun that fires at three hexes: the button, a drag, the turn, and a lane of the enemy.
func _fire_lane() -> void:
	Weather.set_calm(false)
	main.open("halden", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var gun := b.battle.unit(3)
	await tap(at(b, 9, 6))
	var lane_button: Button = b._order_buttons[Order.LANE]
	check(lane_button.visible and lane_button.size.y >= Look.TOUCH, "a machine gun has a fire lane button")
	await press(lane_button)
	await shot("14-lane-aim")
	await drag(b, [Vector2i(12, 6), Vector2i(11, 7)])
	check(not b.orders.has(gun.id) and b._said.text == BattleScreen.LANE_HELP, "two hexes are too few, and it says so")
	await drag(b, [Vector2i(12, 6), Vector2i(11, 7), Vector2i(11, 8), Vector2i(10, 8)])
	var hexes := PackedInt32Array([b.battle.map.at(12, 6), b.battle.map.at(11, 7), b.battle.map.at(11, 8)])
	check(b.orders.has(gun.id) and b.orders[gun.id].type == Order.LANE and b.orders[gun.id].path == hexes, "a drag over the ground lays the lane, three hexes long")
	await shot("14-lane-plan")
	await press(b._order_buttons[Order.HOLD])
	check(b.orders[gun.id].type == Order.HOLD and b.board.lanes.is_empty(), "hold takes it back")
	await press(lane_button)
	await drag(b, [Vector2i(9, 6), Vector2i(10, 6), Vector2i(11, 6), Vector2i(12, 6)])
	check(b.orders[gun.id].type == Order.LANE and b.orders[gun.id].path[0] == b.battle.map.at(10, 6), "it may start at the gun")
	await press(lane_button)
	await drag(b, [Vector2i(12, 6), Vector2i(11, 7), Vector2i(11, 8)])
	# Rifles walk into it, and an enemy gun has a lane of its own over yours.
	var foes := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1)
	var mine := b.battle.unit(2)
	mine.hex = b.battle.map.at(12, 9)
	foes[0].hex = b.battle.map.at(13, 6)
	b.battle.look()
	b.enemy_orders = {foes[0].id: Order.along(PackedInt32Array([b.battle.map.at(12, 6), b.battle.map.at(11, 7)]))}
	var theirs := PackedInt32Array([b.battle.map.at(12, 7), b.battle.map.at(12, 8), b.battle.map.at(12, 9)])
	var other: Unit = foes[3]
	b.enemy_orders[other.id] = Order.lane(theirs, FireLane.facing_for(b.battle.map, other.hex, other.facing, theirs))
	check(b.battle.problem(other, b.enemy_orders[other.id]) == "", "the enemy may lay its lane")
	b._execute()
	var beats := b._story.filter(func(e: Dictionary) -> bool: return e.t == "lane" and e.unit == gun.id).map(func(e: Dictionary) -> int: return e.beat)
	check(beats == [2, 4, 6], "it fires on beats 2, 4 and 6")
	var shown: Dictionary = b._story.filter(func(e: Dictionary) -> bool: return e.t == "lane" and e.beat == 2)[0]
	while b.board.beat() < 2 or b.board.moment() < shown.start + Board.SHOT * 0.45:
		await process_frame
	b.board.running = false
	await shot("14-lane-watch")
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.board.lanes.any(func(l: Dictionary) -> bool: return l.side == 1 and l.path == theirs), "a lane that you saw firing stays on the map")
	check(b.board.lanes.any(func(l: Dictionary) -> bool: return l.side == 0 and l.path == hexes), "and yours goes on")
	await tap(at(b, 9, 6))
	await shot("14-lane-next")
	Weather.set_calm(true)


## A storm that waits until the machine gun has pinned the enemy, and a signal of the enemy.
func _signals() -> void:
	main.open("millbrook", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	await drag(b, [Vector2i(9, 9), Vector2i(8, 9), Vector2i(7, 9)])
	check(b._order_buttons[Order.FALL_BACK].visible and b._flare.get_global_rect().end.x <= b._go.get_global_rect().position.x and b.get_global_rect().encloses(b._bar.get_global_rect()), "four orders, six beats and the signal fit in the bar")
	check(b._flare.size.x >= Look.TOUCH and b._flare.size.y >= Look.TOUCH, "the signal button is large enough for a finger")
	await shot("15-bar")
	await drag(b, [Vector2i(9, 9), Vector2i(10, 8), Vector2i(12, 7)])
	await press(b._flare)
	await shot("15-who")
	await tap(at(b, 9, 7))
	await shot("15-what")
	await tap(at(b, 9, 7))
	check(b.aiming == "signal" and b._said.text.begins_with("That unit has no path"), "a unit that stays has no end of its path")
	await tap(at(b, 12, 7))
	var o: Order = b.orders[1]
	check(o.waits() and o.type == Order.ASSAULT and o.signal_for == Order.PINNED and o.signal_at == 3, "flare, signaller, enemy: a storm on the signal")
	check("Signal on beat 4" in b.forecast.lines and b._said.text.contains("signal on beat 4"), "the forecast says when: " + b._said.text)
	await shot("15-pinned")
	var saved := Order.from_dict(BattleScreen.saved_game().draft["1"])
	check(saved.waits_like(o) and saved.waits(), "the signal is in the save")
	await drag(b, [Vector2i(9, 9), Vector2i(10, 9), Vector2i(11, 8)])
	check(b.orders[1].waits(), "a new path keeps the signal")
	await press(b._order_buttons[Order.RUSH])
	check(b.orders[1].waits() and b.orders[1].type == Order.RUSH, "another kind of move too")
	await press(b._beat_buttons[2])
	check(not b.orders[1].waits() and b.orders[1].start == 3, "a beat replaces it")
	await press(b._flare)
	await tap(at(b, 9, 5))
	await tap(at(b, 14, 9))
	check(b.orders[1].signal_for == Order.ENTERED and b.orders[1].signal_at == b.battle.map.at(14, 9), "a tap on the ground: when an enemy comes there")
	check("No signal: 1 unit will wait" in b.forecast.lines, "the forecast says that it doesn't come")
	await shot("15-area")
	await drag(b, [Vector2i(9, 5), Vector2i(10, 5)])
	await tap(at(b, 9, 9))
	await press(b._flare)
	await tap(at(b, 9, 5))
	await tap(at(b, 9, 5))
	check(b.orders[1].signal_for == Order.ARRIVED, "a second tap on the signaller: at the end of its path")
	await shot("15-arrived")
	await drag(b, [Vector2i(9, 9), Vector2i(10, 8), Vector2i(12, 7)])
	await press(b._flare)
	await tap(at(b, 9, 7))
	await tap(at(b, 12, 7))
	await execute(b)
	check(b._story.any(func(e: Dictionary) -> bool: return e.t == "signal"), "the light goes up")
	await _shot_of_signal(b, "15-light")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.battle.command[0] == 2 and not b._pins.visible, "the signal is paid, and the practice battle shows no points")
	main.open("halden", 0)
	b = main._screen
	await ready_to_plan(b)
	var foes := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.type.foot and u.type.barrage == 0)
	b.enemy_orders = {}
	for u: Unit in foes.slice(0, 2):
		for h in b.battle.map.near.slice(u.hex * 6, u.hex * 6 + 6):
			if h >= 0 and b.battle.map.step_cost(u.hex, h, true) > 0 and b.battle.unit_at(h) == null:
				b.enemy_orders[u.id] = Order.along(PackedInt32Array([h]))
	b.enemy_orders[foes[1].id] = b.enemy_orders[foes[1].id].on_signal(foes[0].id, Order.ARRIVED)
	await execute(b)
	check(b._story.any(func(e: Dictionary) -> bool: return e.t == "signal" and e.unit == foes[0].id) and not b._story.any(func(e: Dictionary) -> bool: return e.t == "starts"), "you see who fired the enemy's signal, not who waited for it")
	await _shot_of_signal(b, "15-enemy-light")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.board.tokens.has(foes[0].id) and b._what.text.contains("the enemy fired a signal"), "and it is on your map: " + b._what.text)
	await shot("15-enemy-after")


## An anti-tank gun shows itself in a wood: the turn stops, is left and continued, and two units get new orders.
func _stopwatch() -> void:
	main.open("halden", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var mine := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0)
	var foes := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1)
	var tank := mine.filter(func(u: Unit) -> bool: return u.kind == UnitType.TANK)[0] as Unit
	var mortar := mine.filter(func(u: Unit) -> bool: return u.type.barrage > 0)[0] as Unit
	for i in foes.size():
		foes[i].hex = b.battle.map.at(22, 2 + i)
	for i in mine.size():
		mine[i].hex = b.battle.map.at(1 + i % 3, 4 + i)
	tank.hex = b.battle.map.at(6, 12)
	mortar.hex = b.battle.map.at(5, 13)
	foes[0].kind = UnitType.index("atgun")
	foes[0].type = UnitType.all[foes[0].kind]
	foes[0].hex = b.battle.map.at(11, 12)
	b.battle.known = [{}, {}]
	b.battle.look()
	b.enemy_orders = {}
	b._refresh()
	check(not b.board.tokens.has(foes[0].id), "nobody knows of the gun")
	check(b._timer.visible and b._timer.size.x >= Look.TOUCH and b._timer.size.y >= Look.TOUCH, "the stopwatch is large enough for a finger")
	await press(b._timer)
	check(b._armed and b._said.text.begins_with("Stopwatch on"), "a tap turns it on, and says what it does")
	await shot("16-armed")
	await drag(b, range(6, 11).map(func(c: int) -> Vector2i: return Vector2i(c, 12)))
	await execute(b)
	check(b._state == "watch" and b.battle.stopped() and b.history.is_empty(), "the turn has only been played to beat 3")
	check(b.board.frames.size() == 4, "and nothing after that is on the screen")
	b.board.clock = b.board.length() - 0.3
	await wait(2.0)
	check(b._state == "stop" and b._go_on.is_visible_in_tree() and b._redirect.is_visible_in_tree() and not b._pause.visible, "it stops, with two choices")
	check(b._watch_label.text.contains("anti-tank gun") and b.board.surprises.size() > 0, "and says why: " + b._watch_label.text)
	check(b.get_global_rect().encloses(b._watch.get_global_rect()), "the choices fit on the screen")
	await shot("16-stopped")
	await press(b._redirect)
	check(b._state == "plan" and b.board.planning and not b._undo.visible, "new orders")
	check(b.board.selected < 0 and not b._air.visible, "but no new plane")
	await tap(at(b, tank.hex % 24, 12))
	check(b._beat_buttons[2].disabled and not b._beat_buttons[3].disabled, "the first three beats have passed")
	await drag(b, [Vector2i(tank.hex % 24, 12), Vector2i(tank.hex % 24 - 1, 12)])
	check(b.orders.has(tank.id) and b.orders[tank.id].start == 4, "the tanks go back from beat 4")
	await press(b._order_buttons[Order.FALL_BACK])
	await shot("16-fall-back")
	await tap(at(b, 5, 13))
	await press(b._order_buttons[Order.BARRAGE])
	await tap(at(b, 11, 12))
	check(b.orders.size() == 2 and b.orders[mortar.id].start == 4, "the mortar shells the gun on beat 4")
	var third := mine.filter(func(u: Unit) -> bool: return u != tank and u != mortar)[0] as Unit
	var c := Vector2i(third.hex % 24, third.hex / 24)
	await drag(b, [c, c + Vector2i(1, 0)])
	check(b.orders.size() == 2 and b._said.text.begins_with("Only two units"), "a third unit is refused")
	b.board.selected = -1
	b._refresh()
	check(b._undo.visible and b._what.text.contains(tank.name), "it says who the enemy will hear: " + b._what.text)
	await shot("16-new-orders")
	# Leaving and coming back finds the same stopped turn. The gun was put there by hand, so only the save is compared.
	var saved := BattleScreen.saved_game()
	check(b._listened.size() == b.battle.turn, "what was heard before the turn still counts")
	check(saved.has("half") and BattleScreen.from_pairs(saved.half.again).keys() == [tank.id, mortar.id], "the stopped turn is in the save, with the first one first")
	await press(b._undo)
	check(b.orders.is_empty(), "both can be taken back")
	b.orders = BattleScreen.from_pairs(saved.half.again)
	b._refresh()
	await execute(b)
	check(b._state == "watch" and b.battle.command[0] == 1 and b.history.size() == 1 and b.board.beat() >= 3, "the turn goes on from beat 3")
	check(b._story.any(func(e: Dictionary) -> bool: return e.t == "radio" and e.unit == tank.id), "the radio is heard")
	check(not b._undo.visible and b._pause.visible and b._skip.visible, "with the usual buttons")
	b.board.running = false
	var radio: Dictionary = b._story.filter(func(e: Dictionary) -> bool: return e.t == "radio")[0]
	b.board.clock = Sound.when(b.board, radio) + 0.3
	b.board.queue_redraw()
	await shot("16-radio")
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	check(not b._armed and b._timer.visible and b._replay.visible and not b._undo.visible, "and it is off again")
	b.battle.command[0] = 1
	await press(b._timer)
	check(not b._armed and b._said.text.begins_with("You don't have the command points"), "a tap says that one point is not enough")
	await shot("16-used")
	await _stopped_and_left()


## A real battle that is left in a stopped turn, and continued.
func _stopped_and_left() -> void:
	main.open("halden", 0)
	var b: BattleScreen = main._screen
	for i in 6:
		await ready_to_plan(b)
		b._armed = true
		b.orders = AI.new().plan(b.battle.view(0), 0, 1)
		b._execute()
		if b.battle.stopped():
			break
		b.board.clock = 99
	check(b.battle.stopped(), "something unexpected happened on turn %d" % b.battle.turn)
	b.board.clock = 99
	while b._state != "stop":
		await wait(0.1)
	var before := [b.battle.turn, b._snapshot(), b._why, b.enemy_plan]
	main.home()
	await wait(0.2)
	main._continue()
	b = main._screen
	await wait(0.2)
	check(b._state == "stop" and [b.battle.turn, b._snapshot(), b._why, b.enemy_plan] == before, "the battle goes on in the same stopped turn")
	await press(b._go_on)
	check(b.battle.command[0] == 3 and b._armed, "going on is free")
	b.board.clock = 99
	await ready_to_plan(b)


func _shot_of_signal(b: BattleScreen, name: String) -> void:
	var e: Dictionary = b._story.filter(func(x: Dictionary) -> bool: return x.t == "signal")[0]
	b.board.running = false
	b.board.clock = Sound.when(b.board, e) + Board.SIGNAL * 0.5 * b.board._beats[e.beat - 1].pace
	b.board.queue_redraw()
	await shot(name)
	b.board.running = true


## Rifles on a tank, one that is hit on the way, shells that scouts guide, and a tank that rolls over broken rifles.
func _combined_arms() -> void:
	var b := await _halden()
	var tank := b.battle.unit(6)
	var rifles := b.battle.unit(1)
	await tap(at(b, 7, 8))
	check(b._order_buttons[Order.RIDE].visible, "a tank beside them: you can tap Ride")
	await drag(b, [Vector2i(7, 8), Vector2i(6, 7)])
	check(b.orders[1].type == Order.RIDE and b.orders[1].who == 6 and b.board.tokens[6].get("rider", -1) == UnitType.RIFLES, "rifles dragged onto a tank sit on it")
	check(b._beats.visible and not b._beat_buttons[0].visible and b._beat_buttons[1].size.x >= Look.TOUCH, "the beats to get off on")
	await shot("16-ride")
	await drag(b, [Vector2i(6, 7), Vector2i(8, 7), Vector2i(12, 7)])
	check(b._what.text.begins_with("Carries rifles"), "the tank says so: " + b._what.text)
	await shot("16-tank")
	await tap(at(b, 7, 8))
	await tap(at(b, 9, 8))
	check(b.board.selected == 1 and b.orders[1].target == b.battle.map.at(9, 8) and b.orders[1].start < 6, "a tap beside its way: get off there, on beat %d" % b.orders[1].start)
	check(b._said.text.contains("gets off the tank on beat %d" % b.orders[1].start), "the forecast says when: " + b._said.text)
	await shot("16-off")
	await press(b._beat_buttons[4])
	check(b.orders[1].start == 5 and b.orders[1].type == Order.RIDE, "or you choose the beat")
	await tap(at(b, 9, 8))
	var end := b.forecast.after.unit(1).hex
	await execute(b)
	await _still(b, 2, 0.95, "16-on-the-way")
	check(b._frames[2][1].on == 6 and b._frames[2][6].rider == UnitType.RIFLES, "they ride")
	b.board.clock = 99
	await ready_to_plan(b)
	check(rifles.hex == end and rifles.on == -1 and tank.hex == b.battle.map.at(12, 7), "they got off where the forecast said, and the tank went on")
	await shot("16-after")

	b = await _halden()
	var foe := b.battle.unit(13)
	foe.hex = b.battle.map.at(10, 7)
	b.battle.look()
	await drag(b, [Vector2i(7, 8), Vector2i(6, 7)])
	await drag(b, [Vector2i(6, 7), Vector2i(8, 7)])
	await execute(b)
	var hit: int = b._story.filter(func(e: Dictionary) -> bool: return e.t == "off")[0].beat
	await _still(b, hit, 0.3, "16-hit")
	await _still(b, hit, 0.9, "16-thrown-off")
	check(b._frames[hit][1].state == "Pinned" and b._frames[hit][1].on == -1, "a hit on the tank throws them off")
	b.board.clock = 99
	await ready_to_plan(b)

	b = await _halden()
	b.battle.unit(7).hex = b.battle.map.at(9, 7)
	b.battle.unit(5).hex = b.battle.map.at(11, 6)
	b.battle.look()
	b._refresh()
	await tap(at(b, 9, 7))
	await press(b._order_buttons[Order.BARRAGE])
	await tap(at(b, 14, 6))
	check(b.orders[7].who == 10 and b._what.text.begins_with("Your scouts guide"), "shells on an enemy that scouts watch are guided: " + b._what.text)
	await press(b._beat_buttons[3])
	check(b.orders[7].who == 10 and b.orders[7].start == 4, "on any beat")
	await shot("16-guided")
	await drag(b, [Vector2i(11, 6), Vector2i(10, 6)])
	await tap(at(b, 9, 7))
	check(b._what.text.begins_with("Shells land"), "not when the scouts have to move: " + b._what.text)

	b = await _halden()
	foe = b.battle.unit(8)
	foe.hex = b.battle.map.at(9, 7)
	foe.suppression = 16
	foe.broken = true
	b.battle.look()
	b._refresh()
	await drag(b, [Vector2i(6, 7), Vector2i(9, 7), Vector2i(12, 7)])
	check(b.orders[6].type == Order.ASSAULT and b.orders[6].path.size() == 6, "a path through an enemy on foot: a storm that goes on behind it")
	check(b.forecast.after.unit(6).hex == b.battle.map.at(12, 7), "the forecast has the tank at the end of it")
	await shot("16-overrun")
	main.open("millbrook", 0)
	await ready_to_plan(main._screen)


## Units that learned something in the campaign: every new order with real touches, and the marks.
func _veterans() -> void:
	var b := await _halden()
	var gun := b.battle.unit(3)
	gun.skills = PackedStringArray(["swing", "long_lane"])
	var raiders := b.battle.unit(1)
	raiders.skills = PackedStringArray(["follow", "prisoners"])
	raiders.hex = b.battle.map.at(9, 7)
	var foe: Unit = b.battle.unit(8)
	foe.hex = b.battle.map.at(10, 7)
	foe.suppression = 9
	foe.skills = PackedStringArray(["trench"])
	for u: Unit in b.battle.units:
		if u.side == 1 and u != foe:
			u.hex = b.battle.map.at(21, 2 + u.id - foe.id)
	b.battle.unit(4).hex = b.battle.map.at(3, 12)
	b.battle.unit(0).hex = b.battle.map.at(2, 10)
	var diggers := b.battle.unit(2)
	diggers.skills = PackedStringArray(["trench"])
	diggers.dug_in = true
	b.battle.look()
	b._refresh()
	await tap(at(b, 9, 6))
	check(b._said.text.begins_with("Watchmen: ") and _fits(b._said), "a veteran tells what it can do, and it fits: " + b._said.text)
	await shot("22-veteran")
	var swing: Button = b._order_buttons[Order.SWING]
	check(swing.visible and swing.size.y >= Look.TOUCH and not b._order_buttons[Order.RELIEVE].visible, "its own button, and not that of others")
	await press(swing)
	await tap(at(b, 9, 6) + Vector2(-44, 0))
	await press(b._beat_buttons[1])
	check(b.orders[3].type == Order.SWING and b.orders[3].facing == 3 and b.orders[3].start == 2, "a button, an arrow and a beat")
	check(_fits(b._what), "and it says so: " + b._what.text)
	await shot("22-swing")
	await press(b._order_buttons[Order.LANE])
	await drag(b, [Vector2i(12, 6), Vector2i(11, 7), Vector2i(11, 8), Vector2i(10, 8), Vector2i(9, 9)])
	check(b.orders[3].type == Order.LANE and b.orders[3].path.size() == 4, "a lane of four hexes")
	await shot("22-long-lane")
	await press(swing)
	await tap(at(b, 9, 6) + Vector2(-44, 0))
	await press(b._beat_buttons[1])
	await drag(b, [Vector2i(9, 7), Vector2i(10, 7), Vector2i(11, 7), Vector2i(12, 7)])
	check(b.orders[1].type == Order.ASSAULT and b.orders[1].path.size() == 2, "a storm goes on for one hex, however far you draw")
	check(b.forecast.after.unit(1).hex == b.battle.map.at(11, 7) and b._what.text.contains("walk on"), "and the forecast has them there")
	await shot("22-follow")
	await drag(b, [Vector2i(8, 11), Vector2i(8, 12)])
	await tap(at(b, 10, 7))
	check(b._said.text.contains("Diggers: "), "an enemy in sight tells it too: " + b._said.text)
	await shot("22-enemy")
	b.enemy_orders = {}
	await execute(b)
	await _still(b, 4, 0.5, "22-watch")
	b.board.clock = 99
	await ready_to_plan(b)
	check(gun.facing == 3 and raiders.hex == b.battle.map.at(11, 7), "the gun turned, and the raiders walked on: %d, %s" % [gun.facing, _cell(b, raiders.hex)])
	foe.suppression = 0
	foe.broken = false  # Whoever flees has no order to tell.
	b.battle.look()
	b._report = b._tell(b._expected)
	check(b._report.contains("men of the enemy rifles talk"), "prisoners: " + b._report)
	b.enemy_orders = {foe.id: Order.along(PackedInt32Array([foe.hex + 1, foe.hex + 2]))}
	b.read = b.battle.read(0, b.enemy_orders)
	b._refresh()
	await tap(at(b, foe.hex % b.battle.map.width, foe.hex / b.battle.map.width))
	check(b._what.text.begins_with("Its captured men tell: move") and b.board.arrows.any(func(a: Dictionary) -> bool: return a.path[-1] == foe.hex + 2), "its order, with the way it goes: " + b._what.text)
	await shot("22-prisoners")
	b.board.selected = -1
	await tap(at(b, 8, 11))
	check(b._what.text.begins_with("Your empty trench"), "a tap on the trench: " + b._what.text)
	await shot("22-trench")


## The fullest bar of a machine gun: hold, ambush, lane, relieve, ride, papers and the range of its ambush.
func _full_bar() -> void:
	main.open("ostrel", 1)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var mine := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0)
	var gun: Unit = mine.filter(func(u: Unit) -> bool: return u.kind == UnitType.MG)[0]
	var tank: Unit = mine.filter(func(u: Unit) -> bool: return u.kind == UnitType.TANK)[0]
	var tired: Unit = mine.filter(func(u: Unit) -> bool: return u.kind == UnitType.RIFLES)[0]
	gun.skills = PackedStringArray(["relieve", "ride_along"])
	gun.hex = b.battle.map.at(9, 7)
	for u: Unit in mine:
		if u != gun and b.battle.map.gap(u.hex, gun.hex) <= 1:
			u.hex = b.battle.map.at(2 + mine.find(u), 12)
	tank.hex = b.battle.map.at(8, 7)
	tired.hex = b.battle.map.at(10, 7)
	tired.suppression = 9
	b.battle.look()
	b._refresh()
	await tap(at(b, 9, 7))
	await press(b._order_buttons[Order.AMBUSH])
	await process_frame
	var bar := b._bar.get_global_rect()
	check([Order.HOLD, Order.AMBUSH, Order.LANE, Order.RELIEVE, Order.RIDE].all(func(k: int) -> bool: return b._order_buttons[k].visible) and b._write.visible and b._beats.visible, "five orders, the papers and the distance together")
	check(b._beat_buttons[2].get_global_rect().end.x <= b._pins.get_global_rect().position.x and bar.end.x <= 1582.5, "and they fit: the bar ends at %d of 1582" % bar.end.x)
	await shot("22-bar")
	# The fullest ones of scouts and tanks, with the papers.
	var scouts: Unit = mine.filter(func(u: Unit) -> bool: return u.kind == UnitType.SCOUTS)[0]
	for full: Array in [[scouts, ["noise", "slip_away"], Order.NOISE], [tank, ["roll_on", "smoke_pots"], Order.POTS], [tank, ["on_the_move", "wait_for_steel"], Order.STEEL]]:
		var u: Unit = full[0]
		u.skills = PackedStringArray(full[1])
		b.board.selected = u.id
		b._refresh()
		await press(b._order_buttons[full[2]])
		await process_frame
		var ends := b._beats.get_global_rect().end.x
		check(b._write.visible and b._beats.visible and ends <= b._pins.get_global_rect().position.x and b._bar.get_global_rect().end.x <= 1582.5, "%s fits with the papers: the beats end at %d, the pins start at %d" % [Order.NAMES[full[2]], ends, b._pins.get_global_rect().position.x])
		check(b._order_buttons[full[2]].size.x >= Look.TOUCH and _fits(b._what) and _fits(b._said), b._what.text)
		await shot("22-bar-%s" % Order.NAMES[full[2]].to_lower().replace(" ", "-"))
		b.orders.erase(u.id)
		u.skills = PackedStringArray()
	b.board.selected = gun.id
	b._refresh()
	await press(b._order_buttons[Order.RELIEVE])
	check(b.orders[gun.id].type == Order.RELIEVE, "one friend beside it: Relieve needs no second tap")
	check(b.forecast.after.unit(gun.id).hex == tired.hex and b.forecast.after.unit(tired.id).hex == gun.hex, "the forecast has them swapped")
	check(_fits(b._what), b._what.text)
	await shot("22-relieve")
	await press(b._order_buttons[Order.HOLD])
	await drag(b, [Vector2i(9, 7), Vector2i(10, 7)])
	check(b.orders[gun.id].type == Order.RELIEVE, "a drag onto that friend does the same")
	b.enemy_orders = {}
	await execute(b)
	await _still(b, 3, 0.4, "22-relieving")
	b.board.clock = 99
	await ready_to_plan(b)


## What scouts and tanks learn, with real touches.
func _scouts_and_tanks() -> void:
	var b := await _halden()
	var map := b.battle.map
	var scouts := b.battle.unit(5)
	var tank := b.battle.unit(6)
	scouts.skills = PackedStringArray(["noise", "slip_away"])
	tank.skills = PackedStringArray(["roll_on", "smoke_pots"])
	var foe := b.battle.unit(8)
	foe.hex = map.at(8, 7)
	foe.suppression = 9
	for u: Unit in b.battle.units:
		if u.side == 1 and u != foe:
			u.hex = map.at(21, 2 + u.id - foe.id)
	b.battle.look()
	b._refresh()
	await tap(at(b, 9, 4))
	check(b._said.text.begins_with("Decoys: ") and _fits(b._said), "decoys: " + b._said.text)
	await press(b._order_buttons[Order.NOISE])
	await press(b._beat_buttons[2])
	await tap(at(b, 9, 4) + Vector2(20, 34))
	check(b.orders[5].type == Order.NOISE and b.orders[5].start == 3 and b.orders[5].facing == 5, "a button, a beat and an arrow")
	check(_fits(b._what), b._what.text)
	await shot("23-noise")
	await tap(at(b, 6, 7))
	check(b._said.text.begins_with("Breakers: ") and _fits(b._said) and b._order_buttons[Order.POTS].visible, "breakers: " + b._said.text)
	await press(b._order_buttons[Order.POTS])
	check(b.orders[6].type == Order.POTS and _fits(b._what), b._what.text)
	await shot("23-pots")
	await execute(b)
	await _still(b, 2, 0.9, "23-in-smoke")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.battle.smoke.keys() == [tank.hex], "smoke on one hex")
	await tap(at(b, 6, 7))
	check(not b._order_buttons[Order.POTS].visible, "once per battle")
	foe = b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.alive and u.kind == UnitType.RIFLES)[0]
	foe.hex = map.at(8, 7)
	foe.suppression = 9
	b.battle.smoke.clear()
	b.battle.look()
	b._refresh()
	await drag(b, [Vector2i(6, 7), Vector2i(7, 7), Vector2i(8, 7), Vector2i(9, 7), Vector2i(10, 7)])
	check(b.orders[6].type == Order.ASSAULT and b.forecast.after.unit(6).hex == map.at(10, 7), "the forecast has them past the pinned men")
	check(_fits(b._what), b._what.text)
	await shot("23-roll-on")

	b = await _halden()
	map = b.battle.map
	tank = b.battle.unit(6)
	tank.skills = PackedStringArray(["on_the_move", "wait_for_steel"])
	scouts = b.battle.unit(5)
	scouts.skills = PackedStringArray(["lie_low", "read_on"])
	scouts.hex = map.at(10, 5)
	foe = b.battle.unit(8)
	foe.hex = map.at(12, 7)
	b.battle.look()
	b._refresh()
	await tap(at(b, 6, 7))
	await press(b._order_buttons[Order.STEEL])
	await press(b._beat_buttons[1])
	check(b.orders[6].steel and b.orders[6].reach == 2 and _fits(b._what), "an ambush for vehicles, within 2: " + b._what.text)
	check(b._beat_buttons[2].get_global_rect().end.x <= b._pins.get_global_rect().position.x and b._bar.get_global_rect().end.x <= 1582.5, "and the bar fits")
	await shot("23-steel")
	await drag(b, [Vector2i(6, 7), Vector2i(8, 7), Vector2i(11, 7)])
	check(b._what.text.contains("fires once on the way") and _fits(b._what), b._what.text)
	await tap(at(b, 10, 5))
	check(b._what.text.begins_with("Lies low") and _fits(b._what) and _fits(b._said), "shadows: %s | %s" % [b._what.text, b._said.text])
	await shot("23-lie-low")
	b.enemy_orders = {8: Order.along(PackedInt32Array([map.at(11, 7), map.at(11, 8), map.at(12, 8)]))}
	b.read = b.battle.read(0, b.enemy_orders)
	b._refresh()
	b.board.selected = -1
	await tap(at(b, 12, 7))
	check(b._what.text.begins_with("Your scouts can tell: move") and b.board.arrows.any(func(a: Dictionary) -> bool: return a.path[-1] == map.at(12, 8)), "the whole way of an enemy: " + b._what.text)
	await shot("23-read-on")


## All that the player can see and hear of a turn, as the pictures of the playback, its sounds and what stays behind.
func _watch_all(b: BattleScreen, name: String) -> Array:
	b._execute()
	b.board.running = false
	var found := [str(b._frames), str(b._sound._due), b.board.length(), b.board.action()]
	for beat in range(1, Battle.BEATS + 1):
		var plays: Dictionary = b.board._beats[beat - 1]
		for part: float in [0.3, 0.8]:
			b.board.clock = plays.from + plays.length * plays.pace * part
			b.board.queue_redraw()
			await process_frame
			if beat == 1:
				await create_timer(2.0).timeout  # The mist of before fades in real time.
			await RenderingServer.frame_post_draw
			found.append(hash(root.get_texture().get_image().get_data()))
		if beat == 2:
			await shot(name)
	b.board.clock = 99
	b.board.running = true
	await ready_to_plan(b)
	b.enemy_plan = ""
	b.read = {}
	b._refresh()
	var seen := b.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)
	return found + [str(b.board.tokens), str(seen), str(b._traces.marks)]


## Compares two turns on the screen, one picture at a time.
func _same_show(shows: Array, what: String) -> void:
	var differs := range(shows[0].size()).filter(func(i: int) -> bool: return shows[0][i] != shows[1][i])
	check(differs.is_empty(), "%s: %d things to see and hear, different: %s" % [what, shows[0].size(), differs])


## Twins: in one of them enemy tanks drive to a hex out of sight, in the other scouts on that hex make noise.
func _only_an_engine() -> void:
	var shows := []
	for noise in [false, true]:
		var b := await _halden()
		var map := b.battle.map
		for u in b.battle.units:
			if u.side == 1:
				u.hex = map.at(22, 1 + u.id - 8)
		var foe := b.battle.unit(13)
		b.battle._become(foe, UnitType.SCOUTS if noise else UnitType.TANK)
		foe.skills = PackedStringArray(["noise"] if noise else [])
		foe.hex = map.at(13, 3) if noise else map.at(14, 3)
		foe.facing = 3
		b.battle.known[0].clear()
		b.battle.look()
		b.battle.command[1] = 0
		b.enemy_orders = {13: Order.noise(2) if noise else Order.along(PackedInt32Array([map.at(13, 3)]))}
		b._refresh()
		check(not b.battle.known[0].has(13), "nobody knows of it")
		shows.append(await _watch_all(b, "23-engine-%s" % ("noise" if noise else "tanks")))
		check(b.battle.known[0].has(13) and b.battle.known[0][13].kind < 0, "only an engine")
	_same_show(shows, "noise or tanks")


## Twins: in one of them enemy scouts lie low in a wood that the player looks into, in the other they are far away.
func _nobody_there() -> void:
	var shows := []
	for there in [true, false]:
		var b := await _halden()
		var map := b.battle.map
		for u in b.battle.units:
			if u.side == 1:
				u.hex = map.at(22, 1 + u.id - 8)
		var foe := b.battle.unit(13)
		b.battle._become(foe, UnitType.SCOUTS)
		foe.skills = PackedStringArray(["lie_low"])
		foe.hex = map.at(10, 4) if there else map.at(22, 14)
		b.battle.unit(5).hex = map.at(8, 4)
		b.battle.known[0].clear()
		b.battle.look()
		b.battle.command[1] = 0
		b.enemy_orders = {13: Order.ambush(1)}
		b._refresh()
		check(b.battle.in_sight(0)[map.at(10, 4)] == 1, "the player looks into that wood")
		shows.append(await _watch_all(b, "23-wood-%s" % ("scouts" if there else "empty")))
	_same_show(shows, "scouts or nobody")


## Twins: only in one of them the units of the enemy that nobody has identified have learned something.
func _hidden_veterans() -> void:
	var texts: Array = [[], []]
	for i in 2:
		var b := BattleScreen.new()
		main.add_child(b)
		b.start("corvane", 200)
		await ready_to_plan(b)
		var hidden := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1 and not (b.battle.known[0].has(u.id) and b.battle.known[0][u.id].kind >= 0))
		check(hidden.size() > 0, "%d enemies that nobody has identified" % hidden.size())
		b.enemy_orders = {}
		b.battle.command[1] = 0
		if i == 1:
			for u: Unit in hidden:
				u.skills = PackedStringArray({UnitType.RIFLES: ["trench", "last_out"], UnitType.SCOUTS: ["lie_low", "read_on"], UnitType.TANK: ["on_the_move", "wait_for_steel"]}.get(u.kind, ["swing", "long_lane"]))
				u.dug_in = true
		b._refresh()
		texts[i].append(_readable(b))
		b.queue_free()
	check(texts[0] == texts[1], "nothing on the screen tells of them")
	await process_frame


## A new battle for Halden in which the enemy stays where it is.
func _halden() -> BattleScreen:
	main.open("halden", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	b.enemy_orders = {}
	return b


## A picture of this beat of the playback, this far into it.
func _still(b: BattleScreen, beat: int, part: float, name: String) -> void:
	var plays: Dictionary = b.board._beats[beat - 1]
	b.board.running = false
	b.board.clock = plays.from + plays.length * plays.pace * part
	b.board.queue_redraw()
	await shot(name)
	b.board.running = true


## Storming an anti-tank gun and manning it, manning an empty gun, and the enemy doing the same.
func _guns() -> void:
	main.open("millbrook", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var foe := b.battle.unit(3)
	b.battle._become(foe, UnitType.ANTI_TANK)
	b.battle.unit(1).hex = b.battle.map.at(11, 7)
	b.battle.look()
	b._refresh()
	await drag(b, [Vector2i(11, 7), Vector2i(12, 7)])
	var man: Button = b._order_buttons[Order.MAN]
	check(man.visible and man.size.x >= Look.TOUCH and man.size.y >= Look.TOUCH and b._flare.get_global_rect().end.x <= b._go.get_global_rect().position.x, "a storm on a gun offers to man it, and the bar still fits")
	await press(man)
	check(b.orders[1].mans and b._what.text.contains("mans its gun"), "chosen beforehand: " + b._what.text)
	await press(b._beat_buttons[3])
	check(b.orders[1].mans and b.orders[1].start == 4, "another beat keeps that choice")
	await press(b._flare)
	await tap(at(b, 9, 7))
	await tap(at(b, 12, 7))
	check(b.orders[1].mans and b.orders[1].waits(), "a signal too")
	check(b.forecast.outcomes.get(1, "").begins_with("Mans the gun"), "the forecast: %s" % b.forecast.outcomes.get(1, ""))
	await shot("18-storm")
	await execute(b)
	var there := b._story.filter(func(e: Dictionary) -> bool: return e.t == "manned")
	check(there.size() == 1 and b.battle.unit(1).kind == UnitType.ANTI_TANK, "they have the gun")
	var stormed: Dictionary = b._story.filter(func(e: Dictionary) -> bool: return e.t == "stormed")[0]
	await _shot_at(b, stormed, 0.8, "18-stormed")
	await _shot_at(b, there[0], 0.45, "18-manning")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._what.text.contains("2nd Rifles manned the anti-tank gun") or b._what.text.contains("Rifles manned the anti-tank gun"), "the report: " + b._what.text)
	await tap(b.board.get_global_transform() * b.board.at(b.battle.unit(1).hex))
	check(b._said.text.contains("Now: anti-tank gun"), "their name stays, and the bar says what they are: " + b._said.text)
	await shot("18-after")
	# Three empty guns: one under your own unit, one under the enemy's crew, and one in the open.
	var second := b.battle.unit(2)
	foe.suppression = 0
	foe.broken = false
	var hexes := [second.hex, foe.hex, b.battle.map.at(10, 9)]
	for i in 3:
		b.battle.guns[hexes[i]] = {"kind": [UnitType.MG, UnitType.MORTAR, UnitType.ANTI_TANK][i], "facing": i, "side": 1, "until": b.battle.turn + 3}
	b.battle.look()
	b.board.selected = -1
	b._refresh()
	check(b.board.guns.size() == 3, "all three are on the map")
	await tap(at(b, 10, 9))
	check(b._what.text.begins_with("Empty gun: anti-tank gun"), "a tap explains it: " + b._what.text)
	await wait(0.4)
	await tap(b.board.get_global_transform() * b.board.at(second.hex))
	check(man.visible, "a unit on a gun can man it")
	await press(man)
	check(b.orders[2].type == Order.MAN and b._what.text.begins_with("Takes over the machine gun"), "manning: " + b._what.text)
	await tap(b.board.get_global_transform() * b.board.at(second.hex) + Vector2(20, -34))
	check(b.orders[2].type == Order.MAN and b.orders[2].facing == 1, "and which way it will face")
	await shot("18-plan")
	b.enemy_orders = {foe.id: Order.man()}
	b.orders[0] = Order.hold(3)
	b.orders[1] = Order.hold(3)
	await execute(b)
	there = b._story.filter(func(e: Dictionary) -> bool: return e.t == "manned")
	check(there.size() == 2 and foe.kind == UnitType.MORTAR and second.kind == UnitType.MG, "both sides man a gun")
	await _shot_at(b, there[0], 0.35, "18-both")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._what.text.contains("the enemy manned the mortars"), "the report: " + b._what.text)
	await shot("18-end")


## Drawing the line of a plane, sliding its mark, and watching it and one of the enemy.
func _planes() -> void:
	main.open("orrin", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var fits := func() -> bool: return b._no_air.get_global_rect().end.x <= b._air.get_global_rect().position.x + 1 and b._air.get_global_rect().end.x <= b._go.get_global_rect().position.x + 1 and b.get_global_rect().encloses(b._bar.get_global_rect())
	check(b._air.visible and not b._no_air.visible and fits.call(), "a plane can be asked for while no unit is selected")
	await tap(at(b, b.battle.unit(0).hex % 24, b.battle.unit(0).hex / 24))
	check(not b._air.visible, "with a unit selected the button makes room")
	b.board.selected = -1
	b._refresh()
	await press(b._air)
	await shot("20-start")
	var key := Battle.flyer(0)
	await drag(b, [Vector2i(16, 8), Vector2i(18, 8)])
	check(b.orders.has(key) and b.orders[key].target == b.battle.map.at(16, 8) and b.orders[key].facing == 0, "a drag on the ground draws the line")
	check(b._no_air.visible and fits.call() and b._no_air.size.x >= Look.TOUCH, "it can be taken back, and the bar still fits")
	check(b._what.text.contains("from the west") and b._what.text.contains("beat 5"), "the bar says when: " + b._what.text)
	await drag(b, [Vector2i(16, 8), Vector2i(14, 8)])
	check(b.orders[key].target == b.battle.map.at(14, 8) and b.orders[key].facing == 0, "the mark slides along the line")
	await tap(at(b, 15, 8))
	check(b.orders[key].target == b.battle.map.at(15, 8), "a tap on the line does too")
	check(b._pins.get_global_rect().position.x >= b._air.get_global_rect().end.x and b._info.text.contains("Costs 2 of your 3 points"), "with its price")
	await shot("20-line")
	b._armed = true
	b._refresh()
	check(b._said.text.begins_with("This plan can cost 4 command points, and you have 3"), "a warning when it can cost too much: " + b._said.text)
	await shot("23-plane-too-much")
	b._armed = false
	b._refresh()
	check(Order.from_dict(BattleScreen.saved_game().draft[str(key)]).target == b.battle.map.at(15, 8), "it is in the save")
	var before: Dictionary = b.orders.duplicate()
	touch(0, at(b, 5, 3), true)
	move_finger(at(b, 8, 3))
	touch(1, at(b, 12, 3), true)
	check(b.orders[key].target == before[key].target, "a second finger takes a new line back")
	touch(1, at(b, 12, 3), false)
	touch(0, at(b, 8, 3), false)
	b.lens.reset()
	await press(b._no_air)
	check(not b.orders.has(key) and b.aiming == "", "taken back")
	await press(b._air)
	await drag(b, [Vector2i(15, 8), Vector2i(13, 8)])
	await press(b._air)
	check(b.aiming == "" and b.orders.has(key), "done")
	b.enemy_orders = {Battle.flyer(1): Order.flight(b.battle.unit(0).hex, 1)}
	await execute(b)
	check(not b._story.any(func(e: Dictionary) -> bool: return e.t in ["flight", "strike"]), "nothing flies yet")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._turn.text.contains("Your plane comes this turn, on beat ") and b._turn.text.contains("an enemy plane comes"), "both are heard: " + b._turn.text.replace("\n", ", "))
	check(b.board.flights.size() == 1, "only your own line is on the map")
	b._refresh()
	await shot("20-heard")
	b.enemy_orders = {}
	await execute(b)
	var strikes := b._story.filter(func(e: Dictionary) -> bool: return e.t == "strike")
	check(strikes.size() == 2, "both strikes are in sight, or your own")
	check(b._story.filter(func(e: Dictionary) -> bool: return e.t == "flight" and e.side == 1).all(func(e: Dictionary) -> bool: return Array(e.hexes).all(func(h: int) -> bool: return h < 0 or b.board.sights[e.beat][h] == 1 or b.board.sights[e.beat - 1][h] == 1)), "the enemy plane shows only over ground in sight")
	for e: Dictionary in strikes:
		await _shot_at(b, e, 0.35, "20-strike-%d" % e.side)
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._what.text.contains("an enemy plane struck"), "the report: " + b._what.text)
	check(b.battle.command == PackedInt32Array([1, 1]), "both sides paid two points")
	await shot("20-after")
	main.open("orrin", 100)
	b = main._screen
	await ready_to_plan(b)
	check(not b._air.visible, "no planes in the rain")


## Both sides lose a unit. You pick up your own men, take the enemy's prisoner, and then lose some to the enemy.
func _survivors() -> void:
	main.open("millbrook", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var map := b.battle.map
	var lost := b.battle.add(0, UnitType.RIFLES, map.at(10, 7), 0)
	lost.name = "4th Rifles"
	lost.strength = 1
	var foe := b.battle.add(1, UnitType.RIFLES, map.at(11, 9), 3)
	foe.strength = 1
	var hidden: Array[Unit] = []
	for place: Vector2i in [Vector2i(17, 3), Vector2i(17, 11), Vector2i(19, 7)]:
		hidden.append(b.battle.add(1, UnitType.TANK, map.at(place.x, place.y), 3))
	b.battle.unit(0).hex = map.at(9, 6)
	b.battle.unit(0).strength = 6
	b.battle.look()
	for u in hidden:
		b.battle.known[0].erase(u.id)
	b._refresh()
	b.orders[0] = Order.hold(0)
	await execute(b)
	var ends := b._story.filter(func(e: Dictionary) -> bool: return e.t == "destroyed")
	check(ends.size() == 2 and b.battle.wounded.size() == 2, "both sides lose a unit, and its survivors lie there")
	await _shot_at(b, ends[-1], 0.95, "22-lost")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.board.lying.size() == 2 and b.board.notes.any(func(n: Dictionary) -> bool: return n.text == "4th Rifles") and b.board.notes.any(func(n: Dictionary) -> bool: return n.text == "Enemy survivors"), "you see both, and who your own are")
	await tap(at(b, 11, 9))
	check(b._what.text.begins_with("Enemy survivors, until turn 3"), "a tap explains them: " + b._what.text)
	await wait(0.4)
	await tap(at(b, 10, 7))
	check(b._what.text.begins_with("Survivors of 4th Rifles, until turn 3") and _fits(b._what), "your own too, and it fits: " + b._what.text)
	await shot("22-tap")
	b.battle.unit(3).suppression = 6
	for u in hidden:
		b.battle.known[0].erase(u.id)
	await drag(b, [Vector2i(9, 6), Vector2i(9, 7), Vector2i(10, 7)])
	await drag(b, [Vector2i(9, 9), Vector2i(10, 9), Vector2i(11, 9)])
	check(b.forecast.outcomes.get(0, "").contains("icks up survivors") and b.forecast.outcomes.get(1, "").contains("akes prisoners"), "the forecast: %s" % b.forecast.outcomes)
	await shot("22-plan")
	b.battle.unit(3).broken = true
	b.enemy_orders = {}
	await execute(b)
	var took := b._story.filter(func(e: Dictionary) -> bool: return e.t == "picked_up")
	check(took.size() == 2, "both are picked up")
	await _shot_at(b, took[0], 0.5, "22-pick-up")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._what.text.contains("picked up survivors of 4th Rifles"), "the report: " + b._what.text)
	var told := b.board.tokens.values().filter(func(t: Dictionary) -> bool: return t.get("prisoners", false))
	check(told.size() <= Battle.TOLD and not told.is_empty() and b._what.text.contains("prisoners told where"), "%d contacts from prisoners" % told.size())
	await shot("22-told")
	# An enemy takes survivors out of sight: they stay on your map, and nothing is said.
	var men := b.battle.add(0, UnitType.RIFLES, map.at(21, 8), 0)
	men.name = "5th Rifles"
	men.alive = false
	men.strength = 0
	b.battle._leave_survivors(men, false)
	hidden[2].hex = men.hex
	for id: int in [0, 1, 2]:
		b.battle.unit(id).hex = map.at(1, 4 + id * 2)
	b.battle.known[0].clear()
	b.enemy_orders = {}
	b.orders = {}
	await execute(b)
	check(b.battle.wounded.is_empty() and not b._story.any(func(e: Dictionary) -> bool: return e.t == "picked_up"), "the enemy takes them, and you don't see it")
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.board.lying.size() == 1 and not b._what.text.contains("captured"), "so they are still on your map: " + b._what.text)
	# Under a unit, with a gun on the same hex, and both next to each other.
	b.battle.unit(0).hex = map.at(5, 6)
	for h: int in [map.at(5, 6), map.at(8, 6)]:
		b.battle.guns[h] = {"kind": UnitType.MG, "facing": 0, "side": 0, "until": b.battle.turn + 3}
		b.battle.wounded[100 + h] = {"hex": h, "side": 0, "kind": 0, "name": "4th Rifles", "until": b.battle.turn + 1}
		b.battle.wounded[600 + h] = {"hex": h, "side": 1, "kind": 0, "name": "4th Rifles", "until": b.battle.turn}
	b.battle.look()
	b.board.lying = b._lying(b.battle, b.battle.wounded_seen[0])
	b.board.guns = b.battle.gun_seen[0].duplicate()
	b.board.tokens = b._snapshot()
	b.board.queue_redraw()
	await shot("22-crowded")


## Is all of this one line in view?
func _fits(l: Label) -> bool:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x <= l.size.x


## Stops the playback this far into an event, in parts of what a manned gun takes.
func _shot_at(b: BattleScreen, e: Dictionary, part: float, name: String) -> void:
	b.board.running = false
	b.board.clock = Sound.when(b.board, e) + Board.LEAVING * part * b.board._beats[e.beat - 1].pace
	b.board.queue_redraw()
	await shot(name)
	b.board.running = true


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
	main.open("ostrel", 2)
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


## Papers for the enemy to find, written on the screen, and papers of the enemy.
func _satchel() -> void:
	main.open("ostrel", 1)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var scouts := b.battle.unit(7)
	await tap(at(b, 9, 7))
	check(b._write.visible and minf(b._write.size.x, b._write.size.y) >= Look.TOUCH, "a unit can carry papers where there are two places")
	await press(b._write)
	await shot("21-write-empty")
	await press(button(b._menu, "Wickmoor"))
	check(b.orders[Battle.satcheler(0)].aim == scouts.id and b.orders[Battle.satcheler(0)].target == 1, "a tap on a place writes the papers")
	check(_readable(b).contains("The attack comes at Wickmoor.") and _readable(b).contains(Sheet.WARNING), "the sheet says so, and that papers can lie")
	await shot("21-write")
	await press(button(b._menu, "Don't write it"))
	check(not b.orders.has(Battle.satcheler(0)), "you can take it back")
	await press(b._write)
	await press(button(b._menu, "Wickmoor"))
	await press(button(b._menu, "Done"))
	var save := BattleScreen.saved_game()
	main.open(save.map, int(save.seed), save)
	b = main._screen
	await ready_to_plan(b)
	check(b._written() == PackedInt32Array([scouts.id, 1]), "a saved battle keeps the papers")
	b.board.selected = -1
	b._refresh()
	check(b._pins.visible and b._said.text.begins_with("Can cost 1 of your 4 command points"), "it says what the plan can cost: " + b._said.text)
	await shot("23-points")
	b.battle.command[0] = 2
	await press(b._timer)
	b._refresh()
	check(b._said.text.begins_with("This plan can cost 3 command points, and you have 2"), "and warns when that is too much: " + b._said.text)
	await shot("23-too-much")
	await press(b._timer)
	b.battle.command[0] = 4
	b._refresh()
	var shown := _readable(b)
	b.battle.command[1] = 0
	b._refresh()
	check(_readable(b) == shown, "nothing on the screen tells what the enemy has left")
	b.battle.command[1] = 4
	# The fullest bar: a path away from an enemy in sight.
	var foe: Unit = b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1)[0]
	foe.hex = b.battle.map.at(12, 7)
	b.battle.look()
	b._refresh()
	await drag(b, [Vector2i(9, 7), Vector2i(8, 7), Vector2i(7, 7)])
	await process_frame
	check(b._order_buttons[Order.FALL_BACK].visible and b._write.visible and b._flare.visible, "four orders, the papers and the beats together")
	check(b._flare.get_global_rect().end.x <= b._pins.get_global_rect().position.x and b._bar.get_global_rect().end.x <= 1582.5, "and they fit: the bar ends at %d of 1582" % b._bar.get_global_rect().end.x)
	await shot("21-bar")
	# And a machine gun that can relieve and ride: five orders, the papers and the beats to get off on.
	var side: Array = b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0)
	var gun: Unit = side.filter(func(u: Unit) -> bool: return u.kind == UnitType.MG)[0]
	var tank: Unit = side.filter(func(u: Unit) -> bool: return u.kind == UnitType.TANK)[0]
	var friend: Unit = side.filter(func(u: Unit) -> bool: return u.kind == UnitType.RIFLES)[0]
	gun.skills = PackedStringArray(["relieve", "ride_along"])
	gun.hex = b.battle.map.at(5, 8)
	tank.hex = b.battle.map.at(6, 8)
	friend.hex = b.battle.map.at(4, 8)
	b.battle.look()
	b.orders.erase(gun.id)
	b.board.selected = gun.id
	b.give(gun, Order.ride(tank.id))
	await process_frame
	check(b._order_buttons.values().filter(func(x: Button) -> bool: return x.visible).size() == 5 and b._write.visible and b._beats.visible, "five orders, the papers and the beats of a machine gun")
	check(b._beats.get_global_rect().end.x <= b._pins.get_global_rect().position.x and b._bar.get_global_rect().end.x <= 1582.5, "and they fit too: the beats end at %d, the pins start at %d" % [b._beats.get_global_rect().end.x, b._pins.get_global_rect().position.x])
	await shot("21-bar-gun")
	# Twins: only in one of them the enemy has found the papers. Capt. Threll trusts nobody, so he does nothing with them.
	var texts: Array = [[], []]
	for i in 2:
		main.open("ostrel", 6)
		b = main._screen
		await ready_to_plan(b)
		var s := Satchel.new()
		s.place = 1
		s.carrier = 7
		s.found = i
		b.battle.satchels[0] = s
		b.battle.finds[1] = s if i == 1 else null
		for turn in 2:
			b._plan()
			await ready_to_plan(b)
			await tap(b.board.get_global_transform() * b.board.at(b.battle.unit(7).hex))
			texts[i].append(_readable(b))
			b._execute()
			b.board.running = false
			texts[i].append(_readable(b))
			b.board.clock = 99
			b.board.running = true
			await ready_to_plan(b)
	check(texts[0] == texts[1], "nothing on the screen tells that the enemy found your papers")
	# The enemy finds yours next to your scouts, and you find his.
	main.open("ostrel", 1)
	b = main._screen
	await ready_to_plan(b)
	foe = b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1)[0]
	foe.hex = b.battle.map.at(10, 7)
	b.battle.look()
	b.orders = {Battle.satcheler(0): Order.satchel(7, 1)}
	b.enemy_orders = {Battle.satcheler(1): Order.satchel(foe.id, 0)}
	b._refresh()
	check(not b._story.any(func(e: Dictionary) -> bool: return e.t == "papers") and "\n".join(b.forecast.lines).contains("find your papers"), "the forecast warns")
	b._execute()
	var mine := b._story.filter(func(e: Dictionary) -> bool: return e.t == "papers")
	check(b.battle.satchels[0].found == 1 and mine.size() == 1 and mine[0].side == 0, "you see that you find papers, and not that he does")
	b.board.running = false
	b.board.clock = Sound.when(b.board, mine[0]) + 0.4
	b.board.queue_redraw()
	await shot("21-find")
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._menu.visible and _readable(b).contains("We hold Ostrel with everything we have.") and _readable(b).contains(Sheet.WARNING), "the papers are on the table")
	await shot("21-found")
	await press(button(b._menu, "Done"))
	await shot("21-found-later")
	while b._state != "over":
		if b._state == "plan":
			b._execute()
			b.board.clock = 99
		await process_frame
	b._menu.hide()
	# Units were moved by hand above, so study a battle in which the scouts really drive to the enemy.
	var fresh := Battle.create(b.battle.data, 1)
	var flood := fresh.map.flood(fresh.unit(7).hex, false)
	var to: Unit = fresh.units.filter(func(u: Unit) -> bool: return u.side == 1)[0]
	var beside := Array(fresh.map.near.slice(to.hex * 6, to.hex * 6 + 6)).filter(func(h: int) -> bool: return h >= 0)
	beside.sort_custom(func(x: int, y: int) -> bool: return flood[0][x] < flood[0][y])
	b.history[0] = {"7": Order.along(BattleMap.route(flood[1], beside[0])).to_dict(), str(Battle.satcheler(0)): Order.satchel(7, 1).to_dict()}
	b._study()
	b._open_chapter(1)
	await wait(0.3)
	check(b._watch_label.text.contains("He believed your papers"), "studying tells it")
	await shot("21-study")


## A battle over an exit, played to the end by an AI through the same screen.
func _exits(id: String, seed_value: int) -> void:
	Weather.set_calm(true)
	main.open(id, seed_value)
	var draws := 0
	for i in 8:
		await RenderingServer.frame_post_draw
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	check(draws < 3000, "painting %s: %d draw calls" % [id, draws])
	var b: BattleScreen = main._screen
	var mine := b.battle.attacker() == 0
	await ready_to_plan(b)
	await wait(0.2)
	print("planning %s: %d draw calls" % [id, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	check(b._turn.text.ends_with("Your units out: 0. 3 more to win" if mine else "Enemy units out: 0. 3 more and you lose"), "the panel counts: " + b._turn.text.replace("\n", ", "))
	check(b.board.entries.size() == 1 and b.board.entries[0].hexes == b.battle.exits, "the exit is marked")
	await tap(b.board.get_global_transform() * b.board.at(b.battle.exits[0]))
	check(b._what.text.contains("exit. Units here"), "a tap on it explains it: " + b._what.text)
	await shot("11-%s" % id)
	var plan := ""
	var told := false
	while b._state != "over":
		if b._state == "plan":
			var ai := AI.new()
			b.orders = ai.plan(b.battle.view(0), 0, 7, plan)
			plan = ai.name
			b._refresh()
			if not told and b.forecast.outcomes.values().any(func(t: String) -> bool: return t.begins_with("Gets out")):
				told = true
				check(b._said.text.contains("out"), "the forecast says it: " + b._said.text)
				await shot("11-%s-forecast" % id)
			var before := b.battle.out
			b._execute()
			if b.battle.out > before:
				_halfway_out(b)
				await shot("11-%s-leaves-%d" % [id, b.battle.out])
				var gone := b.battle.units.filter(func(u: Unit) -> bool: return u.out)
				check(b._report.contains("got out") and gone.all(func(u: Unit) -> bool: return not b._snapshot().has(u.id) or u.side == 1), "the report: " + b._report)
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	check(b.battle.out > 0, "%d units got out" % b.battle.out)
	var lost := [0, 1].map(func(side: int) -> int: return b.battle.units.filter(func(u: Unit) -> bool: return u.side == side and not u.alive and not u.out).size())
	var text := " ".join(b._menu.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	check(text.contains("Units lost: %d of yours, %d of the enemy" % lost) and text.contains("got out"), "the result: " + text.replace("\n", " "))
	var panel := b._menu.get_global_rect()
	check(Array(b.battle.zone).all(func(z: int) -> bool: return not panel.grow(33).has_point(b.board.get_global_transform() * b.board.at(z))), "the exit is in view behind the result")
	await shot("11-%s-end" % id)
	b._menu.hide()
	b._study()
	b._open_chapter(b._chapters.find_custom(func(c: Dictionary) -> bool: return c.story.any(func(e: Dictionary) -> bool: return e.t == "out")))
	_halfway_out(b)
	await shot("11-%s-study" % id)


## The charge under a bridge: choosing where, sliding the clock along two turns, and the blast.
func _long_fuse() -> void:
	main.open("tessel", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var north: int = b.battle.charge.bridges[0]
	var south: int = b.battle.charge.bridges[1]
	var place := func(h: int) -> Vector2: return b.board.get_global_transform() * b.board.at(h)
	var clear := func() -> void: await wait(0.4)  # So two taps are no double tap.
	check(b._charge.visible and b.board.charge.hex == north, "the charge is on the map and has a button: " + b._charge.text)
	check(b.get_global_rect().encloses(b._charge.get_parent().get_global_rect()) and b._charge.get_global_rect().position.x > 700, "the buttons at the top fit")
	await shot("16-start")
	await press(b._charge)
	check(b.aiming == "charge" and b._fuse.is_visible_in_tree(), "the button opens the clock")
	check(b._fuse_buttons.all(func(x: Button) -> bool: return x.size.x >= Look.TOUCH and x.size.y >= Look.TOUCH), "every beat is large enough for a finger")
	check(b._fuse_buttons[-1].get_global_rect().end.x <= b._go.get_global_rect().position.x and b.get_global_rect().encloses(b._bar.get_global_rect()), "two turns fit in the bar")
	await shot("16-clock")
	await clear.call()
	await tap(place.call(south))
	check(b._fuse_order().target == south, "a tap on the other bridge moves it")
	await clear.call()
	await tap(place.call(north))
	var from := b._fuse_buttons[3].get_global_rect().get_center()
	var to := b._fuse_buttons[10].get_global_rect().get_center()
	mouse(from, true)
	check(b._fuse_order().start == 3, "a touch sets a beat")
	var beats := {}
	for s in range(1, 41):
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, s / 40.0)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(m)
		beats[b._fuse_order().start] = true
	mouse(to, false)
	await process_frame
	check(b._fuse_order().start == 10 and beats.size() >= 7, "sliding goes on to beat 4 of the next turn: %s" % [beats.keys()])
	check(b._charge.text == "Charge: next turn, beat 4", "the button says when: " + b._charge.text)
	check(b._said.text.begins_with("On the bridge then"), "it says who would be caught: " + b._said.text)
	check((BattleScreen.saved_game().draft["-3"] as Dictionary).start == 10.0, "it is in the save")
	await shot("16-next-turn")
	b.enemy_orders = {}
	var tank := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.kind == UnitType.TANK)[0] as Unit
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.battle.charge.clock == 4 and b._charge.text == "Charge: beat 4", "the clock runs: " + b._charge.text)
	await press(b._charge)
	check(not b._fuse.is_visible_in_tree() and b._what.text.contains("Nothing can stop"), "and can't be changed")
	await shot("16-runs")
	await press(b._charge)
	# Someone on the bridge and a friend beside it.
	tank.hex = north
	b.battle.look()
	b.enemy_orders = {tank.id: Order.hold()}
	b.assumed = {tank.id: Order.hold()}
	b._refresh()
	check("The bridge goes up on beat 4" in b.forecast.lines, "the forecast says it")
	await shot("16-forecast")
	b._execute()
	var blast: Dictionary = b._story.filter(func(e: Dictionary) -> bool: return e.t == "blast")[0]
	b.board.running = false
	for part: Array in [["before", -0.05], ["blast", 0.25], ["after", 0.75]]:
		b.board.clock = Sound.when(b.board, blast) + Board.BLAST * part[1] * b.board._beats[blast.beat - 1].pace
		b.board.queue_redraw()
		await wait(0.1)
		await shot("16-" + part[0])
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	check(not b._charge.visible and b.board.wreck == north and b._report.contains("the north bridge went up"), "the bridge is gone: " + b._report)
	await clear.call()
	b.board.selected = -1
	b._refresh()
	if b.board.token_at(north) < 0:
		await tap(place.call(north))
		check(b._what.text.begins_with("Wrecked bridge"), "a tap explains the wreck: " + b._what.text)
	await shot("16-wreck")


## All that the player can read or see on a battle screen, as text.
func _readable(b: BattleScreen) -> String:
	var words := b.find_children("*", "Label", true, false) + b.find_children("*", "Button", true, false)
	var seen := words.filter(func(c: Control) -> bool: return c.is_visible_in_tree()).map(func(c: Control) -> String: return c.text)
	var d := b.board
	return str([seen, d.tokens, d.entries, d.caches, d.notes, d.ghosts, d.depots, d.frames, d.story, d.fords, d.wades, d.length(), b._sound._due, b._traces.marks])


## The same battle twice, and only in one of them the enemy has other supplies and calls in units. In fog, so that
## the player can't see them arrive.
func _secrets() -> void:
	var twins: Array[BattleScreen] = []
	var texts: Array = [[], []]
	for i in 2:
		var b := BattleScreen.new()
		main.add_child(b)
		b.start("corvane", 200)
		twins.append(b)
		await ready_to_plan(b)
		b.enemy_orders.erase(Battle.buyer(1))
		b.battle.command[1] = 0  # With more units on their way the enemy may give other new orders halfway, by the rules.
		if i == 1:
			b.battle.pool[1] = 77
			b.enemy_orders[Battle.buyer(1)] = Order.buy(PackedInt32Array([UnitType.RIFLES, UnitType.RIFLES, UnitType.RIFLES, UnitType.MG]))
		b._on_supplies()
		b._refresh()
		texts[i].append(_readable(b))
		b._execute()
		b.board.running = false
		texts[i].append(_readable(b))
		b.board.clock = 99
		b.board.running = true
		await ready_to_plan(b)
		# With more units the enemy may choose another plan, and the radio and your scouts may tell that by the rules.
		b.enemy_plan = twins[0].enemy_plan
		b.read = twins[0].read
		b._refresh()
		b._on_supplies()
		texts[i].append(_readable(b))
	var foes := twins.map(func(b: BattleScreen) -> int: return b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.alive).size())
	check(foes[1] > foes[0] and twins[1].battle.coming.size() > 0, "the enemy called in units, and some wait: %s" % [foes])
	for n in 3:
		check(texts[0][n] == texts[1][n], "nothing on the screen tells it: " + ["planning", "playback", "the next turn"][n])
	for b in twins:
		b.queue_free()
	await process_frame


## A battle in which both sides call in units, through the real panel.
func _supplies() -> void:
	Weather.set_calm(true)
	main.open("corvane", 0)
	var draws := 0
	for i in 8:
		await RenderingServer.frame_post_draw
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	check(draws < 3000, "painting corvane: %d draw calls" % draws)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	await wait(0.2)
	print("planning corvane: %d draw calls" % RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	check(b._turn.text.contains("Enemy reinforcements are possible") and not b._said.text.contains("reinforcements"), "the warning has its own place")
	check(b._supplies.text == "Call in units: 40 supplies" and b.board.caches.size() == 3, "supplies and caches are visible")
	var panel_end: float = (b._objective.get_parent().get_parent() as Control).get_global_rect().end.x
	check(b._strip.get_global_rect().position.x > panel_end, "the buttons at the top leave %d pixels beside the panel" % (b._strip.get_global_rect().position.x - panel_end))
	await shot("13-supplies")
	await tap(b.board.get_global_transform() * b.board.at(b.battle.entry(0).area[0]))
	check(b._what.text.begins_with("Units you call in arrive here"), "a tap on the entry explains it")
	await wait(0.4)
	await tap(at(b, 12, 1))
	check(b._what.text.begins_with("Supply cache"), "a tap on a cache explains it: " + b._what.text)
	await press(b._supplies)
	await process_frame
	var small := b._shop.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.size.y < Look.TOUCH or x.size.x < Look.TOUCH)
	check(small.is_empty() and b._shop_rows.size() == 6, "six kinds of units, with buttons for a finger")
	var panel := b._shop.get_global_rect()
	check(b.get_global_rect().encloses(panel) and Array(b.battle.entry(0).area).all(func(h: int) -> bool: return not panel.has_point(b.board.get_global_transform() * b.board.at(h))), "the panel leaves the entry area in view")
	await shot("13-panel")
	await press(b._shop_rows[UnitType.TANK][3])
	check(b._supplies.text.contains("18 supplies") and b._shop_rows[UnitType.TANK][0].text.contains("can't afford") and b._shop_rows[UnitType.TANK][3].disabled, "one tank, and no more: " + b._shop_rows[UnitType.TANK][0].text)
	await press(b._shop_rows[UnitType.TANK][1])
	check(b.orders.is_empty() and b._supplies.text.contains("40 supplies"), "a choice can be taken back")
	for kind: int in [UnitType.RIFLES, UnitType.MG, UnitType.SCOUTS]:
		await press(b._shop_rows[kind][3])
	check(b._shop_text.text.contains("Only 10 of your units fit on the map, so 1 will wait"), "it says who waits: " + b._shop_text.text.replace("\n", " "))
	check(b.forecast.lines[0].contains("2 new units arrive, 1 waits for room"), "the forecast counts them: " + b.forecast.lines[0])
	await shot("13-panel-chosen")
	await press(b._shop_rows[UnitType.SCOUTS][1])
	await press(button(b._shop, "Done"))
	check(not b._shopping(), "the panel closes")
	await _secrets()
	await drag(b, [Vector2i(9, 4), Vector2i(10, 4), Vector2i(11, 4), Vector2i(12, 4)])
	b.board.selected = -1
	b._refresh()
	await shot("13-chosen")
	# Leaving and coming back.
	var save := BattleScreen.saved_game()
	main.open(save.map, int(save.seed), save)
	b = main._screen
	await ready_to_plan(b)
	check(Array(b._called()) == [UnitType.RIFLES, UnitType.MG] and b._supplies.text.contains("18 supplies"), "a saved battle keeps what was chosen")
	await execute(b)
	check(b._state == "watch" and not b._supplies.visible, "the button goes away while the turn plays")
	var took := b._story.filter(func(e: Dictionary) -> bool: return e.t == "cache")
	var came := b._story.filter(func(e: Dictionary) -> bool: return e.t == "arrive")
	check(took.size() == 1 and took[0].side == 0 and came.size() == 2, "a cache is taken and two units arrive")
	for e: Dictionary in took + [came[-1]]:
		b.board.running = false
		b.board.clock = Sound.when(b.board, e) + 0.6
		b.board.queue_redraw()
		await wait(0.1)
		await shot("13-" + e.t)
		print("playback corvane, %s: %d draw calls" % [e.t, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._report.contains("2 of your units came in from the west") and b._report.contains("you took 12 supplies"), "the report: " + b._report)
	check(b._supplies.text == "Call in units: 30 supplies" and b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.alive).size() == 10, "paid, and there")
	await shot("13-turn-2")
	var plan := ""
	while b._state != "over":
		if b._state == "plan":
			if b.battle.turn == 5:
				await shot("13-turn-5")
			var ai := AI.new()
			b.orders = ai.plan(b.battle.view(0), 0, 7, plan)
			plan = ai.name
			b._refresh()
			b._execute()
			b.board.clock = 99
		await process_frame
	print("corvane: enemy plans took at most %d ms, %d turns" % [b.thinking.max(), b.battle.turn - 1])
	await wait(0.2)
	await shot("13-end")
	b._menu.hide()
	b._study()
	var i := b._chapters.find_custom(func(c: Dictionary) -> bool: return c.story.any(func(e: Dictionary) -> bool: return e.t == "arrive" and e.token.side == 1))
	check(i >= 0, "studying shows what the enemy called in")
	if i >= 0:
		b._open_chapter(i)
		_halfway_out(b)
		await shot("13-study")


## Listening to the enemy's radio, pencilling in a word, and reading the truth afterwards.
func _codewords() -> void:
	DirAccess.remove_absolute("user://codebook.json")
	Weather.set_calm(true)
	main.open("millbrook", 0)
	await ready_to_plan(main._screen)
	check(not main._screen._strip.visible, "no radio in the practice battle")
	main.open("halden", 6)
	var b: BattleScreen = main._screen
	var who: String = b.battle.commander.name
	await ready_to_plan(b)
	check(who == "Capt. Threll" and b._strip.text == "Radio: nothing heard", "nobody listened before the first turn")
	await press(b._strip)
	check(b._reading() and button(b._codes, "Done") != null, "the strip opens the codebook")
	await shot("14-empty")
	await press(b._strip)
	check(not b._reading(), "and closes it")
	b._execute()  # Without orders, so the scouts stand still.
	check(b._strip.text == "Radio: nothing heard", "the playback of a turn doesn't tell the next word")
	b.board.clock = 99
	await ready_to_plan(b)
	var word := b._word_of(2)
	check(word in b.battle.commander.words.values() and b._strip.text == "Radio: " + word, "scouts that stood still hear a word: " + b._strip.text)
	check(not _readable(b).contains("%s: %s" % [word, Codewords.kind(b.battle.commander, b.enemy_plan)]), "the screen doesn't say what it means")
	await shot("14-heard")
	await press(b._strip)
	await shot("14-codebook")
	await press(button(b._codes, word))
	var small := b._codes.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.size.y < Look.TOUCH or x.size.x < Look.TOUCH)
	check(small.is_empty(), "every meaning has a button for a finger")
	await shot("14-meaning")
	await press(button(b._codes, "Advance"))
	check(button(b._codes, word + ": Advance") != null and b._strip.text == "Radio: %s, perhaps: Advance" % word, "a meaning is pencilled in: " + b._strip.text)
	await shot("14-pencilled")
	await press(button(b._codes, "Done"))
	var save := BattleScreen.saved_game()
	main.open(save.map, int(save.seed), save)
	b = main._screen
	await ready_to_plan(b)
	check(b._strip.text == "Radio: %s, perhaps: Advance" % word, "a continued battle has the same word and the same pencil")
	var scouts := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.kind == UnitType.SCOUTS)
	check(not scouts.is_empty(), "there are scouts to send")
	for u: Unit in scouts:
		for h in b.battle.map.near.slice(u.hex * 6, u.hex * 6 + 6):
			if h >= 0 and b.battle.map.step_cost(u.hex, h, u.type.foot) > 0 and b.battle.unit_at(h) == null:
				b.give(u, Order.along(PackedInt32Array([h])))
				break
	b._execute()
	b.board.clock = 0.5
	check(b._strip.text.begins_with("Radio: " + word), "the word stays while its turn plays")
	await press(b._strip)
	check(b._reading() and not b.board.running, "opening the codebook pauses the turn")
	await shot("14-paused")
	await press(b._strip)
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._strip.text == ("Radio: nothing heard" if not Codewords.listens(b.battle, 0) else "Radio: " + b._word_of(3)), "after scouting: " + b._strip.text)
	while b._state != "over":
		if b._state == "plan":
			b._execute()
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	check(not b._strip.visible, "no strip beside the result")
	var lie := Codewords.lie(b.battle.commander, b.battle.last_turn(), 6)
	b._menu.hide()
	b._study()
	var heard := 0
	for i in b._chapters.size():
		b._open_chapter(i)
		if b._word_of(i + 1) != "":
			heard += 1
			check(b._strip.text.ends_with(", a lie" if i + 1 == lie else ", which was: " + Codewords.kind(b.battle.commander, b.plans[i])), "turn %d: %s (%s)" % [i + 1, b._strip.text, b.plans[i]])
			await shot("14-study-%d" % (i + 1))
	check(heard > 1, "studying tells the truth about %d words" % heard)
	await press(b._strip)
	check(b._reading() and b._state == "study", "the codebook opens while studying")
	await shot("14-study-codebook")
	await press(button(b._codes, "Done"))
	await press(b._close)
	check(b._state == "over" and b._menu.visible, "and the result comes back")


func _cell(b: BattleScreen, h: int) -> Vector2i:
	return Vector2i(h % b.battle.map.width, h / b.battle.map.width)


## Orders for everyone to hurry to our own edge.
func _homeward(b: BattleScreen) -> void:
	for u in b.battle.units:
		if u.side != 0 or not u.alive or u.broken:
			continue
		var flood := b.battle.map.flood(u.hex, u.type.foot)
		var to := -1
		for h in b.battle.map.count:
			if b.battle.map.edge(0, h) and b.battle.unit_at(h) == null and flood[0][h] < BattleMap.FAR and (to < 0 or flood[0][h] < flood[0][to]):
				to = h
		if to >= 0 and to != u.hex:
			b.give(u, Order.along(BattleMap.route(flood[1], to), Order.RUSH))


## The telegram of Take Halden, its prize, and breaking off that battle.
func _telegram() -> void:
	Weather.set_calm(true)
	main.open("halden", 1)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	check(b.board.marks.map(func(m: Dictionary) -> String: return m.state) == ["?", "?", "?"], "three question marks from the start")
	check(range(3).all(func(i: int) -> bool: return free_of_panels(b, b.battle.prize_hex(i))), "in view")
	for i in 3:
		await wait(0.4)
		await tap(b.board.get_global_transform() * b.board.at(b.battle.prize_hex(i)))
		check(b._what.text.begins_with("Perhaps a ") and b._what.get_line_count() == 1 and b._what.get_theme_font("font").get_string_size(b._what.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x < b._what.size.x, "a tap says what it would bring: " + b._what.text)
	await shot("16-marks")
	b._on_menu()
	await process_frame
	check(button(b._menu, "Break off the battle (from turn 5)").disabled, "breaking off starts halfway")
	await shot("16-menu-early")
	b._on_menu()
	while b.battle.turn < 4:
		check(not is_instance_valid(b._telegram), "no telegram on turn %d" % b.battle.turn)
		b._execute()
		b.board.clock = 99
		await ready_to_plan(b)
	check(b._telegram == b._menu and b._menu.visible, "the telegram comes on turn 4")
	await shot("16-telegram-slides")
	await wait(1.0)
	var real := b.battle.prize_open()
	var panel := b._menu.get_global_rect()
	check(b.get_global_rect().encloses(panel) and not panel.has_point(b.board.get_global_transform() * b.board.at(real)), "it lies on the map beside the real one")
	check(b.board.marks.map(func(m: Dictionary) -> String: return m.state).count("crossed") == 2, "the other two are crossed out")
	await shot("16-telegram")
	await press(button(b._menu, "Understood"))
	check(not b._menu.visible, "and goes away")
	await shot("16-crossed-out")
	var near: Unit = null
	for u in b.battle.units:
		if u.side == 0 and u.type.barrage == 0 and (near == null or b.battle.map.flood(u.hex, u.type.foot)[0][real] / u.type.speed < b.battle.map.flood(near.hex, near.type.foot)[0][real] / near.type.speed):
			near = u
	await drag(b, [_cell(b, near.hex), _cell(b, real)])
	check(b.orders.has(near.id) and b.orders[near.id].path[-1] == real, "a unit goes there: " + near.name)
	while b.battle.prize_open() >= 0 and b.battle.turn < 7:
		b.enemy_orders = {}
		b._execute()
		if near.hex == real:
			b.board.running = false
			b.board.clock = b.board.length() - 1.2
			b.board.queue_redraw()
			await shot("16-taken")
		b.board.clock = 99
		await ready_to_plan(b)
	check(b.battle.prize_side == 0 and b._report.contains("you have the"), "the prize is ours: " + b._report)
	await shot("16-ours")
	check(b.battle.turn >= b.battle.halfway(), "halfway")
	await press(button(b, "Menu"))
	await shot("16-menu")
	await press(button(b._menu, "Break off the battle"))
	await shot("16-ask")
	await press(button(b._menu, "Break off the battle"))
	check(b.orders.has(Battle.quitter(0)) and BattleScreen.saved_game().draft.has(str(Battle.quitter(0))), "breaking off is an order, and saved")
	check(b._what.text.begins_with("You break off this turn") and b.forecast.lines[0].contains("must get out"), "the bar says so: %s / %s" % [b._what.text, b.forecast.lines[0]])
	await press(button(b, "Menu"))
	await press(button(b._menu, "Don't break off after all"))
	check(b.orders.is_empty() and b.board.entries.is_empty(), "it can be taken back")
	await press(button(b, "Menu"))
	await press(button(b._menu, "Break off the battle"))
	await press(button(b._menu, "Break off the battle"))
	_homeward(b)
	await shot("16-way-out")
	while b._state != "over":
		if b._state == "plan":
			if b.battle.leaver == 0:
				check(b._turn.text.contains("You broke off. %d more" % b.battle.to_save), "the panel counts: " + b._turn.text.replace("\n", ", "))
				_homeward(b)
				await shot("16-retreat")
			b.enemy_orders = {}
			b._execute()
			b.board.running = false
			b.board.clock = maxf(0.0, b.board.length() - 1.2)
			b.board.queue_redraw()
			await shot("16-leaving")
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	check(b.battle.withdrawn and b.battle.winner == 1 and (b._menu.find_children("*", "Label", true, false)[0] as Label).text == "Withdrawn in good order", "the result has its own name")
	await shot("16-end")
	b._menu.hide()
	b._study()
	check(b.board.marks.all(func(m: Dictionary) -> bool: return m.state == "?"), "studying starts with question marks again")
	b._open_chapter(3)
	check(b.board.marks.any(func(m: Dictionary) -> bool: return m.state == "real"), "and shows the telegram on turn 4")


## What the radio post reports: that something moves, not what.
func _radio_post() -> void:
	main.open("halden", 300)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	b.battle.reports[0] = 1
	var foe: Unit = null
	for u in b.battle.units:
		if u.side == 1 and u.type.foot and not b.battle.known[0].has(u.id):
			foe = u
	for h in b.battle.map.near.slice(foe.hex * 6, foe.hex * 6 + 6):
		if h >= 0 and b.battle.map.step_cost(foe.hex, h, true) > 0 and b.battle.unit_at(h) == null:
			b.enemy_orders = {foe.id: Order.along(PackedInt32Array([h]))}
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.board.tokens.has(foe.id) and b.board.tokens[foe.id].told, "a unit that moved is on the map")
	b.board.selected = foe.id
	b._refresh()
	check(b._name.text == "Unknown unit" and b.board.notes.any(func(n: Dictionary) -> bool: return n.text == "On the radio"), "without its kind")
	await shot("16-radio")


## Stops the playback where units are on their way out.
func _halfway_out(b: BattleScreen) -> void:
	b.board.running = false
	b.board.clock = maxf(0.0, b.board.length() - 1.6)
	b.board.queue_redraw()


# --- The campaign ---


## One finger from here to there on the map of the campaign, over the places in between.
func march_drag(points: Array) -> void:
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


func front_state(f: FrontScreen, wanted: Array) -> void:
	while f.state not in wanted or (f.state == "plan" and f._task >= 0):
		await process_frame


## Everything on the campaign screen that a player can read.
func _front_words(f: FrontScreen) -> String:
	return "\n".join((f.find_children("*", "Label", true, false) + f.find_children("*", "Button", true, false)).filter(func(c: Control) -> bool: return c.is_visible_in_tree()).map(func(c: Control) -> String: return c.text))


func _small_buttons(f: Control) -> Array:
	return f.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and (b.size.y < Look.TOUCH or b.size.x < Look.TOUCH))


## The first week of a campaign by hand: every order, taken back, split and joined.
func _front_orders(f: FrontScreen) -> void:
	var map := f.map
	var c := f.campaign
	check(map._roads.values().all(func(r: PackedVector2Array) -> bool: return r.size() > 8), "every link has a painted road")
	var view := c.front.view(0)
	check(map._cards.keys().all(func(id: int) -> bool: return id < 100 or not view.column(id).is_empty()), "only columns in sight are on the map")
	var spots := map._cards.values().map(func(x: Dictionary) -> Rect2: return x.rect)
	check(spots.all(func(r: Rect2) -> bool: return r.size.y >= Look.TOUCH and f.get_global_rect().encloses(r) and spots.all(func(o: Rect2) -> bool: return o == r or not o.intersects(r))), "columns are large enough for a finger, and apart")
	await shot("15-week-1")
	await march_drag([map.card(0).get_center(), map.place(0)])
	check(Array(c.orders.get(0, [])) == [0], "a drag to the next region is an order")
	await march_drag([map.card(0).get_center(), map.place(5)])
	check(not c.orders.has(0) and f._said.text.begins_with("Too far"), "too far says why: " + f._said.text)
	await shot("15-too-far")
	await march_drag([map.card(0).get_center(), map.place(1)])
	check(not c.orders.has(0) and f._said.text.contains("tanks and scouts"), "two links on foot: " + f._said.text)
	await march_drag([map.card(2).get_center(), map.place(0), map.place(1)])
	check(Array(c.orders.get(2, [])) == [0, 1], "tanks go two links, over the region that the finger came through")
	await march_drag([map.card(2).get_center(), map.place(4), map.place(1)])
	check(Array(c.orders.get(2, [])) == [4, 1], "or over the other one")
	await shot("15-orders")
	await press(button(f, "Stay here"))
	check(not c.orders.has(2), "Stay here takes an order back")
	await march_drag([map.card(2).get_center(), map.place(4)])
	await march_drag([map.card(2).get_center(), map.place(4), map.place(3)])
	check(not c.orders.has(2), "and so does dragging it back")
	await tap(map.card(0).get_center())
	check(f._said.text.contains("can choose what to learn") or not f.tip.is_empty() or f._what.text.contains("Drag it"), "the screen says who can learn something")
	await press(button(f, "1st Rifles"))
	await shot("15-units")
	check(_fits(f._what) and _fits(f._said) and f._what.text.begins_with("Raiders: ") and f._said.text.begins_with("Diggers: "), "two paths, each in a line that fits: " + f._what.text)
	await press(button(f, "Diggers"))
	check(c.veteran("1st Rifles")[4] == "diggers" and c.front.columns[0].units[0][4] == "", "a tap chooses one")
	await press(button(f, "Raiders"))
	check(c.veteran("1st Rifles")[4] == "raiders", "and until the march another")
	await shot("15-learned")
	check(_small_buttons(f).is_empty(), "every button is large enough for a finger")
	await press(button(f, "1st Rifles"))
	await press(button(f, "1st Mortars"))
	await press(button(f, "New column"))
	check(f._said.text == "A column has at least 2 units", "splitting off one unit is refused: " + f._said.text)
	await press(button(f, "1st Mortars"))
	await press(button(f, "1st Rifles"))
	await press(button(f, "Join a column"))
	check((c.mine.column(2).units as Array).size() == 3 and (c.mine.column(0).units as Array).size() == 2, "but it can join the tanks")
	check((c.front.column(2).units as Array).size() == 2, "and the enemy's view of the week doesn't know")
	await shot("15-joined")
	await tap(map.card(2).get_center())
	await press(button(f, "1st Rifles"))
	await press(button(f, "Join a column"))
	check((c.mine.column(0).units as Array).size() == 3, "and go back")
	# The fullest bar: four units, one of them a machine gun that can choose, and an order.
	var units: Array = c.mine.column(0).units
	units.append((units[1] as Array).duplicate())
	units[-1][1] = "9th Machine gun"
	c.orders[0] = PackedInt32Array([0])
	await tap(map.card(0).get_center())
	await press(button(f, "1st Machine gun"))
	await process_frame
	var last := f.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.is_visible_in_tree() and x.position.x > 0).reduce(func(m: float, x: Button) -> float: return maxf(m, x.get_global_rect().end.x), 0.0) as float
	check(button(f, "Watchmen") != null and button(f, "Join a column") != null and last <= 1582.5, "four units and two paths fit in the bar: it ends at %d of 1582" % last)
	await shot("15-full")
	units.pop_back()
	c.orders.erase(0)
	for f2: Front in [c.front, c.mine]:
		Campaign._find(f2, "1st Tanks")[3] = 2
	await tap(map.place(5))
	await tap(map.card(2).get_center())
	await press(button(f, "1st Tanks"))
	check(f._what.text.begins_with("Breakers: ") and _fits(f._what) and _fits(f._said), "tanks choose too: " + f._what.text)
	await press(button(f, "Hunters"))
	check(c.veteran("1st Tanks")[4] == "hunters", "and learn")
	await shot("15-tanks")
	for f2: Front in [c.front, c.mine]:
		Campaign._find(f2, "1st Tanks")[3] = 0
	c.veteran("1st Tanks")[4] = ""
	await tap(map.place(5))
	var far := map._cards.keys().filter(func(id: int) -> bool: return id >= 100)
	if not far.is_empty():
		await tap(map.card(far[0]).get_center())
		check(f._name.text == "Enemy column", "an enemy column tells what it is: " + f._what.text)
	for r: int in [4, 5]:
		await tap(map.place(r))
		await shot("15-region-%d" % r)
		check(f._name.text == c.front.region_name(r) and f._what.get_theme_font("font").get_string_size(f._what.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x <= f._what.size.x, "a region tells what it is worth, and it fits: " + f._what.text)
	await tap(map.place(5))


## Plays the battle that is open to its end, with an AI in the player's chair. leave: goes away after the first turn, and comes back.
func _front_battle(f: FrontScreen, leave: bool) -> FrontScreen:
	var b := f.battle
	var r := f.campaign.led
	await ready_to_plan(b)
	var left := f.campaign.front.columns_in(r, 0).reduce(func(sum: int, c: Dictionary) -> int: return sum + (c.units as Array).size(), 0) as int
	var here := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0).size() + b.battle.coming.reduce(func(sum: int, g: Dictionary) -> int: return sum + ((g.units as Array).size() if g.side == 0 else 0), 0) as int
	check(here == left, "exactly the units that got there: %d" % here)
	await shot("15-battle-%d" % f.campaign.front.week)
	var plan := ""
	while b._state != "over":
		if b._state == "plan":
			if leave and b.battle.turn == 2:
				leave = false
				var single := saved_text()
				b._on_menu()
				check(button(b._menu, "Start this battle again") == null, "a battle of the campaign can't be started again")
				await press(button(b._menu, "Leave"))
				check(f.battle == null and f.state == "choose" and button(f, "Continue the battle") != null, "leaving a battle goes back to the map")
				await shot("15-left")
				f._leave.pressed.emit()
				await process_frame
				main.home()
				await shot("15-home")
				await press(button(main, "The long front"))
				await press(button(main, "Continue, week"))
				f = main._screen
				await wait(0.1)
				await press(button(f, "Continue the battle"))
				b = f.battle
				await ready_to_plan(b)
				check(b.battle.turn == 2 and b.battle.data.name == f.campaign.front.region_name(r), "and it continues where it was")
				check(saved_text() == single, "a single battle and its save are left alone")
			var ai := AI.new()
			b.orders = ai.plan(b.battle.view(0), 0, 7, plan)
			plan = ai.name
			b._execute()
			b.board.clock = 99
		await process_frame
	await wait(0.2)
	check(not r in f.campaign.front.fights and not FileAccess.file_exists(Campaign.BATTLE), "the result is in the campaign at once")
	await shot("15-battle-end-%d" % r)
	check(HisFile.from_dict(BattleScreen.stored(Campaign.FILES).get(f.campaign.commander().name, {})).pages == f.campaign.file.pages, "what his troops saw is saved: %s, now %s" % [b.habits.marks, f.campaign.file.pages])
	await press(button(b._menu, "Back to the campaign"))
	return f


## The folder with what the enemy commander wrote down: empty, and with everything he can know.
func _his_file(f: FrontScreen) -> void:
	await press(button(f, "His file on you"))
	check(_front_words(f).contains("Nothing yet"), "his file starts empty")
	await shot("15-file-empty")
	await press(button(f, "Close the file"))
	f.campaign.file = HisFile.from_dict({"pace": ["late", "early", "early", "early", "early"], "groups": ["one", "two", "two", "one"], "lead": ["tanks", "tanks", "tanks", "tanks", "infantry"]})
	f.campaign.write_down({})
	await press(button(f, "His file on you"))
	var folder := f._open.get_child(0) as Control
	check(f.get_global_rect().encloses(folder.get_global_rect()), "the folder fits on the screen")
	check(_front_words(f).count("He is sure") == 2 and _front_words(f).count("TANKS") == 4, "all his stamps, and what he is sure of")
	check(_small_buttons(f._open).is_empty(), "its button is large enough")
	await shot("15-file")
	f.back()
	await process_frame
	check(not is_instance_valid(f._open) and f.is_inside_tree(), "the back button closes only the folder")


func _front() -> void:
	DirAccess.remove_absolute(Campaign.FILES)
	DirAccess.remove_absolute(Campaign.SAVE)
	DirAccess.remove_absolute(Campaign.BATTLE)
	# A single battle waits in its own save meanwhile.
	main.open("millbrook", 0)
	await ready_to_plan(main._screen)
	main._screen.give(main._screen.battle.unit(0), Order.hold(0))
	main.home()
	await shot("15-start")
	await press(button(main, "The long front"))
	await shot("15-page")
	await press(button(main, "Start the campaign"))
	check(main._screen is FrontScreen, "a campaign starts")
	main._campaign(Campaign.begin(FRONT_SEED))
	var f: FrontScreen = main._screen
	await front_state(f, ["plan"])
	await _front_orders(f)
	f.back()
	await press(button(main, "Start again"))
	await shot("15-ask")
	await press(button(main._ask, "Cancel"))
	check(Campaign.resume().front.seed_value == FRONT_SEED, "it asks before a campaign is given up")
	await press(button(main, "Continue, week 1"))
	f = main._screen
	await _his_file(f)
	var weeks := 0
	var led := 0
	var others := 0
	var stopped := false
	while true:
		await front_state(f, ["plan", "choose", "compute", "report"])
		var c := f.campaign
		match f.state:
			"plan":
				weeks += 1
				check(c.front.week == weeks, "week %d. %s" % [weeks, f._said.text])
				var foes := f.map._cards.values().filter(func(x: Dictionary) -> bool: return x.column.side == 1).map(func(x: Dictionary) -> int: return x.column.id)
				check(foes.all(func(id: int) -> bool: return c.front.column(id).at in c.front.in_sight(0)), "%d enemy columns in sight" % foes.size())
				var plan := FrontAI.new().plan(c.mine.view(0), 0, 5, f.tip)
				for id: int in plan:
					if not (plan[id] as PackedInt32Array).is_empty():
						await march_drag([f.map.card(id).get_center()] + Array(plan[id]).map(f.map.place))
						check(c.orders.get(id) == plan[id], "a drag sends column %d to %s" % [id, c.front.region_name(plan[id][-1])])
				await shot("15-plan-%d" % weeks)
				var go := f._go.get_global_rect().get_center()
				await tap(go)
				check(f.state == "plan" and f._said.text.begins_with("Keep the button"), "a short tap doesn't execute the week")
				mouse(go, true)
				await wait(0.6)
				mouse(go, false)
				while f.state == "answer":
					await process_frame
				check(f.state == "watch", "holding it does")
				while f.map.clock >= 0 and f.map.clock < FrontMap.MARCH * 0.5:
					await process_frame
				await shot("15-march-%d" % weeks)
			"choose":
				var fights := c.front.fights.duplicate()
				if fights.size() > 1:
					await tap(f.map.place(fights[1]))
					check(f._region == fights[1], "a tap on a region chooses its battle")
				await shot("15-choose-%d" % weeks)
				check(f._what.get_theme_font("font").get_string_size(f._what.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x <= f._what.size.x, "the briefing fits: " + f._what.text)
				if c.front.attacker(f._region) == 0 and c.front.task(f._region) == "take" and not c.file.convictions().is_empty():
					check(f._what.text.contains(c.commander().name + " expects"), "and says what he counts on")
				check(_small_buttons(f).is_empty(), "the buttons are large enough")
				others += fights.size() - 1
				await press(button(f, "Lead this battle"))
				led += 1
				f = await _front_battle(f, led == 1)
			"compute":
				var start := Time.get_ticks_msec()
				var frames := 0
				var region := f._auto.region
				# Once, the game is stopped in the middle: the save is as it was before the result.
				if not stopped:
					stopped = true
					# It is over too soon for a picture, so hold the screen still.
					f.set_process(false)
					await shot("15-computer")
					check(f._progress.is_visible_in_tree() and f._what.text.contains("The computer fights"), "it says that the computer fights, and how far it is")
					var before := FileAccess.get_file_as_string(Campaign.SAVE)
					var fought := AutoBattle.new(c.front.copy(), region)
					fought.play()
					f.back()
					await process_frame
					FileAccess.open(Campaign.SAVE, FileAccess.WRITE).store_string(before)
					main.front()
					await process_frame
					await press(button(main, "Continue, week"))
					f = main._screen
					while region in f.campaign.front.fights:
						await process_frame
					var ends := f.campaign.front.events.filter(func(e: Dictionary) -> bool: return e.t == "battle" and e.region == region)
					check(ends.size() == 1 and ends[0].won == fought.won, "a stopped battle of the computer starts again, with the same result")
					continue
				while f._auto != null and f._auto.region == region:
					frames += 1
					await process_frame
				print("the computer's battle at %s took %d ms, with %d frames meanwhile" % [c.front.region_name(region), Time.get_ticks_msec() - start, frames])
				check(not region in f.campaign.front.fights, "its result is in the campaign")
			"report":
				await wait(0.1)
				await shot("15-report-%d" % weeks)
				var text := _front_words(f)
				print("report: " + text.replace("\n", " | "))
				check(f.get_global_rect().encloses(f._panel.get_global_rect()), "the report fits on the screen")
				if c.front.winner >= 0:
					break
				await press(button(f, "Plan week"))
	check(weeks >= 2 and led >= 1 and others >= 1, "%d weeks, %d battles led, %d by the computer" % [weeks, led, others])
	check(f.campaign.front.winner >= 0 and ("Victory" if f.campaign.front.winner == 0 else "Defeat") in _front_words(f), "it ends with a clear result")
	f.back()
	await process_frame
	check(button(main, "See how it ended") != null, "the end waits until it has been read")
	await press(button(main, "See how it ended"))
	await press(button(main._screen, "Back to the start"))
	check(Campaign.resume() == null and button(main, "Start the campaign") != null, "after that a new campaign can start")
	check(BattleScreen.saved_game().map == "millbrook", "and the single battle is still there")


## Tanks behind the enemy's back at Halden: its units are cut off and surrender, and then the same happens to ours.
func _cut_off() -> void:
	main.open("halden", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var mine := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0)
	var foes := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1)
	var tank := mine.filter(func(u: Unit) -> bool: return u.kind == UnitType.TANK)[0] as Unit
	await tap(b.board.get_global_transform() * b.board.at(tank.hex))
	var home := b.board.way_home
	check(home.size() > 1 and home[0] == tank.hex and b.battle.map.edge(0, home[-1]), "a selected unit shows its way home")
	await shot("14-way-home")
	# The tanks have come around over the north, and the enemy only has its rifles and machine guns left in the west.
	tank.hex = b.battle.map.at(20, 7)
	tank.facing = 3
	for u: Unit in foes:
		if u.hex % b.battle.map.width > 16 or u.type.vehicle:
			u.hex = b.battle.map.at(22, 1 + u.id % 3)
	var scouts := mine.filter(func(u: Unit) -> bool: return u.kind == UnitType.SCOUTS)[0] as Unit
	scouts.hex = b.battle.map.at(11, 6)
	b.battle.look()
	b.orders = {}
	b.enemy_orders = {}
	b.board.selected = -1
	b._plan()
	await ready_to_plan(b)
	b.enemy_orders = {}
	await drag(b, [Vector2i(20, 7), Vector2i(19, 7), Vector2i(18, 7)])
	b.board.selected = -1
	b._refresh()
	check(Array(b.forecast.lines).any(func(l: String) -> bool: return l.begins_with("You cut off")), "the forecast says that it cuts them off: %s" % b.forecast.lines)
	await shot("14-forecast")
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	var cut := foes.filter(func(u: Unit) -> bool: return u.alive and u.cut > 0 and b.board.tokens.has(u.id))
	check(cut.size() >= 2 and cut.all(func(u: Unit) -> bool: return b.board.tokens[u.id].cut), "%d enemies are cut off, with a broken ring" % cut.size())
	b.board.selected = cut[0].id
	b._refresh()
	check(b._info.text.contains("cut off") and b._said.text.contains("it surrenders"), "the bar explains it: " + b._said.text)
	await shot("14-enemy-cut-off")
	b.board.selected = -1
	cut[0].broken = true
	cut[0].suppression = 16
	cut[0].strength = Unit.MAX_STRENGTH
	for u: Unit in mine:
		if u != tank:
			u.hex = b.battle.map.at(1 + u.id % 3, 10 + u.id / 3)  # Nobody shoots it first.
	tank.facing = 0
	b.enemy_orders = {}
	b._execute()
	var gave := b._story.filter(func(e: Dictionary) -> bool: return e.t == "surrender")
	check(gave.size() > 0 and b._report.contains("surrendered"), "a broken one surrenders: " + b._report)
	if not gave.is_empty():
		b.board.running = false
		b.board.clock = Sound.when(b.board, gave[0]) + 0.6
		b.board.queue_redraw()
		await shot("14-surrender")
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	# An enemy that nobody sees stands on the road behind ours.
	main.open("orrin", 200)
	b = main._screen
	await ready_to_plan(b)
	mine = b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0)
	mine[0].cut = 1
	mine[0].shut = b.battle.map.at(4, 6)
	b.board.selected = mine[0].id
	b._refresh()
	check(b.board.shut == PackedInt32Array([mine[0].shut]) and b.board.way_home.is_empty(), "it says about where the way is closed")
	await shot("14-cut-off")


## Old Pell and Ines Tarn on the Orrin: who comes along, with whom, a ford, an officer, and a save in between.
func _specialists() -> void:
	main.battles()
	main._show_battle("orrin")
	main._choose("summer")
	await wait(0.3)
	check(main._along.text.contains("Old Pell or Ines Tarn") and main._along.text.contains("The enemy has Ines Tarn"), "the briefing names them: " + main._along.text)
	await shot("17-briefing")
	main._choose("winter")
	check(not main._along.text.contains("Pell"), "no ferryman over ice: " + main._along.text)
	main.open("orrin", 1)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var map := b.battle.map
	var cell := func(c: int, r: int) -> int: return map.at(c, r)
	var guide := b.battle.unit_at(cell.call(9, 4), 0)
	var rest := func() -> void: await wait(0.4)  # So two taps are no double tap.
	check(b._aide.visible and b._aide.size.y >= Look.TOUCH, "he has a button: " + b._aide.text)
	check(b.get_global_rect().encloses(b._aide.get_parent().get_global_rect()) and b._aide.get_global_rect().position.x > 420, "the buttons at the top fit")
	check(b._what.text.contains("Old Pell"), "the bar tells that he comes along: " + b._what.text)
	check(b._weather.text.contains("Ines Tarn is with them"), "and who the enemy has: " + b._weather.text)
	await shot("17-start")
	await press(b._aide)
	check(b._people.is_visible_in_tree() and b._people.get_child_count() == 2, "you can choose who comes along")
	check(b._people.get_children().all(func(x: Button) -> bool: return x.size.y >= Look.TOUCH), "with buttons for a finger")
	check(b.get_global_rect().encloses(b._people.get_global_rect()), "that fit on the screen")
	await press(b._people.get_child(1))
	check(b._specialist().name() == "Ines Tarn" and b._name.text == "Ines Tarn", "Ines Tarn")
	await shot("17-who")
	await press(b._people.get_child(0))
	await tap(at(b, 9, 4))
	check(b._specialist().name() == "Old Pell" and b._specialist().unit == guide.id, "a tap on a foot unit sends him there")
	check(b.board.tokens[guide.id].has("aide") and b.board.tokens.values().filter(func(t: Dictionary) -> bool: return t.has("aide")).size() == 1, "his portrait is on its base, and nowhere else")
	await shot("17-pell")
	await press(b._aide)
	await drag(b, [Vector2i(9, 4), Vector2i(10, 4), Vector2i(11, 4)])
	b.enemy_orders = {}
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	await rest.call()
	await drag(b, [Vector2i(11, 4), Vector2i(12, 4), Vector2i(13, 4)])
	check(not b.orders.has(guide.id) or not cell.call(12, 4) in b.orders[guide.id].path, "no way into the river without him")
	await rest.call()
	await tap(at(b, 11, 4) + b.board.get_global_transform().basis_xform(Board.FACE))
	check(b.aiming == "specialist" and b.board.reach.has(cell.call(12, 4)), "a tap on the portrait lights the river next to them")
	await shot("17-where")
	await rest.call()
	await tap(at(b, 12, 4))
	check(b._act_hex() == cell.call(12, 4) and b.board.fords.size() == 1, "a tap there makes a ford")
	await press(b._aide)
	await drag(b, [Vector2i(11, 4), Vector2i(12, 4), Vector2i(13, 4)])
	check(b.order_of(guide).path == PackedInt32Array([cell.call(12, 4), cell.call(13, 4)]), "now the arrow goes through: %s" % [b.order_of(guide).path])
	await shot("17-ford")
	await press(b._aide)
	await rest.call()
	await tap(at(b, 12, 4))
	check(b._act_hex() < 0 and not b.orders.has(guide.id), "taking it back takes the order through the river back")
	await rest.call()
	await tap(at(b, 12, 4))
	await press(b._aide)
	await drag(b, [Vector2i(11, 4), Vector2i(12, 4), Vector2i(13, 4)])
	check(b._aide.text.contains("this turn"), "the button says so: " + b._aide.text)
	var saved := BattleScreen.saved_game()
	b.board.selected = -1
	b._refresh()
	var tokens := str(b.board.tokens)
	main.open("orrin", 1, saved)
	b = main._screen
	await ready_to_plan(b)
	check(str(b.board.tokens) == tokens and b.board.fords.size() == 1 and b._specialist().unit == guide.id, "a continued battle is the same")
	b.enemy_orders = {}
	b._execute()
	check(b.board.wades.filter(func(w: Array) -> bool: return not w.is_empty()).size() == 6, "the ford is there for all six beats")
	b.board.running = false
	b.board.clock = b.board._beats[4].from + 0.01
	b.board.queue_redraw()
	await wait(0.1)
	await shot("17-wading")
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	check(b.battle.unit(guide.id).hex == cell.call(13, 4), "they are across")
	check(b._aide.text.contains("done") and b._aide.disabled and b.board.fords.is_empty(), "and he has done his act: " + b._aide.text)
	await shot("17-across")
	await _officers()


## We take an officer, and they take one of ours.
func _officers() -> void:
	main.open("orrin", 0)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var map := b.battle.map
	var tarn := Specialist.index("tarn")
	var mine := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.kind == UnitType.RIFLES)
	var foe := b.battle.unit_at(map.at(14, 3), 1)
	for u in b.battle.units:
		if u.side == 1 and u != foe:
			u.hex = map.at(23, 15 - u.id % 4)
			u.facing = 0
	b.battle.known[0].clear()
	b.read = {}
	foe.facing = 3
	mine[0].hex = map.at(16, 3)
	mine[0].facing = 3
	b.battle.look()
	b.orders[Battle.helper(0)] = Order.specialist(tarn, mine[0].id)
	b._refresh()
	await press(b._aide)
	check(b.board.reach.has(foe.hex), "an enemy with an officer to take lights up")
	await shot("17-tarn")
	await tap(b.board.get_global_transform() * b.board.at(foe.hex))
	check(b._act_hex() == foe.hex and b._said.text.contains("behind that enemy"), "a tap chooses it: " + b._said.text)
	await press(b._aide)
	await drag(b, [Vector2i(16, 3), Vector2i(15, 3)])
	check(b.forecast.outcomes.get(foe.id, "").begins_with("Loses its officer"), "the forecast has it: %s" % [b.forecast.outcomes.get(foe.id, "")])
	await shot("17-officer")
	b.enemy_orders = {foe.id: Order.hold(3)}
	b._execute()
	b.board.running = false
	b.board.clock = b.board.length() - 0.3
	b.board.queue_redraw()
	await wait(0.1)
	await shot("17-taken")
	b.board.running = true
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._report.contains("lost its officer") and b.battle.leaderless(b.battle.unit(foe.id)), "the report tells it: " + b._report)
	# Now theirs, from a unit that comes from behind.
	var ours: Unit = mine[1]
	var hidden := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.alive and u.type.foot and u != foe)[0] as Unit
	for u in b.battle.units:
		if u.side == 0 and u != ours:
			u.hex = map.at(0, 1 + b.battle.units.find(u))
	ours.hex = map.at(9, 5)
	ours.facing = 0
	hidden.hex = map.at(7, 5)
	b.battle.specialists[1].unit = hidden.id
	b.battle.look()
	b._refresh()
	b.enemy_orders = {Battle.helper(1): Order.specialist(tarn, hidden.id, ours.hex), hidden.id: Order.along(PackedInt32Array([map.at(8, 5)]))}
	b.orders = {ours.id: Order.hold(0)}
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	check(b._report.contains("%s lost its officer" % ours.name), "the report tells that ours lost it: " + b._report)
	await tap(at(b, 9, 5))
	check(b._what.text.contains("Its officer is gone"), "a tap on it says why it gets no order: " + b._what.text)
	await drag(b, [Vector2i(9, 5), Vector2i(10, 5)])
	check(not b.orders.has(ours.id), "and it gets none")
	await shot("17-ours")


## The same battle twice, and only in one of them the enemy has its specialist with another unit.
func _whose_unit() -> void:
	var twins: Array[BattleScreen] = []
	var texts: Array = [[], []]
	for i in 2:
		var b := BattleScreen.new()
		main.add_child(b)
		b.start("orrin", 0)
		twins.append(b)
		await ready_to_plan(b)
		var foot := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1 and u.type.foot)
		b.enemy_orders = {Battle.helper(1): Order.specialist(Specialist.index("tarn"), foot[i].id)}
		b._refresh()
		texts[i].append(_readable(b))
		b._execute()
		b.board.running = false
		texts[i].append(_readable(b))
		b.board.clock = 99
		b.board.running = true
		await ready_to_plan(b)
		b.enemy_plan = twins[0].enemy_plan
		b.read = twins[0].read
		b._refresh()
		texts[i].append(_readable(b))
	check(twins[0].battle.specialists[1].unit != twins[1].battle.specialists[1].unit, "he is with another unit")
	for n in 3:
		check(texts[0][n] == texts[1][n], "nothing on the screen tells it: " + ["planning", "playback", "the next turn"][n])
	for b in twins:
		b.queue_free()
	await process_frame


## The place of a hex on the screen where you choose your units.
func spot(f: ForceScreen, c: int, r: int) -> Vector2:
	return f.board.get_global_transform() * f.board.at(f._battle.map.at(c, r))


func plus(f: ForceScreen, type: String, times: int = 1) -> void:
	for i in times:
		await press(f._cells[type][2])


## Choosing units and placing them, keeping them as a favourite, and playing with them.
func _force() -> void:
	DirAccess.remove_absolute("user://forces.json")
	await press(button(main, "Battles"))
	await press(button(main, "Choose your force"))
	check(main._shown == ["halden", "ostrel"], "the battles for which you choose your units")
	await press(main._rows[0])
	await press(main._choices["rain"])
	await wait(0.2)
	await shot("20-menu")
	await press(button(main, "Choose your units"))
	check(main._screen is ForceScreen, "the page to choose your units")
	main.back()
	await process_frame
	check(main._page == "battles" and main._kind == "Choose your force", "back goes to the list")
	main.choose_force("halden", 100)
	var f: ForceScreen = main._screen
	await wait(0.6)
	check(f._battle.conditions.id == "rain" and f._battle.commander.name == "Col. Varrick", "you know the weather and the commander: " + f._battle.commander.name)
	check(f._start.disabled and f._status.text.contains("at least 6"), "no start without units")
	await plus(f, "tank", 2)
	await plus(f, "atgun")
	await plus(f, "mg")
	await plus(f, "rifles", 2)
	check(f._types().size() == 6 and f._cells["tank"][2].disabled and not f._cells["scouts"][2].disabled, "with 10 left only what you can pay for: " + f._status.text)
	await plus(f, "rifles")
	await plus(f, "scouts")
	check(f._types().size() == 7 and f._status.text.begins_with("0 supplies"), "what costs too much is not added")
	await press(f._cells["rifles"][0])
	await plus(f, "scouts")
	check(f._types().count("scouts") == 1 and not f._start.disabled, "minus gives the supplies back")
	var tank: Array = f.force[0].duplicate()
	mouse(spot(f, tank[1], tank[2]), true)
	for step in range(1, 9):
		var m := InputEventMouseMotion.new()
		m.position = spot(f, tank[1], tank[2]).lerp(spot(f, 9, 5), step / 8.0)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(m)
	await shot("20-drag")
	mouse(spot(f, 9, 5), false)
	await process_frame
	check(f.force[0] == ["tank", 9, 5], "a unit goes where you drag it")
	var other: Array = f.force[1].duplicate()
	await tap(spot(f, other[1], other[2]))
	check(f.board.selected == 1, "a tap selects a unit")
	await tap(spot(f, 9, 5))
	check(f.board.selected == 0, "a tap on another unit selects that one")
	await tap(spot(f, 6, 10))
	check(f.force[0] == ["tank", 6, 10], "a tap in the area moves the selected unit")
	await tap(spot(f, 6, 10))
	await tap(spot(f, 12, 9))
	check(f.force[0] == ["tank", 6, 10], "not outside the area")
	await shot("20-choose")
	var small := f.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.size.y < Look.TOUCH or b.size.x < Look.TOUCH)
	check(small.is_empty(), "every button is large enough for a finger")
	check(f._start.get_global_rect().end.x <= 1600 and f._start.size.x > 120, "the bar fits on the screen")
	await press(button(f, "Favourites"))
	var field := f._menu.find_children("*", "LineEdit", true, false)[0] as LineEdit
	check(button(f._menu, "Keep").disabled, "a favourite needs a name")
	field.grab_focus()
	for letter in "Mud":
		var e := InputEventKey.new()
		e.unicode = letter.unicode_at(0)
		e.pressed = true
		root.push_input(e)
	await press(button(f._menu, "Keep"))
	check(f._favourites.names() == ["Mud"], "kept under a name")
	await wait(0.2)
	await shot("20-favourites")
	await press(button(f._menu, "Close"))
	var kinds := f._types()
	for i in 3:
		await press(f._cells["rifles" if i < 2 else "tank"][0])
	check(f._start.disabled, "too few units again")
	await press(button(f, "Favourites"))
	await press(button(f._menu, "Mud"))
	check(f._types() == kinds and not f._start.disabled, "a favourite brings them back")
	f._put(0, f._battle.map.at(5, 7))
	f._refresh()
	var chosen := f.force.duplicate(true)
	await press(f._start)
	var b: BattleScreen = main._screen
	await ready_to_plan(b)
	var mine := b.battle.units.filter(func(u: Unit) -> bool: return u.side == 0).map(func(u: Unit) -> Array: return [u.type.id, u.hex % b.battle.map.width, u.hex / b.battle.map.width])
	check(mine == chosen, "the battle starts with your units where you put them")
	await shot("20-battle")
	check(not _readable(b).contains(Force.text(b.battle.units.filter(func(u: Unit) -> bool: return u.side == 1).map(func(u: Unit) -> String: return u.type.id))), "the screen doesn't say which list it is")
	b._on_menu()
	await shot("20-lists")
	check(b._menu.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains(Force.text(b.battle.data.enemy[0]))), "the menu of the battle repeats the three lists")
	b._on_menu()
	b.orders = AI.new().plan(b.battle.view(0), 0, 1)
	b._execute()
	b.board.clock = 99
	await ready_to_plan(b)
	var state := func(s: BattleScreen) -> String: return str(s.battle.units.map(func(u: Unit) -> Array: return [u.id, u.kind, u.hex, u.strength, u.suppression]))
	var before: String = state.call(b)
	main.home()
	await process_frame
	await press(button(main, "Continue"))
	b = main._screen
	await ready_to_plan(b)
	check(b.battle.turn == 2 and state.call(b) == before, "a continued battle is exactly the same")
	while b._state != "over":
		if b._state == "plan":
			b.orders = AI.new().plan(b.battle.view(0), 0, b.battle.turn)
			b._execute()
			b.board.clock = 99
		await process_frame
	b._menu.hide()
	b._study()
	var last: Dictionary = b._chapters[-1].frames[-1]
	check(b.battle.units.all(func(u: Unit) -> bool: return u.alive == last.has(u.id) and (not u.alive or last[u.id].hex == u.hex)), "studying shows the same battle")
	await press(b._close)
	await press(button(b._menu, "Again, same enemy"))
	check(main._screen is ForceScreen and main._screen.force == chosen, "again: you choose first, starting from the same units")
	main.back()
	await process_frame
	main.choose_force("ostrel", 6)
	f = main._screen
	await plus(f, "rifles", 9)
	await plus(f, "rifles")
	check(f._types().size() == 9, "nine units at most")
	await wait(0.6)
	await shot("20-ostrel")
	await press(f._start)
	b = main._screen
	await ready_to_plan(b)
	b._on_menu()
	await shot("20-ostrel-menu")
	check(b._menu.get_global_rect().position.y >= 0 and b._menu.get_global_rect().end.y <= 1068, "the menu with the lists fits on the screen: %s" % b._menu.get_global_rect())
	b.closed.emit()
	await process_frame
	await press(main._rows[1])
	await press(button(main, "Choose your units"))
	f = main._screen
	await plus(f, "rifles", 6)
	await press(f._start)
	check(is_instance_valid(main._ask) and main._screen is ForceScreen, "asks before it gives up a battle with units you chose")
	await shot("20-ask")
	await press(button(main._ask, "Cancel"))
	check(main._screen == f and f._types().size() == 6, "and cancelling keeps what you have chosen")
	chosen = f.force
	await press(f._start)
	await press(button(main._ask, "Give it up"))
	b = main._screen
	await ready_to_plan(b)
	check(b.force == chosen and Force.types_of(b.force).count("rifles") == 6, "giving it up starts the battle with your units")
