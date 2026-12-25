class_name BattleScreen
extends Control
## One battle from the player's chair: plan, execute, watch, repeat.

signal closed
signal again(map_id: String, seed_value: int)
signal ended(battle: Battle)  ## As soon as somebody has won, before the last turn plays.

const SAVE := "user://battle.json"
const VERSION := 7  ## Goes up when a rule or a map changes: replaying an old save would give another battle.
const PIN := 32.0  ## From one pin to the next, in pixels.
const LANE_HELP := "Drag over three hexes next to each other"

var battle: Battle
var map_id: String
var seed_value: int
var force: Array = []  ## The units that the player chose, as in Force. Empty in a battle with fixed units.
var show_forecast: bool = true
var scenario: Dictionary = {}  ## A battle of the campaign instead of the one in the map's own data. It can't be played again.
var save_path: String = SAVE

var board: Board
var lens: Lens
var orders: Dictionary = {}  ## New orders this turn, unit id to Order.
var assumed: Dictionary = {}  ## What the player thinks enemies will do.
var enemy_orders: Dictionary = {}
var read: Dictionary = {}
var forecast: Forecast
var plans: Array = []  ## The names of the enemy's plans, turn by turn.
var history: Array = []  ## The orders of both sides, turn by turn. Together with the seed, this is the save.
var aiming: String = ""  ## "barrage", "smoke", "bridge", "fire lane", "signal" or "flight" while waiting for a target. "charge" while setting its clock, "specialist" while choosing for him or her.
var _signaller: int = -1  ## While aiming a signal: who gives it, or -1 while that is still the question.
var enemy_plan: String = ""
var _plan_before: String = ""  ## What the enemy was doing when it made this plan. A reload must start from the same.
var thinking: Array[int] = []  ## Milliseconds per enemy plan.
var pace := FramePace.new()  ## Of the last turn that was played.

var _task: int = -1
var _ai: AI
var _ai_ms: int = 0
var _frames: Array[Dictionary] = []
var _story: Array[Dictionary] = []
var _armed: bool = false  ## The stopwatch: stop a turn after beat 3 when something unexpected happens.
var _half: Dictionary = {}  ## A turn that stopped there, as the save has it: the orders, and the enemy's new ones under "stop".
var _why: Array = []  ## What was unexpected then, from Stopwatch.surprises.
var _expected: Array[Dictionary] = []  ## Who was on the way before this turn.
var _bridges_before: PackedInt32Array  ## A bridge is only there after the turn that builds it.
var _state: String = "plan"  ## plan, wait, watch, stop, over, study
var _held: float = 0.0
var _report: String = ""

var _chapters: Array[Dictionary] = []  ## Every turn as it really went, to study afterwards.
var _chapter: int = 0

var _before: Array = []  ## Orders and guesses when the finger came down.
var _last_tap: int = -1000
var _last_hex: int = -1
var _whole: Button
var _view_before: Array = []  ## The place and zoom to go back to after the playback of a turn on a large map.
var _ground: Ground
var _sky: Weather
var _sound: Sound
var _volumes: Array[Button] = []  ## Mute, then louder and louder.
var _traces: Traces
var _weather: Label
var _close: Button
var _objective: Label
var _turn: Label
var _bar: PanelContainer
var _name: Label
var _info: Label
var _order_buttons: Dictionary = {}
var _what: Label
var _buttons: HBoxContainer
var _beats: HBoxContainer
var _beat_label: Label
var _hint: PanelContainer
var _hint_text: Label
var _beat_buttons: Array[Button] = []
var _flare: Button  ## Starts an order on a signal.
var _fuse: HBoxContainer  ## The clock of the charge: not yet, and the beats of this turn and the next.
var _fuse_buttons: Array[Button] = []
var _then: Battle  ## Where everyone would be when it goes off, or null.
var _charge: Button  ## Opens that clock.
var _aide: Button  ## Who came along. Opens what he or she can do.
var _people: HBoxContainer  ## Who can come along, on turn 1.
var _wading: BattleMap  ## The ground with the ford that was chosen, see _ground_for.
var _wading_at: int = -1
var _said: Label
var _air: Button  ## Starts and ends drawing the line of a plane, while no unit is selected.
var _no_air: Button  ## Takes that plane back.
var _pins: Control  ## Your command points.
var _go: Button
var _go_fill: ColorRect
var _watch: PanelContainer
var _watch_label: Label
var _pause: Button
var _menu: PanelContainer
var _replay: Button
var _timer: Button  ## Arms the stopwatch.
var _undo: Button  ## Takes back the new orders in a stopped turn.
var _skip: Button
var _go_on: Button  ## The two choices in a stopped turn.
var _redirect: Button
var _supplies: Button  ## How many you have left. Opens the panel to call in units.
var _shop: PanelContainer  ## That panel, while it is the open menu.
var _shop_text: Label
var _shop_rows: Dictionary = {}  ## Kind of unit to its [price, minus, count, plus].
var habits := Habits.new()  ## What the enemy's troops saw of how you fight.
var _codebook := Codebook.new()
var _listened: Array[bool] = []  ## Per turn played: whether someone could overhear the enemy's word.
var _strip: Button  ## The word on the radio. Opens the codebook.
var _codes: PanelContainer  ## The codebook, while it is the open menu.
var _papers: PanelContainer  ## Papers to write or read, while they are the open menu.
var _write: Button  ## Lets the chosen unit carry papers.
var _telegram: PanelContainer  ## The telegram, while it is the open menu.


func start(id: String, new_seed: int, saved: Dictionary = {}) -> void:
	map_id = id
	seed_value = new_seed
	battle = _new_battle()
	_build()
	for turn: Dictionary in saved.get("turns", []):
		_run(_orders_from(turn), from_pairs(turn.get("stop", [])))
		history.append(turn)
	enemy_plan = saved.get("plan", "")
	plans = saved.get("plans", [])
	for key: String in saved.get("draft", {}):
		orders[int(key)] = Order.from_dict(saved.draft[key])
	if board.large:
		_show_troops()
	_armed = saved.get("armed", false)
	if saved.has("half"):
		_half = saved.half
		for s: Dictionary in _half.why:
			_why.append({"unit": int(s.unit), "hex": int(s.hex), "text": s.text})
		orders = from_pairs(_half.again)
		_expected = battle.expected(0)
		_start_turn(_orders_from(_half.turn))
		_keep_traces(battle.turn, 0)
		_freeze()
		return
	_think()
	_plan()


## The battle as it begins.
func _new_battle() -> Battle:
	var data := Battle.load_data(map_id) if scenario.is_empty() else scenario
	return Battle.create(data, seed_value) if force.is_empty() else Force.battle(data, seed_value, force)


static func _orders_from(turn: Dictionary) -> Dictionary:
	var all := {}
	for key: String in turn:
		if key != "stop":
			all[int(key)] = Order.from_dict(turn[key])
	return all


## New orders halfway a turn, as the save has them. A list, because the first one counts as the first.
static func pairs(again: Dictionary) -> Array:
	return again.keys().map(func(id: int) -> Array: return [id, (again[id] as Order).to_dict()])


static func from_pairs(list: Array) -> Dictionary:
	var again := {}
	for p: Array in list:
		again[int(p[0])] = Order.from_dict(p[1])
	return again


## Plays one turn by the rules, and keeps what the player saw of it. again: the new orders halfway.
func _run(all: Dictionary, again: Dictionary = {}) -> void:
	var played := battle.turn
	_start_turn(all)
	_end_turn(again)
	_keep_traces(played, 0)


## The first three beats.
func _start_turn(all: Dictionary) -> void:
	_listened.append(Codewords.listens(battle, 0))
	_bridges_before = battle.bridges.duplicate()
	_frames = [_snapshot(all)]
	board.wades = [[]]
	board.smokes = [battle.smoke.duplicate()]
	board.sights = [battle.in_sight(0)]
	board.depots = [battle.cache_seen[0].keys()]
	board.empties = [battle.gun_seen[0].duplicate()]
	board.litters = [_lying(battle, battle.wounded_seen[0])]
	battle.after_beat = func() -> void:
		habits.see(battle)
		_frames.append(_snapshot())
		board.smokes.append(battle.smoke.duplicate())
		board.sights.append(battle.in_sight(0))
		board.wades.append(Array(battle.fords).filter(func(h: int) -> bool: return h >= 0 and (h == battle.fords[0] or board.sights[-1][h] == 1)))
		board.depots.append(battle.cache_seen[0].keys())
		board.empties.append(battle.gun_seen[0].duplicate())
		board.litters.append(_lying(battle, battle.wounded_seen[0]))
	battle.begin(all)
	battle.play(Battle.STOP)
	_story = _seen_story()


## The rest, with the new orders of both sides.
func _end_turn(again: Dictionary) -> void:
	battle.redirect(again)
	_frames[-1] = _snapshot()
	battle.play(Battle.BEATS)
	battle.after_beat = Callable()
	_story = _seen_story()


## played: the turn. after: the beats up to this one have left theirs already.
func _keep_traces(played: int, after: int) -> void:
	_traces.add(battle, played, _frames, _story.filter(func(e: Dictionary) -> bool: return e.beat > after))


## What the player could notice of this turn so far.
func _seen_story() -> Array[Dictionary]:
	var all := _dressed(battle)
	for e in all:
		if e.t == "lane":
			_blur_lane(e)
	return all.filter(_witnessed)


## What happened, with what the board needs to show arrivals and caches in a supply battle.
func _dressed(b: Battle) -> Array[Dictionary]:
	var all := b.events.duplicate(true)
	if b.data.has("supplies"):
		for e in all:
			if e.t == "arrive":
				e.token = _token_of(b.unit(e.unit))
			elif e.t == "cache":
				e.side = b.unit(e.unit).side
	return all


## Leaves of a fire lane only what the player can notice: who was hit in sight, and of a gun out of sight only the hexes
## where it hits your own units.
func _blur_lane(e: Dictionary) -> void:
	var now := _frames[e.beat]
	var seen := func(id: int) -> bool: return now.has(id) and now[id].seen
	e.hits = Array(e.hits).filter(seen)
	if not seen.call(e.unit):
		e.hits = e.hits.filter(func(id: int) -> bool: return now[id].side == 0)
		e.path = PackedInt32Array(e.hits.map(func(id: int) -> int: return now[id].hex))


## May the player know that this happened? An enemy that falls or surrenders must be in sight at that moment. One that
## comes in or takes a cache does so in secret, unless its hex was in sight just before, and the unit is in sight after.
## Whoever mans a gun or picks up survivors must be in sight before and after. That a crew left a gun shows only on the
## map, if the player sees it lie there.
func _witnessed(e: Dictionary) -> bool:
	if e.t in ["destroyed", "left", "surrender", "captured"]:
		return e.seen or battle.unit(e.unit).side == 0
	if e.t == "found":
		return battle.attacker() == 0
	if e.t == "no_plane":
		return e.side == 0
	if e.t == "ford":
		return e.side == 0 or board.wades.any(func(seen: Array) -> bool: return e.hex in seen)
	if e.t in ["flight", "strike"]:
		return e.side == 0 or part_in_sight(e, board.sights[e.beat - 1], board.sights[e.beat])
	if e.t == "papers":
		return e.side == 0 and _frames[e.beat].has(e.unit) and _frames[e.beat][e.unit].seen
	if e.t == "lane":
		return not e.path.is_empty()
	if e.t in ["starts", "waited"]:
		return battle.unit(e.unit).side == 0  # Who waited for a signal is a secret too.
	if e.t in ["gun_left", "manned", "picked_up"] and battle.unit(e.unit).side == 1:
		return e.t != "gun_left" and [_frames[-1], _snapshot()].all(func(f: Dictionary) -> bool: return f.has(e.unit) and f[e.unit].seen)
	if not e.t in ["arrive", "cache"] or battle.unit(e.unit).side == 0:
		return true
	var after: Dictionary = _snapshot() if e.t == "arrive" else _frames[e.beat]
	var before: PackedByteArray = board.sights[-1 if e.t == "arrive" else e.beat - 1]
	return before[e.hex] == 1 and after.has(e.unit) and after[e.unit].seen and not (e.t == "cache" and e.hex in board.depots[e.beat])


## Of an enemy plane the player only sees what happens over ground in sight. The other hexes become -1.
static func part_in_sight(e: Dictionary, before: PackedByteArray, after: PackedByteArray) -> bool:
	e.hexes = PackedInt32Array(Array(e.hexes).map(func(h: int) -> int: return h if before[h] == 1 or after[h] == 1 else -1))
	return Array(e.hexes).max() >= 0


# --- What a large map shows ---


## Your units, at the size to give orders on.
func _show_troops() -> void:
	var places := battle.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.alive).map(func(u: Unit) -> Vector2: return board.at(u.hex))
	if places.is_empty():
		places = [board.at(battle.zone[0])]
	var part := Rect2(places[0], Vector2.ZERO)
	for p: Vector2 in places:
		part = part.expand(p)
	lens.show_place(part.get_center(), 1.0)


## Shows a large map from as close as possible with all of the action in view, and then leaves it there: a camera
## that follows each shot would never be calm.
func _show_action() -> void:
	if not board.large:
		return
	if not lens.guided:
		_view_before = [lens.view().get_center(), lens.zoom]
	var part := board.action()
	if part.has_area() and (lens.zoom < 1 or not lens.view().encloses(part)):
		lens.show_place(part.get_center(), minf(1.0, lens.fit(part.size)), Lens.GLIDE)
	lens.guided = true


# --- Phases ---


## The enemy makes its plan from its own view, before the player gives any order.
func _think() -> void:
	_ai = AI.new()
	_plan_before = enemy_plan
	var view := battle.view(1)
	# Its own copy of the ground, so both threads can look up lines of sight.
	view.map = battle.map.copy()
	var leader := battle.commander
	var s := seed_value
	var last := enemy_plan
	var result := {}
	_ai.set_meta("result", result)
	# In the practice battle the enemy only holds its place.
	if battle.data.get("enemy_waits", false):
		_ai_ms = 0
		return
	var job := func() -> void:
		var t := Time.get_ticks_msec()
		result.merge(_ai.plan(view, 1, s, last, leader))
		_ai_ms = Time.get_ticks_msec() - t
	_task = WorkerThreadPool.add_task(job)


func _thought() -> void:
	if _task < 0:
		enemy_orders = {} if battle.data.get("enemy_waits", false) else enemy_orders
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	enemy_orders = _ai.get_meta("result")
	enemy_plan = _ai.name
	thinking.append(_ai_ms)
	read = battle.read(0, enemy_orders)


func _plan() -> void:
	_state = "wait"
	board.clock = -1
	board.planning = false
	_watch.hide()
	_bar.show()
	_turn.text = "Turn %d of %d" % [battle.turn, battle.last_turn()]
	_turn.text += "\nEnemies: you know of %d of at most %d" % [battle.known[0].size(), maxi(battle.known[0].size(), battle.most_enemies(0))]
	var open := _names(func(p: int) -> bool: return battle.alone_in(p) != battle.attacker())
	var lacking := battle.need() - battle.places.size() + open.size()
	var rest := " or ".join(open) if lacking == 1 else Forecast._list(open)
	if lacking > 1 and lacking < open.size():
		rest = "%d of %s" % [lacking, rest]
	if battle.leaver == 0:
		_turn.text += "\nYou broke off. %d more %s to get out" % [battle.to_save, "has" if battle.to_save == 1 else "have"]
	elif battle.held > 0 and battle.can_win_early():
		_turn.text += "\nHold %s %s" % ["it" if battle.need() == 1 else "them", "one more turn" if battle.hold_turns() - battle.held == 1 else "%d more turns" % (battle.hold_turns() - battle.held)]
	elif battle.can_win_early() and not battle.in_time():
		_turn.text += "\nToo late to take " + rest
	elif battle.exits.is_empty() and battle.can_win_early() and battle.turn + battle.hold_turns() - 1 == battle.last_turn():
		_turn.text += "\nLast chance to take " + rest
	elif battle.can_win_early() and battle.places.size() > 1:
		_turn.text += "\nYou still need " + rest
	if not battle.exits.is_empty() and battle.leaver < 0:
		_turn.text += "\n" + _out_text()
	if _waiting() > 0:
		_turn.text += "\nWaiting for room: %d of your units" % _waiting()
	if battle.data.has("supplies") and battle.turn < battle.last_turn():
		_turn.text += "\n" + Forecast.POSSIBLE
	for g in battle.expected(0):
		if g.has("secret"):
			continue
		if g.turn > battle.turn:
			_turn.text += "\n%s help comes on turn %d, from %s" % ["Your" if g.side == 0 else "Enemy", g.turn, g.from]
		else:
			_turn.text += "\nYour help from %s waits for room: %d" % [g.from, (g.units as Array).size()]
	if _my_plane_comes():
		_turn.text += "\nYour plane comes this turn, on beat %d" % Flight.beat(battle.map, battle.flights[0].mark, battle.flights[0].dir)
	if battle.engines(0) != "":
		_turn.text += "\nEngines in the %s: an enemy plane comes" % battle.engines(0)
	if _found_papers() != "":
		_turn.text += "\nPapers: \u201c%s\u201d\n%s" % [_found_papers(), Sheet.WARNING]
	_weather.text = _conditions_text() + (_leader_text() if battle.turn == 1 else "")
	_refresh()
	if battle.prize >= 0 and battle.turn == int(battle.data.telegram.turn):
		_show_telegram()


