extends SceneTree
## Pictures of the speed test in out/: xvfb-run -a -s "-screen 0 1600x1068x24" godot --path game --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x1068 -s tools/shots.gd
## `-- touch` checks the fingers without a picture. `-- behind` puts soldiers in front of, behind and inside things instead, `-- poses` shows every pose.

var _test: SpeedTest
var _view: LevelView


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_test = SpeedTest.new()
	root.add_child(_test)
	_view = _test.view
	await _wait(0.5)
	if "behind" in args:
		await _behind()
	elif "touch" in args:
		_touch()
	elif "poses" in args:
		await _poses()
	else:
		await _wait(3.4)
		await _shot("start")
		_view.zoom_to(0.0)
		await _wait(1.0)
		await _shot("everything")
		_view.look_at_ground(Vector2(4700, 1400))
		_view.zoom_to(1.1)
		await _wait(1.0)
		await _shot("close")
	quit()


func _stop() -> void:
	_test.set_process(false)
	for soldier: SoldierView in _view.people.get_children():
		_view.people.remove_child(soldier)
		soldier.queue_free()
	_test._soldiers.clear()
	_test.show_people()
	_test.map.hide()


func _put(side: String, kind: String, x: int, y: int, facing: int, pose: String) -> void:
	var soldier := SoldierView.new(side, kind, _view.time)
	_view.add_soldier(soldier)
	soldier.place(Vector2(x, y), facing, pose)


func _behind() -> void:
	_stop()
	_put("ours", "rifleman", 2720, 1887, 0, "stand")  # In front of the farm.
	_put("enemy", "rifleman", 2960, 1053, 1, "stand")  # Behind it.
	_put("ours", "scout", 3680, 1470, 2, "crouch")  # Beside it.
	_put("ours", "gunner", 4400, 1748, 2, "shoot")  # In the inn, at its south window.
	_put("enemy", "rifleman", 4320, 1470, 3, "aim")  # At its west window.
	_put("enemy", "gunner", 5040, 1331, 0, "stand")
	_put("ours", "engineer", 4640, 1887, 5, "stand")  # At its door.
	_put("ours", "scout", 1280, 3277, 0, "stand")  # In the crops.
	_put("ours", "rifleman", 1880, 3000, 3, "stand")  # Behind the hedge.
	_put("enemy", "rifleman", 4720, 636, 1, "stand")  # Behind the low wall.
	_put("enemy", "gunner", 4880, 775, 1, "stand")  # In front of it.
	_put("enemy", "rifleman", 4160, 2860, 0, "fallen")
	_put("ours", "rifleman", 3920, 2026, 3, "pinned")
	_test._soldiers.assign(_view.people.get_children())
	_test.show_people()
	_view.open_roof("inn", true)
	_view.zoom_to(1.0)
	for at: Array in [["farm", 3100, 1500], ["inn", 4700, 1450], ["field", 1600, 3000]]:
		_view.look_at_ground(Vector2(at[1], at[2]))
		await _wait(0.5)
		await _shot("behind-" + at[0])
	_view.open_roof("inn", false)
	_view.pale_roof("inn", true)
	_view.look_at_ground(Vector2(4700, 1450))
	await _wait(0.6)
	await _shot("behind-pale")


func _poses() -> void:
	_stop()
	var poses := ["stand", "crouch", "walk", "sneak", "aim", "shoot", "throw", "hit", "strike", "work", "pinned", "down", "fallen"]
	var kinds := ["rifleman", "gunner", "scout", "engineer"]
	for side: String in ["ours", "enemy"]:
		for i in poses.size():
			for k in kinds.size() if side == "ours" else 2:
				var at := LevelProjection.to_ground(Vector2(i * 190.0, k * 220.0))
				_put(side, kinds[k], int(at.x), int(at.y), 1 if i % 2 == 0 else 0, poses[i])
		for child in _view._world.get_children():
			if child is Sprite2D:
				child.hide()
		_view._heights_texture.update(Image.create(_view._heights.get_width(), _view._heights.get_height(), false, Image.FORMAT_L8))
		_view._world.scale = Vector2.ONE * 0.64
		_view._world.position = Vector2(80, 200)
		await _wait(0.3)
		await _shot("poses-" + side)
		_stop()


func _touch() -> void:
	var taps: Array[Vector2] = []
	_view.tapped.connect(func(ground: Vector2, _picture: Vector2) -> void: taps.append(ground))
	var home := Vector2(3240, 2095)
	_view.look_at_ground(home)
	_finger(0, Vector2(800, 534), true)
	_finger(0, Vector2(805, 530), false)
	_check(taps.size() == 1 and taps[0].distance_to(home) < 20.0, "a tap tells the place on the ground")
	_finger(0, Vector2(800, 534), true)
	for i in 10:
		_move(0, Vector2(800 - 20 * i, 534))
	_finger(0, Vector2(620, 534), false)
	_check(taps.size() == 1 and _view.to_picture(Vector2(620, 534)).distance_to(LevelProjection.to_picture(home)) < 3.0, "a pan is no tap, and the ground stays under the finger")
	var before := _view.zoom()
	_finger(0, Vector2(700, 500), true)
	_finger(1, Vector2(900, 500), true)
	var held := _view.to_picture(Vector2(800, 500))
	_move(0, Vector2(650, 500))
	_move(1, Vector2(950, 500))
	_finger(0, Vector2(650, 500), false)
	_finger(1, Vector2(950, 500), false)
	_check(taps.size() == 1 and is_equal_approx(_view.zoom(), before * 1.5) and _view.to_picture(Vector2(800, 500)).distance_to(held) < 3.0, "two fingers zoom around their middle, and are no tap")
	_view.zoom_to(0.62)
	for i in 40:
		_finger(0, Vector2(300, 300), true)
		_move(0, Vector2(1300, 900))
		_finger(0, Vector2(1300, 900), false)
	_check(LevelProjection.to_ground(_view.to_picture(Vector2(800, 534))).x > 0.0, "the view stops at the edge")


func _finger(id: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = down
	_view._unhandled_input(event)


func _move(id: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = at
	_view._unhandled_input(event)


func _check(good: bool, what: String) -> void:
	print(("ok   " if good else "FAIL ") + what)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../out/level-%s.png" % id)
	print("%s: %s" % [id, _test._label.text.replace("\n", ", ")])
