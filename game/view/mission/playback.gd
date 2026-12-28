class_name Playback
extends Node
## Plays the events of the rules one after another (docs/MISSION-API.md): aim, shot, hit, meaning. The mission itself has already moved on.
## So it only believes the events, and skips a kind it doesn't know. A tap makes it three times as fast.

signal said(text: String)  ## One line about what happens now.
signal changed  ## A soldier shows something else: strength, a mark, pinned.
signal _tick

const FAST := 3.0
const OWN_LIMIT := 2.3  ## Seconds that your own action takes at most.
const THEIR_LIMIT := 8.5  ## The same for the enemy's turn.
const STEP_REST := 0.17  ## Seconds between two footsteps at least, however fast it goes.
const MARCH := 2.4  ## The longest that anyone walks in one go.
const CROWDS: Array[String] = ["spotted", "call", "report", "home", "too_near"]  ## Of these, some in a row are shown at once.
const BLOWS: Array[String] = ["takedown", "knock_out", "pull", "knife"]  ## With "together" before them two of these happen side by side,
const FALLS: Array[String] = ["hurt", "pinned", "out", "cold", "dragged"]  ## each with what comes of it.
const FREE_KINDS: Array[String] = ["move", "turn", "spotted", "lost", "hidden", "free", "watch", "side"]  ## In the enemy's turn these happen side by side.

var screen: MissionScreen
var view: LevelView
var effects: EffectsInk
var ink: GroundInk
var sound: MissionSound
var playing: bool = false
var hurried: bool = false
var took: float = 0.0  ## Seconds that the last one took.
var kinds: Array = []  ## Of the events it played last, for the tour.
var shots: Array[Dictionary] = []  ## The shots at yours since your turn ended, for the lines that stay.

var least: float = 1.0  ## How fast it goes at least.

var _pace: float = 1.0
var _home: Vector2  ## Where the player was looking.
var _stays: bool = false  ## The view doesn't move now.
var _went: bool = false
var _walker: int = -1  ## The one whose steps are heard.
var _steps_heard: int = 0
var _since_step: float = 0.0


func _process(delta: float) -> void:
	if playing:
		took += delta
		_footsteps(delta)
	_tick.emit()


## One row of steps, also when many walk at once. Only of somebody who is on the map, and never of who sneaks.
func _footsteps(delta: float) -> void:
	_since_step += delta
	if not _is_heard(_walker):
		_walker = -1
		_steps_heard = 0
		for id: int in screen.views:
			if _is_heard(id):
				_walker = id
				break
	if _walker >= 0 and screen.views[_walker].steps() > _steps_heard and _since_step >= STEP_REST:
		_steps_heard = screen.views[_walker].steps()
		_since_step = 0.0
		sound.make("step")


func _is_heard(id: int) -> bool:
	if not screen.views.has(id) or not screen.shown[id].known:
		return false
	var one: SoldierView = screen.views[id]
	return one.steps() > 0 and one.visible and not one.is_tank()


func hurry() -> void:
	if not hurried:
		hurried = true
		_apply_rate()


func rate() -> float:
	return _pace * (FAST if hurried else 1.0)


func _apply_rate() -> void:
	effects.rate = maxf(1.0, rate() * 0.7)
	for one: SoldierView in screen.views.values():
		one.speed = _walk_speed.get(one, 1.0) * rate()


var _walk_speed: Dictionary = {}  ## SoldierView -> how much faster than in life he goes, so that a walk doesn't last too long.


## Plays them all. `theirs` for the enemy's turn.
func play(events: Array[Dictionary], theirs: bool = false) -> void:
	playing = true
	hurried = false
	took = 0.0
	kinds = events.map(func(e: Dictionary) -> String: return e.kind)
	_went = false
	_home = view.looks_at()
	_walk_speed = {}
	_pace = 1.0
	if theirs:
		shots.clear()
	var steps := _steps(events, theirs)
	var long := 0.0
	for step in steps:
		long += _guess(step)
	_pace = clampf(long / (THEIR_LIMIT if theirs else OWN_LIMIT), least, 3.0)
	_apply_rate()
	for step in steps:
		if step[0].kind == "together":
			await _pair(step)
		elif step.size() == 1 and step[0].kind not in FREE_KINDS and step[0].kind != "mark":
			await _one(step[0], theirs)
		else:
			await _together(step, theirs)
	if _went and not view.is_held():
		view.look_at_ground(_home, 0.3)
	sound.hush(false)
	playing = false
	_walk_speed = {}
	hurried = false
	_pace = 1.0
	_apply_rate()


## What happens side by side is one step: every quiet move of the enemy's turn up to the first piece of news. Marks of one group too.
func _steps(events: Array[Dictionary], theirs: bool) -> Array[Array]:
	var steps: Array[Array] = []
	var side := Squad.THEIRS if theirs else Squad.OURS
	for e in events:
		if e.kind == "side":
			side = e.side
		var free: bool = theirs and side == Squad.THEIRS and e.kind in FREE_KINDS
		if not steps.is_empty():
			var last: Dictionary = steps[-1][-1]
			if steps[-1][0].kind == "together" and (e.kind in BLOWS or e.kind in FALLS):
				steps[-1].append(e)
				continue
			if free and last.kind in FREE_KINDS and last.kind != "side" and e.kind != "side":
				steps[-1].append(e)
				continue
			if e.kind == "mark" and last.kind == "mark" and e.mark == last.mark or e.kind == last.kind and e.kind in CROWDS:
				steps[-1].append(e)
				continue
		steps.append([e])
	return steps


