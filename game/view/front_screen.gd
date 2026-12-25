class_name FrontScreen
extends Control
## The campaign from the player's chair: plan a week, execute it, lead a battle, read the report, repeat.

signal closed
signal again  ## The player wants another campaign.

const HOLD := 0.45  ## Seconds to keep Execute pressed.

var campaign: Campaign
var map: FrontMap  ## Gone while you lead a battle: two painted maps are a lot for a tablet.
var battle: BattleScreen
var state: String = ""  ## plan, answer, watch, choose, compute, report
var tip: Dictionary = {}  ## What your radio post heard.

var _selected: int = -1
var _region: int = -1
var _marked: Array = []  ## Names of units to split off.
var _joining: bool = false
var _task: int = -1
var _enemy_orders: Dictionary = {}
var _auto: AutoBattle  ## The battle that the computer fights now.
var _held: float = 0.0
var _sound: Sound
var _head: PanelContainer
var _week: Label
var _count: Label
var _leave: Button
var _open: FilePanel  ## That file, while you read it.
var _file: Button  ## Opens what the enemy commander has on you.
var _bar: PanelContainer
var _name: Label
var _info: Label
var _what: Label
var _said: Label
var _row: HBoxContainer
var _go: Button
var _go_fill: ColorRect
var _progress: ProgressBar
var _panel: PanelContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sound = Sound.new()
	_sound.look = Conditions.named("summer").look
	add_child(_sound)
	_build()
	_open_map()
	_next()


func _exit_tree() -> void:
	if _auto != null:
		_auto.stop = true
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## The Android back button.
func back() -> void:
	if is_instance_valid(_open):
		_open.queue_free()
	elif battle != null:
		battle.back()
	else:
		closed.emit()


# --- The course of a week ---


func _next() -> void:
	_select(-1, -1)
	match campaign.phase():
		"plan":
			state = "plan"
			tip = {}
			_enemy_orders = {}
			if not campaign.overheard():
				_think({})
		"battles":
			_choose()
		"report":
			state = "report"
			_report()
	_refresh()


## The enemy plans from its own view of how the week began. heard: what its radio post tells it about you.
func _think(heard: Dictionary) -> void:
	var view := campaign.front.view(1)
	var number := campaign.front.seed_value
	var leader := campaign.commander()
	var plan := func() -> void: _enemy_orders = FrontAI.new().plan(view, 1, number, heard, leader)
	_task = WorkerThreadPool.add_task(plan)


