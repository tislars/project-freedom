class_name Home
extends Control
## The first page: go on where you were, or begin. The very first time there is only Begin, and the story.

signal go_on
signal begin
signal trials
signal quit

const TRIALS := "Trials"
const LEFT := 520.0

var campaign: Campaign  ## The one that was saved, or null.
var had_old: bool = false  ## Saves of the old game were just removed.
var buttons: Dictionary = {}  ## Text -> Button

var _sheet: MissionPage


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Paper.set_time("day")
	var table := ColorRect.new()
	table.color = Paper.of("wash")
	add_child(table)
	table.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 44)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 44)
	margin.add_child(halves)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LEFT
	left.add_theme_constant_override("separation", 18)
	halves.add_child(left)
	left.add_child(Paper.label("Project Freedom", 72, Paper.title))
	left.add_child(Paper.label(Campaign.story.name, 38, Paper.bold, "ours"))
	var is_going := campaign != null and campaign.over == ""
	_say(left, _where() if campaign else Campaign.story.intro)
	if campaign == null and CampaignSave.why() != "none":
		_say(left, "Your saved campaign is from another version, so it can't go on." if CampaignSave.why() == "old" else "Your saved campaign is damaged, so it can't go on.")
	if had_old:
		_say(left, "The old battles are gone, and what you saved of them too. Your settings are as they were.")
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_child(space)
	if campaign:
		_button(left, "Continue" if is_going else "The road you took", go_on.emit, is_going)
		_button(left, "New campaign", _ask, not is_going)
		_button(left, "Settings", _settings, false)
	else:
		_button(left, "Begin", begin.emit, true)
	var small := PaperBox.paint(Button.new(), 24)
	small.text = TRIALS
	small.size_flags_horizontal = SIZE_SHRINK_BEGIN
	small.pressed.connect(trials.emit)
	left.add_child(small)
	buttons[TRIALS] = small
	var map := RouteMap.new()
	map.size_flags_horizontal = SIZE_EXPAND_FILL
	map.size_flags_vertical = SIZE_SHRINK_CENTER
	map.custom_minimum_size.y = 720
	halves.add_child(map)
	map.show_road((campaign if campaign else Campaign.fresh(1)).road(), "")


func _say(box: VBoxContainer, text: String) -> void:
	var it := Paper.label(text, 28)
	it.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(it)


func _button(box: VBoxContainer, text: String, does: Callable, main_one: bool) -> void:
	var b := PaperBox.paint(Button.new(), 34, main_one)
	b.text = text
	b.custom_minimum_size.y = 92
	b.pressed.connect(does)
	box.add_child(b)
	buttons[text] = b


## Where the saved campaign was left, in a sentence.
func _where() -> String:
	if campaign.over != "":
		return Campaign.story.home if campaign.over == "won" else Campaign.story.end
	if campaign.mission and campaign.mission.over == "":
		return "You are in %s, turn %d." % [campaign.mission.name, campaign.mission.turn]
	return "%d soldiers, on the way to %s." % [campaign.team.size(), campaign.node(campaign.at).place]


func _ask() -> void:
	if campaign.over != "":
		begin.emit()
		return
	_open(MissionPage.make("A new campaign?", [Campaign.story.intro, "The one you are in will be gone for good."], [["Keep mine", _close], ["Begin again", begin.emit]], 760.0))


func _settings() -> void:
	_open(MissionPage.make("Settings", [SettingsPage.volumes(_settings)], [["Done", _close]], 760.0))


func _open(page: MissionPage) -> void:
	_close()
	_sheet = page
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _close() -> void:
	if is_instance_valid(_sheet):
		_sheet.queue_free()
	_sheet = null


func back() -> void:
	if is_instance_valid(_sheet):
		_close()
	else:
		quit.emit()