## About how long a step takes, to see whether everything fits.
func _guess(step: Array) -> float:
	if step.size() > 1 and step[0].kind in CROWDS and step.all(func(one: Dictionary) -> bool: return one.kind == step[0].kind):
		return _guess([step[0]]) + 0.38
	if step[0].kind == "together":
		return _rows_of(step).map(func(row: Array) -> float: return row.reduce(func(sum: float, one: Dictionary) -> float: return sum + _guess([one]), 0.0)).max()
	if step.size() > 1 and step[0].kind != "mark":
		var each := {}
		for e: Dictionary in step:
			each[e.get("id", -1)] = each.get(e.get("id", -1), 0.0) + _guess([e])
		return minf(MARCH + 0.3, each.values().max())
	var e: Dictionary = step[0]
	match e.kind:
		"move":
			return minf(MARCH, _walk_time(e))
		"shot":
			return 1.0 if int(e.chance) >= 100 else 1.45
		"suppress", "grenade", "smoke":
			return 1.1
		"load":
			return 1.4
		"storm", "takedown", "knock_out", "pull", "stone", "lane_fires":
			return 0.7
		"side":
			return 0.45
		"rescued", "patch", "hold":
			return 1.1
		"bell":
			return 1.0
		"work", "lamp", "lit", "charge", "trap", "fuse", "open", "observe", "knife", "job", "wave", "alarm", "blast":
			return 0.7
		"sign", "ready", "opened", "freed", "took", "learned", "slipped", "call", "report", "home", "too_near", "track", "go", "climb", "cut_down", "trap_fires", "smoke_lifts", "coat":
			return 0.45
		"hurt", "out", "end", "down", "dragged":
			return 0.45
		"mark":
			return 0.5
		"smelled", "trail", "cackle":
			return 0.8
		"noise", "spotted", "lane":
			return 0.3
	return 0.08


static func _walk_time(e: Dictionary) -> float:
	return maxf(0.0, e.path.size() - 1) * Level.WIDE / (SoldierView.SNEAK_PACE if e.pace == "sneak" else SoldierView.WALK_PACE)


