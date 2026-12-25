extends Control
## The start screen with its pages, and the way in and out of a battle.

const HELP := [
	["Plan in secret", "Give orders to your units. The enemy has already made its plan. Then both happen at once, in six beats."],
	["Go around", "Fire from the front pins a unit. Only fire from the side or rear, or mortar shells, breaks it, unless enemies closed its way home. The arc shows where a unit faces."],
	["Pin, then storm", "A pinned unit can't move. Drag your unit onto it to storm it. Without that, only soldiers that nobody has noticed can storm it, from behind."],
	["Tap to ask", "Tap a unit to see who it is good against, and what the forecast says will happen to it. Tap an enemy to see what it sees."],
	["Listen in", "Scouts, or a unit on a hill, that stand still a whole turn overhear the enemy's codeword for its next plan. Find out what it means. The enemy can't listen to you."],
	["Spend your points", "The pins beside Execute pay for signals, planes, papers and new orders halfway a turn. They never come back. A pin that leans over can be spent this turn."],
]
const LIGHT := Color("f1ead6")  ## Text on the table.
const PRACTICE := "millbrook"
const EDGE := 48
const LIST_WIDTH := 440
const ROW_HEIGHT := 104
const MODES: Array[String] = ["Battle", "Supply battle", "Choose your force"]
const NORMAL_WIDTH := 24  ## In hexes. A wider map is called large in the list.

var _screen: Control
var _page: String = "home"  ## home, front, battles, help or settings
var _battles: Array = Battle.all()
var _battle: String = ""  ## The battle chosen on the page with battles.
var _kind: String = ""  ## The chosen one of MODES.
var _weather: String = ""  ## The conditions to play in, "" for a surprise.
var _shown: Array = []  ## The battles of the chosen mode.
var _rows: Array[Button] = []  ## One per battle in the list.
var _choices: Dictionary = {}  ## Condition id to its button.
var _detail: VBoxContainer
var _picture: TextureRect
var _along: Label  ## The specialists of both sides.
var _ask: Control  ## The question before a saved battle is given up.


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(Color("4d4f36"))
	get_tree().quit_on_go_back = false
	home()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## The Android back button: one step back, and out of the game only from the first page.
func back() -> void:
	if is_instance_valid(_ask):
		_ask.queue_free()
	elif _screen is BattleScreen:
		(_screen as BattleScreen).back()
	elif _screen is ForceScreen:
		(_screen as ForceScreen).back()
	elif _screen is FrontScreen:
		(_screen as FrontScreen).back()
	elif _page == "home":
		get_tree().quit()
	else:
		home()


func _swap(to: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = to
	add_child(to)


func open(id: String, seed_value: int, saved: Dictionary = {}, force: Array = []) -> void:
	_battle = id
	var b := BattleScreen.new()
	b.force = saved.get("force", force)
	_kind = MODES[2] if not b.force.is_empty() else _modes(id)[0]
	_swap(b)
	b.closed.connect(battles)
	b.again.connect(func(map_id: String, s: int) -> void:
		if b.force.is_empty():
			open(map_id, s)
		else:
			choose_force(map_id, s, b.force))
	b.start(id, seed_value, saved)


## The page before a battle with your own choice of units. first: the units to begin with.
func choose_force(id: String, seed_value: int, first: Array = []) -> void:
	var f := ForceScreen.new()
	_swap(f)
	f.closed.connect(battles)
	f.chosen.connect(func(force: Array) -> void: play(id, func() -> void: open(id, seed_value, {}, force)))
	f.start(id, seed_value, first)


# --- Pages ---


func home() -> void:
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", EDGE)
	halves.size_flags_vertical = SIZE_EXPAND_FILL
	_open_page("home").add_child(halves)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 20)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	halves.add_child(page)
	page.add_child(Look.label("Project Freedom", 74, Look.title, LIGHT))
	var saved := BattleScreen.saved_game()
	halves.add_child(_home_picture(saved))
	if not saved.is_empty():
		_home_button(page, _continue_text(saved), _continue, true)
	elif BattleScreen.outdated_save():
		var sorry := Look.label("The rules have changed since your last battle, so it can't be continued. Please start a new one.", 22, Look.plain, LIGHT)
		sorry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(sorry)
	_home_button(page, "The long front", front)
	_home_button(page, "Battles", battles, saved.is_empty())
	_home_button(page, "How to play", help)
	_home_button(page, "Settings", settings)