## How many units have left over the exit, and how many it takes.
func _out_text() -> String:
	return "%s out: %d. %d more %s" % ["Your units" if battle.attacker() == 0 else "Enemy units", battle.out, battle.need() - battle.out, "to win" if battle.attacker() == 0 else "and you lose"]


## The names of these places.
func _names(which: Callable) -> PackedStringArray:
	return PackedStringArray(range(battle.places.size()).filter(which).map(battle.place_name))


## Keeps the orders as they were, in case this finger turns out to be the first of two.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_before = [orders.duplicate(), assumed.duplicate(), board.selected]


func _on_two_fingers() -> void:
	if board.let_go():
		orders = _before[0]
		assumed = _before[1]
		board.selected = _before[2]
		_refresh()


func _process(delta: float) -> void:
	board.blocked = lens.busy
	_whole.visible = lens.zoom > lens.whole or board.large
	_whole.text = "Whole map" if lens.zoom > lens.whole else "Your troops"
	if _state == "wait" and (_task < 0 or WorkerThreadPool.is_task_completed(_task)):
		_thought()
		_state = "plan"
		board.planning = true
		_sound.make("paper")
		if _word_of(battle.turn) != "":
			_codebook.hear(battle.commander.name, _word_of(battle.turn))
			_sound.make("radio")
		if battle.flights.any(func(f: Dictionary) -> bool: return not f.is_empty()):
			_sound.make("plane")
		_save()
		_refresh()
		if _found_papers() != "" and battle.finds[0].found == battle.turn - 1 and not (is_instance_valid(_telegram) and _telegram == _menu and _menu.visible):
			_read_papers()
	if _state == "plan":
		_held = _held + delta if _go.button_pressed else 0.0
		_go_fill.size = Vector2(_go.size.x * minf(1.0, _held / 0.45), 10)
		if _held > 0.45:
			_held = 0
			_execute()
	if _state == "watch" or _state == "study":
		# The first frame still holds the working out of the turn.
		if board.clock > 0.2:
			pace.add(delta)
		_sound.reach(board.clock)
		_watch_label.text = "Beat %d of %d" % [board.beat(), Battle.BEATS]
		if _state == "study":
			_watch_label.text = "Turn %d. Enemy plan: %s. %sBeat %d" % [_chapter + 1, _chapters[_chapter].plan, _chapters[_chapter].papers, board.beat()]
		if board.clock > board.length():
			if _state == "watch":
				_after()
			elif _chapter + 1 < _chapters.size():
				_open_chapter(_chapter + 1)
			else:
				_end_study()
	_light()


func _execute() -> void:
	_go.set_pressed_no_signal(false)
	if battle.stopped():
		_resume(orders)
		return
	var all := enemy_orders.duplicate()
	all.merge(orders)
	var turn := {}
	for id: int in all:
		turn[str(id)] = (all[id] as Order).to_dict()
	_expected = battle.expected(0)
	var foreseen := [Forecast.make(battle, 0, orders, assumed, read).trouble if _armed and Stopwatch.ready(battle, 0) else {}, Stopwatch.foresee(battle, 1, enemy_orders)]
	_start_turn(all)
	_why = Stopwatch.surprises(battle, 0, foreseen[0]) if _armed and Stopwatch.ready(battle, 0) else []
	# The enemy decides now, before the player does. In the practice battle it has no stopwatch.
	if not battle.data.get("enemy_waits", false):
		var again := Stopwatch.answer(battle, 1, foreseen[1], battle.commander)
		if not again.is_empty():
			turn.stop = pairs(again)
	orders = {}
	assumed = {}
	aiming = ""
	board.selected = -1
	_half = {"turn": turn, "why": _why, "again": []}
	if _why.is_empty():
		_resume({})
		return
	_keep_traces(battle.turn, 0)
	_state = "watch"
	_save()
	_play()
	board.halting = true
	_show_action()


## Plays the rest of the turn, and shows what the player hasn't seen of it yet. again: the player's new orders.
func _resume(again: Dictionary) -> void:
	var stopped := not _why.is_empty()
	var turn: Dictionary = _half.turn
	if not again.is_empty():
		turn.stop = turn.get("stop", []) + pairs(again)
		_armed = false
	var played := battle.turn
	_end_turn(from_pairs(turn.get("stop", [])))
	_armed = _armed and Stopwatch.ready(battle, 0)
	_keep_traces(played, Battle.STOP if stopped else 0)
	history.append(turn)
	plans.append(enemy_plan)
	_half = {}
	_why = []
	_report = _tell(_expected)
	orders = {}
	assumed = {}
	aiming = ""
	board.selected = -1
	board.surprises = []
	_state = "watch"
	if battle.winner < 0:
		_save()
		_think()
	else:
		ended.emit(battle)
		DirAccess.remove_absolute(save_path)
	_play()
	if stopped:
		_turn.text = "Turn %d of %d" % [played, battle.last_turn()]
		# From the end of beat 3, so the radio of whoever gave new orders is heard.
		board.clock = board.after_moves(Battle.STOP)
		_sound.skip(board.clock)
	_show_action()


## The turn stands still after beat 3, and shows why.
func _freeze() -> void:
	_state = "stop"
	board.halting = false
	board.planning = false
	board.clock = -1
	board.surprises.assign(_why)
	read = battle.read(0, from_pairs(_half.turn.get("stop", [])))
	_bar.hide()
	_watch.show()
	_turn.text = "Turn %d of %d\nStopped after beat %d" % [battle.turn, battle.last_turn(), Battle.STOP]
	_weather.text = _conditions_text()
	_watch_label.text = "Not foreseen: %s" % Forecast._list(PackedStringArray(_why.slice(0, 2).map(_surprise_text)))
	if _why.size() > 2:
		_watch_label.text += ", and %d more" % (_why.size() - 2)
	_refresh()


func _surprise_text(s: Dictionary) -> String:
	var u := battle.unit(s.unit)
	return "a new enemy, %s" % u.type.name.to_lower() if u.side == 1 else "%s %s" % [u.name, (s.text as String).to_lower()]


## The player wants to use the stopwatch: orders as while planning, but for two units.
func _change_orders() -> void:
	_state = "plan"
	board.planning = true
	_watch.hide()
	_bar.show()
	_refresh()


func _take_back() -> void:
	orders = {}
	aiming = ""
	_save()
	_refresh()


func _on_timer() -> void:
	if _state != "plan" or battle.stopped():
		return
	if Stopwatch.ready(battle, 0):
		_armed = not _armed
		_sound.make("pencil")
		_save()
	board.selected = -1
	_refresh()
	_said.text = "You don't have the command points for the stopwatch" if not Stopwatch.ready(battle, 0) else ("Stopwatch on: the turn stops after beat 3 if a new enemy appears within 5 hexes, or a unit of yours is pinned, broken, stopped or lost against the forecast. Then you can go on, or pay %d command points and give two units new orders" % Command.price("stopwatch") if _armed else "Stopwatch off: the turn plays to its end")


## Passes the light of this moment to the ground, and the time to the traces.
func _light() -> void:
	_ground.flash = _sky.flash
	_ground.lights = _traces.lights + board.lights
	_traces.turn = battle.turn
	_traces.beat = float(Battle.STOP) if battle.stopped() else 0.0
	if board.clock >= 0:
		_traces.turn = _turn_shown()
		_traces.beat = board.beat() - 1 + (1.0 if board.part() > 0.6 else 0.0)
	_ground.sight = board.sight if board.clock < 0 else (board.sights[board.beat() - (0 if board.part() > 0.6 else 1)] if not board.sights.is_empty() else PackedByteArray())
	_ground.look.fog_now = _ground.look.get("fog", 0.0) if battle.conditions.limits(_traces.turn) else 0.15


# --- Looking back ---


## Plays the whole battle again with everything visible, and the enemy's orders as arrows.
func _study() -> void:
	_chapters = []
	var b := _new_battle()
	for i in history.size():
		var all := _orders_from(history[i])
		var chapter := {"frames": [_truth(b)] as Array[Dictionary], "smokes": [b.smoke.duplicate()] as Array[Dictionary], "bridges": b.bridges.duplicate(), "owners": b.owners.duplicate(), "depots": [b.caches.duplicate()], "empties": [b.guns.duplicate()], "wades": [[]], "marks": _marks(b), "litters": [_lying(b, b.wounded)]}
		chapter.plan = plans[i] if i < plans.size() and plans[i] != "" else "stay"
		chapter.papers = ("He believed your papers. " if Satchel.believed(b, 1) else "He didn't believe your papers. ") if Satchel.counts(b, 1) else ""
		var arrows: Array[Dictionary] = []
		for u in b.units:
			var o: Order = all.get(u.id, Order.along(u.rest_of_path()) if u.walking() else u.order)
			if u.side == 1 and u.alive and not u.broken and (o.shells() or (o.moves() and not o.path.is_empty())):
				var way := PackedInt32Array([u.hex])
				way.append_array(PackedInt32Array([o.target]) if o.shells() else o.path)
				arrows.append({"path": way, "colour": Look.AMBER if o.type == Order.ASSAULT or o.shells() else Color("e0705c"), "width": 6.0 if o.shells() else 9.0, "dashed": o.shells()})
		if not b.flights[1].is_empty():
			arrows.append({"path": Flight.way(b.map, b.flights[1].mark, b.flights[1].dir), "colour": Look.AMBER, "width": 6.0, "dashed": true})
		chapter.arrows = arrows
		b.after_beat = func() -> void:
			chapter.frames.append(_truth(b))
			chapter.smokes.append(b.smoke.duplicate())
			chapter.depots.append(b.caches.duplicate())
			chapter.empties.append(b.guns.duplicate())
			chapter.wades.append(Array(b.fords).filter(func(h: int) -> bool: return h >= 0))
			chapter.litters.append(_lying(b, b.wounded))
		b.resolve(all, from_pairs(history[i].get("stop", [])))
		b.after_beat = Callable()
		chapter.story = _dressed(b)
		chapter.wreck = _wreck_of(b)
		_chapters.append(chapter)
	_open_chapter(0)


func _open_chapter(i: int) -> void:
	_chapter = i
	var c := _chapters[i]
	var follow := _state != "study" or lens.guided
	_play()
	_state = "study"
	_close.show()
	board.smokes = c.smokes
	board.sights = []
	board.depots = c.depots
	board.marks = c.marks
	board.empties = c.empties
	board.wades = c.wades
	board.litters = c.litters
	board.bridges = c.bridges
	board.wreck = c.wreck
	board.owners = c.owners
	_turn.text = "Turn %d of %d" % [i + 1, battle.last_turn()]
	_show_word()
	board.plan = c.arrows
	board.lead = 1.6
	board.play(c.frames, c.story)
	if follow:
		_show_action()
	_sound.follow(board, battle, c.frames, c.story)


func _end_study() -> void:
	_sound.stop()
	board.plan = []
	board.lead = 0.0
	board.owners = battle.owners
	board.bridges = battle.bridges
	board.wreck = _wreck_of(battle)
	board.running = false
	board.clock = -1
	_close.hide()
	_over()


func _truth(b: Battle) -> Dictionary:
	var all := {}
	for u in b.units:
		if u.alive:
			all[u.id] = _token_with(u, b.specialists[u.side])
	_load_tanks(all)
	return all


func _play() -> void:
	_state = "watch"
	_bar.hide()
	_hint.hide()
	_supplies.hide()
	_charge.hide()
	_aide.hide()
	if _shopping() or _reading() or (is_instance_valid(_papers) and _papers == _menu) or (is_instance_valid(_telegram) and _telegram == _menu):
		_menu.hide()
	_show_word()
	_watch.show()
	_show_stopwatch()
	board.halting = false
	_pause.text = "Pause"
	pace = FramePace.new()
	board.bridges = _bridges_before
	board.wreck = _wreck_of(battle)
	board.charge = {}
	board.play(_frames, _story)
	_sound.follow(board, battle, _frames, _story)


func _after() -> void:
	board.running = false
	board.clock = -1
	board.owners = battle.owners
	if battle.stopped():
		_freeze()
		return
	if battle.winner >= 0:
		_over()
		return
	# Back to where the player was planning, unless they moved the map themselves.
	if lens.guided:
		lens.show_place(_view_before[0], _view_before[1], Lens.GLIDE)
	_plan()


func _over() -> void:
	_state = "over"
	_turn.text = "Turn %d of %d" % [battle.turn - 1, battle.last_turn()]
	board.planning = false
	_refresh()
	_bar.hide()
	_hint.hide()
	_watch.hide()
	_strip.hide()
	# Show where everything really was.
	for u in battle.units:
		if u.alive:
			board.tokens[u.id] = _token_with(u, battle.specialists[u.side])
	_load_tanks(board.tokens)
	for h in battle.caches:
		board.caches.append({"hex": h, "seen": true})
	board.guns = battle.guns.duplicate()
	board.lying = _lying(battle, battle.wounded)
	board.queue_redraw()
	if board.large:
		lens.reset()
	var won := battle.winner == 0
	var lost := [0, 0]
	for u in battle.units:
		if not u.alive and not u.out:
			lost[u.side] += 1
	var mine := Forecast._list(_names(func(p: int) -> bool: return battle.owners[p] == 0))
	var theirs := Forecast._list(_names(func(p: int) -> bool: return battle.owners[p] == 1))
	var why: String
	if battle.leaver == 0:
		why = "You broke off the battle, and enough of your units got out over your own edge." if battle.withdrawn else "You broke off the battle, but too few of your units got out over your own edge."
	elif not battle.exits.is_empty() and not battle.gone(1 - battle.attacker()):
		why = ("%d of your units got out. You needed %d." if battle.attacker() == 0 else "%d enemy units got out. They needed %d.") % [battle.out, battle.need()]
	elif battle.gone(1 - battle.winner):
		why = "Nothing is left of the other side." if won else "None of your units are left."
	elif battle.attacker() == 0 and not won and battle.owner == 0:
		why = "Time ran out before you had held %s long enough." % mine
	elif battle.attacker() == 0:
		why = "%s %s yours." % [mine, "is" if battle.owners.count(0) == 1 else "are"] if won else "Time ran out, and the enemy still holds %s." % theirs
	else:
		why = "%s %s yours after the last turn." % [mine, "is" if battle.owners.count(0) == 1 else "are"] if won else "The enemy holds %s." % theirs
	var box := _open_menu("Victory" if won else ("Withdrawn in good order" if battle.withdrawn else "Defeat"), why + "\nTurns: %d. Units lost: %d of yours, %d of the enemy." % [battle.turn - 1, lost[0], lost[1]])
	_put_menu_beside(battle.zone)  # So you see how it ended.
	box.custom_minimum_size.x = 400
	_menu_button(box, "Look at the field", func() -> void: pass)
	_menu_button(box, "Study it with the enemy's plan", _study)
	if not scenario.is_empty():
		_menu_button(box, "Back to the campaign", func() -> void: closed.emit())
		return
	_menu_button(box, "Again, other starting positions" if force.is_empty() else "Again, another enemy force", func() -> void: again.emit(map_id, seed_value / 100 * 100 + (seed_value % 100 + 1) % 99))
	_menu_button(box, "Again, same enemy", func() -> void: again.emit(map_id, seed_value))
	_menu_button(box, "Choose another battle", func() -> void: closed.emit())


## Moves the menu to the side with the most room beside these hexes.
func _put_menu_beside(hexes: PackedInt32Array) -> void:
	var columns := Array(hexes).map(func(z: int) -> int: return z % battle.map.width)
	var left: bool = columns.min() > battle.map.width - 1 - columns.max()
	_menu.anchor_left = 0.0 if left else 1.0
	_menu.anchor_right = _menu.anchor_left
	_menu.grow_horizontal = GROW_DIRECTION_END if left else GROW_DIRECTION_BEGIN
	_menu.offset_left = 18.0 if left else -18.0
	_menu.offset_right = _menu.offset_left