func pause(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await _tick
		left -= get_process_delta_time() * rate()


## Takes him to a place that he doesn't walk to: a crawl, or a body that is pulled along.
func _slide(who: SoldierView, to: Vector2, seconds: float) -> void:
	var from := who.ground
	var t := 0.0
	while t < 1.0:
		await _tick
		t = minf(1.0, t + get_process_delta_time() * rate() / seconds)
		who.ground = from.lerp(to, t)
		screen.signs.queue_redraw()
		ink.queue_redraw()


## His strength falls off one by one, within this time. In a calm picture it goes at once.
func _fall_off(id: int, to: int, seconds: float) -> void:
	var from: int = screen.shown[id].strength
	var t := 1.0 if Comfort.is_calm() or to >= from else 0.0
	while t < 1.0:
		await _tick
		t = minf(1.0, t + get_process_delta_time() * rate() / seconds)
		var now := from - ceili((from - to) * t)
		if now != screen.shown[id].strength and t < 1.0:
			screen.shown[id].strength = now
			changed.emit()
	screen.shown[id].strength = to
	changed.emit()


## Quiet things of several soldiers at once. What one soldier does stays in its own row.
func _together(step: Array, theirs: bool) -> void:
	if step[0].kind == "side":
		await _side(step[0])
		return
	if step[0].kind == "mark":
		await _marks(step)
		return
	var rows := {}
	for e: Dictionary in step:
		rows.get_or_add(e.id, []).append(e)
	var places: Array[Vector2] = []
	for e: Dictionary in step:
		if e.kind == "move":
			places.append(Vector2(screen.mission.level.centre(e.path[-1])))
	if theirs and not places.is_empty():
		var middle := places[0]
		for at in places:
			if at.distance_to(view.looks_at()) < middle.distance_to(view.looks_at()):
				middle = at
		await _go_to([middle])
	if step.size() > 1 and step[0].kind in CROWDS and step.all(func(e: Dictionary) -> bool: return e.kind == step[0].kind):
		await _go_to(step.map(func(e: Dictionary) -> Vector2: return _at(e.at)))
	_stays = true  # Not each to his own place.
	var left := [rows.size()]
	for id: int in rows:
		_row(rows[id], theirs, left)
	while left[0] > 0:
		await _tick
	_stays = false


## Their last officer is gone: the lamp says so at once.
func _nobody_sends(id: int) -> String:
	if not screen.mission.soldiers[id].type.is_officer or screen.mission.lamp().get("stands", 0) == 0:
		return ""
	screen.lamp_now.stands = 1
	screen.lamp.pop()
	return ". Nobody sends the reserve now"


## Two blows in the same moment, and what comes of each.
func _pair(step: Array) -> void:
	var rows := _rows_of(step)
	await _go_to(rows.map(func(row: Array) -> Vector2: return _at(row[0].at)))
	_stays = true
	var left := [rows.size()]
	for row in rows:
		_row(row, false, left)
	while left[0] > 0:
		await _tick
	_stays = false
	said.emit("%s and %s strike at the same moment" % step[0].ids.map(func(id: int) -> String: return screen.called(id, true)))


## The events after "together", a row for each blow.
static func _rows_of(step: Array) -> Array[Array]:
	var rows: Array[Array] = []
	for e: Dictionary in step.slice(1):
		if e.kind in BLOWS:
			rows.append([])
		rows[-1].append(e)
	return rows


func _row(row: Array, theirs: bool, left: Array) -> void:
	for e: Dictionary in row:
		await _one(e, theirs)
	left[0] -= 1


## A ? or ! jumps up above everyone of the group.
func _marks(step: Array) -> void:
	var places: Array = []
	for e: Dictionary in step:
		places.append(_at(e.at))
	if step[0].mark != "":
		await _go_to(places)
	for e: Dictionary in step:
		screen.shown[e.id].mark = e.mark
		if e.mark != "":
			screen.signs.pop(e.id)
	changed.emit()
	if step[0].mark == "":
		return
	sound.make("drum" if step[0].mark == "!" else "pencil", 1.5 if step[0].mark == "!" else 0.7)
	said.emit("%s %s" % [screen.called(step[0].id, true), "knows you are there" if step[0].mark == "!" else "noticed something"] if step.size() == 1
			else "%d of them %s" % [step.size(), "know you are there" if step[0].mark == "!" else "noticed something"])
	await pause(0.5)


func _side(e: Dictionary) -> void:
	if e.side == Squad.THEIRS:
		said.emit("The enemy's turn")
		sound.make("paper", 0.9)
		await pause(0.35)
	else:
		sound.make("paper", 1.1)


func _at(hex: int) -> Vector2:
	return Vector2(screen.mission.level.centre(hex))


## Breast height above a hex, in the picture.
func _breast(hex: int, high: float = 95.0) -> Vector2:
	return LevelProjection.to_picture(_at(hex), high)


## Brings these places into view, if they aren't.
func _go_to(places: Array) -> void:
	if view.is_held() or _stays:
		return
	var room := screen.room().grow(-70)
	var sum := Vector2.ZERO
	var out := false
	for at: Vector2 in places:
		sum += at
		out = out or not room.has_point(view.to_screen(LevelProjection.to_picture(at)))
	if not out:
		return
	_went = true
	view.look_at_ground(screen.centred(sum / places.size()), 0.35 / rate())
	await pause(0.38)


func _one(e: Dictionary, theirs: bool) -> void:
	var who: SoldierView = screen.views.get(e.get("id", -1))
	match e.kind:
		"move":
			await _move(e, who, theirs)
		"turn", "watch":
			if who:
				who.turn(e.facing)
				if e.kind == "watch":
					who.take("aim")
			await pause(0.06)
		"shot":
			await _shot(e, who)
		"suppress", "lane_fires":
			await _burst(e, who)
		"storm", "takedown", "knock_out", "pull":
			await _strike(e, who)
		"dragged":
			await _dragged(e, who)
		"grenade":
			await _grenade(e, who)
		"smoke":
			await _smoke(e, who)
		"smoke_lifts":
			await _go_to([_at(e.at)])
			said.emit("The smoke lifts")
			screen.signs.clouds = []
			screen.signs.queue_redraw()
			if screen.clouds.has(e.at):
				screen.clouds[e.at].fade(0.0, 0.4 / rate())
			await pause(0.4)
		"cackle":
			await _cackle(e)
		"stone":
			await _stone(e, who)
		"lane":
			who.turn(e.facing)
			who.take("aim")
			screen.show_lanes()
			sound.make("pencil")
			await pause(0.3)
		"hurt":
			await _hurt(e, who)
		"pinned", "free":
			screen.shown[e.id].pinned = e.kind == "pinned"
			if who:
				who.take("pinned" if e.kind == "pinned" else screen.rest_pose(e.id))
				if e.kind == "pinned" and not screen.shown[e.id].cold:
					effects.add("word", who.position - Vector2(0, 60), {"text": "Pinned", "size": 28, "colour": "ink"})
			changed.emit()
			await pause(0.12)
		"cold", "woke":
			screen.shown[e.id].cold = e.kind == "cold"
			screen.shown[e.id].pinned = e.kind == "cold"
			if who:
				who.take(screen.rest_pose(e.id))
			said.emit("%s %s" % [screen.called(e.id, true), "is out cold" if e.kind == "cold" else "wakes up"] + _nobody_sends(e.id))
			changed.emit()
			await pause(0.35)
		"out":
			if who:
				who.take("fallen")
				sound.make("drum")
				effects.add("word", who.position - Vector2(0, 90), {"text": "Out", "colour": "ours" if who.side == "ours" else "theirs"})
			said.emit("%s is out" % screen.called(e.id, true) + _nobody_sends(e.id))
			screen.shown[e.id].strength = 0
			screen.shown[e.id].down = 0
			changed.emit()
			await pause(0.4)
		"down":
			screen.shown[e.id].strength = 0
			screen.shown[e.id].down = e.turns
			who.take("down")
			sound.make("drum")
			effects.add("word", who.position - Vector2(0, 90), {"text": "Down", "colour": "ours"})
			said.emit("%s is down" % screen.called(e.id, true))
			changed.emit()
			await pause(0.5)
		"rescued":
			await _go_to([_at(e.at)])
			said.emit("%s rescues %s" % [screen.called(e.id, true), screen.called(e.target)])
			who.turn(e.facing)
			who.take("work")
			await pause(0.6)
			var back: SoldierView = screen.views[e.target]
			screen.shown[e.target].strength = e.strength
			screen.shown[e.target].down = 0
			back.take("crouch")
			effects.add("word", back.position - Vector2(0, 110), {"text": "+%d" % e.strength, "size": 46, "colour": "ours"})
			sound.make("paper")
			changed.emit()
			await pause(0.5)
			who.take(screen.rest_pose(e.id))
		"patch":
			await _patch(e, who)
		"observe":
			await _go_to([_at(e.from), _at(e.at)])
			who.turn(e.facing)
			said.emit("%s watches %s and learns his orders" % [screen.called(e.id, true), screen.called(e.target)])
			sound.make("pencil")
			effects.add("word", _breast(e.at, 190.0), {"text": "Observed", "size": 32})
			await pause(0.6)
		"work", "charge", "trap", "fuse", "open":
			await _handwork(e, who)
		"bell":
			await _bell(e, who)
		"load":
			await _load(e, who)
		"lamp", "lit":
			await _lamp(e, who)
		"climb":
			said.emit("%s climbs over" % screen.called(e.id, true))
			who.turn(e.facing)
			await pause(0.1)
		"go":
			said.emit("%s waves %s on" % [screen.called(e.id, true), screen.called(e.target)])
			who.turn(e.facing)
			effects.add("word", _breast(e.at, 190.0), {"text": "Go!", "size": 44, "colour": "ours"})
			sound.make("pencil", 1.2)
			await pause(0.5)
		"knife":
			await _go_to([_at(e.from), _at(e.at)])
			said.emit("%s throws a knife at %s" % [screen.called(e.id, true), screen.called(e.target)])
			sound.hush(true)
			sound.music.rest()
			who.turn(e.facing)
			who.take("throw")
			await pause(0.15)
			effects.add("tracer", _breast(e.from, 130.0), {"to": _breast(e.at), "life": 0.22})
			await pause(0.24)
			sound.make("thud")
			effects.add("blow", _breast(e.at))
			who.take(screen.rest_pose(e.id))
			await pause(0.1)
		"cut_down":
			await _cut_down(e, who)
		"opened":
			await _opened(e)
		"blast", "trap_fires":
			await _blast(e)
		"ready":
			await _go_to([_at(e.at)])
			screen.show_things()
			said.emit("The big charge lies there. Anyone can set it off")
			effects.add("word", _breast(e.at, 150.0), {"text": "Ready", "colour": "ours"})
			sound.make("paper")
			await pause(0.5)
		"job":
			said.emit("The job is done. Now get everyone out" if e.state == "done" else "It can't be done any more. Get everyone out")
			sound.make("drum" if e.state == "done" else "burst", 1.2)
			screen.lamp.goal = "Get everyone out"
			screen.lamp.pop()
			await pause(0.7)
		"learned":
			await _go_to([_at(e.hexes[0])])
			said.emit("Now you know: it is in %s" % screen.place_name(e.place))
			effects.add("word", _breast(e.hexes[0], 150.0), {"text": "Here", "size": 44, "colour": "ours"})
			sound.make("paper")
			await pause(0.7)
		"slipped":
			await _go_to(Array(e.hexes).map(_at) if not e.hexes.is_empty() else [_at(screen.mission.soldiers[e.id].hex)])
			said.emit(MissionWords.slipped(screen.mission, e))
			sound.make("paper")
			await pause(0.8)
		"freed":
			await _go_to([_at(e.at)])
			screen.join(e.id)
			var held: bool = screen.mission.win.get("kind", "") == "free" and screen.mission.win.soldiers.any(func(one: Dictionary) -> bool: return one.name == e.name) or screen.mission.soldiers[e.id].fallen  # Who was left behind.
			said.emit(("%s is free, and one of yours" if held else "%s joins you") % e.name)
			effects.add("word", _breast(e.at, 170.0), {"text": "Free" if held else "Joins you", "colour": "ours"})
			sound.make("paper")
			changed.emit()
			await pause(0.5)
		"took":
			await _go_to([_at(e.at)])
			var find: String = Finds.all[e.find].name
			said.emit("%s takes the %s along. It is ours when he gets home" % [screen.called(e.id, true), find.to_lower()])
			effects.add("word", _breast(e.at, 170.0), {"text": find, "colour": "ours"})
			sound.make("paper")
			screen.show_things()
			changed.emit()
			await pause(0.6)
		"home":
			await _home_(e, who)
		"hold":
			await _hold(e, who)
		"too_near":
			await _go_to([_at(e.at)])
			var all := screen.mission.job.too_near.keys().map(func(id: int) -> String: return screen.mission.soldiers[id].name)
			said.emit("Someone is too near. %s can't slip away yet" % MissionWords.list(all))
			effects.add("word", _breast(e.at, 170.0), {"text": "Too near", "colour": "theirs", "size": 32})
			sound.make("pencil", 0.7)
			await pause(0.4)
		"alarm":
			await _alarm(e)
		"sign":
			screen.lamp_now.signs = e.signs
			changed.emit()
			screen.lamp.pop()
			sound.make("pencil", 0.7)
			said.emit(("They find the telephone dead: %d of %d" if e.phone == 1 else "They miss someone: %d of %d") % [e.signs, screen.lamp_now.signs_most])
			await pause(0.45)
		"call", "report":
			await _go_to([_at(e.at)])
			said.emit("%s %s" % [screen.called(e.id, true), "calls the others" if e.kind == "call" else "reports: all quiet"])
			effects.add("word", _breast(e.at, 190.0), {"text": "Calls!" if e.kind == "call" else "Reports", "colour": "theirs", "size": 34})
			sound.make("drum" if e.kind == "call" else "pencil", 1.4)
			await pause(0.45)
		"smelled", "trail":
			await _go_to([_at(e.at)] + ([who.ground] if who else []))
			said.emit(("The dog smells %s" if e.kind == "smelled" else "The dog finds where %s walked") % screen.called(e.of))
			if who:
				effects.add("word", who.position - Vector2(0, 165), {"text": "Smells you" if e.kind == "smelled" else "A trail", "colour": "theirs", "size": 34})
			sound.make("bark")
			await pause(0.8)
		"flag":
			screen.lamp_now.flag = e.at
			changed.emit()
			await pause(0.1)
		"track":
			await _go_to([_at(e.at)])
			said.emit("%s sees a track, and comes to look" % screen.called(e.id, true))
			effects.add("word", _breast(e.at, 40.0), {"text": "A track", "colour": "theirs", "size": 34})
			sound.make("pencil", 0.7)
			await pause(0.45)
		"wave":
			screen.lamp_now.wave = -1
			changed.emit()
			screen.lamp.pop()
			said.emit("Their reinforcements are here")
			sound.make("drum")
			await pause(0.6)
		"spotted":
			await _spotted(e)
		"lost":
			screen.shown[e.id].known = false
			if who:
				who.create_tween().tween_property(who, "modulate:a", 0.0, 0.2)
			changed.emit()
			await pause(0.1)
		"exposed", "hidden":
			screen.shown[e.id].hidden = e.kind == "hidden"
			changed.emit()
		"coat":
			await _go_to([_at(e.at)])
			screen.shown[e.id].coat = e.on == 1
			said.emit("%s %s" % [screen.called(e.id, true), "puts on his coat" if e.on == 1 else "is himself again: the coat is gone"])
			if e.on == 1:
				screen.signs.pop(e.id)
			else:
				effects.add("word", who.position - Vector2(0, 110), {"text": "Coat gone", "size": 32, "colour": "ours"})
			sound.make("paper")
			changed.emit()
			await pause(0.45)
		"noise":
			var far := float(e.reach) * Level.WIDE
			ink.spread(_at(e.at), minf(far, 5200.0), (0.7 if e.level < 3 else 1.0) / rate())
			await pause(0.18)
		"end":
			await pause(0.7)


## Busy with his hands: at the charge, at a wire.
func _handwork(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)])
	var what: String = {"work": "works on the big charge", "charge": "lays a charge", "trap": "lays a tripwire", "fuse": "lays a charge with a fuse", "open": "opens it" + ("" if e.get("now", 0) == 1 else ": ready next turn")}[e.kind]
	if e.kind == "work" and e.left == 0:
		what = "has placed it. He must hold there this turn"
	if e.get("what", "") == "telephone":
		what = "cuts the telephone" + (": it is dead" if e.get("now", 0) == 1 else ": dead next turn")
	said.emit("%s %s" % [screen.called(e.id, true), what])
	who.turn(e.facing)
	who.take("work")
	sound.make("pencil", 0.7)
	await pause(0.5)
	screen.show_things()
	await pause(0.2)
	who.take(screen.rest_pose(e.id))


