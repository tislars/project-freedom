class_name CampaignScreen
extends Control
## Between two missions: the map of the way home, what comes next, and your soldiers. Here you choose who goes, give a veteran a skill, and call for replacements.
## It asks Campaign and shows what that says. Every change is saved before it is shown.

signal started  ## A mission has begun, in campaign.mission.
signal closed

const EDGE := 16.0
const SIDE := 452.0  ## The panel on the right.
const CARD := Vector2(158, 150)
const KINDS := {"scout": "Scout", "rifleman": "Rifleman", "gunner": "Gunner", "engineer": "Engineer"}  ## Short enough for a card.

var campaign: Campaign
var map := RouteMap.new()
var cards: Dictionary = {}  ## Name -> BarCard
var call_card: BarCard  ## Command can send someone. null when it can't.
var buttons: Dictionary = {}  ## Text -> Button, of what is in the panel now.
var chosen: Array = []  ## Names of who goes.
var from: String = ""  ## The start that is chosen.
var choosing: bool = false

var _which: int = -1  ## The one of the history that is played another way.
var _about: String = ""  ## What the panel is about: "" is what comes next, else the id of a mission, the name of a soldier, or CALL.
var _picked: String = ""  ## A skill or a type that was tapped once.
var _sheet: Control  ## The result, or the diary.
var _panel := PanelContainer.new()
var _box: VBoxContainer
var _bottom := HBoxContainer.new()
var _faces: Array[String] = []  ## The pictures of the cards.
var _roll := PaperBox.paint(Button.new(), 26)  ## On the map, once somebody is lost or missing.
var _diary := PaperBox.paint(Button.new(), 26)  ## Beside it, once something was played. On the last page it is in the panel.

const CALL := "+"
const ROLL := "-"


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Paper.set_time("day")
	var table := ColorRect.new()
	table.color = Paper.of("wash")
	add_child(table)
	table.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel.add_theme_stylebox_override("panel", PaperBox.make(Paper.of("sheet"), Paper.of("ink"), 24, 3.0))
	_bottom.add_theme_constant_override("separation", 6)
	for it: Control in [map, _panel, _bottom]:
		add_child(it)
	_bottom.draw.connect(func() -> void: BarCard.draw_all(_bottom.get_children().filter(func(it: Control) -> bool: return it is BarCard and it.visible), _bottom))
	_bottom.sort_children.connect(_bottom.queue_redraw)
	_roll.pressed.connect(_look_at.bind(ROLL))
	add_child(_roll)
	_diary.text = "Diary"
	_diary.pressed.connect(_open_diary)
	add_child(_diary)
	map.picked.connect(_on_place)
	for type: String in KINDS:
		_faces.append(SoldierView.sheet("ours", type, "day"))
	Pictures.need(_faces)
	Pictures.begin(_faces + _next_pictures())
	resized.connect(_place)
	_place()
	if campaign.mission and campaign.mission.over != "":  # It was closed before the result could be shown.
		_sheet = ResultPage.close(campaign, _close_sheet)
		add_child(_sheet)
		_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	refresh()


## Those of the mission that comes next, so it starts at once.
func _next_pictures() -> Array[String]:
	var files: Array[String] = []
	var level := campaign.next_level()
	if level != "":
		files = LevelView.pictures(level)
		var time: String = LevelView.read_index(level).time
		var rare := ["enemy_tank", "enemy_officer", "enemy_handler"]  # Few missions have these, and a sheet is large.
		var text := FileAccess.get_file_as_string("res://data/missions/%s.json" % level) if FileAccess.file_exists("res://data/missions/%s.json" % level) else ""
		for type: String in SquadType.all:
			if type in rare and "\"%s\"" % type not in text:
				continue
			files.append(SoldierView.sheet("enemy" if type.begins_with("enemy_") else "ours", type.trim_prefix("enemy_"), time))
		files.append(SoldierView.sheet("enemy", "old_hand", time))
	return files.filter(func(path: String) -> bool: return FileAccess.file_exists(path))  # There is no tank by night.


func _process(_delta: float) -> void:
	Pictures.go_on()