## The land of the saved battle, or of the first real one.
func _home_picture(saved: Dictionary) -> Control:
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = SIZE_EXPAND_FILL
	sheet.size_flags_vertical = SIZE_SHRINK_CENTER
	sheet.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 14))
	var id: String = saved.get("map", "halden")
	var can := Battle.choices(Battle.load_data(id))
	var sky: String = can[posmod(int(saved.get("seed", 0)) / 100, can.size())]
	var picture := TextureRect.new()
	picture.texture = MapPicture.of(id, sky)
	picture.custom_minimum_size.y = 590
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sheet.add_child(picture)
	return sheet


func battles() -> void:
	var page := _open_page("battles")
	_head(page, "Battles")
	if _battle == "":
		var saved := BattleScreen.saved_game()
		_battle = saved.get("map", _battles[0])
		_kind = MODES[2] if saved.has("force") else ""
	if not _kind in _modes(_battle):
		_kind = _modes(_battle)[0]
	var mode := _kind
	_shown = _battles.filter(func(id: String) -> bool: return mode in _modes(id))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	page.add_child(modes)
	for m in MODES:
		var b := Look.button(m, 24)
		b.custom_minimum_size = Vector2((LIST_WIDTH - 8) / 2, Look.TOUCH)
		Look.paint(b, m == mode)
		_on_table(b)
		b.pressed.connect(func() -> void:
			if m != mode:
				_kind = m
				if not m in _modes(_battle):
					_battle = _battles.filter(func(id: String) -> bool: return m in _modes(id))[0]
				battles())
		modes.add_child(b)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(columns)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = LIST_WIDTH
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = int(Board.SLOP)
	columns.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	_rows = []
	for id: String in _shown:
		var row := _row(id)
		_rows.append(row)
		list.add_child(row)
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 18))
	columns.add_child(sheet)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 12)
	sheet.add_child(_detail)
	_show_battle(_battle)
	scroll.ensure_control_visible.call_deferred(_rows[_shown.find(_battle)])


## The campaign: what it is, and the way in.
func front() -> void:
	var page := _open_page("front")
	_head(page, "The long front")
	var weeks := int(Front.load_data().weeks)
	for text: String in ["A campaign of %d weeks over six regions. Each week you send your columns over the roads, in secret, and so does the enemy. Then all of them march at once. Where they meet there is a battle, with exactly the units that got there. You lead one battle a week yourself, and the computer fights the others." % weeks,
			"Hold Halden, the enemy's railhead, at the end of two weeks in a row and you win. Lose Brannock for that long and you lose. In the last week once is enough. Otherwise whoever holds more regions after week %d wins, and it is over sooner when a side has too few units left." % weeks,
			"Units linked to their railhead recover. A beaten column without a way back is captured. Destroyed units stay lost. Both sides get three more units in week 3."]:
		var l := Look.label(text, 26, Look.plain, Color("ddd6bf"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(l)
	var saved := Campaign.resume()
	var start := func() -> void: _campaign(Campaign.begin(randi() % 100000))
	if saved == null:
		if Campaign.outdated():
			page.add_child(Look.label("The rules have changed, so your last campaign can't be continued.", 24, Look.plain, LIGHT))
		_home_button(page, "Start the campaign", start, true)
		return
	_home_button(page, _front_text(saved), _campaign.bind(saved), true)
	_home_button(page, "Start again", func() -> void:
		_ask_first("You have a saved campaign", [[_front_text(saved), _campaign.bind(saved)], ["Give it up and start again", start]]))


func _front_text(saved: Campaign) -> String:
	return "Continue, week %d" % saved.front.week if saved.front.winner < 0 else "See how it ended"


func _campaign(c: Campaign) -> void:
	var s := FrontScreen.new()
	s.campaign = c
	s.closed.connect(front)
	s.again.connect(func() -> void: _campaign(Campaign.begin(randi() % 100000)))
	_swap(s)


func help() -> void:
	var page := _open_page("help")
	_head(page, "How to play")
	for h: Array in HELP:
		page.add_child(Look.label(h[0], 32, Look.title, LIGHT))
		var text := Look.label(h[1], 26, Look.plain, Color("ddd6bf"))
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(text)
	_home_button(page, "Practise with %s" % Battle.load_data(PRACTICE).name, func() -> void: play(PRACTICE), true)


func settings() -> void:
	var page := _open_page("settings")
	_head(page, "Settings")
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = SIZE_SHRINK_BEGIN
	sheet.custom_minimum_size.x = 760
	sheet.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 28))
	page.add_child(sheet)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	sheet.add_child(box)
	box.add_child(Look.label("Sound", 28, Look.title))
	Settings.volume_row(box)
	box.add_child(Look.label("Weather, glow and flashes", 28, Look.title))
	var effects := Look.button(Settings.effects_text(), 22)
	effects.custom_minimum_size.y = Look.TOUCH
	effects.pressed.connect(func() -> void:
		Weather.set_calm(not Weather.calm)
		effects.text = Settings.effects_text())
	box.add_child(effects)