func _save() -> void:
	var draft := {}
	var all := {"version": VERSION, "map": map_id, "seed": seed_value, "plan": enemy_plan if _state == "watch" or battle.stopped() else _plan_before, "turns": history, "plans": plans, "draft": draft, "armed": _armed}
	if battle.stopped():
		_half.again = pairs(orders)
		all.half = _half
	else:
		for id: int in orders:
			draft[str(id)] = (orders[id] as Order).to_dict()
	if not force.is_empty():
		all.force = force
	store(save_path, all)


## Writes a save in one go: whatever happens halfway, the old one is still there.
static func store(path: String, what: Dictionary) -> void:
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(what))
	f.close()
	DirAccess.rename_absolute(path + ".new", path)


static func saved_game(path: String = SAVE) -> Dictionary:
	var d := stored(path)
	return d if d.get("version") == float(VERSION) else {}


## There is a battle from an earlier version, which can't go on under the new rules.
static func outdated_save(path: String = SAVE) -> bool:
	var d := stored(path)
	return not d.is_empty() and d.get("version") != float(VERSION)


static func stored(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


# --- What the player may see ---


func _token_of(u: Unit) -> Dictionary:
	return {"side": u.side, "kind": u.kind, "hex": u.hex, "facing": u.facing, "strength": u.strength, "suppression": u.suppression, "state": u.state_name(), "dug": u.dug_in, "cut": u.cut > 0, "seen": true, "on": u.on, "skills": u.able()}


## Survivors on the map, with the number of turns in which they can still be picked up.
func _lying(b: Battle, book: Dictionary) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for id: int in book:
		all.append({"id": id, "hex": book[id].hex, "side": book[id].side, "turns": mini(Battle.LIE_TURNS, book[id].until - b.turn + 1)})
	return all


## The same, with the portrait of this specialist if he or she is with this unit.
func _token_with(u: Unit, s: Specialist) -> Dictionary:
	return _token_of(u).merged({"aide": s.who, "aide_done": s.used} if s != null and s.unit == u.id else {})


## given: the orders of this turn, for who comes along with whom.
func _snapshot(given: Dictionary = orders) -> Dictionary:
	var all := {}
	var mine := _specialist(given)
	for u in battle.units:
		if u.side == 0 and u.alive:
			all[u.id] = _token_with(u, mine)
	for id: int in battle.known[0]:
		var s: Sighting = battle.known[0][id]
		var state := "Broken" if s.broken else ("Pinned" if s.suppression >= Unit.PINNED else "Steady")
		all[id] = {"side": 1, "kind": s.kind, "hex": s.hex, "facing": s.facing, "strength": s.strength, "suppression": s.suppression, "state": state, "dug": s.dug_in, "cut": s.cut > 0, "seen": s.seen, "turn": s.turn, "told": s.told, "prisoners": s.prisoners, "on": battle.tank_of(0, id), "skills": s.skills}
	var theirs := battle.specialists[1]
	if theirs != null and theirs.shown and all.has(theirs.unit) and all[theirs.unit].seen:
		all[theirs.unit].merge({"aide": theirs.who, "aide_done": theirs.used})
	_load_tanks(all)
	return all


## Gives each tank the kind of unit that rides on it, to show there.
static func _load_tanks(all: Dictionary) -> void:
	for id: int in all:
		if all.has(all[id].on):
			all[all[id].on].rider = all[id].kind


## The most important things that happened, for the start of the next turn. expected: who was on the way before.
func _tell(expected: Array[Dictionary]) -> String:
	var said: PackedStringArray = []
	if _found_papers() != "" and battle.finds[0].found == battle.turn - 1:
		said.append("you found enemy papers")
	for e in _story:
		if e.t == "objective":
			said.append("%s is %s" % [battle.place_name(e.place), "yours" if e.side == 0 else "lost"])
		elif e.t == "prize":
			said.append("%s the %s: %s" % ["you have" if e.side == 0 else "the enemy has", battle.data.telegram.prizes[battle.prize].name, _gain(battle.prize, e.side)])
		elif e.t == "waited":
			said.append(("no command points were left for the signal to " if e.broke else "no signal came for ") + battle.unit(e.unit).name)
		elif e.t == "signal" and e.side == 1:
			said.append("the enemy fired a signal")
		elif e.t == "no_plane":
			said.append("no command points were left for your plane")
		elif e.t == "officer":
			said.append("%s lost its officer" % (battle.unit(e.unit).name if e.side == 1 else "the enemy %s" % battle.unit(e.unit).type.name.to_lower()))
		elif e.t == "ford" and e.side == 1:
			said.append("the enemy waded through the river")
		elif e.t == "strike" and e.side == 1:
			said.append("an enemy plane struck")
		elif e.t == "radio" and e.side == 1:
			said.append("the enemy gave new orders halfway")
		elif e.t == "blast":
			said.append("the %s went up" % _bridge_name(e.hex))
		elif e.t == "pulled":
			said.append("the charge under the %s was pulled out" % _bridge_name(e.hex))
		elif e.t == "manned":
			said.append("%s manned the %s" % [battle.unit(e.unit).name if battle.unit(e.unit).side == 0 else "the enemy", UnitType.all[e.kind].name.to_lower()])
		elif e.t == "gun_left" and battle.unit(e.unit).side == 0 and battle.unit(e.unit).alive:
			said.append(battle.unit(e.unit).name + " left its gun behind")
		elif e.t == "picked_up":
			var ours: bool = battle.unit(e.unit).side == 0
			var who := battle.unit(e.unit).name if ours else "the enemy"
			if e.from == 0:
				said.append("%s %s survivors of %s" % [who, "picked up" if ours else "captured", battle.unit(e.lost).name])
			else:
				said.append(who + (" took prisoners" if ours else " picked up survivors"))
		elif e.t == "captured":
			said.append("survivors of %s fell into enemy hands" % battle.unit(e.unit).name if e.side == 0 else "you took prisoners")
	for id: int in battle.talkers[0]:
		if battle.talkers[0][id] == battle.turn - 1 and battle.known[0].has(id) and not battle.unit(id).broken:
			said.append("men of the enemy %s talk: tap it to see its order" % battle.unit(id).type.name.to_lower())
	var told := battle.known[0].values().filter(func(s: Sighting) -> bool: return s.prisoners and s.turn == battle.turn).size()
	if told > 0:
		said.append("prisoners told where %d enem%s" % [told, "y is" if told == 1 else "ies are"])
	var act: Dictionary = history[-1].get(str(Battle.helper(0)), {}) if not history.is_empty() else {}
	if not act.is_empty() and Order.from_dict(act).target >= 0 and battle.specialists[0].act() == "officer" and not battle.specialists[0].used:
		said.append("%s couldn't get to the officer, but can try again" % battle.specialists[0].name())
	var called := _story.filter(func(e: Dictionary) -> bool: return e.t == "arrive" and e.has("token"))
	var ours := called.filter(func(e: Dictionary) -> bool: return e.token.side == 0).size()
	if ours > 0:
		said.append("%d of your units came in from %s" % [ours, battle.entry(0).from])
	for e: Dictionary in called:
		if e.token.side == 1:
			said.append("enemy %s came in" % UnitType.all[e.token.kind].name.to_lower())
	var gone: Array = board.depots[0].filter(func(h: int) -> bool: return not battle.cache_seen[0].has(h))
	for e in _story:
		if e.t == "cache":
			said.append("you took %d supplies" % int(battle.data.supplies.cache) if e.side == 0 else "the enemy took a supply cache")
			gone.erase(e.hex)
	if not gone.is_empty():
		said.append("a supply cache is gone")
	for g in expected:
		if g.has("secret"):
			continue
		var came := (g.units as Array).filter(func(u: Unit) -> bool: return battle.unit(u.id) != null).size()
		if came > 0:
			said.append("%d of your units came in from %s" % [came, g.from])
		elif g.side == 1 and g.turn == battle.turn:
			said.append("enemy help was due from " + g.from)
	for e in _story:
		if e.t == "out":
			var u := battle.unit(e.unit)
			if u.side == 0:
				said.append(u.name + " got out")
			else:
				said.append("enemy %s got out" % u.type.name.to_lower() if _frames[-1].has(e.unit) and _frames[-1][e.unit].seen else "an enemy unit got out unseen")
	for e in _story:
		if e.t == "destroyed" or e.t == "left":
			var u := battle.unit(e.unit)
			if u.side == 0:
				said.append("%s %s" % [u.name, "lost" if e.t == "destroyed" else "fled the field"])
			else:
				said.append("Enemy %s %s" % [u.type.name.to_lower(), "destroyed" if e.t == "destroyed" else "fled the field"])
	for e in _story:
		if e.t == "surrender":
			var u := battle.unit(e.unit)
			said.append("%s surrendered" % u.name if u.side == 0 else "enemy %s surrendered" % u.type.name.to_lower())
	var cut := battle.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.alive and u.cut == 1)
	if not cut.is_empty():
		said.append("%d of your units %s cut off" % [cut.size(), "is" if cut.size() == 1 else "are"])
	return "Last turn: " + ", ".join(said) if not said.is_empty() else ""


# --- Calling in units ---


## The kinds of units chosen to come in this turn.
func _called() -> PackedInt32Array:
	return (orders[Battle.buyer(0)] as Order).path.duplicate() if orders.has(Battle.buyer(0)) else PackedInt32Array()


## The supplies that are left after what was chosen this turn.
func _left() -> int:
	return Array(_called()).reduce(func(n: int, kind: int) -> int: return n - UnitType.all[kind].cost, battle.pool[0])


## Your units that were paid for earlier, but have no room on the map yet.
func _waiting() -> int:
	return battle.expected(0).reduce(func(n: int, g: Dictionary) -> int: return n + ((g.units as Array).size() if g.has("secret") else 0), 0)


## Chooses one more unit of this kind, or takes one back.
func _call_in(kind: int, more: bool) -> void:
	var kinds := _called()
	if more:
		kinds.append(kind)
	else:
		kinds.remove_at(kinds.rfind(kind))
	if _state != "plan" or battle.buy_problem(0, kinds) != "":
		return
	if kinds.is_empty():
		orders.erase(Battle.buyer(0))
	else:
		orders[Battle.buyer(0)] = Order.buy(kinds)
	_sound.make("pencil")
	_save()
	_refresh()


func _shopping() -> bool:
	return is_instance_valid(_shop) and _shop == _menu and _menu.visible


func _on_supplies() -> void:
	if _shopping():
		_menu.hide()
		return
	var box := _open_menu("Call in units", "")
	_shop = _menu
	_shop_text = box.get_child(1)
	_shop_text.custom_minimum_size.y = 80
	_put_menu_beside(battle.entry(0).area)
	_shop_rows = {}
	for kind in UnitType.all.size():
		var type := UnitType.all[kind]
		if type.cost == 0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var icon := TextureRect.new()
		icon.texture = Look.icons[kind]
		icon.modulate = Look.INK
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(46, 46)
		icon.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(icon)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		var price := Look.label("", 21, Look.body)
		words.add_child(price)
		var role := Look.label(type.role, 18)
		role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role.custom_minimum_size.x = 360
		words.add_child(role)
		row.add_child(words)
		var minus := Look.button("\u2212", 30)
		var plus := Look.button("+", 30)
		for b: Button in [minus, plus]:
			b.custom_minimum_size = Vector2(Look.TOUCH, Look.TOUCH)
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			b.pressed.connect(_call_in.bind(kind, b == plus))
		var count := Look.label("", 26, Look.body)
		count.custom_minimum_size.x = 26
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.size_flags_vertical = SIZE_SHRINK_CENTER
		for c: Control in [minus, count, plus]:
			row.add_child(c)
		box.add_child(row)
		_shop_rows[kind] = [price, minus, count, plus]
	_menu_button(box, "Done", func() -> void: pass)
	_show_supplies()


func _show_supplies() -> void:
	var late := battle.turn >= battle.last_turn()
	_supplies.visible = battle.data.has("supplies")
	_supplies.disabled = late or _state != "plan" or battle.stopped()
	if not _supplies.visible:
		return
	var left := _left()
	_supplies.text = "Too late to call in units" if late else "Call in units: %d supplies" % left
	if not _shopping():
		return
	var chosen := _called()
	var there := battle.units.filter(func(u: Unit) -> bool: return u.side == 0 and u.alive).size() + _waiting()
	var over := there + chosen.size() - Battle.MOST_UNITS
	_shop_text.text = "You have %d supplies left. New units arrive in %s at the end of this turn.\n" % [left, battle.entry(0).from]
	if over > 0:
		_shop_text.text += "Only %d of your units fit on the map, so %d will wait for room." % [Battle.MOST_UNITS, mini(over, chosen.size() + _waiting())]
	else:
		_shop_text.text += "You have %d units. Beyond %d on the map, new ones wait for room." % [there, Battle.MOST_UNITS]
	for kind: int in _shop_rows:
		var row: Array = _shop_rows[kind]
		var type := UnitType.all[kind]
		var can := type.cost <= left
		row[0].text = "%s: %d supplies" % [type.name, type.cost] + ("" if can else ". You can't afford it")
		row[0].add_theme_color_override("font_color", Color(Look.INK, 1.0 if can else 0.6))
		row[1].disabled = not kind in chosen
		row[2].text = str(chosen.count(kind))
		row[3].disabled = not can


# --- The telegram, and breaking off ---


## The three side objectives, as both sides know them in this battle.
static func _marks(b: Battle) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in (b.data.telegram.prizes as Array).size() if b.data.has("telegram") else 0:
		var p: Dictionary = b.data.telegram.prizes[i]
		var name: String = (p.name as String).left(1).to_upper() + (p.name as String).substr(1)
		if b.prize < 0:
			all.append({"hex": b.prize_hex(i), "state": "?", "text": name + "?"})
		elif i == b.prize:
			all.append({"hex": b.prize_hex(i), "state": "real", "text": name if b.prize_side < 0 else name + (", yours" if b.prize_side == 0 else ", the enemy's"), "side": b.prize_side})
		elif b.prize_side < 0:
			all.append({"hex": b.prize_hex(i), "state": "crossed", "text": ""})
	return all


## What a side gets for this side objective.
func _gain(i: int, side: int) -> String:
	var p: Dictionary = battle.data.telegram.prizes[i]
	if p.has("turns"):
		return "for %d turns %s every enemy that moves" % [int(p.turns), "you see" if side == 0 else "it sees"]
	if p.kind == "depot":
		return "new %s come in from %s" % [p.unit, battle.entry(side).from]
	return "%s with strength %d join %s there" % [p.unit, int(p.strength), "you" if side == 0 else "it"]


func _mark_text(i: int) -> String:
	var name: String = battle.data.telegram.prizes[i].name
	if battle.prize < 0:
		return "Perhaps a %s. A telegram tells on turn %d. If real: %s" % [name, int(battle.data.telegram.turn), _gain(i, 0)]
	if i != battle.prize:
		return "There is no %s here, says the telegram" % name
	if battle.prize_side >= 0:
		return "The %s. %s has it" % [name, "Your side" if battle.prize_side == 0 else "The enemy"]
	return "The %s. For who is here at the end of a turn, once: %s" % [name, _gain(i, 0)]