## He pulls the rope, and it sounds over the whole village.
func _bell(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)])
	said.emit("%s rings the church bell" % screen.called(e.id, true))
	who.turn(e.facing)
	who.take("work")
	for i in 2:
		sound.make("bell", 1.0 - 0.06 * i)
		effects.add("word", _breast(e.at, 330.0 + 60.0 * i), {"text": "Dong", "size": 44 - 6 * i})
		await pause(0.42)
	who.take(screen.rest_pose(e.id))


## Someone came near the geese. Who it was, they don't tell.
func _cackle(e: Dictionary) -> void:
	await _go_to([_at(e.at)])
	said.emit("The geese cackle")
	var flock: GeeseView = screen.flocks[e.at]
	sound.make("cackle")
	effects.add("word", _breast(e.at, 150.0), {"text": "Honk!", "size": 38})
	for i in 5:
		flock.look = "up_1" if i % 2 == 0 or Comfort.is_calm() else "up_2"
		await pause(0.15)
	flock.is_awake = false


## Logs that roll, or bricks that drop. Those it hits are told of after it.
func _load(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.at), _at(e.hexes[-1])])
	var rolls: bool = e.what == "logs"
	said.emit("%s lets the %s" % [screen.called(e.id, true), "logs roll" if rolls else "bricks drop"])
	who.turn(e.facing)
	who.take("work")
	sound.make("bolt", 0.8)
	await pause(0.3)
	screen.signs.uses = screen.signs.uses.filter(func(one: Dictionary) -> bool: return one.hex != e.at)
	screen.signs.queue_redraw()
	(screen.loads[e.at] as LoadInk).fall((0.9 if rolls else 0.32) / rate())
	for i in 3 if rolls else 0:
		sound.make("thud", 0.62 + 0.07 * i)
		effects.add("puff", LevelProjection.to_picture(_at(e.hexes[mini(i, e.hexes.size() - 1)])))
		await pause(0.27)
	await pause(0.1 if rolls else 0.32)
	sound.make("shells", 0.7)
	sound.make("thud", 0.5)
	for off: Vector2 in [Vector2(-50, 10), Vector2(45, -20), Vector2(0, 45)]:
		effects.add("puff", LevelProjection.to_picture(_at(e.hexes[-1]) + off))
	who.take(screen.rest_pose(e.id))
	await pause(0.3)