func _process(delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		match state:
			"plan":
				tip = campaign.front.radio(0, _enemy_orders)
				if not tip.is_empty():
					_sound.make("radio")
				_refresh()
			"answer":
				_march()
			"compute":
				campaign.settle(_auto.region, _auto.won, _auto.left)
				_auto = null
				_next()
	if state == "compute" and _auto != null:
		_progress.max_value = _auto.last_turn
		_progress.value = _auto.turn
		_said.text = "Turn %d of %d" % [mini(_auto.turn, _auto.last_turn), _auto.last_turn]
	_held = _held + delta if state == "plan" and _go.button_pressed and not _go.disabled else 0.0
	_go_fill.size = Vector2(_go.size.x * minf(1.0, _held / HOLD), 10)
	if _held > HOLD:
		_held = 0.0
		_go.set_pressed_no_signal(false)
		_execute()


func _execute() -> void:
	_sound.make("paper")
	_select(-1, -1)
	if campaign.overheard():
		state = "answer"
		_think(campaign.mine.radio(1, campaign.orders))
		_refresh()
	else:
		_march()


func _march() -> void:
	state = "watch"
	var before := campaign.mine.view(0)
	var ways := campaign.orders
	campaign.march(_enemy_orders)
	tip = {}
	map.planning = false
	map.orders = ways
	map.play(before, campaign.front.view(0))
	_refresh()


## Which battle do you lead? Once that is chosen it stays yours, and after it the computer fights the others.
func _choose() -> void:
	var f := campaign.front
	if campaign.led >= 0 and not campaign.led in f.fights:
		state = "compute"
		_auto = AutoBattle.new(f, f.fights[0])
		_region = _auto.region
		_task = WorkerThreadPool.add_task(_auto.play)
		return
	state = "choose"
	_region = campaign.led if campaign.led >= 0 else f.fights[0]


func _lead() -> void:
	var f := campaign.front
	var r := _region
	campaign.lead(r)
	map.queue_free()
	map = null
	_show_controls(false)
	battle = BattleScreen.new()
	battle.save_path = Campaign.BATTLE
	battle.scenario = campaign.scenario(r)
	var habits := battle.habits
	battle.ended.connect(func(b: Battle) -> void:
		campaign.settle(r, b.winner, Front.survivors(b))
		campaign.write_down(habits.marks))
	battle.closed.connect(_back_from_battle)
	add_child(battle)
	var saved := BattleScreen.saved_game(Campaign.BATTLE)
	var id: String = f.data.regions[r].id
	if saved.get("map") != id or int(saved.get("seed", -1)) != f.battle_seed(r):
		saved = {}
	battle.start(id, f.battle_seed(r), saved)


func _back_from_battle() -> void:
	battle.queue_free()
	battle = null
	_show_controls(true)
	_open_map()
	_next()


# --- Touches ---


func _on_tapped(id: int, region: int) -> void:
	if state == "choose":
		if campaign.led < 0 and region in campaign.front.fights:
			_region = region
			_refresh()
		return
	if state != "plan":
		return
	if _joining and id >= 0:
		_move_to(id)
		return
	_select(id if id != _selected else -1, region if id < 0 and region != _region else -1)
	_refresh()


func _on_drawn(id: int, to: int, over: int, done: bool) -> void:
	if id != _selected:
		_select(id, -1)
	var c := campaign.mine.column(id)
	var path := PackedInt32Array()
	var no := ""
	if to >= 0 and to != c.at:
		path = _path(c, to, over)
		no = campaign.mine.problem(c, path) if not path.is_empty() else "Too far for one week"
	if no != "":
		if path.size() == 2:
			no += ". Only a column of nothing but tanks and scouts goes two regions"
		path = PackedInt32Array()
	if done or path != campaign.orders.get(id, PackedInt32Array()):
		campaign.send(id, path)
	if done:
		_sound.make("pencil")
	_refresh()
	_said.text = no


## The shortest way there, over the region that the finger came through when there is a choice.
func _path(c: Dictionary, to: int, over: int) -> PackedInt32Array:
	if to in campaign.mine.links(c.at):
		return PackedInt32Array([to])
	var between := Array(campaign.mine.links(c.at)).filter(func(r: int) -> bool: return to in campaign.mine.links(r))
	if between.is_empty():
		return PackedInt32Array()
	return PackedInt32Array([over if over in between else between[0], to])


func _select(id: int, region: int) -> void:
	_selected = id
	_region = region
	_marked = []
	_joining = false


## Moves the marked units, or all of the column when none are marked.
func _move_to(id: int) -> void:
	var names := _marked
	if names.is_empty():
		names = campaign.mine.column(_selected).units.map(func(u: Array) -> String: return u[1])
	_regroup(names, id)


func _regroup(names: Array, to: int) -> void:
	var no := campaign.regroup(_selected, names, to)
	_joining = false
	if no == "":
		_marked = []
		_sound.make("pencil")
		if campaign.mine.column(_selected).is_empty():
			_selected = to
	_refresh()
	_said.text = no


# --- Words ---


## Units in a text: "2 rifles, 1 machine gun".
static func _kinds(units: Array) -> String:
	var count := {}
	for u: Array in units:
		count[u[0]] = count.get(u[0], 0) + 1
	return ", ".join(count.keys().map(func(k: String) -> String: return "%d %s" % [count[k], UnitType.all[UnitType.index(k)].name.to_lower()]))


static func _units(n: int) -> String:
	return "%d unit%s" % [n, "" if n == 1 else "s"]


## What a region means to you.
func _tell_region(r: int) -> String:
	var f := campaign.mine
	var parts: PackedStringArray = []
	if r == f.railhead(1):
		parts.append("Hold it at the end of two weeks in a row and you win. In week %d, once is enough" % int(f.data.weeks))
	elif r == f.railhead(0):
		parts.append("Lose it for two weeks in a row, or at the end of week %d, and you lose. Your reserves and new units come in here" % int(f.data.weeks))
	match f.data.regions[r].get("prize", ""):
		"railway":
			parts.append("The railway brings a new unit to your railhead each week, up to %d in all, while roads you hold link both" % int(f.data.most))
		"radio":
			parts.append("Whoever holds the radio post hears where one enemy column goes, before planning its own")
	return ". ".join(parts)


## What matters this week before you plan.
func _tell_week() -> String:
	var f := campaign.front
	if f.fallen[0] > 0:
		return "The enemy holds %s. Take it back this week, or you lose!" % f.region_name(f.railhead(0))
	if f.fallen[1] > 0:
		return "You hold %s. One more week and you win" % f.region_name(f.railhead(1))
	if campaign.overheard():
		return "The enemy holds the radio post. It hears where one of your columns goes, and plans after you"
	if not tip.is_empty():
		var there := f.region_name(tip.at)
		if (tip.path as PackedInt32Array).is_empty():
			return "Your radio post: a column in %s stays there" % there
		return "Your radio post: a column in %s goes to %s" % [there, f.region_name(tip.path[-1])]
	return "The enemy plans at the same time, and sees only the regions next to its own" if _task < 0 else "The enemy is planning"


## Your units that can choose what to learn, and haven't yet.
func _undecided() -> PackedStringArray:
	return PackedStringArray(campaign.mine.ready_to_learn(0).filter(func(u: Array) -> bool: return campaign.can_choose(u[1])).map(func(u: Array) -> String: return u[1]))


## What this unit has learned and when it learns more.
static func _tell_unit(u: Array) -> String:
	var skills := Skill.learned(u[3], u[4])
	var fought := "%s, %d battle%s. " % [u[1], u[3], "" if u[3] == 1 else "s"]
	if Skill.paths(u[0]).is_empty():
		return fought + UnitType.all[UnitType.index(u[0])].role
	if skills.is_empty():
		return fought + "It can choose what to learn after %d" % int(Skill.rules.first)
	return fought + Skill.tell(skills) + ("" if skills.size() == 2 else ". It learns more after %d battles" % int(Skill.rules.second))


func _news() -> PackedStringArray:
	var f := campaign.front
	var said: PackedStringArray = []
	var list := f.news(0)
	for e in list:
		if e.t == "battle":
			var who := "led by you" if e.region == campaign.led else "fought by the computer"
			said.append("%s, %s: %s. You lost %s, the enemy %s." % [f.region_name(e.region), who, "victory" if e.won == 0 else "defeat", Forecast._list(PackedStringArray(e.lost[0])) if not e.lost[0].is_empty() else "nobody", _units((e.lost[1] as Array).size()) if not e.lost[1].is_empty() else "nobody"])
	for e in list:
		match e.t:
			"taken":
				said.append("%s took %s." % ["You" if e.side == 0 else "The enemy", f.region_name(e.region)])
			"retreat":
				var back := "%s fell back from %s to %s." % ["Your column" if int(e.column) < 100 else "An enemy column", f.region_name(e.from), f.region_name(e.to)]
				if not back in said:
					said.append(back)
			"captured":
				var back := f.away.filter(func(c: Dictionary) -> bool: return c.id == e.column)
				var when := "" if e.side == 1 else (" They come back in week %d, at half strength." % (int(back[0].back) + 1) if not back.is_empty() and back[0].back < int(f.data.weeks) else " They don't come back.")
				said.append("%s captured at %s, without a way back.%s" % [("%s of yours" if e.side == 0 else "%s of the enemy") % _units(e.units) + (" was" if e.units == 1 else " were"), f.region_name(e.region), when])
			"arrived":
				said.append("A column of yours arrived at %s." % f.region_name(e.region))
			"picked_up":
				said.append("You picked up survivors of %s. %s." % [Forecast._list(PackedStringArray(e.names)), "Back in week %d, at strength %d" % [int(e.back) + 1, int(f.data.picked_up)] if e.back < int(f.data.weeks) else "Too late to fight again"])
			"recruit":
				said.append("%s came in by railway." % e.name)
	if said.is_empty():
		said.append("A quiet week. No battles, and no region changed hands.")
	return said


## How the campaign ended, and why.
func _why() -> String:
	var f := campaign.front
	var won := f.winner == 0
	match f.reason():
		"railhead":
			return ("You hold %s, the railhead of the enemy." if won else "The enemy holds %s, your railhead.") % f.region_name(f.railhead(1 - f.winner))
		"hopeless":
			return "The enemy has too few units left to win: %d against your %d." % [f.sizes[1], f.sizes[0]] if won else "You have too few units left to win: %d against %d." % [f.sizes[0], f.sizes[1]]
	var regions := [Array(f.holders).count(0), Array(f.holders).count(1)]
	var text := "After %d weeks you hold %d regions and the enemy %d" % [int(f.data.weeks), regions[0], regions[1]]
	if regions[0] != regions[1]:
		return text + "."
	if f.sizes[0] != f.sizes[1]:
		return text + ". Then the units decide: %d of yours against %d." % [f.sizes[0], f.sizes[1]]
	return text + (", with as many units. Yours have more strength." if won else ", with as many units. Yours don't have more strength, and then the enemy wins.")


func _report() -> void:
	var f := campaign.front
	var over := f.winner >= 0
	var week := f.week if over else f.week - 1
	var head := "Week %d" % week if not over else ("Victory" if f.winner == 0 else "Defeat")
	var text := "\n".join(_news())
	if not over and not _undecided().is_empty():
		text += "\n%s can choose what to learn." % Forecast._list(_undecided())
	if over:
		text = _why() + "\n\nWeek %d. " % week + text
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 28))
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	_panel.grow_horizontal = GROW_DIRECTION_BOTH
	_panel.grow_vertical = GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 640
	box.add_theme_constant_override("separation", 12)
	box.add_child(Look.label(head, 38, Look.title))
	var l := Look.label(text, 23)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	_panel.add_child(box)
	add_child(_panel)
	var buttons := [["Plan week %d" % f.week, func() -> void:
		campaign.read_report()
		_next()]] if not over else [["Another campaign", func() -> void:
		Campaign.forget()
		again.emit()], ["Back to the start", func() -> void:
		Campaign.forget()
		closed.emit()]]
	for item: Array in buttons:
		var b := Look.button(item[0], 26)
		b.custom_minimum_size.y = 70
		if item == buttons[0]:
			Look.paint(b, true)
		var does: Callable = item[1]
		b.pressed.connect(func() -> void:
			_panel.queue_free()
			does.call())
		box.add_child(b)