func _show_telegram() -> void:
	var p: Dictionary = battle.data.telegram.prizes[battle.prize]
	var box := _open_menu("Telegram", "The %s is real. The other two are not.\n\nWhoever has an unbroken unit there at the end of a turn gets it, once. For you: %s.\n\nThe enemy reads the same telegram. You can win without it." % [p.name, _gain(battle.prize, 0)])
	box.custom_minimum_size.x = 420
	_telegram = _menu
	_put_menu_beside(PackedInt32Array([battle.prize_hex(battle.prize)]))
	_menu_button(box, "Understood", func() -> void: pass)
	var slip := _telegram
	await get_tree().process_frame
	if not is_instance_valid(slip):
		return
	var to := slip.position.y
	slip.position.y = -slip.size.y
	create_tween().tween_property(slip, "position:y", to, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _breaks_off() -> bool:
	return orders.has(Battle.quitter(0))


func _ask_break_off() -> void:
	var n := battle.half(0)
	var box := _open_menu("Break off?", "You can't win any more after this turn. If %d of your units get out over your own edge, on the left, before turn %d is over, you have withdrawn in good order. That is less bad than a defeat.\n\nA unit gets out when it is on the edge at the end of a turn and not broken. The enemy will come after you." % [n, battle.last_turn()])
	_menu_button(box, "Break off the battle", func() -> void:
		orders[Battle.quitter(0)] = Order.break_off()
		_sound.make("pencil")
		_save()
		_refresh())
	_menu_button(box, "Fight on", func() -> void: pass)


# --- The enemy's radio ---


## The enemy's word for its plan on this turn, or "" when nobody could hear it.
func _word_of(turn: int) -> String:
	var now := turn == battle.turn and not battle.stopped()
	if battle.data.get("enemy_waits", false) or not (Codewords.listens(battle, 0) if now else _listened[turn - 1]):
		return ""
	return Codewords.word(battle.commander, _plan_of(turn), turn, battle.last_turn(), seed_value)


func _plan_of(turn: int) -> String:
	if turn == battle.turn:
		return enemy_plan
	return plans[turn - 1] if turn <= plans.size() else ""


## The turn on the screen: the one being played or studied, or else the one being planned.
func _turn_shown() -> int:
	return _chapter + 1 if _state == "study" else (battle.turn - 1 if _state == "watch" and not battle.stopped() else battle.turn)


## Shows the word of this turn with what the player pencilled in. Only studying tells what it really meant.
func _show_word() -> void:
	_strip.visible = not battle.data.get("enemy_waits", false)
	_strip.disabled = _state == "wait"
	var word := _word_of(_turn_shown()) if _state != "wait" else ""
	_strip.text = "Radio: " + ("nothing heard" if word == "" else word)
	if word == "":
		return
	var meaning: String = _codebook.of(battle.commander.name).get(word, "")
	if _state == "study":
		var lied := _turn_shown() == Codewords.lie(battle.commander, battle.last_turn(), seed_value)
		_strip.text += ", a lie" if lied else ", which was: " + Codewords.kind(battle.commander, _plan_of(_turn_shown()))
	elif meaning != "":
		_strip.text += ", perhaps: " + meaning


func _reading() -> bool:
	return is_instance_valid(_codes) and _codes == _menu and _menu.visible


func _on_strip() -> void:
	if _reading():
		_menu.hide()
		return
	if board.running:
		_pause.pressed.emit()
	_open_codebook()


func _open_codebook() -> void:
	var leader := battle.commander
	var words := _codebook.of(leader.name)
	var text := "When your scouts, or a unit on a hill, stand still for a whole turn, you overhear the enemy's word for its next plan. Only you can listen in. The enemy can't."
	if leader.get("lies", false):
		text += "\n%s lies once per battle." % leader.name
	var heard := range(1, _turn_shown() + 1).filter(func(t: int) -> bool: return _word_of(t) != "").map(func(t: int) -> String: return "turn %d %s" % [t, _word_of(t)])
	if not heard.is_empty():
		text += "\n\nThis battle: %s." % ", ".join(heard)
	text += "\n\n" + ("No words yet." if words.is_empty() else "Tap a word to pencil in what you think it means.")
	var box := _open_menu("Codebook: " + leader.name, text)
	_codes = _menu
	_choices(box, words.keys(), func(word: String) -> String: return "%s: %s" % [word, words[word] if words[word] != "" else "?"], _ask_meaning)
	_menu_button(box, "Done", func() -> void: pass)


func _ask_meaning(word: String) -> void:
	var box := _open_menu(word, "What do you think it means? Studying the battle afterwards shows the truth.")
	_codes = _menu
	_choices(box, battle.commander.words.keys() + [""], func(kind: String) -> String: return kind if kind != "" else "I don't know", func(kind: String) -> void:
		_codebook.pencil(battle.commander.name, word, kind)
		_sound.make("pencil")
		_show_word()
		_open_codebook())


## A button for each of these, in two columns.
func _choices(box: VBoxContainer, items: Array, name_of: Callable, chosen: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	for side: String in ["h", "v"]:
		grid.add_theme_constant_override(side + "_separation", 8)
	box.add_child(grid)
	for item: String in items:
		var b := Look.button(name_of.call(item), 22)
		b.custom_minimum_size.y = Look.TOUCH
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(chosen.bind(item))
		grid.add_child(b)


# --- Planes ---


func _on_air() -> void:
	aiming = "" if aiming == "flight" else "flight"
	board.selected = -1
	_refresh()


## A finger that comes down on the mark slides it along the line. Anywhere else it draws a new line from there.
func _draw_flight(from: int, to: int, done: bool) -> void:
	var key := Battle.flyer(0)
	var old: Order = _before[0].get(key)
	if old != null and battle.map.gap(from, old.target) <= 1:
		var best := old.target
		for h in Flight.way(battle.map, old.target, old.facing):
			if battle.map.gap(h, to) < battle.map.gap(best, to):
				best = h
		orders[key] = Order.flight(best, old.facing)
	elif from != to:
		orders[key] = Order.flight(from, battle.map.toward(from, to))
	if done:
		_sound.make("pencil")
		_save()
	_refresh(done)


func _call_off() -> void:
	orders.erase(Battle.flyer(0))
	aiming = ""
	_sound.make("pencil")
	_save()
	_refresh()


## The planes of the player on the map: the one that comes this turn, and the one asked for.
func _show_flights() -> void:
	board.lining = aiming == "flight"
	board.flights = []
	var now := battle.flights[0]
	if _my_plane_comes():
		_show_flight(now.mark, now.dir, "Plane, beat %d", false)
	var next: Order = orders.get(Battle.flyer(0))
	if next != null:
		_show_flight(next.target, next.facing, "Next turn, beat %d", true)
	elif not battle.booked[0].is_empty():
		_show_flight(battle.booked[0].mark, battle.booked[0].dir, "Next turn, beat %d", true)


## In a stopped turn it may have struck already.
func _my_plane_comes() -> bool:
	var f := battle.flights[0]
	return not f.is_empty() and not (battle.stopped() and Flight.beat(battle.map, f.mark, f.dir) <= Battle.STOP)


func _show_flight(mark: int, dir: int, text: String, next: bool) -> void:
	board.flights.append({"way": Flight.way(battle.map, mark, dir), "hexes": Flight.struck(battle.map, mark, dir), "next": next})
	board.notes.append({"hex": mark, "text": text % Flight.beat(battle.map, mark, dir), "below": false})


func _show_air() -> void:
	var on := aiming == "flight"
	_air.visible = _state == "plan" and not aiming in ["charge", "specialist"] and board.selected < 0 and battle.grounded(0) == ""
	_no_air.visible = _air.visible and orders.has(Battle.flyer(0))
	_air.text = "Done" if on else "Plane"
	Look.paint(_air, on or _no_air.visible)
	if not on:
		return
	_name.text = "A plane"
	_info.text = "It comes next turn\nCosts %d of your %d points" % [Command.price("flight"), battle.command[0]]
	if not _no_air.visible:
		_what.text = "Put your finger on the target, and drag the way the plane should fly"
		_said.text = "It strikes that hex and the next two like shells, friends too. Where it enters the map sets the beat. Both sides will hear from which edge it comes, but only you know the line"
		return
	var o: Order = orders[Battle.flyer(0)]
	_what.text = "Comes from the %s next turn, and strikes on beat %d" % [Flight.edge(battle.map, o.target, o.facing), Flight.beat(battle.map, o.target, o.facing)]
	_said.text = "Drag the mark to slide it along the line, or draw another line. A strike alone doesn't pin: something else has to keep them there, or finish them"


# --- The satchel ---


## What the papers say that your side found, as long as that counts, or "".
func _found_papers() -> String:
	return Satchel.text(battle, 1, battle.finds[0].place) if Satchel.counts(battle, 0) else ""


func _read_papers() -> void:
	var box := _open_menu("Papers found", "Your men found these on the enemy.")
	_papers = _menu
	box.add_child(Sheet.new(_found_papers()))
	_menu_button(box, "Done", func() -> void: pass)


## Where the papers are that you wrote, now or on an earlier turn: [unit, place], or empty.
func _written() -> PackedInt32Array:
	var o: Order = orders.get(Battle.satcheler(0))
	if o != null:
		return [o.aim, o.target]
	return [battle.satchels[0].carrier, battle.satchels[0].place] if battle.satchels[0] != null else []


func _on_write() -> void:
	var u := _chosen()
	if u == null or _state != "plan":
		return
	var leader := battle.commander
	var box := _open_menu("Write a satchel", "%s will carry it. The enemy finds it when he comes within 1 hex, or when this unit breaks or is stormed. If he believes it, one of his reserves goes there. It counts for %d turns.\nIt costs %d command point, and replaces papers you wrote before. You won't hear if they were found.\n%s trusts papers %d out of 4. He acts on them from %d." % [u.name, Satchel.LASTS, Command.price("satchel"), leader.name, int(leader.trust), Satchel.BELIEVES])
	_papers = _menu
	var now: Order = orders.get(Battle.satcheler(0))
	var place := now.target if now != null and now.aim == u.id else -1
	box.add_child(Sheet.new(Satchel.text(battle, 0, place) if place >= 0 else "Tap a place."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for p in battle.places.size():
		var b := Look.button(battle.place_name(p), 22)
		b.custom_minimum_size.y = Look.TOUCH
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		Look.paint(b, p == place)
		b.pressed.connect(_set_papers.bind(u, p))
		row.add_child(b)
	if place >= 0:
		_menu_button(box, "Don't write it", _set_papers.bind(u, -1))
	_menu_button(box, "Done", func() -> void: pass)


func _set_papers(u: Unit, place: int) -> void:
	if _state != "plan":
		return
	if place < 0:
		orders.erase(Battle.satcheler(0))
	else:
		orders[Battle.satcheler(0)] = Order.satchel(u.id, place)
	_sound.make("pencil")
	_save()
	_refresh()
	if place >= 0:
		_on_write()


# --- Giving orders ---


func _chosen() -> Unit:
	var u := battle.unit(board.selected) if board.selected >= 0 else null
	return u if u != null and u.side == 0 and u.alive else null


## The order a unit will carry out this turn: the new one, or what is left of the old one.
func order_of(u: Unit) -> Order:
	if orders.has(u.id):
		return orders[u.id]
	if battle.stopped():
		if u.order.shells() and u.order.start <= Battle.STOP:
			return Order.hold()
		var o := Order.from_dict(u.order.to_dict())
		if o.moves():
			o.path = u.rest_of_path()
		return battle.timely(o)
	return Order.along(u.rest_of_path(), u.order.type).manning(u.order.mans) if u.walking() else u.order


func give(u: Unit, o: Order) -> void:
	var no := battle.problem(u, o, orders)
	if no != "":
		_refresh()
		_said.text = no
		return
	orders[u.id] = battle.timely(o) if o.type == Order.LANE else battle.timely(o).aimed_at(_aim_of(u))
	_sound.make("pencil")
	_save()
	_refresh()


## The enemy a unit was told to fire at first, or -1.
func _aim_of(u: Unit) -> int:
	return (orders[u.id] as Order).aim if orders.has(u.id) else u.aim


## Could this unit fire at that enemy from where its order leaves it?
func _can_aim(u: Unit, id: int) -> bool:
	if u.broken or battle.leaderless(u) or u.type.barrage > 0 or order_of(u).type == Order.RIDE or not board.tokens.has(id) or board.tokens[id].side == 0 or not board.tokens[id].seen:
		return false
	var foe := UnitType.all[board.tokens[id].kind]
	if (u.type.hard if foe.vehicle else u.type.soft) == 0:
		return false
	var o := order_of(u)
	if o.type == Order.LANE:
		return false
	var on_the_way := o.moves() and not o.path.is_empty()
	var from: int = o.path[-1] if on_the_way else u.hex
	var to: int = board.tokens[id].hex
	if from == to or battle.map.gap(from, to) > u.type.range_max or not battle.map.clear(from, to, battle.smoke):
		return false
	return on_the_way or battle.map.in_front(from, o.facing if o.facing >= 0 else u.facing, to)


func _on_tapped(h: int, offset: Vector2) -> void:
	# A double tap on the ground shows the whole map, and on the whole of a large map it goes to that place.
	# On a unit, both taps keep their own meaning.
	var quick := Time.get_ticks_msec() - _last_tap < 350 and _last_hex >= 0 and battle.map.gap(h, _last_hex) <= 1
	_last_tap = Time.get_ticks_msec()
	_last_hex = h
	if quick and aiming == "" and board.token_at(h) < 0:
		if lens.zoom > lens.whole:
			lens.reset()
			return
		if board.large:
			lens.show_place(board.at(h) + offset, 1.0)
			return
	if aiming == "flight":
		var o: Order = orders.get(Battle.flyer(0))
		if o == null or h in Flight.way(battle.map, o.target, o.facing):
			_draw_flight(o.target if o != null else h, h, true)
			return
		aiming = ""
	if battle.charge != null and h in battle.charge.bridges and board.token_at(h) < 0 and _can_blow() and not battle.stopped():
		if aiming != "charge":
			_on_charge()
		elif battle.turn == 1:
			_set_fuse(h, _fuse_order().start)
		return
	if aiming == "specialist":
		_choose_act(h)
		return
	var carried := _specialist()
	if carried != null and _state == "plan" and not battle.stopped() and battle.unit(carried.unit).alive and battle.unit(carried.unit).hex == h and offset.distance_to(Board.FACE) < Board.FACE_SIZE + 6:
		_on_aide()
		return
	var u := _chosen()
	if u != null and aiming == "fire lane" and board.reach.has(h):
		_said.text = LANE_HELP
		return
	if u != null and aiming == "fire lane":
		aiming = ""
	if u != null and aiming == "signal":
		_choose_signal(u, h)
		return
	if u != null and aiming != "":
		var wish := aiming
		aiming = ""
		match wish:
			"smoke": give(u, Order.shell(h, 1, Order.SMOKE))
			"relieve": give(u, Order.relieve(h))
			"bridge": give(u, Order.bridge(h))
			_: give(u, _shells_at(h))
		return
	# The handles around a unit that holds.
	if u != null and board.turning:
		var from := board.at(u.hex)
		var v := board.at(h) + offset - from
		if v.length() > 24 and v.length() < (46 if board.token_at(h) >= 0 and h != u.hex else 72):
			var o := order_of(u)
			var d := posmod(roundi(-v.angle() / (PI / 3)), 6)
			give(u, o.turned(d) if o.type in [Order.AMBUSH, Order.MAN, Order.SWING, Order.NOISE, Order.POTS] else Order.hold(d))
			return
	var id := board.token_at(h)
	if u != null and id < 0 and order_of(u).type == Order.RIDE and _choose_way_off(u, h):
		return
	# A second tap on a tank selects who rides on it.
	if id >= 0 and id == board.selected and board.tokens[id].has("rider"):
		for x: int in board.tokens:
			if board.tokens[x].on == id:
				id = x
	# The first tap on an enemy makes it the target. A second one lets go of it, and selects it.
	var again_tapped := u != null and id >= 0 and _aim_of(u) == id
	if (again_tapped or (u != null and _can_aim(u, id))) and (not battle.stopped() or battle.problem(u, order_of(u), orders) == ""):
		orders[u.id] = order_of(u).aimed_at(-1 if again_tapped else id)
		_save()
		if not again_tapped:
			_refresh()
			return
	board.selected = id if id != board.selected or id < 0 else -1
	aiming = ""
	_refresh()
	if id < 0:
		_what.text = _ground_text(h)
		if h in board.trenches:
			_what.text = "Your empty trench, until the end of turn %d. Your next unit on foot here is dug in at once" % battle.trenches[h].until
		var men := battle.wounded_seen[0].values().filter(func(m: Dictionary) -> bool: return m.hex == h)
		if not men.is_empty():
			_said.text = _what.text
			_what.text = ". ".join(men.map(_men_text))


## Shells on this hex, or on the enemy there if scouts can guide them.
func _shells_at(h: int, beat: int = 2) -> Order:
	var id := board.token_at(h)
	if id >= 0 and board.tokens[id].side == 1 and board.tokens[id].seen and battle.guide(0, battle.unit(id), orders) != null:
		return Order.guided(id, h, beat)
	return Order.shell(h, beat)


## Lets riders get off as close as possible to this hex, when their tank is closest to it. False when it never comes near.
func _choose_way_off(u: Unit, h: int) -> bool:
	var tank := battle.unit(order_of(u).who)
	var places := battle.ahead(tank, order_of(tank), true)
	var best := 2
	var beat := 0
	for n in range(Battle.STOP + 1 if battle.stopped() else (1 if u.on >= 0 else 2), Battle.BEATS + 1):
		var far := battle.map.gap(places[n - 1], h)
		if far < best:
			best = far
			beat = n
	if beat > 0:
		give(u, Order.ride(tank.id, beat, h))
	return beat > 0


## A tank of yours beside this unit that it can climb on, or -1.
func _tank_beside(u: Unit) -> int:
	for x in battle.units:
		if battle.problem(u, Order.ride(x.id), orders) == "":
			return x.id
	return -1


## Where the friends are that this unit can swap places with.
func _relievable(u: Unit) -> PackedInt32Array:
	if not u.can(Skill.RELIEVE):
		return PackedInt32Array()
	return PackedInt32Array(Array(battle.map.near.slice(u.hex * 6, u.hex * 6 + 6)).filter(func(h: int) -> bool: return h >= 0 and battle.problem(u, Order.relieve(h), orders) == ""))


func _on_laid(path: PackedInt32Array) -> void:
	var u := _chosen()
	if u == null:
		return
	if path.size() < FireLane.LENGTH:
		_said.text = LANE_HELP
		board.queue_redraw()
		return
	aiming = ""
	give(u, Order.lane(path, FireLane.facing_for(battle.map, u.hex, u.facing, path)))


## First who gives the signal, then what for: an enemy, a place, or the end of its own path.
func _choose_signal(u: Unit, h: int) -> void:
	var id := board.token_at(h)
	if _signaller < 0:
		if id >= 0 and id != u.id and board.tokens[id].side == 0:
			_signaller = id
			_refresh()
			return
		aiming = ""
		_refresh()
		_said.text = "Only another of your units can give the signal"
		return
	var path := _path_of(_signaller)
	if id == _signaller and path.is_empty():
		_said.text = "That unit has no path to finish. Tap an enemy or a place, or let it move first"
		return
	aiming = ""
	if id == _signaller or (not path.is_empty() and h == path[-1]):
		give(u, order_of(u).on_signal(_signaller, Order.ARRIVED))
	elif id >= 0 and board.tokens[id].side == 1:
		give(u, order_of(u).on_signal(_signaller, Order.PINNED, id))
	else:
		give(u, order_of(u).on_signal(_signaller, Order.ENTERED, h))


## The hexes this unit of yours is told to enter, if it moves.
func _path_of(id: int) -> PackedInt32Array:
	var o := order_of(battle.unit(id))
	return o.path if o.moves() else PackedInt32Array()


func _on_drawn(from: int, path: PackedInt32Array, done: bool) -> void:
	if aiming == "flight":
		_draw_flight(from, path[-1] if not path.is_empty() else from, done)
		return
	var id := board.token_at(from)
	if id < 0 or path.is_empty():
		if done and id >= 0 and assumed.erase(id):
			_refresh()
		return
	aiming = ""
	board.selected = id
	var mine := battle.unit(id) if board.tokens[id].side == 0 else null
	var foot := true
	if mine != null:
		foot = mine.type.foot
		if mine.broken or battle.leaderless(mine):
			_refresh()
			return
		var no := battle.problem(mine, Order.hold(), orders)
		if no != "":
			_refresh()
			_said.text = no
			return
	else:
		foot = board.tokens[id].get("told", false) or board.tokens[id].kind >= 0 and UnitType.all[board.tokens[id].kind].foot
	var way := _join(from, path, foot, _ground_for(mine))
	if way.is_empty():
		return
	var end := board.token_at(way[way.size() - 1])
	if mine != null and end >= 0 and battle.map.gap(from, way[-1]) == 1 and battle.problem(mine, Order.ride(end), orders) == "":
		if done:
			give(mine, Order.ride(end))
		else:
			orders[id] = Order.ride(end)
			_refresh(false)
		return
	if mine != null and end >= 0 and board.tokens[end].side == 0 and battle.problem(mine, Order.relieve(way[-1]), orders) == "":
		if done:
			give(mine, Order.relieve(way[-1]))
		else:
			orders[id] = Order.relieve(way[-1])
			_refresh(false)
		return
	var storms: bool = end >= 0 and board.tokens[end].side != board.tokens[id].side
	if mine != null and mine.type.vehicle:
		# Tanks can roll on over an enemy on foot, so their path may go on behind it.
		storms = storms or Array(way).any(func(h: int) -> bool: return _on_foot(board.token_at(h)))
	if mine != null and mine.can(Skill.FOLLOW):
		var first := Array(way).find_custom(func(h: int) -> bool: return board.token_at(h) >= 0 and board.tokens[board.token_at(h)].side == 1)
		if first >= 0:
			storms = true
			way = way.slice(0, first + 2)
	var kind := Order.ASSAULT if storms else Order.MOVE
	var beat := 1
	if mine != null and order_of(mine).moves():
		beat = order_of(mine).start
		if order_of(mine).type == Order.RUSH and not storms:
			kind = Order.RUSH
		elif order_of(mine).type == Order.FALL_BACK and not storms and _leads_away(mine, way):
			kind = Order.FALL_BACK
	var o := Order.along(way, kind, beat)
	if mine != null:
		o = _timed_like(o, order_of(mine)).manning(storms and order_of(mine).mans)
		orders[id] = battle.timely(o).aimed_at(_aim_of(mine))
	else:
		assumed[id] = o
	if done:
		_sound.make("pencil")
		_save()
	_refresh(done)


## Is this an enemy in sight that a tank could overrun?
func _on_foot(id: int) -> bool:
	return id >= 0 and board.tokens[id].side == 1 and board.tokens[id].seen and UnitType.all[board.tokens[id].kind].foot


## Does this path end further from the nearest enemy in sight?
func _leads_away(u: Unit, path: PackedInt32Array) -> bool:
	var near := BattleMap.FAR
	var foe := -1
	for id: int in board.tokens:
		var t: Dictionary = board.tokens[id]
		if t.side == 1 and t.seen and battle.map.gap(u.hex, t.hex) < near:
			near = battle.map.gap(u.hex, t.hex)
			foe = t.hex
	return foe >= 0 and not path.is_empty() and battle.map.gap(path[-1], foe) > near


## Follows the finger where it can, and finds a way around where it can't.
func _join(from: int, path: PackedInt32Array, foot: bool, map: BattleMap) -> PackedInt32Array:
	var way := PackedInt32Array()
	var at := from
	for h in path:
		if map.gap(at, h) == 1 and map.step_cost(at, h, foot) > 0:
			way.append(h)
		elif map.foot_cost[h] == 0:
			continue
		else:
			var flood := map.flood(at, foot)
			if flood[0][h] >= BattleMap.FAR:
				continue
			way.append_array(BattleMap.route(flood[1], h))
		at = h
	return way


## This order, still waiting for the signal that the old one waited for.
static func _timed_like(o: Order, old: Order) -> Order:
	return o.on_signal(old.signaller, old.signal_for, old.signal_at) if old.waits() else o


func _on_order(kind: int) -> void:
	var u := _chosen()
	if u == null:
		return
	var now := order_of(u)
	aiming = ""
	match kind:
		Order.RIDE:
			if now.type != Order.RIDE:
				give(u, Order.ride(_tank_beside(u)))
		Order.HOLD:
			give(u, Order.hold(u.facing if now.facing < 0 else now.facing))
		Order.AMBUSH:
			give(u, Order.ambush(u.type.range_max, u.facing if now.facing < 0 else now.facing))
		Order.MOVE, Order.RUSH, Order.FALL_BACK:
			if now.moves():
				give(u, _timed_like(Order.along(now.path, kind, now.start), now))
		Order.BARRAGE:
			aiming = "barrage"
			_refresh()
			_said.text = "Tap where the shells should land"
		Order.SMOKE:
			aiming = "smoke"
			_refresh()
			_said.text = "Tap where the smoke should come"
		Order.BRIDGE:
			aiming = "bridge"
			_refresh()
			_said.text = "Tap the river next to this unit"
		Order.LANE:
			aiming = "fire lane"
			_refresh()
		Order.SWING:
			if now.type != Order.SWING:
				give(u, Order.swing(u.facing if now.facing < 0 else now.facing, Battle.STOP + 1))
		Order.STEEL:
			give(u, Order.wait_for_steel(u.type.range_max, u.facing if now.facing < 0 else now.facing))
		Order.NOISE:
			if now.type != Order.NOISE:
				give(u, Order.noise(2, u.facing if now.facing < 0 else now.facing))
		Order.POTS:
			if now.type != Order.POTS:
				give(u, Order.pots(1, u.facing if now.facing < 0 else now.facing))
		Order.RELIEVE:
			var friends := _relievable(u)
			if friends.size() == 1:
				give(u, Order.relieve(friends[0]))
			elif not now.type == Order.RELIEVE:
				aiming = "relieve"
				_refresh()
		Order.MAN:
			give(u, now.manning(not now.mans) if now.moves() else Order.man(u.facing if now.facing < 0 else now.facing))


func _on_beat(n: int) -> void:
	var u := _chosen()
	if u == null:
		return
	var now := order_of(u)
	if now.type == Order.AMBUSH:
		if n <= u.type.range_max:
			var face := now.facing if now.facing >= 0 else u.facing
			give(u, Order.wait_for_steel(n, face) if now.steel else Order.ambush(n, face))
	elif now.shells() or now.type in [Order.RIDE, Order.SWING, Order.NOISE, Order.POTS]:
		give(u, now.on_beat(n))
	elif now.moves():
		give(u, Order.along(now.path, now.type, n).manning(now.mans))


func _on_flare() -> void:
	if not battle.can_signal(0):
		_said.text = "You don't have the command points for a signal"
		return
	aiming = "signal"
	_signaller = -1
	_refresh()


# --- The charge ---


static func _wreck_of(b: Battle) -> int:
	return b.charge.wreck if b.charge != null else -1


func _bridge_name(h: int) -> String:
	return battle.data.charge[battle.charge.bridges.find(h)][0]


## Is there a charge of yours that hasn't gone off?
func _can_blow() -> bool:
	return battle.charge != null and battle.charge.live and battle.attacker() == 1 and _state == "plan"


## Where the charge is and when it goes off, with what you chose this turn.
func _fuse_order() -> Order:
	return orders.get(Battle.fuser(0), Order.fuse(battle.charge.hex, battle.charge.clock))


func _on_charge() -> void:
	aiming = "charge" if aiming != "charge" else ""
	board.selected = -1
	_refresh()


func _set_fuse(h: int, n: int) -> void:
	var now := _fuse_order()
	var o := Order.fuse(h, n)
	if (now.target == h and now.start == n) or battle.charge.problem(o, battle.turn) != "":
		return
	orders[Battle.fuser(0)] = o
	_sound.make("pencil")
	_save()
	_refresh()


## The finger slides along the beats.
func _on_fuse_slid(e: InputEvent, from: Button) -> void:
	if not e is InputEventMouseMotion or not e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		return
	var x := (from.get_global_transform() * (e as InputEventMouseMotion).position).x
	for i in _fuse_buttons.size():
		var there := _fuse_buttons[i].get_global_rect()
		if x >= there.position.x and x < there.end.x:
			_set_fuse(_fuse_order().target, i)


static func _when_text(beat: int) -> String:
	return "beat %d" % beat if beat <= Battle.BEATS else "next turn, beat %d" % (beat - Battle.BEATS)


static func _moment_text(beat: int) -> String:
	return ("on " if beat <= Battle.BEATS else "") + _when_text(beat)


## The mark on the bridge. While you set the clock, everyone stands where they would be at that moment.
func _show_charge() -> void:
	_charge.visible = _can_blow() and not battle.stopped()
	board.charge = {}
	_then = null
	if not _can_blow():
		return
	var o := _fuse_order()
	_charge.text = "Charge: " + ("not set" if o.start == 0 else _when_text(o.start))
	board.charge = {"hex": o.target, "text": "Your charge" if o.start == 0 else "Goes off " + _moment_text(o.start)}
	if aiming != "charge":
		return
	if battle.turn == 1:
		for h in battle.charge.bridges:
			board.reach[h] = true
	if o.start == 0 or not show_forecast:
		return
	board.ghosts = []
	board.notes = []
	_then = Forecast.at_beat(battle, 0, orders, assumed, read, o.start)
	for u in _then.units:
		if u.alive and board.tokens.has(u.id) and u.hex != board.tokens[u.id].hex:
			board.ghosts.append(_token_of(u))


## Who would be caught, by what you know.
func _caught() -> String:
	var o := _fuse_order()
	var on := ""
	var near: PackedStringArray = []
	for u in _then.units:
		if u.alive and battle.map.gap(u.hex, o.target) <= 1:
			var who := ("your " if u.side == 0 else "enemy ") + ("unknown vehicle" if u.name == "Engine noise" else "unknown unit" if u.name == "Unknown unit" else u.type.name.to_lower())
			if u.hex == o.target:
				on = who
			else:
				near.append(who)
	return "On the bridge then, as far as you know: %s. Next to it: %s" % [on if on != "" else "nobody", Forecast._list(near) if not near.is_empty() else "nobody"]


func _show_fuse_bar() -> void:
	var o := _fuse_order()
	var runs := battle.charge.clock > 0
	_name.text = "Your charge"
	_info.text = "Under the %s\nThe enemy may look for it" % _bridge_name(o.target)
	_what.text = "It goes off %s. Nothing can stop the clock" % _moment_text(o.start) if runs else "Choose the beat it goes off. That is final once you execute"
	if not runs and battle.turn == 1:
		_what.text = "Tap a bridge to choose where it is, now or never. Then choose the beat it goes off, now or on a later turn"
	_said.text = "Whoever is on the bridge loses %d strength and breaks. The hexes around it get %d suppression, friends too" % [Charge.LOSS, Charge.SHOCK] if _then == null else _caught()
	_buttons.visible = not runs
	_fuse.visible = not runs
	if not runs:
		_said.autowrap_mode = TextServer.AUTOWRAP_OFF
		_said.max_lines_visible = 1
		_said.custom_minimum_size.y = 23
	for i in _fuse_buttons.size():
		Look.paint(_fuse_buttons[i], i == o.start)


# --- Specialists ---


## Who comes along on your side, as your orders of this turn leave it. Null without anyone.
func _specialist(given: Dictionary = orders) -> Specialist:
	var s := battle.specialists[0]
	return s.after(battle, 0, given.get(Battle.helper(0))) if s != null else null


## The hex you chose for the act this turn, or -1.
func _act_hex() -> int:
	return (orders[Battle.helper(0)] as Order).target if orders.has(Battle.helper(0)) else -1


## The ground this unit can walk on, with the ford if it is yours and on foot.
func _ground_for(u: Unit) -> BattleMap:
	var h := maxi(battle.ford(0, orders), battle.fords[0]) if u != null and u.type.foot else -1
	if h < 0:
		return battle.map
	if h != _wading_at or _wading == null:
		_wading = battle.map.with_ford(h)
		_wading_at = h
	return _wading


func _on_aide() -> void:
	aiming = "specialist" if aiming != "specialist" else ""
	board.selected = -1
	_refresh()


## Who, with whom and where. Units that would have used another ford lose their order.
func _set_specialist(who: int, unit_id: int, h: int) -> void:
	var old := battle.ford(0, orders)
	orders[Battle.helper(0)] = Order.specialist(who, unit_id, h)
	if old >= 0 and battle.ford(0, orders) != old:
		for u in battle.units:
			if orders.has(u.id) and old in (orders[u.id] as Order).path:
				orders.erase(u.id)
	_sound.make("pencil")
	_save()
	_refresh()


## A tap while choosing: on turn 1 a foot unit of yours, any turn a place where the act works. Anywhere else ends it.
func _choose_act(h: int) -> void:
	var s := _specialist()
	var u := battle.unit_at(h, 0)
	if h == _act_hex():
		_set_specialist(s.who, s.unit, -1)
	elif board.reach.has(h) and u == null:
		_set_specialist(s.who, s.unit, h)
	elif battle.turn == 1 and u != null and u.type.foot:
		_set_specialist(s.who, u.id, -1)
	else:
		_on_aide()


## His or her button, the places where the act works, and what it will do.
func _show_specialist() -> void:
	var s := _specialist()
	_aide.visible = s != null and _state in ["plan", "wait"] and not battle.stopped()
	board.fords = PackedInt32Array([battle.fords[0]]) if battle.fords[0] >= 0 else PackedInt32Array()
	if s == null or battle.stopped():
		return
	var h := _act_hex()
	var with := battle.unit(s.unit)
	_aide.text = "%s%s" % [s.name(), ": gone" if not with.alive else ": done" if s.used else ": this turn" if h >= 0 else ""]
	_aide.disabled = _state != "plan" or s.used or not with.alive
	_aide.queue_redraw()
	if h >= 0 and s.act() == "ford":
		board.fords = PackedInt32Array([h])
		board.notes.append({"hex": h, "text": "Ford, this turn"})
	elif h >= 0:
		board.notes.append({"hex": h, "text": "Take its officer", "below": false})
	if aiming == "specialist":
		board.reach = {}
		for at in s.works_on(battle.view(0)):
			board.reach[at] = true


## One line above buttons, or else three.
func _fit_said() -> void:
	_said.autowrap_mode = TextServer.AUTOWRAP_OFF if _buttons.visible else TextServer.AUTOWRAP_WORD_SMART
	_said.max_lines_visible = 1 if _buttons.visible else 3
	_said.custom_minimum_size.y = 23 if _buttons.visible else 72


func _show_act_bar() -> void:
	var s := _specialist()
	var d: Dictionary = Specialist.all[s.who]
	_name.text = s.name()
	_info.text = "With %s\nOnce per battle" % battle.unit(s.unit).name
	_what.text = d.does
	_said.text = d.about
	if battle.turn == 1:
		_info.text = "With %s. Tap another\nfoot unit to change that" % battle.unit(s.unit).name
	if _act_hex() >= 0:
		_said.text = "Chosen for this turn. Tap the place again to take it back"
	elif board.reach.is_empty():
		_said.text = "Nothing within reach from where this unit stands now"
	else:
		_said.text = "Tap one of the lit places"
	if s.act() == "officer" and _act_hex() >= 0:
		_said.text = "Now move her unit behind that enemy. The forecast says if it works"
	_buttons.visible = battle.turn == 1 and _people.get_child_count() > 1
	_people.visible = _buttons.visible
	_fit_said()
	for i in _people.get_child_count():
		Look.paint(_people.get_child(i), _people.get_child(i).get_meta("who") == s.who)


# --- Showing it all ---


func _refresh(full: bool = true) -> void:
	board.tokens = _snapshot()
	board.owners = battle.owners
	board.arrows = []
	board.ghosts = []
	board.notes = []
	board.shells = []
	board.lanes = []
	board.laning = aiming == "fire lane"
	board.longest = FireLane.most(_chosen()) if _chosen() != null else FireLane.LENGTH
	board.trenches = PackedInt32Array(battle.trenches.keys().filter(func(h: int) -> bool: return battle.trenches[h].side == 0 and board.token_at(h) < 0))
	board.acting = aiming == "specialist"
	board.signals = []
	board.sites = []
	board.marks = _marks(battle)
	board.entries = []
	board.way_home = []
	board.shut = []
	board.caches = []
	board.guns = battle.gun_seen[0].duplicate()
	board.lying = _lying(battle, battle.wounded_seen[0])
	board.bridges = battle.bridges
	board.wreck = _wreck_of(battle)
	board.reach = {}
	board.pale = []
	board.eyes = []
	board.smoke = battle.smoke
	board.sight = battle.in_sight(0) if _state != "over" else PackedByteArray()
	board.aims = []
	board.turning = false
	if _state == "over":
		return
	_show_word()
	_show_stopwatch()
	if battle.data.has("supplies"):
		board.entries.append({"hexes": battle.entry(0).area, "side": 0, "text": "Waiting for room: %d" % _waiting() if _waiting() > 0 else "Your new units"})
	for h: int in battle.cache_seen[0]:
		var seen: int = battle.cache_seen[0][h]
		board.caches.append({"hex": h, "seen": seen == battle.turn})
		if seen < battle.turn:
			board.notes.append({"hex": h, "text": _ago(seen)})
	for h: int in board.guns:
		if board.guns[h].seen < battle.turn:
			board.notes.append({"hex": h, "text": _ago(board.guns[h].seen)})
	for g in battle.expected(0):
		if g.has("secret"):
			continue
		board.entries.append({"hexes": g.area, "side": g.side, "text": "%s help, turn %d" % ["Your" if g.side == 0 else "Enemy", g.turn] if g.turn > battle.turn else "Waiting for room"})
	if not battle.exits.is_empty():
		board.entries.append({"hexes": battle.exits, "side": battle.attacker(), "text": "Your exit" if battle.attacker() == 0 else "Enemy exit"})
	if _breaks_off() or battle.leaver == 0:
		board.entries.append({"hexes": PackedInt32Array(range(battle.map.count).filter(func(h: int) -> bool: return battle.map.edge(0, h) and battle.map.foot_cost[h] > 0)), "side": 0, "text": "Way out"})
	for e in _story:
		if e.t == "arrive" and battle.unit(e.unit).side == 0:
			board.notes.append({"hex": e.hex, "text": "New", "below": false})
	_show_flights()
	for u in battle.units:
		if u.side == 0 and u.alive and u.cut > 0 and not u.shut in board.shut:
			board.shut.append(u.shut)
	for u in battle.units:
		if u.side != 0 or not u.alive or u.broken:
			continue
		var o := order_of(u)
		if o.moves() and not o.path.is_empty():
			var way := PackedInt32Array([u.hex])
			way.append_array(o.path)
			board.arrows.append({"path": way, "colour": Look.AMBER if o.type == Order.ASSAULT else Look.ORDER, "width": 11.0 if u.id == board.selected else 7.0, "dashed": o.waits()})
		elif o.shells():
			board.shells.append({"from": u.hex, "to": o.target, "beat": o.start, "smoke": o.type == Order.SMOKE})
			board.notes.append({"hex": o.target, "text": ("Smoke" if o.type == Order.SMOKE else ("Guided shells" if _guided(o) else "Shells")) + (", on signal" if o.waits() else ", beat %d" % o.start), "below": false})
		elif o.type == Order.BRIDGE:
			board.sites.append(o.target)
		elif o.type == Order.RIDE:
			var tank: Dictionary = board.tokens[o.who]
			tank.rider = u.kind
			if u.on < 0:
				board.arrows.append({"path": PackedInt32Array([u.hex, tank.hex]), "colour": Look.ORDER, "width": 11.0 if u.id == board.selected else 7.0, "dashed": false})
		elif o.type == Order.LANE:
			if not (board.laning and u.id == board.selected):
				board.lanes.append({"from": u.hex, "path": o.path, "side": 0})
				board.notes.append({"hex": o.path[1], "text": "Fire lane"})
			board.tokens[u.id].facing = o.facing
		elif o.facing >= 0:
			board.tokens[u.id].facing = o.facing
			if o.type == Order.SWING:
				board.notes.append({"hex": u.hex, "text": "Turns, beat %d" % o.start})
			elif o.type in [Order.NOISE, Order.POTS]:
				board.notes.append({"hex": u.hex, "text": "%s, beat %d" % ["Noise" if o.type == Order.NOISE else "Smoke", o.start]})
		if o.waits() and battle.unit(o.signaller).alive:
			board.signals.append(_signal_line(u, o))
		elif aiming == "signal" and _signaller >= 0 and u.id == board.selected:
			board.signals.append({"line": [u.hex, battle.unit(_signaller).hex], "hexes": PackedInt32Array()})
		var aim := _aim_of(u)
		if board.tokens.has(aim) and board.tokens[aim].seen:
			board.aims.append({"from": o.path[-1] if o.moves() and not o.path.is_empty() else u.hex, "to": board.tokens[aim].hex, "strong": u.id == board.selected})
	if not _written().is_empty():
		var u := battle.unit(_written()[0])
		if u.alive and not u.broken:
			board.notes.append({"hex": u.hex, "text": "Carries papers"})
	for id: int in battle.known[0]:
		var s: Sighting = battle.known[0][id]
		if not s.lane.is_empty() and not assumed.has(id):
			board.lanes.append({"from": s.hex, "path": s.lane, "side": 1})
			board.notes.append({"hex": s.lane[1], "text": "Enemy fire lane", "foe": true})
	for id: int in assumed.keys():
		if not board.tokens.has(id):
			assumed.erase(id)
			continue
		var way := PackedInt32Array([board.tokens[id].hex])
		way.append_array(assumed[id].path)
		board.arrows.append({"path": way, "colour": Color("d9513f"), "width": 10.0, "dashed": true})
	for id: int in read:
		var o: Order = read[id].get("order")
		if o != null and board.tokens.has(id) and not assumed.has(id) and _state == "plan" and (o.shells() or (o.moves() and not o.path.is_empty())):
			var way := PackedInt32Array([board.tokens[id].hex])
			way.append_array(PackedInt32Array([o.target]) if o.shells() else o.path)
			board.arrows.append({"path": way, "colour": Look.AMBER if o.type == Order.ASSAULT or o.shells() else Color("d9513f"), "width": 7.0, "dashed": o.shells()})
	for id: int in board.tokens:
		var t: Dictionary = board.tokens[id]
		if t.side == 1 and not t.seen:
			board.notes.append({"hex": t.hex, "text": (("From prisoners" if t.prisoners else "On the radio") if t.told else "Engine noise") if t.kind < 0 else _ago(t.turn)})
	if full and _state == "plan" and show_forecast:
		forecast = Forecast.make(battle, 0, orders, assumed, read)
		_show_forecast()
	elif not show_forecast:
		forecast = null
	for u in battle.units:
		if u.alive and battle.leaderless(u) and board.tokens.has(u.id):
			board.notes.append({"hex": board.tokens[u.id].hex, "text": "No officer", "foe": u.side == 0})
	for men in board.lying:
		if board.token_at(men.hex) < 0:
			board.notes.append({"hex": men.hex, "text": battle.unit(men.id).name if men.side == 0 else "Enemy survivors", "foe": men.side == 1})
	_show_charge()
	_show_specialist()
	_show_bar()
	_show_supplies()
	board.queue_redraw()


func _show_stopwatch() -> void:
	var half := battle.stopped()
	_timer.visible = not half and not battle.data.get("enemy_waits", false)
	_timer.disabled = _state != "plan"
	Look.paint(_timer, _armed)
	if not _armed:
		for s: String in ["normal", "hover", "pressed", "disabled"]:
			_timer.add_theme_stylebox_override(s, Look.box(Look.PAPER, Look.LINE, 6))
	_timer.queue_redraw()
	_replay.visible = not half
	_undo.visible = half and _state == "plan" and not orders.is_empty()
	for button: Button in [_go_on, _redirect]:
		button.visible = half and _state == "stop"
	for button: Button in [_pause, _skip]:
		button.visible = _state != "stop"


## From the unit that waits, past the one that gives the signal, to what that one looks out for.
func _signal_line(u: Unit, o: Order) -> Dictionary:
	var line := [u.hex, battle.unit(o.signaller).hex]
	var hexes := PackedInt32Array()
	var path := _path_of(o.signaller)
	if o.signal_for == Order.ARRIVED and not path.is_empty():
		line.append(path[-1])
	elif o.signal_for == Order.PINNED and board.tokens.has(o.signal_at):
		line.append(board.tokens[o.signal_at].hex)
	elif o.signal_for == Order.ENTERED:
		line.append(o.signal_at)
		hexes = PackedInt32Array(range(battle.map.count).filter(func(h: int) -> bool: return battle.map.gap(h, o.signal_at) <= 1))
	return {"line": line, "hexes": hexes}


## Will scouts guide these shells, as the orders are now?
func _guided(o: Order) -> bool:
	var e := battle.unit(o.who) if o.type == Order.BARRAGE and o.who >= 0 else null
	return e != null and board.tokens.has(o.who) and board.tokens[o.who].seen and battle.guide(0, e, orders) != null


func _ago(turn: int) -> String:
	if turn == battle.turn:
		return "Seen just now"
	return "Seen last turn" if battle.turn - turn <= 1 else "Seen %d turns ago" % (battle.turn - turn)


func _show_forecast() -> void:
	for u in forecast.after.units:
		var start: Dictionary = board.tokens.get(u.id, {})
		if start.is_empty():
			if u.side == 0 and battle.data.has("supplies"):
				board.ghosts.append(_token_of(u))
			continue
		var there := u.alive or u.out
		if there and u.on < 0 and u.hex != start.hex and (u.side == 0 or assumed.has(u.id) or start.seen):
			board.ghosts.append(_token_of(u))
		# With a unit selected, the other units on your side stay quiet.
		if u.side == 0 and board.selected >= 0 and u.id != board.selected:
			continue
		if forecast.outcomes.has(u.id) and start.seen:
			board.notes.append({"hex": u.hex if there else start.hex, "text": forecast.outcomes[u.id], "foe": (u.side == 0) != (u.out or forecast.outcomes[u.id] in ["Bridge ready", "Mans the gun", "Picks up survivors", "Takes prisoners"] or (forecast.outcomes[u.id] as String).begins_with("Gets off"))})


## Shows only what matters for the selected unit now.
func _show_bar() -> void:
	var u := _chosen()
	var id := board.selected
	var o := order_of(u) if u != null else null
	var on_the_way := o != null and o.moves() and not o.path.is_empty()
	var useful: Array[int] = []
	if u != null and not u.broken and not battle.leaderless(u) and _state == "plan":
		if on_the_way:
			if o.type == Order.ASSAULT:
				useful = [Order.ASSAULT, Order.HOLD]
				if _storms_gun(u, o):
					useful.append(Order.MAN)
			elif o.type == Order.RELIEVE:
				useful = [Order.RELIEVE, Order.HOLD]
			else:
				useful = [Order.MOVE, Order.RUSH, Order.HOLD]
				if o.type == Order.FALL_BACK or _leads_away(u, o.path):
					useful = [Order.MOVE, Order.RUSH, Order.FALL_BACK, Order.HOLD]
		else:
			useful = [Order.HOLD, Order.AMBUSH]
			if u.type.barrage > 0:
				useful = [Order.HOLD, Order.BARRAGE, Order.SMOKE]
			if u.type.builds and not _banks(u).is_empty() and not battle.stopped():
				useful = [Order.HOLD, Order.AMBUSH, Order.BRIDGE]
			if u.type.lane > 0:
				useful = [Order.HOLD, Order.AMBUSH, Order.LANE]
			if u.can(Skill.SWING):
				useful.append(Order.SWING)
			if u.can(Skill.NOISE):
				useful.append(Order.NOISE)
			if u.can(Skill.WAIT_FOR_STEEL):
				useful.append(Order.STEEL)
			if u.can(Skill.SMOKE_POTS) and not u.smoked:
				useful.append(Order.POTS)
			if not _relievable(u).is_empty():
				useful.append(Order.RELIEVE)
			if u.type.mans and battle.guns.has(u.hex) and not battle.stopped():
				useful.append(Order.MAN)
			if u.on >= 0:
				useful = [Order.RIDE]
			elif o.type == Order.RIDE or _tank_beside(u) >= 0:
				useful.append(Order.RIDE)
	for kind: int in _order_buttons:
		var b: Button = _order_buttons[kind]
		b.visible = kind in useful
		b.text = "Stop" if kind == Order.HOLD and on_the_way else Order.NAMES[kind]
		Look.paint(b, Order.NAMES[kind].to_lower() == aiming if aiming != "" else (o != null and ((kind == o.type and not o.steel) or (kind == Order.MAN and o.mans) or (kind == Order.STEEL and o.steel))))
	_write.visible = not useful.is_empty() and aiming == "" and not battle.stopped() and Satchel.problem(battle, 0, Order.satchel(u.id, 0)) == ""
	_beats.visible = false
	_fuse.visible = false
	_people.visible = false
	_buttons.visible = not useful.is_empty()
	_fit_said()
	_said.text = ""
	_go.disabled = _state == "wait"
	_air.visible = false
	_no_air.visible = false
	_show_hint()
	if _state == "wait":
		_name.text = "Planning"
		_info.text = ""
		_what.text = "The enemy is making its plan"
		return
	if u != null:
		_name.text = u.name
		_info.text = "%s%s%s. Strength %d of 10\nRange %d, protection %d in front" % [u.state_name(), ", dug in" if u.dug_in else "", ", cut off" if u.cut > 0 else "", u.strength, u.type.range_max, battle._shelter(u)]
		_what.text = _order_text(u, o)
		_said.text = ("" if u.type.name in u.name else "Now: %s. " % u.type.name.to_lower()) + (u.type.role if u.able().is_empty() else Skill.tell(u.able()))
		if u.cut > 0:
			_said.text = "Cut off: fire from the front can break it too. If it is broken when a turn ends, and still cut off, it surrenders"
		else:
			var seen := battle.view(0)
			board.way_home = WayHome.route(seen, seen.unit(u.id))
		var papers := _written()
		if not papers.is_empty() and papers[0] == u.id:
			_said.text = "Carries papers: \u201c%s\u201d They can be found when an enemy is next to it, or when it breaks" % Satchel.text(battle, 0, papers[1])
		var mine: Order = orders.get(Battle.satcheler(0))
		Look.paint(_write, mine != null and mine.aim == u.id)
		var aim := _aim_of(u)
		if board.tokens.has(aim) and board.tokens[aim].seen:
			_said.text = "Fires at the enemy %s first when it can. Tap that enemy again to let go" % UnitType.all[board.tokens[aim].kind].name.to_lower()
		if board.tokens[id].has("rider"):
			_what.text = "Carries %s, so it leaves from beat 2. A hit throws them off. " % UnitType.all[board.tokens[id].rider].name.to_lower() + _what.text
		_match_ups(u, true)
		board.turning = not on_the_way and not o.shells() and not o.type in [Order.BRIDGE, Order.LANE, Order.RIDE] and aiming != "fire lane" and not u.broken and not battle.leaderless(u)
		_show_beats(u, o)
		if on_the_way:
			_mark_watched(o.path)
		if board.turning and aiming == "":
			_light_reach(u)
		if aiming != "":
			_what.text = {
				"barrage": "Tap where the shells should land. They hit seven hexes, friends too",
				"relieve": "Tap the friend to swap places with. It gets the trench and the front of that friend",
				"fire lane": "Drag over " + ("three or four" if board.longest > FireLane.LENGTH else "three") + " hexes. Everyone who crosses them or stands there in the open is hit, friends too",
				"smoke": "Tap where the smoke should come. It hides seven hexes until the end of next turn",
				"bridge": "Tap the river next to this unit. The bridge is ready at the end of the turn, unless they are pinned",
				"signal": "Tap the unit that gives the signal. Until then %s waits and doesn't fire" % u.name if _signaller < 0 else "When does %s fire the signal? Tap one of these:" % battle.unit(maxi(0, _signaller)).name}[aiming]
			for h in PackedInt32Array() if aiming == "signal" else _banks(u) if aiming == "bridge" else PackedInt32Array(range(battle.map.count)):
				var d := battle.map.gap(u.hex, h)
				if d >= u.type.min_range and d <= u.type.range_max and (aiming != "fire lane" or FireLane.covers(battle.map, u, h)) and (aiming != "relieve" or h in _relievable(u)):
					board.reach[h] = true
	elif aiming == "charge" and _can_blow():
		_show_fuse_bar()
	elif aiming == "specialist":
		_show_act_bar()
	elif id >= 0 and board.tokens.has(id):
		var t: Dictionary = board.tokens[id]
		_name.text = ("Unknown unit" if t.told else "Unknown vehicle") if t.kind < 0 else "Enemy " + UnitType.all[t.kind].name.to_lower()
		if t.seen:
			_info.text = "%s%s%s. Strength %d of 10\nRange %d" % [t.state, ", dug in" if t.dug else "", ", cut off" if t.cut else "", t.strength, UnitType.all[t.kind].range_max]
			if t.has("rider"):
				_info.text += ", carries " + UnitType.all[t.rider].name.to_lower()
			_match_ups(battle.view(0).unit(id), false)
		else:
			_info.text = "Not in sight now"
		if t.seen:
			_what.text = "It sees the pale ground. Drag from it to try out: what if it goes there?"
			var view := battle.view(0)
			var ground := view.in_sight(1, view.unit(id))
			board.pale = PackedInt32Array(range(battle.map.count).filter(func(h: int) -> bool: return ground[h] == 1))
		else:
			_what.text = "It can be anywhere on the pale ground by now. Drag from it to try out: what if it goes there?"
			board.pale = battle.whereabouts(0, battle.known[0][id])
		if assumed.has(id):
			_what.text = "Your guess. Drag back to the unit to remove it"
		elif read.has(id):
			var r: Dictionary = read[id]
			_what.text = "%s tell: %s%s" % ["Its captured men" if r.has("men") else "Your scouts can", Order.NAMES[r.type].to_lower(), " to the " + ["east", "north-east", "north-west", "west", "south-west", "south-east"][r.dir] if r.dir >= 0 else ""]
		if t.kind >= 0:
			_said.text = "Cut off: fire from the front can break it. If it is broken when a turn ends, and still cut off, it surrenders" if t.cut else UnitType.all[t.kind].beat
			if not t.skills.is_empty():
				_said.text = Skill.tell(t.skills) + ". " + _said.text
	else:
		_name.text = "Your orders" if not battle.stopped() else "New orders"
		var idle := battle.units.filter(func(x: Unit) -> bool: return x.side == 0 and x.alive and not orders.has(x.id) and not x.walking() and not x.broken and x.order.type != Order.LANE).size()
		_info.text = "%d units without a new order\nThey stay and hold" % idle if idle > 0 else "Every unit has an order"
		_what.text = "Tap a unit, then drag from it to move it"
		if battle.turn == 1 and _specialist() != null:
			_what.text = "%s comes along with %s. Tap the portrait to change that, or to see what is possible" % [_specialist().name(), battle.unit(_specialist().unit).name]
		if battle.stopped():
			_info.text = "%d of %d units chosen\nThe others go on" % [orders.size(), Battle.REDIRECTED]
			_what.text = "They start on beat 4. The enemy hears the first one you choose, and sees it on its map"
			if not orders.is_empty():
				_what.text = "The enemy hears %s on the radio. Execute goes on with the turn" % battle.unit(orders.keys()[0]).name
		elif _report != "" and orders.is_empty():
			_what.text = _report
		if _breaks_off():
			_what.text = "You break off this turn, and can't win any more. Get %d units to your edge" % battle.half(0)
		if forecast != null:
			# What is always possible has its own place on the screen.
			var lines := Array(forecast.lines).filter(func(l: String) -> bool: return l != Forecast.POSSIBLE)
			var text := "; ".join(lines.slice(0, 3)) if not lines.is_empty() else "no big changes this turn"
			_said.text = "Forecast: " + text + (". Unclear contacts could change this" if forecast.unsure else "")
	_show_air()
	if forecast != null and forecast.reasons.has(id):
		_said.text = forecast.reasons[id] + ("\n" + _said.text if u == null else "")
	if aiming == "signal" and u != null:
		_said.text = "Both sides see the light, and who fired it. It costs %d command point when it goes up. You have %d" % [Command.price("signal"), battle.command[0]] if _signaller < 0 else "An enemy: when it is pinned. The ground: when an enemy comes there. The unit itself: at the end of its path"
	_show_points(u)


## The pins beside Execute, and in words what this plan can cost when it matters for what is selected.
func _show_points(u: Unit) -> void:
	var cost := Command.cost(battle, 0, orders, _armed)
	var left := battle.command[0]
	_pins.visible = not battle.data.get("enemy_waits", false)
	_pins.queue_redraw()
	if cost == 0 or not aiming in ["", "flight"] or (aiming == "flight" and cost <= left) or _state != "plan" or (u == null and board.selected >= 0):
		return
	var text := "This plan can cost %d command points, and you have %d. What happens first is paid first" % [cost, left] if cost > left else "Can cost %d of your %d command points" % [cost, left]
	if u == null:
		_said.text = text + (". " + _said.text if aiming == "" else "")
	elif cost > left and (order_of(u).waits() or (orders.has(Battle.satcheler(0)) and orders[Battle.satcheler(0)].aim == u.id)):
		_said.text = text


## One pin for each point that is left. Those that this plan can cost lean over, and all are red when it can cost more.
func _draw_pins() -> void:
	var cost := Command.cost(battle, 0, orders, _armed) if _state == "plan" else 0
	var left := battle.command[0]
	for i in left:
		var at := Vector2(_pins.size.x / 2 - 2, _pins.size.y / 2 + (i - (left - 1) / 2.0) * PIN)
		Look.pin(_pins, at, Look.FOE if cost > left else (Look.AMBER if i < cost else Look.INK), i < cost)


## An eye on each step that an enemy in sight would see, facing as it does now.
func _mark_watched(path: PackedInt32Array) -> void:
	var view := battle.view(0)
	view.units = view.units.filter(func(u: Unit) -> bool: return u.side == 0 or board.tokens[u.id].seen)
	var watched := view.in_sight(1)
	board.eyes = PackedInt32Array(Array(path).filter(func(h: int) -> bool: return watched[h] == 1 and board.token_at(h) < 0))


## Does this order storm the crew of a gun that these men could use themselves?
func _storms_gun(u: Unit, o: Order) -> bool:
	var id := board.token_at(o.path[-1]) if o.type == Order.ASSAULT and not o.path.is_empty() else -1
	return id >= 0 and u.type.mans and board.tokens[id].side == 1 and board.tokens[id].kind >= 0 and UnitType.all[board.tokens[id].kind].gun


## The river hexes next to this unit.
func _banks(u: Unit) -> PackedInt32Array:
	var found := PackedInt32Array()
	for h in battle.map.near.slice(u.hex * 6, u.hex * 6 + 6):
		if h >= 0 and battle.map.kinds[h] in ["~", "w"]:
			found.append(h)
	return found


## A word at every unit on the other side: what one does to the other.
func _match_ups(one: Unit, mine: bool) -> void:
	if one == null:
		return
	for other in battle.view(0).units:
		if other.side != one.side and board.tokens.has(other.id) and board.tokens[other.id].seen:
			board.tokens[other.id].word = battle.match_up(one, other) if mine else battle.match_up(other, one)


func _show_hint() -> void:
	var hints: Array = battle.data.get("hints", [])
	_hint.visible = _state in ["plan", "wait"] and not hints.is_empty()
	if _hint.visible:
		_hint_text.text = hints[mini(battle.turn - 1, hints.size() - 1)]


func _order_text(u: Unit, o: Order) -> String:
	if u.broken:
		return "Broken: falls back on its own until it recovers"
	if battle.leaderless(u):
		return "Its officer is gone, so it can't get a new order this turn. It goes on with the old one"
	if u.pinned() and o.moves():
		return "Pinned: can't move this turn"
	if o.waits():
		var when := "at the end of its path"
		if o.signal_for == Order.PINNED:
			when = "at the moment it sees the enemy %s pinned" % UnitType.all[board.tokens[o.signal_at].kind].name.to_lower() if board.tokens.has(o.signal_at) and board.tokens[o.signal_at].kind >= 0 else "at the moment it sees that enemy pinned"
		elif o.signal_for == Order.ENTERED:
			when = "when an enemy comes into the marked area"
		return "Waits for a signal from %s, %s. Doesn't fire before that" % [battle.unit(o.signaller).name, when]
	match o.type:
		Order.HOLD:
			if u.can(Skill.LIE_LOW) and battle._hides(u.hex):
				return "Lies low: seen only from the next hex, until it fires. An ambush within 1 hex keeps it quiet"
			return "Holds and fires at enemies in front. Drag to move, tap an arrow to turn, or an enemy to aim at it"
		Order.AMBUSH:
			if o.steel:
				return "Lets soldiers pass, and hits the first vehicle that comes close harder. Tap an arrow to turn"
			return "Waits for an enemy to come close, then hits harder. Tap an arrow to turn"
		Order.MOVE:
			if u.can(Skill.ON_THE_MOVE):
				return "Moves along the arrow, and fires once on the way. Drag onto an enemy to storm it"
			return "Moves along the arrow and doesn't fire on the way. Drag onto an enemy to storm it"
		Order.RUSH:
			return "Moves faster, but doesn't fire at all this turn"
		Order.FALL_BACK:
			if u.can(Skill.LAST_OUT):
				return "Moves slower, keeps its front to the enemy, and still fires on beat 6"
			if u.can(Skill.ON_THE_MOVE):
				return "Moves slower, keeps its front to the enemy, and fires once on the way"
			return "Moves slower and doesn't fire on the way, but keeps its front to the enemy"
		Order.SWING:
			return "Holds, and turns to its new front at the start of beat %d. Tap an arrow to choose that front" % o.start
		Order.NOISE:
			return "Holds, and its engine roars on beat %d. Enemies within hearing take it for any engine that comes here" % o.start
		Order.POTS:
			return "Holds, and hides in smoke on its own hex from beat %d until the end of next turn. Once per battle" % o.start
		Order.RELIEVE:
			return "Swaps places with this friend, also when that is pinned, and takes over its trench and its front"
		Order.SMOKE:
			return "Smoke blocks the view of both sides, until the end of next turn. It does no harm"
		Order.ASSAULT:
			if o.mans and _storms_gun(u, o):
				return "Storms the enemy and mans its gun, ready at the end of the turn. Only works if that unit is pinned or broken by then"
			return "Storms the enemy. This only works if that unit is pinned or broken by then" + (". In the open, tanks roll on over %s soldiers" % ("pinned" if u.can(Skill.ROLL_ON) else "broken") if u.type.vehicle else ". Then they walk on" if u.can(Skill.FOLLOW) and o.path.size() > 1 and board.token_at(o.path[-1]) < 0 else ", or from behind if nobody has noticed yours")
		Order.RIDE:
			return "Rides on %s. Tap the ground next to its way to choose where they get off" % battle.unit(o.who).name
		Order.LANE:
			return "Fires at these %s hexes on beats 2, 4 and 6, and at nothing else, until it gets another order" % ("four" if o.path.size() > FireLane.LENGTH else "three")
		Order.BRIDGE:
			return "Builds a bridge. It is ready at the end of the turn, if they are not pinned then"
		Order.MAN:
			return "Takes over the %s. Ready at the end of the turn, if they are not pinned then. Doesn't fire meanwhile" % UnitType.all[battle.guns[u.hex].kind].name.to_lower() if battle.guns.has(u.hex) else "The gun is gone"
	if _guided(o):
		return "Your scouts guide the shells: they follow this enemy up to 1 hex, as long as the scouts hold still and see it"
	return "Shells land on the chosen beat and hit seven hexes, friends too"


func _show_beats(u: Unit, o: Order) -> void:
	var timed := (o.moves() and not o.path.is_empty()) or o.shells()
	var rides := o.type == Order.RIDE
	var swings := o.type in [Order.SWING, Order.NOISE, Order.POTS]
	_beats.visible = (timed or rides or swings or o.type == Order.AMBUSH) and aiming == "" and not u.broken
	_beat_label.text = "Land on\nbeat" if o.shells() else ("Start on\nbeat" if timed else ("Get off on\nbeat" if rides else ({Order.SWING: "Turn on", Order.NOISE: "Roar on", Order.POTS: "Smoke on"}[o.type] + "\nbeat" if swings else "Fire within\n(hexes)")))
	for i in 6:
		var b := _beat_buttons[i]
		b.visible = timed or swings or i < u.type.range_max
		if rides:
			b.visible = i > 0 or u.on >= 0
		b.disabled = (timed or rides or swings) and battle.stopped() and i < Battle.STOP
		var on := i + 1 == o.start if timed or rides or swings else i + 1 == o.reach
		Look.paint(b, on or (o.moves() and i + 1 >= o.start))
		if timed and o.moves() and i + 1 > o.start:
			Look.paint(b, true, Look.MINE.lightened(0.25))
	_flare.visible = timed
	Look.paint(_flare, o.waits())


## The hexes this unit can fire at from where it stands.
func _light_reach(u: Unit) -> void:
	var facing: int = board.tokens[u.id].facing
	var type := UnitType.all[battle.guns[u.hex].kind] if order_of(u).type == Order.MAN and battle.guns.has(u.hex) else u.type
	if type.barrage > 0:
		return
	for h in battle.map.count:
		var d := battle.map.gap(u.hex, h)
		if d >= 1 and d <= type.range_max and battle.map.in_front(u.hex, facing, h) and battle.map.clear(u.hex, h, battle.smoke):
			board.reach[h] = true


func _men_text(men: Dictionary) -> String:
	if men.side == 1:
		return "Enemy survivors, until turn %d. End a turn here to take them, and they tell where two of their units are" % men.until
	return "Survivors of %s, until turn %d. End a turn here, not pinned or broken: %s%s" % [men.name, men.until, "+%d strength" % Battle.PICKED_UP, "" if scenario.is_empty() else ", and %s live on" % men.name]


func _ground_text(h: int) -> String:
	for i in (battle.data.telegram.prizes as Array).size() if battle.data.has("telegram") else 0:
		if h == battle.prize_hex(i):
			return _mark_text(i)
	if battle.cache_seen[0].has(h):
		var seen: int = battle.cache_seen[0][h]
		return "Supply cache. Your first unit here gets %d supplies, if it isn't broken%s" % [int(battle.data.supplies.cache), "" if seen == battle.turn else ". %s, so it may be gone" % _ago(seen)]
	if battle.gun_seen[0].has(h):
		var gun: Dictionary = battle.gun_seen[0][h]
		return "Empty gun: %s. Rifles, engineers or a crew here can man it, until turn %d%s" % [UnitType.all[gun.kind].name.to_lower(), gun.until, "" if gun.seen == battle.turn else ". %s, so it may be gone" % _ago(gun.seen)]
	if battle.data.has("supplies") and h in battle.entry(0).area:
		return "Units you call in arrive here at the end of the turn" + (". Waiting for room: %d" % _waiting() if _waiting() > 0 else "")
	for g in battle.expected(0):
		if h in g.area:
			var who := ", ".join((g.units as Array).map(func(u: Unit) -> String: return u.name))
			var when := "comes in here on turn %d" % g.turn if g.turn > battle.turn else "waits for room here"
			return "Your help %s: %s" % [when, who] if g.side == 0 else "Enemy help %s. You don't know which units" % when
	if h in battle.exits:
		return "%s exit. Units here at the end of a turn leave the map and count, but not scouts or broken units" % ("Your" if battle.attacker() == 0 else "Enemy")
	var t: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/terrain.json")) as Dictionary)[battle.map.kinds[h]]
	if battle.map.kinds[h] == "~":
		return "Frozen river. Soldiers can cross it, slowly. Vehicles can't" if battle.conditions.ice else "River. Can only be crossed at a bridge"
	if battle.map.kinds[h] == "w":
		return "Wrecked bridge. Soldiers can cross it, slowly. Vehicles can't. Engineers can repair it"
	t.wheels = battle.map.wheel_cost[h]
	return "%s%s. Cover %d%s%s" % [("Smoke. " if battle.smoke.has(h) else "") + ("" if board.sight.is_empty() or board.sight[h] == 1 else "Out of sight. "), t.name, int(t.cover), ". Blocks the view" if t.blocks else "", ". Vehicles are %s here" % ("twice as fast" if t.road else "slow") if t.road or t.wheels > 6 else ""]


# --- Building the screen ---


func _build() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var field := Control.new()
	field.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	field.size = Vector2((battle.map.width + 0.5) * Ground.W, battle.map.height * Ground.W * 0.87 + 20)
	field.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(field)
	lens = Lens.new(field)
	_ground = Ground.new()
	_ground.map = battle.map
	_ground.places = battle.data.places
	_ground.zone = battle.zone
	_ground.look = battle.conditions.look.duplicate()
	_ground.mouse_filter = MOUSE_FILTER_IGNORE
	field.add_child(_ground)
	_ground.build(lens.land().grow_side(SIDE_TOP, Lens.HEAD) if lens.whole < 1 else lens.land())
	_traces = Traces.new()
	_traces.ground = _ground
	_traces.mouse_filter = MOUSE_FILTER_IGNORE
	_traces.size = lens.land().size
	field.add_child(_traces)
	board = Board.new()
	board.map = battle.map
	board.look = battle.conditions.look
	board.places = battle.places
	board.names = _names(func(_p: int) -> bool: return true)
	board.owners = battle.owners
	board.size = field.size
	board.large = lens.whole < 1
	board.tapped.connect(_on_tapped)
	board.drawn.connect(_on_drawn)
	board.laid.connect(_on_laid)
	board.slid.connect(func(from: Vector2, to: Vector2, done: bool) -> void:
		lens.move(lens.zoom, from, to)
		if done:
			lens.rest())
	field.add_child(board)
	lens.took_over.connect(_on_two_fingers)
	lens.settled.connect(_ground.look_closer)
	add_child(lens)
	_sky = Weather.new()
	_sky.look = battle.conditions.look
	add_child(_sky)
	_sound = Sound.new()
	_sound.look = battle.conditions.look
	add_child(_sound)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 12))
	top.position = Vector2(18, 16)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	_objective = Look.label(battle.data.name, 25, Look.title)
	_turn = Look.label("", 19)
	col.add_child(_objective)
	col.add_child(_turn)
	_weather = Look.label("", 17)
	_weather.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_weather.custom_minimum_size.x = 270
	col.add_child(_weather)
	top.add_child(col)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(top)

	var corner := HBoxContainer.new()
	corner.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	corner.grow_horizontal = GROW_DIRECTION_BEGIN
	corner.position += Vector2(-18, 16)
	corner.add_theme_constant_override("separation", 8)
	for item: Array in [["Charge", _on_charge], ["Specialist", _on_aide], ["Radio", _on_strip], ["Call in units", _on_supplies], ["Whole map", func() -> void:
			if lens.zoom > lens.whole:
				lens.reset()
			else:
				_show_troops()], ["Watch again", func() -> void:
			if _state == "plan" and not _frames.is_empty():
				_play()
				_show_action()], ["Menu", _on_menu]]:
		var b := Look.button(item[0], 20)
		b.custom_minimum_size = Vector2(0, 62)
		for s: String in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(s, Look.box(Look.PAPER, Look.LINE, 14))
		b.pressed.connect(item[1])
		corner.add_child(b)
		if item[0] == "Watch again":
			_replay = b
		elif item[0] == "Radio":
			_strip = b
			for s: String in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(s, Look.box(Look.PAPER.lightened(0.55), Look.LINE, 14))
		elif item[0] == "Charge":
			_charge = b
		elif item[0] == "Specialist":
			_aide = b
			Portrait.button(b, func() -> int: return _specialist().who if _specialist() != null else -1)
		elif item[0] == "Call in units":
			_supplies = b
			_timer = Look.button("")
			_timer.custom_minimum_size = Vector2(62, 62)
			_timer.pressed.connect(_on_timer)
			_timer.draw.connect(func() -> void: Look.watch(_timer, _timer.size / 2, Color("f3ecd6") if _armed else Color(Look.INK, 1.0 if Stopwatch.ready(battle, 0) else 0.35)))
			corner.add_child(_timer)
			_undo = Look.button("Take back", 20)
			_undo.custom_minimum_size = Vector2(0, 62)
			for s: String in ["normal", "hover", "pressed", "disabled"]:
				_undo.add_theme_stylebox_override(s, Look.box(Look.PAPER, Look.LINE, 14))
			_undo.pressed.connect(_take_back)
			corner.add_child(_undo)
		elif item[0] == "Whole map":
			_whole = b
	add_child(corner)
	_build_bar()

	_hint = PanelContainer.new()
	_hint.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 14))
	_hint.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_hint.grow_horizontal = GROW_DIRECTION_BOTH
	_hint.offset_top = 16
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	_hint_text = Look.label("", 21)
	_hint_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_text.custom_minimum_size.x = 640
	_hint.add_child(_hint_text)
	add_child(_hint)

	_watch = PanelContainer.new()
	_watch.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 10))
	_watch.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_watch.grow_horizontal = GROW_DIRECTION_BOTH
	_watch.grow_vertical = GROW_DIRECTION_BEGIN
	_watch.position.y -= 18
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_watch_label = Look.label("Beat 1 of 6", 22, Look.body)
	_watch_label.custom_minimum_size.x = 110
	row.add_child(_watch_label)
	_pause = Look.button("Pause")
	_pause.custom_minimum_size = Vector2(120, 62)
	_pause.pressed.connect(func() -> void:
		board.running = not board.running
		_pause.text = "Pause" if board.running else "Continue"
		_sound.pause(not board.running))
	row.add_child(_pause)
	var skip := Look.button("Skip")
	skip.custom_minimum_size = Vector2(100, 62)
	skip.pressed.connect(func() -> void:
		board.clock = board.length() + 1
		_sound.stop())
	row.add_child(skip)
	_skip = skip
	_go_on = Look.button("Go on")
	_redirect = Look.button("New orders")
	_go_on.pressed.connect(func() -> void: _resume({}))
	_redirect.pressed.connect(_change_orders)
	for b: Button in [_go_on, _redirect]:
		b.custom_minimum_size = Vector2(150, 62)
		b.hide()
		row.add_child(b)
	_close = Look.button("Close")
	_close.custom_minimum_size = Vector2(100, 62)
	_close.pressed.connect(_end_study)
	_close.hide()
	row.add_child(_close)
	_watch.add_child(row)
	add_child(_watch)
	_watch.hide()