## One of yours puts a lamp out, or one of theirs lights it again.
func _lamp(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)])
	said.emit("%s %s" % [screen.called(e.id, true), "puts out the lamp" if e.kind == "lamp" else "lights the lamp again"])
	who.turn(e.facing)
	who.take("work")
	sound.make("bolt", 1.3)
	await pause(0.4)
	screen.show_things()
	await pause(0.2)
	who.take(screen.rest_pose(e.id))


func _patch(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.at)])
	said.emit("%s patches up %s" % [screen.called(e.id, true), screen.called(e.target)])
	who.turn(e.facing)
	who.take("work")
	await pause(0.5)
	effects.add("word", _breast(e.at, 180.0), {"text": "+%d" % (e.strength - screen.shown[e.target].strength), "size": 46, "colour": "ours"})
	screen.shown[e.target].strength = e.strength
	sound.make("paper")
	changed.emit()
	await pause(0.4)
	who.take(screen.rest_pose(e.id))


func _cut_down(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)])
	said.emit("%s shoots a hole in it" % screen.called(e.id, true))
	who.turn(e.facing)
	who.take("shoot")
	sound.make("mg")
	var way := (_breast(e.at) - _breast(e.from)).normalized()
	for i in 4:
		effects.add("flash", _breast(e.from) + way * 40, {"way": way})
		var to := _breast(e.at, 50.0) + Vector2(randf_range(-50, 50), randf_range(-40, 40))
		effects.add("tracer", _breast(e.from) + way * 60, {"to": to})
		effects.add("splinter", to, {"age": -0.1})
		await pause(0.12)
	who.take(screen.rest_pose(e.id))