func _place() -> void:
	var low := size.y - EDGE - CARD.y * Comfort.size()
	map.position = Vector2(EDGE, EDGE)
	map.size = Vector2(size.x - SIDE - EDGE * 3, low - EDGE * 2)
	_panel.position = Vector2(size.x - SIDE - EDGE, EDGE)
	_panel.size = Vector2(SIDE, low - EDGE * 2)
	_bottom.position = Vector2(EDGE, low)
	_bottom.scale = Vector2.ONE * Comfort.size()
	_bottom.size = Vector2(size.x - EDGE * 2, CARD.y * Comfort.size()) / Comfort.size()
	_roll.size = Vector2(150 * Comfort.size(), Paper.TOUCH)
	_roll.position = map.position + Vector2(14, map.size.y - _roll.size.y - 14)
	_diary.size = _roll.size
	_diary.position = _roll.position + Vector2(_roll.size.x + 12, 0)


func refresh() -> void:
	map.show_road(campaign.road(), _about if campaign.node(_about) else campaign.history[_which].id if _which >= 0 else campaign.at)
	_show_cards()
	if _box:
		_box.hide()
		_box.queue_free()
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	_panel.add_child(_box)
	buttons = {}
	if choosing:
		_show_choice()
	elif _about == CALL:
		_show_call()
	elif _about == ROLL:
		_show_roll()
	elif not campaign.missing.is_empty() and _about == campaign.missing.name:
		_show_missing()
	elif cards.has(_about):
		_show_soldier()
	elif campaign.node(_about) and _about != campaign.at:
		_show_other_place()
	elif campaign.over != "":
		_show_end()
	else:
		_show_next()


# --- The soldiers, below ---


func _show_cards() -> void:
	for old in _bottom.get_children():
		old.hide()
		old.queue_free()
	cards = {}
	var all := campaign.roster(_which)
	var wide := minf(CARD.x, (_bottom.size.x - 260) / maxi(all.size() + (0 if campaign.missing.is_empty() or _which >= 0 else 1), 1) - 6)
	for s in all:
		var goes: bool = s.name in chosen
		var it := _card(s.type, wide)
		it.fill({"heading": s.name, "full": s.full, "strength": s.strength, "below": "{bond} " + s.bond.with if choosing and all.any(func(one: Dictionary) -> bool: return one.name == s.bond.get("with", "")) else KINDS[s.type], "bond": not s.bond.is_empty(), "chosen": goes if choosing else _about == s.name, "pale": choosing and not goes, "scars": campaign.scars(s.name).size(),
				"more": ("goes" if goes else "stays") if choosing else "New skill" if not s.learns.is_empty() else "%d of %d" % [s.strength, s.full] if s.wounded else _skill(s).get("name", "" if campaign.scars(s.name).is_empty() else "scarred")})
		it.pressed.connect(_on_card.bind(s.name))
		cards[s.name] = it
	if not campaign.missing.is_empty() and _which < 0:
		var gone := _card(campaign.missing.type, wide)
		gone.fill({"heading": campaign.missing.name, "full": SquadType.all[campaign.missing.type].strength, "strength": 0, "below": "missing", "bond": not campaign.missing.get("bond", {}).is_empty(), "pale": true, "warn": true, "chosen": _about == campaign.missing.name})
		if not choosing:
			gone.pressed.connect(_on_card.bind(campaign.missing.name))
			cards[campaign.missing.name] = gone
	_roll.visible = not campaign.lost.is_empty() and not choosing
	_roll.text = "Lost: %d" % campaign.lost.size()
	_diary.visible = not campaign.history.is_empty() and not choosing and campaign.over == ""
	call_card = null
	if not campaign.can_call().is_empty() and not choosing:
		call_card = _button(120, "Call", "%d left" % campaign.replacements, _on_card.bind(CALL))
		call_card.chosen = _about == CALL
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	space.mouse_filter = MOUSE_FILTER_IGNORE
	_bottom.add_child(space)
	_button(120, "Home", "it is saved", closed.emit)


func _card(type: String, wide: float) -> BarCard:
	var it := BarCard.new()
	it.custom_minimum_size = Vector2(wide, CARD.y)
	it.face = SoldierView.new("ours", type)
	it.tree_exiting.connect(it.face.queue_free)
	it.by = _bottom  # All cards are drawn together, which saves draw calls.
	_bottom.add_child(it)
	return it


func _button(wide: float, heading: String, below: String, does: Callable) -> BarCard:
	var it := BarCard.new()
	it.custom_minimum_size = Vector2(wide, CARD.y)
	it.fill({"heading": heading, "below": below})
	it.pressed.connect(does)
	it.by = _bottom  # All cards are drawn together, which saves draw calls.
	_bottom.add_child(it)
	return it