# --- Showing it all ---


func _refresh() -> void:
	var f := campaign.mine if state in ["plan", "answer"] else campaign.front
	var over := f.winner >= 0
	_week.text = "Week %d of %d" % [f.week - (1 if state == "report" and not over else 0), int(f.data.weeks)]
	_count.text = "You: %s, %d regions.  Enemy: %s, %d regions" % [_units(f.sizes[0]), Array(f.holders).count(0), _units(f.sizes[1]), Array(f.holders).count(1)]
	map.planning = state == "plan"
	map.selected = _selected
	map.region = _region
	if map.clock < 0:
		map.orders = campaign.orders
		map.tip = tip
		map.refresh(f.view(0))
	_bar.visible = not state in ["report", "watch"]
	_go.visible = state in ["plan", "answer"]
	_go.disabled = _task >= 0 or state != "plan"
	_progress.visible = state == "compute"
	_said.text = ""
	for old in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	match state:
		"plan": _show_plan(f)
		"answer":
			_name.text = "The enemy plans"
			_info.text = ""
			_what.text = "It heard on the radio where one of your columns goes"
		"choose": _show_battle(f)
		"compute":
			_name.text = "Battle at " + f.region_name(_region)
			_info.text = "%d of yours, %d enemies" % [f.units_in(_region, 0), f.units_in(_region, 1)]
			_what.text = "The computer fights this battle for both sides, by the same rules"