## An empty page on the table, with room at the edges.
func _open_page(title: String) -> VBoxContainer:
	_page = title
	var all := Control.new()
	var table := ColorRect.new()
	table.material = Ground._shader("table", {"noise": Ground.noise})
	table.set_anchors_preset(PRESET_FULL_RECT)
	table.resized.connect(func() -> void: (table.material as ShaderMaterial).set_shader_parameter("area", table.size))
	all.add_child(table)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, EDGE)
	all.add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 20)
	margin.add_child(page)
	_swap(all)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return page


func _head(page: VBoxContainer, title: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var b := _on_table(Look.button("Back", 24))
	b.custom_minimum_size = Vector2(130, Look.TOUCH)
	b.pressed.connect(back)
	row.add_child(b)
	row.add_child(Look.label(title, 46, Look.title, LIGHT))
	page.add_child(row)


func _home_button(page: VBoxContainer, text: String, does: Callable, main_one: bool = false) -> void:
	var b := Look.button(text, 28)
	b.custom_minimum_size = Vector2(560, 84)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	if main_one:
		Look.paint(b, true)
	else:
		_on_table(b)
	b.pressed.connect(does)
	page.add_child(b)


## Light text for a button that lies on the dark table.
func _on_table(b: Button) -> Button:
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, LIGHT)
	return b


# --- The list of battles ---


## The modes in which this battle can be played.
static func _modes(id: String) -> Array[String]:
	var d := Battle.load_data(id)
	var all: Array[String] = [MODES[1] if d.has("supplies") else MODES[0]]
	if d.has("force"):
		all.append(MODES[2])
	return all


static func kind(d: Dictionary) -> String:
	if d.get("enemy_waits", false):
		return "Practice"
	if d.has("exits"):
		return "Break through" if int(d.attacker) == 0 else "Delay"
	return "Attack" if int(d.attacker) == 0 else "Defend"


func _row(id: String) -> Button:
	var d := Battle.load_data(id)
	var large := ", large map" if (d.rows[0] as String).length() > NORMAL_WIDTH else ""
	var later := 0
	for r: Dictionary in d.get("reinforcements", []):
		later += (r.units[0] as Array).size() if r.side == 0 else 0
	var units := str((d.player[0] as Array).size()) if _kind != MODES[2] else "%d to %d" % [Force.rules.least, Force.rules.most]
	var b := Look.button("%s\n%s%s, %d turns, %s units%s" % [d.name, kind(d), large, int(d.turns), units, ", %d later" % later if later > 0 else ""], 24)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = ROW_HEIGHT
	b.mouse_filter = MOUSE_FILTER_PASS  # So a drag that starts on a row scrolls the list.
	b.pressed.connect(_show_battle.bind(id))
	return b


