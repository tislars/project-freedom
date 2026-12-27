class_name Fingers
extends RefCounted
## Plays the mission screen as a tablet does: with touches that go through the whole way of input. For the tour and for pictures.

var tree: SceneTree
var screen: MissionScreen
var out: String = "res://../out/"


func _init(tree_: SceneTree, screen_: MissionScreen = null) -> void:
	tree = tree_
	screen = screen_


## Nothing is drawn meanwhile: without a graphics card that takes most of the time. Game time goes on, faster than real time, so start Godot with --fixed-fps 60.
func wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	await tree.create_timer(seconds).timeout
	await tree.process_frame


## Waits while the pictures of a mission are read.
func unfolded(main: Control) -> void:
	while main._screen is OpeningPage:
		await tree.process_frame
	await tree.process_frame


func picture(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	OS.low_processor_usage_mode = false  # Otherwise a still screen isn't drawn, and this waits for ever.
	for i in 3:
		await RenderingServer.frame_post_draw
	OS.low_processor_usage_mode = true
	tree.root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + name + ".png"))


## How many times the screen is drawn in this time, when nobody touches it.
func drawn_in(seconds: float) -> int:
	RenderingServer.render_loop_enabled = true
	await tree.create_timer(0.5).timeout  # What was still waiting to be drawn.
	var before := Engine.get_frames_drawn()
	await tree.create_timer(seconds).timeout
	RenderingServer.render_loop_enabled = false
	return Engine.get_frames_drawn() - before


func touch(finger: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func slide(finger: int, at: Vector2, by: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = at
	e.relative = by
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(at: Vector2) -> void:
	touch(0, at, true)
	touch(0, at, false)
	await tree.process_frame


## After the pause that a second tap needs.
func tap_again(at: Vector2) -> void:
	await wait(0.34)
	await tap(at)


func press(card: Control) -> void:
	await tree.process_frame
	await tap(card.get_global_rect().get_center())


func swipe(from: Vector2, to: Vector2) -> void:
	touch(0, from, true)
	for i in range(1, 9):
		slide(0, from.lerp(to, i / 8.0), (to - from) / 8.0)
	touch(0, to, false)
	await tree.process_frame


func pinch(middle: Vector2, from: float, to: float) -> void:
	touch(0, middle - Vector2(from, 0), true)
	touch(1, middle + Vector2(from, 0), true)
	for i in range(1, 9):
		var now := lerpf(from, to, i / 8.0)
		slide(0, middle - Vector2(now, 0), Vector2.ZERO)
		slide(1, middle + Vector2(now, 0), Vector2.ZERO)
	touch(1, middle + Vector2(to, 0), false)
	touch(0, middle - Vector2(to, 0), false)
	await tree.process_frame


func hex_at(hex: int) -> Vector2:
	return screen.view.to_screen(LevelProjection.to_picture(Vector2(screen.mission.level.centre(hex))))


func at(column: int, row: int) -> Vector2:
	return hex_at(screen.mission.level.at(column, row))


## The middle of someone on the screen.
func body(id: int) -> Vector2:
	return screen.signs.body(screen.views[id]).get_center()


## Moves the view so that this place is in the middle of what is free.
func show(hex: int) -> void:
	screen.view.look_at_ground(screen.centred(Vector2(screen.mission.level.centre(hex))))
	await tree.process_frame


## Waits until the player is in control again. Gives the seconds that took.
func ready() -> float:
	RenderingServer.render_loop_enabled = false
	while screen.busy:
		await tree.process_frame
	await tree.process_frame
	return screen.playback.took


func called(name: String) -> int:
	if name.begins_with("#"):
		return name.to_int()
	for s in screen.mission.soldiers:
		if s.name == name:
			return s.id
	return -1


## The three taps of a move: who, where, again.
func move(id: int, hex: int) -> void:
	await press(screen.bar.soldiers[id])
	await wait(0.35)
	await tap(hex_at(hex))
	await tap_again(hex_at(hex))
	await ready()