func _opened(e: Dictionary) -> void:
	screen.show_things()
	if e.what.kind in ["blast", "gone", "bell", "lamp_out", "lamp_lit", "load"]:
		return
	var at := Vector2(e.what.x, e.what.y)
	await _go_to([at])
	var is_phone: bool = e.what.kind == "telephone"
	if is_phone:
		said.emit("The telephone is dead. " + ("Nobody can call reinforcements" if screen.mission.lamp().get("cut", 0) == 1 else "But the reinforcements were called before"))
		screen.lamp_now.merge({"cut": screen.mission.lamp().get("cut", 0)}, true)
		changed.emit()
	effects.add("word", LevelProjection.to_picture(at, 110.0), {"text": "Cut off" if is_phone else "Open", "size": 32, "colour": "ours"})
	sound.make("pencil", 0.6)
	await pause(0.4)


## A big charge goes off along the whole place.
func _blast(e: Dictionary) -> void:
	await _go_to([_at(e.at)])
	var big: bool = e.get("job", 0) == 1
	said.emit("The big charge goes off" if big else "The charge goes off" if e.kind == "blast" else "The tripwire goes off")
	sound.make("shells")
	for hex: int in e.get("hexes", [e.at]):
		effects.add("blast", LevelProjection.to_picture(_at(hex)), {"life": 0.9 if big else 0.6})
	await pause(0.3)
	screen.show_things()
	await pause(0.5 if big else 0.2)


func _home_(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.at)])
	said.emit("%s %s" % [screen.called(e.id, true), {"edge": "is out, and safe", "slip": "slips away, unseen", "carried": "is carried home", "held": "gets home"}[e.how]])
	screen.shown[e.id].home = true
	screen.shown[e.id].down = 0
	who.create_tween().tween_property(who, "modulate:a", 0.0, 0.35 / rate())
	effects.add("word", _breast(e.at, 170.0), {"text": "Home", "colour": "ours", "size": 32})
	sound.make("paper")
	changed.emit()
	await pause(0.4)


## He stays. One burst, and the others go.
func _hold(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.at)])
	sound.hush(true)
	who.turn(e.facing)
	who.take("aim")
	said.emit("%s stays, and holds them off" % screen.called(e.id, true))
	changed.emit()
	await pause(0.5)
	sound.make(MissionSound.GUNS[screen.mission.soldiers[e.id].type.id])
	sound.make("drum", 0.8)
	await pause(0.6)