func _build_bar() -> void:
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE))
	_bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_bar.offset_left = 18
	_bar.offset_right = -18
	_bar.offset_top = -Lens.BAR
	_bar.offset_bottom = -5
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	_bar.add_child(row)

	var left := _cell(row, 262)
	_name = Look.label("", 25, Look.title)
	_info = Look.label("", 18)
	left.add_child(_name)
	left.add_child(_info)

	# Buttons are at least 62 pixels high: 9 mm on the tablet.
	var main := _cell(row, 0)
	main.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	_what = _line(Look.plain)
	main.add_child(_what)
	_said = _line(Look.body)
	main.add_child(_said)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	main.add_child(line)
	_buttons = line
	for kind: int in [Order.MOVE, Order.RUSH, Order.FALL_BACK, Order.HOLD, Order.AMBUSH, Order.ASSAULT, Order.BARRAGE, Order.SMOKE, Order.BRIDGE, Order.LANE, Order.SWING, Order.NOISE, Order.STEEL, Order.POTS, Order.MAN, Order.RELIEVE, Order.RIDE]:
		var b := Look.button(Order.NAMES[kind], 21)
		b.custom_minimum_size = Vector2(114, 62)
		b.pressed.connect(_on_order.bind(kind))
		line.add_child(b)
		_order_buttons[kind] = b
	_write = Look.button("")
	_write.custom_minimum_size = Vector2(62, 62)
	_write.pressed.connect(_on_write)
	_write.draw.connect(Sheet.icon.bind(_write))
	line.add_child(_write)
	_beats = HBoxContainer.new()
	_beats.add_theme_constant_override("separation", 3)
	_beats.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	_beat_label = Look.label("", 20)
	_beat_label.size_flags_vertical = SIZE_SHRINK_CENTER
	var gap := MarginContainer.new()
	gap.add_theme_constant_override("margin_right", 10)
	gap.add_child(_beat_label)
	_beats.add_child(gap)
	for i in 6:
		var b := Look.button(str(i + 1), 21)
		b.custom_minimum_size = Vector2(62, 62)
		b.pressed.connect(_on_beat.bind(i + 1))
		_beats.add_child(b)
		_beat_buttons.append(b)
	_flare = Look.button("")
	_flare.custom_minimum_size = Vector2(62, 62)
	_flare.pressed.connect(_on_flare)
	_flare.draw.connect(func() -> void: Look.flare(_flare, _flare.size / 2, 1.5))
	_beats.add_child(_flare)
	line.add_child(_beats)
	_fuse = HBoxContainer.new()
	_fuse.add_theme_constant_override("separation", 3)
	for i in Charge.LONGEST + 1:
		if i in [1, Battle.BEATS + 1]:
			var turn := Look.label("  This\n  turn " if i == 1 else "  Next\n  turn ", 17)
			turn.size_flags_vertical = SIZE_SHRINK_CENTER
			_fuse.add_child(turn)
		var b := Look.button("Not yet" if i == 0 else str((i - 1) % Battle.BEATS + 1), 21)
		b.custom_minimum_size = Vector2(62, 62)
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.pressed.connect(func() -> void: _set_fuse(_fuse_order().target, i))
		b.gui_input.connect(_on_fuse_slid.bind(b))
		_fuse.add_child(b)
		_fuse_buttons.append(b)
	line.add_child(_fuse)
	_people = HBoxContainer.new()
	_people.add_theme_constant_override("separation", 6)
	for who in Specialist.choices(battle.data, 0, battle.conditions):
		var b := Look.button(Specialist.all[who].name, 21)
		b.custom_minimum_size = Vector2(0, 62)
		b.set_meta("who", who)
		Portrait.button(b, func() -> int: return who)
		b.pressed.connect(func() -> void: _set_specialist(who, _specialist().unit, -1))
		_people.add_child(b)
	line.add_child(_people)

	_air = Look.button("Plane", 21)
	_no_air = Look.button("Take back", 21)
	for b: Button in [_no_air, _air]:
		b.custom_minimum_size = Vector2(110, 0)
		row.add_child(b)
	_air.pressed.connect(_on_air)
	_no_air.pressed.connect(_call_off)

	_pins = Control.new()
	_pins.custom_minimum_size.x = 38
	_pins.draw.connect(_draw_pins)
	row.add_child(_pins)
	_go = Look.button("Execute", 27, Look.title)
	_go.custom_minimum_size = Vector2(160, 0)
	for s: String in ["normal", "hover", "pressed", "disabled"]:
		_go.add_theme_stylebox_override(s, Look.box(Color("3b3a2c") if s != "pressed" else Color("55543f")))
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_go.add_theme_color_override(s, Color("ece4cb"))
	_go.add_theme_color_override("font_disabled_color", Color("ece4cb", 0.4))
	var hint := Look.label("Press and hold", 18, Look.plain, Color("ece4cb"))
	hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	hint.offset_top = -40
	hint.offset_bottom = -14
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_go.add_child(hint)
	# A short tap does nothing, so say what to do instead.
	_go.button_up.connect(func() -> void:
		if _state == "plan":
			_said.text = "Keep Execute pressed until the bar on the button is full")
	_go_fill = ColorRect.new()
	_go_fill.color = Look.AMBER
	_go_fill.mouse_filter = MOUSE_FILTER_IGNORE
	_go.add_child(_go_fill)
	row.add_child(_go)
	add_child(_bar)


