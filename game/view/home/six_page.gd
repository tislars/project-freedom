class_name SixPage
extends Control
## Before a new campaign, once one has ended: which six of the twelve go. The present six are chosen already. Asks Campaign who there is and whether these can go.

signal chosen(names: Array)
signal closed

const EACH := 6  ## Cards in a row.
const LOW := 132.0  ## A card without a gift, and the upper part of one with.
const HIGH := 330.0

var cards: Dictionary = {}  ## Name -> BarCard
var names: Array = []  ## Who goes.
var buttons: Dictionary = {}  ## Text -> Button

var _why := Paper.label("", 30, Paper.bold)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Paper.set_time("day")
	var table := ColorRect.new()
	table.color = Paper.of("wash")
	add_child(table)
	table.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	box.add_child(Paper.label("Who goes this time?", 60, Paper.title))
	var all := Campaign.candidates()
	names = all.filter(func(d: Dictionary) -> bool: return d.usual).map(func(d: Dictionary) -> String: return d.name)
	for usual: bool in [true, false]:
		box.add_child(Paper.label("The six you know" if usual else "Six others, each with a gift and a price", 28, Paper.bold))
		var row := GridContainer.new()
		row.columns = EACH
		row.add_theme_constant_override("h_separation", 10)
		box.add_child(row)
		for d in all:
			if d.usual == usual:
				row.add_child(_card(d))
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(space)
	var below := HBoxContainer.new()
	below.add_theme_constant_override("separation", 24)
	box.add_child(below)
	below.add_child(_button("Back", closed.emit, false))
	_why.size_flags_horizontal = SIZE_EXPAND_FILL
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_why.size_flags_vertical = SIZE_SHRINK_CENTER
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	below.add_child(_why)
	below.add_child(_button("Start", func() -> void: chosen.emit(names), true))
	_refresh()


func _card(d: Dictionary) -> BarCard:
	var it := BarCard.new()
	it.size_flags_horizontal = SIZE_EXPAND_FILL
	it.custom_minimum_size.y = LOW if d.text == "" else HIGH
	it.face = SoldierView.new("ours", d.type)
	it.tree_exiting.connect(it.face.queue_free)
	var full: int = SquadType.all[d.type].strength
	it.fill({"heading": d.name, "full": full, "strength": full, "below": CampaignScreen.KINDS[d.type], "note": d.text, "top": LOW})
	it.pressed.connect(_on_card.bind(d.name))
	cards[d.name] = it
	return it


func _button(text: String, does: Callable, main_one: bool) -> Button:
	var b := PaperBox.paint(Button.new(), 34, main_one)
	b.text = text
	b.custom_minimum_size = Vector2(300, 84)
	b.pressed.connect(does)
	buttons[text] = b
	return b


func _on_card(name_: String) -> void:
	if name_ in names:
		names.erase(name_)
	else:
		names.append(name_)
	_refresh()


func _refresh() -> void:
	for name_: String in cards:
		var goes := name_ in names
		cards[name_].fill({"chosen": goes, "pale": not goes, "more": "goes" if goes else "stays"})
	var why := Campaign.problem_of_six(names)
	_why.text = why + "." if why != "" else "These six go."
	PaperBox.paint(buttons["Start"], 34, why == "")
	buttons["Start"].disabled = why != ""
	buttons["Start"].modulate.a = 1.0 if why == "" else 0.45


func back() -> void:
	closed.emit()