## The lamp changes for all of them. The one moment that everything is about, so it takes its time.
func _alarm(e: Dictionary) -> void:
	var now := screen.mission.lamp()
	screen.lamp_now = now if now.state == e.state else screen.lamp_now.merged({"state": e.state, "flag": e.flag, "unseen": 0}, true)
	changed.emit()
	screen.lamp.pop()
	match e.state:
		"alarm":
			said.emit("ALARM. They all know someone is here")
			sound.make("drum", 1.5)
			sound.make("burst", 0.8)
			await pause(0.7)
		"suspicious":
			said.emit("They are suspicious now")
			sound.make("drum", 1.2)
			await pause(0.5)
		_:
			said.emit("They have calmed down")
			sound.make("paper")
			await pause(0.5)


func _move(e: Dictionary, who: SoldierView, theirs: bool) -> void:
	if who == null:
		return
	if not theirs or e.path.size() > 1:
		await _go_to([_at(e.path[-1])])
	var way := PackedVector2Array()
	for hex: int in e.path.slice(1):
		way.append(_at(hex))
	if not theirs:
		said.emit("%s %s" % [screen.called(e.id, true), "crawls" if who.pose == "pinned" else "sneaks" if e.pace == "sneak" else "walks"])
	_walk_speed[who] = maxf(1.0, _walk_time(e) / MARCH)
	who.speed = _walk_speed[who] * rate()
	who.modulate.a = 1.0
	if who.pose == "pinned":  # He crawls.
		await _slide(who, way[-1], 0.3)
	elif who.position.distance_to(LevelProjection.to_picture(way[-1])) > 1.0:
		if who.is_tank():
			sound.make("engine")
		who.walk(way, e.pace == "sneak")
		while who.walking():
			await _tick
	who.turn(e.facing)
	if screen.mission.soldiers[e.id].side == Squad.OURS:
		screen.open_roofs(e.id, e.path[-1])


func _spotted(e: Dictionary) -> void:
	screen.shown[e.id].known = true
	var who := screen.meet(e.id, e.at, e.facing)
	changed.emit()
	if e.new == 1:
		await _go_to([_at(e.at)])
		sound.make("pencil", 0.8)
		effects.add("word", who.position - Vector2(0, 150), {"text": "Enemy!", "colour": "theirs", "size": 32})
		said.emit("%s comes into view" % screen.called(e.id, true))
		await pause(0.45)
	else:
		said.emit("%s is in view again" % screen.called(e.id, true))


func _shot(e: Dictionary, who: SoldierView) -> void:
	var target: SoldierView = screen.views.get(e.target)
	var sure := int(e.chance) >= 100
	var from := _breast(e.from) if e.from >= 0 else _breast(e.at) + Vector2(-700, -420)
	var to := _breast(e.at, 95.0 if target == null or target.pose not in SoldierView.LYING else 35.0)
	var at_us: bool = screen.mission.soldiers[e.target].side == Squad.OURS
	await _go_to([_at(e.at)] if e.from < 0 else [_at(e.from), _at(e.at)])
	said.emit("%s %s at %s: %s" % [screen.called(e.id, true), "waited, and shoots" if e.watch == 1 else "shoots", screen.called(e.target), "%d%%" % e.chance])
	if who:
		who.turn(e.facing)
		who.take("aim")
	if at_us:
		effects.add("word", to - Vector2(0, 90), {"text": "%d%%" % e.chance, "colour": "theirs", "size": 40, "life": 1.0})
	if sure:
		await pause(0.18)
	else:
		if who and not who.is_tank():
			sound.make("bolt")
		sound.hush(true)
		await pause(0.5)  # A short breath with nothing.
	if who:
		who.take("shoot")
	sound.make(MissionSound.GUNS[who.kind] if who else "rifles")
	var way := (to - from).normalized()
	var out := who.muzzle() if who else 40.0
	if e.from >= 0:
		effects.add("flash", from + way * out, {"way": way})
	var miss := Vector2(way.y, -way.x) * 60 + way * 70 if e.hit == 0 else Vector2.ZERO
	for i in 3:
		effects.add("tracer", from + way * (out + 20), {"to": to + miss + Vector2(randf_range(-10, 10), randf_range(-10, 10)), "age": -0.07 * i})
	await pause(0.16)
	if at_us and e.from >= 0:
		shots.append({"from": from, "to": to + miss - way * (50.0 if e.hit == 1 else 0.0), "hit": e.hit == 1})
	if e.hit == 1:
		sound.make("thud")
		effects.add("blow", to)
		effects.add("word", to - Vector2(0, 60), {"text": "-%d" % e.damage, "size": 46, "colour": "ours" if at_us else "theirs"})
		if target and target.pose not in SoldierView.LYING:
			target.take("hit")
		await _fall_off(e.target, e.strength, 0.3)
		await pause(0.12 if not Comfort.is_calm() else 0.42)
		if target and target.pose == "hit":
			target.take(screen.rest_pose(e.target))
	else:
		sound.make("ricochet")
		effects.add("splinter", to + miss)
		effects.add("word", to - Vector2(0, 105), {"text": "Missed" if sure else "Missed, %d%%" % e.chance, "size": 36})
		await pause(0.5)
	if who:
		who.take(screen.rest_pose(e.id))