static func _skill(s: Dictionary) -> Dictionary:
	for one in Skills.of_type(s.type):
		if one.id == s.skill:
			return one
	return {}


# --- The panel ---


func _title(text: String, above: String) -> void:
	_box.add_child(Paper.label(above, 26, Paper.bold, "faint"))
	_text(text, 42, Paper.title)


func _text(text: String, high: int = 27, font: Font = Paper.plain) -> void:
	var it := Paper.label(text, high, font)
	it.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(it)


## Buttons come at the bottom of the panel, so that they stay where they are.
func _push_down() -> void:
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	_box.add_child(space)


func _add(text: String, does: Callable, main_one: bool = false, high: float = 76.0) -> Button:
	var b := PaperBox.paint(Button.new(), 30, main_one)
	b.text = text
	b.custom_minimum_size.y = high
	b.pressed.connect(does)
	_box.add_child(b)
	buttons[text] = b
	return b


func _show_next() -> void:
	var page := campaign.briefing()
	var fork := campaign.choices()
	var chest := _chest()
	var find: String = page.find if fork.is_empty() else ""  # The fork says in a few words what lies there.
	var extra := [page.echo, page.held, page.rest, fork, chest, find].filter(func(what: Variant) -> bool: return not what.is_empty()).size()
	var is_large := Comfort.is_on("larger_text")
	var more := extra if page.day.is_empty() else extra + 1
	var is_full := is_large and more >= 3 or fork.is_empty() and more >= 4
	var is_fullest := is_full and (not fork.is_empty() or more >= 4)
	if is_full or (is_large and not fork.is_empty()):  # Every line counts. The job is on the page to choose too.
		_box.add_theme_constant_override("separation", 8)
	if not fork.is_empty():
		_show_fork(fork, 21 if is_full else 23)
	else:
		_title(page.name, "Next, at %s" % page.place if page.day.is_empty() else "Next, at %s. %s" % [page.place, page.day.name])
		if not is_full:
			_text(page.job, 30, Paper.bold)
	var has_room: bool = more < (2 if is_large else 3) if fork.is_empty() else more < 3 if is_large else page.rest.is_empty()
	if has_room:  # Not all of it fits then, and the mission tells it again.
		_text(page.text)
	if not (is_full and is_large) and (fork.is_empty() or (page.rest.is_empty() and page.held.is_empty())):  # Else its name has to do, above the title or at the fork. The mission says the sentence too.
		_text_day(page.day)
	_text_echo(page.echo, 24 if is_full else 27)
	if fork.is_empty() or extra < 4:  # The fork says it too.
		_text_held(page.held, 24 if is_fullest else 27)
	for text: String in [find, chest]:
		if text != "":
			_text(text, 24 if is_full else 27)
	if page.problem != "":
		_text(page.problem + ".", 27, Paper.bold)
	elif page.fixed:
		_text("%s go." % MissionWords.list(page.proposed))
	_push_down()
	if not page.rest.is_empty():
		_show_rest(page.rest, is_fullest)
	if page.problem == "":
		_add("Start" if page.fixed else "Choose who goes", _choose.bind(-1), true, Paper.TOUCH if is_fullest else 76.0)


## Two ways on, side by side: the job, and what it offers. The dark one is chosen, and the rest of the page is about that one.
func _show_fork(fork: Array[Dictionary], high: int) -> void:
	_text("The road forks. Which way?", 30, Paper.bold)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_box.add_child(row)
	for one in fork:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = SIZE_EXPAND_FILL
		side.custom_minimum_size.x = 1  # Both as wide.
		row.add_child(side)
		var b := PaperBox.paint(Button.new(), 24, one.chosen)
		b.text = one.name
		b.pressed.connect(_go.bind(one.id))
		side.add_child(b)
		buttons[one.name] = b
		for line: Array in [[one.job, Paper.bold], [one.offer if one.day == "" else "%s. %s" % [one.day, one.offer], Paper.plain]] + ([] if one.held.is_empty() else [["They hold %s there." % one.held.name, Paper.bold]]):
			var words := Paper.label(line[0], high, line[1])
			words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			side.add_child(words)


## What kind of day it is there.
func _text_day(day: Dictionary) -> void:
	if not day.is_empty():
		_text(day.words)