func _show_plan(f: Front) -> void:
	var seen := f.view(0)
	var c := seen.column(_selected)
	for p in seen.away:
		if p.id == _selected:
			_name.text = "Picked up" if p.has("hurt") else ("Prisoners" if p.caught > 0 else "Reserves")
			_info.text = _units((p.units as Array).size())
			_what.text = ", ".join(p.units.map(func(u: Array) -> String: return u[1]))
			_said.text = "They come to %s for week %d, as long as you hold it" % [f.region_name(f.railhead(0)), int(p.back) + 1]
			return
	if c.is_empty():
		if _region >= 0:
			_name.text = f.region_name(_region)
			_info.text = FrontMap.about(f, _region)
			_what.text = _tell_region(_region)
			_said.text = "Units linked to their railhead by regions of their own side recover %d strength a week" % int(f.data.recovery)
			return
		_name.text = "Your orders"
		_info.text = "%d of %d columns march" % [campaign.orders.size(), f.columns.filter(func(x: Dictionary) -> bool: return x.side == 0).size()]
		_what.text = "Drag a column to a region next to it. Tap a column to split it, or a region to see what it is worth"
		_said.text = _tell_week()
		if not _undecided().is_empty() and tip.is_empty() and f.fallen[0] == 0:
			_said.text = "%s can choose what to learn. Tap the column, and then the unit" % Forecast._list(_undecided())
		return
	if c.side == 1:
		_name.text = "Enemy column"
		_info.text = "In " + f.region_name(c.at)
		_what.text = ", ".join(c.units.map(func(u: Array) -> String: return "%s, strength %d" % [UnitType.all[UnitType.index(u[0])].name, int(u[2])]))
		return
	_name.text = "Column at " + f.region_name(c.at)
	var path: PackedInt32Array = campaign.orders.get(c.id, PackedInt32Array())
	_info.text = "Stays here" if path.is_empty() else "Goes to " + f.region_name(path[-1]) + (" over " + f.region_name(path[0]) if path.size() > 1 else "")
	_what.text = "Tap the column that they join" if _joining else "Drag it to a region%s. Tap units to send them to another column" % (" one or two links away" if Front.reach(c) > 1 else " next to it")
	for u: Array in c.units:
		var b := _button("%s: %d" % [u[1], int(u[2])], func() -> void:
			if u[1] in _marked:
				_marked.erase(u[1])
			else:
				_marked.append(u[1])
			_refresh())
		Look.paint(b, u[1] in _marked)
	if _marked.size() == 1:
		var one := campaign.veteran(_marked[0])
		_what.text = _tell_unit(one)
		if campaign.can_choose(one[1]):
			var paths := Skill.paths(one[0])
			var lines := paths.map(func(p: Dictionary) -> String: return "%s: %s. Later, %s" % [p.name, p.skills[0].text, p.skills[1].text])
			_what.text = lines[0]
			_said.text = lines[1]
			for p: Dictionary in paths:
				Look.paint(_button(p.name, func() -> void:
					campaign.choose(one[1], p.id)
					_sound.make("pencil")
					_refresh()), one[4] == p.id)
	if _marked.size() > 1 or (_marked.size() == 1 and not campaign.can_choose(_marked[0])):
		_button("New column", func() -> void: _regroup(_marked, -1))
	var others := f.columns_in(c.at, 0).filter(func(x: Dictionary) -> bool: return x.id != c.id)
	if not others.is_empty():
		_button("Join a column", func() -> void:
			if others.size() == 1:
				_move_to(others[0].id)
			else:
				_joining = true
				_refresh())
	if not path.is_empty() and not (_marked.size() == 1 and campaign.can_choose(_marked[0])):
		_button("Stay here", func() -> void:
			campaign.send(c.id, PackedInt32Array())
			_sound.make("pencil")
			_refresh())