## The chosen battle: what it looks like, what to do, and in which conditions.
func _show_battle(id: String) -> void:
	_battle = id
	for i in _rows.size():
		Look.paint(_rows[i], _shown[i] == id)
		_on_table(_rows[i])
		for state: String in ["normal", "hover", "pressed"]:
			(_rows[i].get_theme_stylebox(state) as StyleBoxFlat).content_margin_left = 20
	for old in _detail.get_children():
		old.queue_free()
	var d := Battle.load_data(id)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.size_flags_vertical = SIZE_EXPAND_FILL
	_detail.add_child(_picture)
	_detail.add_child(Look.label(d.name, 38, Look.title))
	var brief := Look.label(d.brief, 24)
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(brief)
	_along = Look.label("", 22, Look.body)
	_along.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(_along)
	var sky := HBoxContainer.new()
	sky.add_theme_constant_override("separation", 6)
	_detail.add_child(sky)
	_choices = {}
	var can := Battle.choices(d)
	for c: String in ([""] if can.size() > 1 else []) + can:
		var b := Look.button("Surprise me" if c == "" else Conditions.named(c).name, 22)
		b.custom_minimum_size.y = Look.TOUCH
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(_choose.bind(c))
		_choices[c] = b
		sky.add_child(b)
	var own := _kind == MODES[2]
	var go := Look.button("Choose your units" if own else "Play", 28)
	go.custom_minimum_size.y = 76
	Look.paint(go, true)
	go.pressed.connect(func() -> void:
		if own:
			choose_force(id, _seed(id))
		else:
			play(id))
	_detail.add_child(go)
	_choose(_weather)


func _choose(id: String) -> void:
	_weather = id
	var can := Battle.choices(Battle.load_data(_battle))
	for key: String in _choices:
		Look.paint(_choices[key], key == id or _choices.size() == 1)
	_picture.texture = MapPicture.of(_battle, id if id in can else can[0])
	var said: PackedStringArray = []
	for side in 2:
		var names := Array(Specialist.choices(Battle.load_data(_battle), side, Conditions.named(id if id in can else can[0]))).map(func(who: int) -> String: return Specialist.all[who].name)
		if not names.is_empty():
			said.append(("One of them can come along: %s." if side == 0 and names.size() > 1 else "%s comes along." if side == 0 else "The enemy has %s along.") % " or ".join(names))
		var stay := names.filter(func(n: String) -> bool: return not n in Array(Specialist.choices(Battle.load_data(_battle), side, Conditions.named("winter"))).map(func(who: int) -> String: return Specialist.all[who].name))
		if id == "" and not stay.is_empty():
			said.append("%s stays at home when the river is frozen." % stay[0])
	_along.text = " ".join(said)
	_along.visible = not said.is_empty()


# --- Starting ---


## Starts a battle, but asks first when that would give up a saved one in which something was done.
func play(id: String, start: Callable = func() -> void: open(id, _seed(id))) -> void:
	var saved := BattleScreen.saved_game()
	if saved.is_empty() or (saved.turns.is_empty() and saved.draft.is_empty() and not saved.has("force") and not saved.has("half")):
		start.call()
		return
	_ask_first("You have a saved battle", [[_continue_text(saved), _continue], ["Give it up and play %s" % Battle.load_data(id).name, start]])


## Asks before something saved is given up. items: [text, what it does].
func _ask_first(head: String, items: Array) -> void:
	_ask = ColorRect.new()
	(_ask as ColorRect).color = Color(0, 0, 0, 0.55)
	add_child(_ask)
	_ask.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	_ask.add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", Look.box(Look.PAPER, Look.LINE, 28))
	middle.add_child(sheet)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 620
	box.add_theme_constant_override("separation", 12)
	sheet.add_child(box)
	box.add_child(Look.label(head, 36, Look.title))
	box.add_child(Look.label("Starting a new one gives it up.", 24))
	for item: Array in items + [["Cancel", func() -> void: pass]]:
		var b := Look.button(item[0], 24)
		b.custom_minimum_size.y = 70
		var does: Callable = item[1]
		b.pressed.connect(func() -> void:
			_ask.queue_free()
			does.call())
		box.add_child(b)


func _continue_text(saved: Dictionary) -> String:
	return "Continue %s, turn %d" % [Battle.load_data(saved.map).name, saved.turns.size() + 1]


func _continue() -> void:
	var saved := BattleScreen.saved_game()
	open(saved.map, int(saved.seed), saved)


## A seed for this map with the chosen conditions. A map without them uses its own.
func _seed(id: String) -> int:
	var can := Battle.choices(Battle.load_data(id))
	var at := can.find(_weather)
	return (at if at >= 0 else randi() % can.size()) * 100 + randi() % 100