## What the last mission changes in this one.
func _text_echo(echo: Array[String], high: int = 27) -> void:
	for text in echo:
		_text(text, high)


## What to do with the medical chest, "" without one, or when nobody needs it.
func _chest() -> String:
	if campaign.treats != "":
		return "The medical chest is for %s." % campaign.treats
	return "We have a medical chest. Tap a wounded soldier to use it." if not campaign.can_treat().is_empty() else ""


## Who of yours is held there, so that you can plan for him.
func _text_held(held: Dictionary, high: int = 27) -> void:
	if not held.is_empty():
		_text("They hold %s %s, with a guard. Now or never." % [held.name, held.where], high, Paper.bold)


## Rest or march, side by side with what each costs.
func _show_rest(rest: Dictionary, is_full: bool = false) -> void:
	if not is_full:
		_text("%s wounded. March, or rest first?" % ("One is" if rest.who.size() == 1 else "%d are" % rest.who.size()), 27, Paper.bold)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_box.add_child(row)
	var hurt := "\n".join(PackedStringArray(rest.who.map(func(s: Dictionary) -> String: return "%s: %d of %d" % [s.name, s.strength, s.full]))) if rest.who.size() < 4 else "They have half their strength"
	var missed := func(signs: int) -> String: return "\n%d more man missed: alarm" % (rest.signs_most - signs) if signs > 0 else "\nThey know nothing"
	for one: Array in [["March", hurt + missed.call(rest.now), false], ["Rest", "All are well" + missed.call(rest.signs) + "\nReinforcements %d turn sooner" % rest.early, true]]:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = SIZE_EXPAND_FILL
		side.custom_minimum_size.x = 1  # Both as wide.
		row.add_child(side)
		var b := PaperBox.paint(Button.new(), 28, one[2] == rest.rests)
		b.text = one[0]
		b.custom_minimum_size.y = Paper.TOUCH
		b.pressed.connect(_rest.bind(one[2]))
		side.add_child(b)
		buttons[one[0]] = b
		var words := Paper.label(one[1], 21 if is_full else 23)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		side.add_child(words)


func _show_choice() -> void:
	var page := campaign.briefing(_which)
	var is_large := Comfort.is_on("larger_text")
	var is_full: bool = [page.echo, page.held, page.find].filter(func(what: Variant) -> bool: return not what.is_empty()).size() > (0 if is_large else 1) or is_large and page.starts.size() > 1  # Two places take four lines there.
	if is_full:  # Every line counts.
		_box.add_theme_constant_override("separation", 8)
	_title(page.name, ("Another way" if _which >= 0 else "Who goes?") if page.day.is_empty() else ("Another way. " if _which >= 0 else "Who goes? ") + page.day.name)
	_text(page.job, 30, Paper.bold)
	_text_echo(page.echo, 24 if is_full else 27)
	_text_held(page.held, 24 if is_full and is_large else 27)
	if page.find != "" and not is_full:  # The page before this one said it, and the map does.
		_text(page.find)
	if page.starts.size() > 1:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		if not is_full:
			_text("Where do they start?", 26)
		_box.add_child(row)
		for one: Dictionary in page.starts:
			var b := PaperBox.paint(Button.new(), 25, one.id == from)
			b.text = one.name
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # Both as wide, and never wider than the panel.
			b.custom_minimum_size.x = 1
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void:
				from = one.id
				refresh())
			row.add_child(b)
			buttons[one.name] = b
			if one.id == from:
				_text(one.text, 24 if is_full and is_large else 27)
	var is_tight := is_full and is_large  # The page before this one said that they have rested, and the cards who goes.
	var how_many := "%d to %d can go." % [page.least, page.most] if page.least < page.most else "%d can go." % page.most
	if not is_tight:
		_text("Tap your soldiers below. " + how_many)
	_push_down()
	if page.rest.get("rests", false) and not is_tight:
		_text("They have rested. The enemy is suspicious.", 24)
	var why := campaign.problem(chosen, _which)
	_text(why + "." if why != "" else "Tap below: " + how_many if is_tight else "%s go." % MissionWords.list(cards.keys().filter(func(one: String) -> bool: return one in chosen)), 27, Paper.bold)
	var go := _add("Start", _begin, why == "")
	go.disabled = why != ""
	go.modulate.a = 1.0 if why == "" else 0.45
	var other := _add("Back", back)
	if is_full:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_box.add_child(row)
		for b: Button in [go, other]:
			b.reparent(row)
			b.size_flags_horizontal = SIZE_EXPAND_FILL