func _show_battle(f: Front) -> void:
	var s := campaign.scenario(_region)
	_name.text = "Battle at " + f.region_name(_region)
	_info.text = "%d of yours, %d enemies" % [f.units_in(_region, 0), f.units_in(_region, 1)]
	_what.text = s.brief
	var late: PackedStringArray = []
	for r: Dictionary in s.reinforcements:
		late.append("%s of %s come from %s on turn %d" % [_units((r.units[0] as Array).size()), "yours" if r.side == 0 else "the enemy", r.from, int(r.turn)])
	_said.text = ". ".join(late)
	if campaign.led >= 0:
		if BattleScreen.outdated_save(Campaign.BATTLE):
			_said.text = "The rules of a battle have changed, so this one starts again"
		Look.paint(_button("Continue the battle", _lead), true)
		return
	if f.fights.size() > 1:
		_said.text += (". " if _said.text != "" else "") + "The computer fights the battles that you don't lead"
		for r in f.fights:
			var b := _button(f.region_name(r), func() -> void:
				_region = r
				_refresh())
			Look.paint(b, r == _region, Look.INK)
	Look.paint(_button("Lead this battle", _lead), true)


func _button(text: String, does: Callable) -> Button:
	var b := Look.button(text, 21)
	b.custom_minimum_size = Vector2(120, Look.TOUCH)
	b.pressed.connect(does)
	_row.add_child(b)
	return b