## A machine gun that keeps heads down.
func _burst(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)] if e.from >= 0 else [_at(e.at)])
	said.emit("%s %s" % [screen.called(e.id, true), "fires along the lane" if e.kind == "lane_fires" else "keeps %s down" % screen.called(e.target)])
	if who:
		who.turn(e.get("facing", LevelProjection.direction(_at(e.from), _at(e.at))))
		who.take("shoot")
	sound.make("mg")
	var from := _breast(e.from)
	var to := _breast(e.at, 60.0)
	var way := (to - from).normalized()
	var out := who.muzzle() if who else 40.0
	for i in 5:
		effects.add("flash", from + way * out, {"way": way})
		for j in 2:
			var off := Vector2(randf_range(-120, 120), randf_range(-60, 60))
			effects.add("tracer", from + way * (out + 20), {"to": to + off, "age": -0.05 * j})
			effects.add("splinter", to + off + Vector2(0, 40), {"age": -0.1, "life": 0.35})
		await pause(0.13)
	if who:
		who.take(screen.rest_pose(e.id))


## Storm and takedown: he leaps at him. The takedown is silent, and that is the reward.
func _strike(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.at)])
	said.emit("%s %s %s" % [screen.called(e.id, true), {"storm": "storms", "takedown": "takes down", "pull": "grabs"}.get(e.kind, "finishes" if e.get("ends", 0) == 1 else "knocks out"), screen.called(e.target)])
	sound.hush(e.kind != "storm")
	if e.kind != "storm":
		sound.music.rest()
	who.turn(e.facing)
	who.take("strike")
	var rest := _at(e.from)
	var leap := who.create_tween()
	leap.tween_property(who, "ground", rest.lerp(_at(e.at), 0.55), 0.16 / rate()).set_ease(Tween.EASE_IN)
	await pause(0.18)
	if e.kind == "storm":
		sound.make("burst")
	sound.make("thud")
	effects.add("blow", _breast(e.at))
	await pause(0.2)
	who.create_tween().tween_property(who, "ground", rest, 0.14 / rate())
	await pause(0.15)
	who.take(screen.rest_pose(e.id))


## The body comes along to who pulled him in.
func _dragged(e: Dictionary, who: SoldierView) -> void:
	if who == null:
		return
	said.emit("%s is pulled in" % screen.called(e.id, true))
	sound.make("paper", 0.7)
	await _slide(who, _at(e.at), 0.34)


func _grenade(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)])
	said.emit("%s throws a grenade" % screen.called(e.id, true))
	who.turn(e.facing)
	who.take("throw")
	await pause(0.15)
	effects.add("throw", _breast(e.from, 150.0), {"to": LevelProjection.to_picture(_at(e.at)), "life": 0.42})
	await pause(0.45)
	sound.make("shells")
	effects.add("blast", LevelProjection.to_picture(_at(e.at)))
	screen.marks.add(_at(e.at))
	who.take(screen.rest_pose(e.id))
	await pause(0.25)


## It lands without a flash, and the cloud grows there.
func _smoke(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)])
	said.emit("%s throws smoke" % screen.called(e.id, true))
	who.turn(e.facing)
	who.take("throw")
	await pause(0.15)
	effects.add("throw", _breast(e.from, 150.0), {"to": LevelProjection.to_picture(_at(e.at)), "life": 0.42})
	await pause(0.45)
	sound.make("paper", 0.6)
	effects.add("puff", LevelProjection.to_picture(_at(e.at)))
	screen.smoke_at(e.at).fade(1.0, 0.5 / rate())
	who.take(screen.rest_pose(e.id))
	await pause(0.5)


func _stone(e: Dictionary, who: SoldierView) -> void:
	await _go_to([_at(e.from), _at(e.at)])
	said.emit(("%s knocks" if e.knock else "%s throws a stone") % screen.called(e.id, true))
	who.turn(e.facing)
	if e.knock:
		who.take("strike")
		for i in 2:
			sound.make("drum", 1.9)
			effects.add("puff", LevelProjection.to_picture(_at(e.at)))
			await pause(0.2)
		who.take(screen.rest_pose(e.id))
		return
	who.take("throw")
	await pause(0.12)
	effects.add("throw", _breast(e.from, 150.0), {"to": LevelProjection.to_picture(_at(e.at)), "life": 0.4})
	await pause(0.4)
	sound.make("pencil", 0.6)
	effects.add("puff", LevelProjection.to_picture(_at(e.at)))
	who.take(screen.rest_pose(e.id))
	await pause(0.1)


func _hurt(e: Dictionary, who: SoldierView) -> void:
	if who == null or who.is_tank():
		screen.shown[e.id].strength = e.strength
		changed.emit()
	else:
		effects.add("word", who.position - Vector2(0, 110), {"text": "-%d" % e.damage, "size": 46, "colour": who.side if who.side == "ours" else "theirs"})
		if who.pose not in SoldierView.LYING:
			who.take("hit")
		await _fall_off(e.id, e.strength, 0.25)
		if Comfort.is_calm():
			await pause(0.25)
		if who.pose == "hit":
			who.take(screen.rest_pose(e.id))