func _show_other_place() -> void:
	var it := campaign.told(_about)
	var i := campaign.history.rfind_custom(func(one: Dictionary) -> bool: return one.id == _about)
	if i < 0:
		var is_ahead: bool = campaign.road().any(func(one: Dictionary) -> bool: return one.id == _about and one.state == "ahead")
		_title(it.name, it.place)
		_text(it.job, 30, Paper.bold)
		_text("Still ahead of you." if is_ahead else "The road went another way.")
		_push_down()
	else:
		var one: Dictionary = campaign.history[i]
		_title(it.name, "Won" if one.won else "Failed")
		_text(it.job, 30, Paper.bold)
		for fate: String in ["wounded", "missing", "lost"]:
			var who: Array = one.soldiers.filter(func(s: Dictionary) -> bool: return s.fate == fate).map(func(s: Dictionary) -> String: return s.name)
			if not who.is_empty():
				_text("%s: %s." % [fate.capitalize(), MissionWords.list(who)])
		if one.soldiers.all(func(s: Dictionary) -> bool: return s.fate == "home"):
			_text("Everyone came home.")
		if one.joined != "":
			_text("%s joined you." % one.joined)
		if not one.get("found", {}).is_empty():
			_text(ResultPage.of_him(one.found))
		_push_down()
		_text("Play it again with who you had then. They walk other routes, and nothing changes on the road.", 24)
		_add("Play another way", _choose.bind(i))
	_add("Back", back)


func _show_soldier() -> void:
	var s: Dictionary = campaign.roster().filter(func(one: Dictionary) -> bool: return one.name == _about)[0]
	_title(s.name, SquadType.all[s.type].name)
	var has_chest: bool = s.treated or s.name in campaign.can_treat()
	var is_full: bool = (s.wounded or has_chest) and not s.learns.is_empty() and Comfort.is_on("larger_text")  # Every line counts.
	if is_full:
		_box.add_theme_constant_override("separation", 8)
	else:
		_text("Came home from %d mission%s." % [s.missions, "" if s.missions == 1 else "s"] if s.missions > 0 else "Has not been on a mission yet.")
	if s.about != "":
		_text(s.about)
	if not s.bond.is_empty() and _picked == "":
		_text("%s %s" % [s.bond.story, s.bond.does] if s.learns.is_empty() else s.bond.short)  # There is no room for more beside the skills.
	for text: String in s.once if s.learns.is_empty() else []:
		_text(text)
	if s.treated:
		_text("The medical chest makes him well before the next mission.", 27, Paper.bold)
	elif s.wounded:
		_text("Wounded: can rest one mission, or come along with %d of %d." % [s.strength, s.full], 27, Paper.bold)
	var scars := campaign.scars(s.name).map(func(id: String) -> String: return campaign.node(id).place)
	if not scars.is_empty():
		_text("Scars from %s." % MissionWords.list(scars))
	var has := _skill(s)
	if not has.is_empty():
		_text(has.name, 30, Paper.bold)
		_text(has.text)
	elif s.learns.is_empty():
		_text("Can choose a skill after %d missions." % campaign.data.veteran)
	else:
		_text("A veteran. Choose one skill, for good.", 27, Paper.bold)
		for one: Dictionary in s.learns:
			_add(one.name, _pick.bind(one.id), one.id == _picked, Paper.TOUCH)
			if s.learns.size() < 3 and not is_full or one.id == _picked:  # There is no room for the words of three.
				_text(one.text, 24)
		if s.learns.size() > 2 and _picked == "":
			_text("Tap one to read what it does.", 24)
	_push_down()
	for one: Dictionary in s.learns:
		if one.id == _picked:
			_add("%s learns this" % s.name, _learn, true)
	var other := _add("Back", back)
	if has_chest:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		_box.add_child(row)
		var chest := _add("Keep the chest" if s.treated else "Use the chest", _treat.bind("" if s.treated else s.name), not s.treated)
		for b: Button in [chest, other]:
			b.reparent(row)
			b.size_flags_horizontal = SIZE_EXPAND_FILL