func _line(font: Font) -> Label:
	var l := Look.label("", 19, font)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.y = 23
	return l


func _cell(row: HBoxContainer, width: int) -> VBoxContainer:
	var m := MarginContainer.new()
	m.custom_minimum_size.x = width
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 14)
	for side: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 6)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	m.add_child(v)
	row.add_child(m)
	return v


## The Android back button. It never leaves the battle by itself, because a swipe from the edge is a back too.
func back() -> void:
	if _state == "study":
		_end_study()
	else:
		_on_menu()


func _open_menu(head: String, text: String) -> VBoxContainer:
	if _menu != null:
		_menu.queue_free()
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 28))
	_menu.set_anchors_and_offsets_preset(PRESET_CENTER)
	_menu.grow_horizontal = GROW_DIRECTION_BOTH
	_menu.grow_vertical = GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 520
	v.add_theme_constant_override("separation", 10)
	v.add_child(Look.label(head, 36, Look.title))
	var l := Look.label(text, 20)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	_menu.add_child(v)
	add_child(_menu)
	return v


func _menu_button(box: VBoxContainer, text: String, does: Callable) -> void:
	var b := Look.button(text, 22)
	b.custom_minimum_size.y = 62
	b.pressed.connect(func() -> void:
		_menu.hide()
		does.call())
	box.add_child(b)