# --- Building the screen ---


func _open_map() -> void:
	map = FrontMap.new()
	map.view = campaign.mine.view(0)
	add_child(map)
	move_child(map, 0)
	map.tapped.connect(_on_tapped)
	map.drawn.connect(_on_drawn)
	map.played.connect(_next)


func _show_controls(on: bool) -> void:
	for c: Control in [_head, _leave, _file, _bar]:
		c.visible = on


func _build() -> void:
	_head = PanelContainer.new()
	_head.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 12))
	_head.position = Vector2(18, 16)
	_head.mouse_filter = MOUSE_FILTER_IGNORE
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 20)
	_week = Look.label("", 25, Look.title)
	_count = Look.label("", 20)
	line.add_child(_week)
	line.add_child(_count)
	_head.add_child(line)
	add_child(_head)
	_leave = Look.button("Leave", 20)
	_leave.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_leave.grow_horizontal = GROW_DIRECTION_BEGIN
	_leave.position += Vector2(-18, 16)
	_leave.custom_minimum_size = Vector2(110, Look.TOUCH)
	for s: String in ["normal", "hover", "pressed", "disabled"]:
		_leave.add_theme_stylebox_override(s, Look.box(Look.PAPER, Look.LINE, 14))
	_leave.pressed.connect(func() -> void: closed.emit())
	add_child(_leave)
	_file = Look.button("His file on you", 20)
	_file.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_file.grow_horizontal = GROW_DIRECTION_BEGIN
	_file.position += Vector2(-140, 16)
	_file.custom_minimum_size = Vector2(160, Look.TOUCH)
	for s: String in ["normal", "hover", "pressed", "disabled"]:
		_file.add_theme_stylebox_override(s, Look.box(FilePanel.FOLDER, Look.LINE, 14))
	_file.pressed.connect(func() -> void:
		_sound.make("paper")
		_open = FilePanel.new(campaign.file, campaign.commander())
		add_child(_open))
	add_child(_file)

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
	var main := _cell(row, 0)
	main.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	_what = _line(Look.plain)
	_said = _line(Look.body)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	main.add_child(_what)
	main.add_child(_said)
	main.add_child(_row)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 16
	_progress.show_percentage = false
	_progress.min_value = 1
	_progress.add_theme_stylebox_override("background", Look.box(Color(Look.INK, 0.15)))
	_progress.add_theme_stylebox_override("fill", Look.box(Look.AMBER))
	main.add_child(_progress)

	_go = Look.button("Execute the week", 25, Look.title)
	_go.custom_minimum_size = Vector2(230, 0)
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
	_go.button_up.connect(func() -> void:
		if state == "plan":
			_said.text = "Keep the button pressed until the bar on it is full")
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