## Who was left behind alive.
func _show_missing() -> void:
	var held: Dictionary = campaign.briefing().held
	var other := campaign.choices().filter(func(one: Dictionary) -> bool: return not one.chosen and not one.held.is_empty())
	_title(campaign.missing.name, "Missing")
	_text(("Stayed behind at %s, so that the others got home." if campaign.missing.has("stayed") else "Was down at %s when the others left, and still alive.") % campaign.node(campaign.missing.mission).place)
	_text("They hold him %s, in the mission that comes next." % held.where if not held.is_empty() else "They hold him %s, at %s. The road you chose doesn't go there." % [other[0].held.where, other[0].place] if not other.is_empty() else "They have taken him along. We don't know where to yet.")
	_text("To free him, bring somebody next to him. He has half his strength, and must get home like everyone. There is one chance: after that he is lost for good.")
	_push_down()
	_add("Back", back)


func _show_call() -> void:
	_title("Call for someone", "Command")
	_text("They are green: they fight as well as anyone, but have no skill. Command has %d left for the whole road." % campaign.replacements)
	for type in campaign.can_call():
		_add(SquadType.all[type].name, _pick.bind(type), type == _picked, Paper.TOUCH)
	_push_down()
	if _picked != "":
		_add("Send the %s" % (SquadType.all[_picked].name as String).to_lower(), _call, true)
	_add("Back", back)


## The roll of the lost: a name, what he was, and where he stayed.
func _show_roll() -> void:
	_title("The lost", campaign.data.name)
	_text_roll()
	_push_down()
	_add("Back", back)


func _text_roll() -> void:
	for one in campaign.lost:
		_text("%s, %s. %s." % [one.name, (KINDS[one.type] as String).to_lower(), campaign.node(one.mission).place], 28 if campaign.lost.size() < 9 else 22)


func _show_end() -> void:
	_title("Home" if campaign.over == "won" else "The end", campaign.data.name)
	_text(campaign.data.home if campaign.over == "won" else campaign.data.end)
	if not campaign.lost.is_empty():
		_text("Lost on the way", 27, Paper.bold)
		_text_roll()
	_push_down()
	if not campaign.history.is_empty():
		_add("Diary", _open_diary)
	_add("Home", closed.emit, true)


# --- What you tap ---


func _on_place(id: String) -> void:
	if choosing:
		return
	if campaign.choices().any(func(one: Dictionary) -> bool: return one.id == id):
		_go(id)
		return
	_look_at("" if id == campaign.at else id)


func _on_card(name_: String) -> void:
	if not choosing:
		_look_at("" if _about == name_ else name_)
		return
	if name_ in chosen:
		chosen.erase(name_)
	else:
		chosen.append(name_)
	refresh()


## The other way, where the road forks.
func _go(id: String) -> void:
	if id != campaign.at and campaign.choose(id):
		CampaignSave.write(campaign)
		Pictures.begin(_faces + _next_pictures())
	_look_at("")


func _look_at(what: String) -> void:
	_about = what
	_picked = ""
	refresh()


func _pick(what: String) -> void:
	_picked = what
	refresh()


func _choose(which: int) -> void:
	var page := campaign.briefing(which)
	_which = which
	_about = ""
	chosen = page.proposed.duplicate()
	from = page.starts[0].id if not page.starts.is_empty() else ""
	if page.fixed:
		_begin()
		return
	choosing = true
	refresh()


func _rest(yes: bool) -> void:
	if campaign.rest(yes):
		CampaignSave.write(campaign)
	refresh()


func _treat(name_: String) -> void:
	if campaign.treat(name_):
		CampaignSave.write(campaign)
	refresh()


func _begin() -> void:
	if campaign.begin(chosen, from, _which) != "":
		refresh()
		return
	CampaignSave.write(campaign)
	started.emit()


func _learn() -> void:
	if campaign.learn(_about, _picked):
		CampaignSave.write(campaign)
	_pick("")


func _call() -> void:
	var name_ := campaign.call_in(_picked)
	if name_ != "":
		CampaignSave.write(campaign)
	_look_at(name_)


## On the road it opens at the last mission, and at the end it is read from the first.
func _open_diary() -> void:
	var pages := campaign.diary()
	_close_sheet()
	_sheet = DiaryPage.make(pages, 0 if campaign.over != "" else pages.size() - 1, _close_sheet)
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _close_sheet() -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = null


## One step back.
func back() -> void:
	if is_instance_valid(_sheet):
		_close_sheet()
	elif choosing or _about != "":
		choosing = false
		_which = -1
		_look_at("")
	else:
		closed.emit()