func _on_menu() -> void:
	if _state == "over":
		_menu.show()
		return
	if _menu != null and _menu.visible:
		_menu.hide()
		return
	var slowest: int = thinking.max() if not thinking.is_empty() else 0
	var box := _open_menu(battle.data.name, "%s\n%s%s\n\nThe battle is saved after every order.\nThe enemy's longest thinking time: %d ms.\n%s" % [battle.data.brief, _conditions_text(), _leader_text() + _lists_text(), slowest, pace.text()])
	if not force.is_empty():
		box.custom_minimum_size.x = 760  # Otherwise the lists make it higher than the screen.
	_menu_button(box, "Back to the battle", func() -> void: pass)
	_menu_button(box, "Turn the forecast %s" % ("off" if show_forecast else "on"), func() -> void:
		show_forecast = not show_forecast
		if _state in ["plan", "wait"]:
			_refresh())
	_menu_button(box, Settings.effects_text(), func() -> void: Weather.set_calm(not Weather.calm))
	_volumes = Settings.volume_row(box, func() -> void: _sound.make("paper"))
	if not battle.data.get("enemy_waits", false) and battle.leaver < 0:
		_menu_button(box, "Don't break off after all" if _breaks_off() else ("Break off the battle" if battle.turn >= battle.halfway() else "Break off the battle (from turn %d)" % battle.halfway()), func() -> void:
			if not _breaks_off():
				_ask_break_off()
				return
			orders.erase(Battle.quitter(0))
			_save()
			_refresh())
		(box.get_child(-1) as Button).disabled = _state != "plan" or battle.stopped() or battle.turn < battle.halfway()
	if scenario.is_empty():
		_menu_button(box, "Start this battle again", func() -> void: again.emit(map_id, seed_value))
	_menu_button(box, "Leave (you can continue later)", func() -> void: closed.emit())


func _conditions_text() -> String:
	var c := battle.conditions
	if c.until > 0 and not c.limits(battle.turn):
		return c.name + ". It has lifted"
	return "%s. %s" % [c.name, c.note] + (", until the end of turn %d" % c.until if c.until > 0 else "")


func _leader_text() -> String:
	if battle.data.get("enemy_waits", false):
		return ""
	var along := battle.specialists[1]
	return "\nEnemy commander: %s. %s" % [battle.commander.name, battle.commander.style] + (". %s is with them, but you don't know in which unit" % along.name() if along != null and not along.shown else "")


## The lists that the enemy could choose from, in a battle for which both sides chose.
func _lists_text() -> String:
	return "" if force.is_empty() else "\nBrings one of these:\n" + "\n".join((battle.data.enemy as Array).map(Force.text))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
