extends Control
## The way between the pages: home, the route map and the missions of the campaign, and the trials.

var _screen: Control
var _campaign: Campaign


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE  # So a tap beside the panels reaches the level of a mission.
	RenderingServer.set_default_clear_color(Color("4d4f36"))
	get_tree().quit_on_go_back = false
	if SpeedTest.wanted():
		speed_test(home)
	else:
		home()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## The Android back button: one step back, and out of the game only from the first page.
func back() -> void:
	if _screen.has_method("back"):
		_screen.call("back")
	else:
		_screen.emit_signal("closed")


func _swap(to: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = to
	add_child(to)


## Does the tablet draw fast enough (#158)? From the trials, or at once in a build made for it.
func speed_test(after: Callable = trials) -> void:
	var test := SpeedTest.new()
	_swap(test)
	test.closed.connect(after)


func home() -> void:
	var had_old := OldSaves.remove()
	_campaign = CampaignSave.read()
	var it := Home.new()
	it.had_old = had_old
	it.campaign = _campaign
	_swap(it)
	it.go_on.connect(go_on)
	it.begin.connect(begin)
	it.trials.connect(trials)
	it.quit.connect(get_tree().quit)


func trials() -> void:
	var it := TrialsPage.new()
	_swap(it)
	it.trial.connect(trial)
	it.speed_test.connect(speed_test)
	it.closed.connect(home)


## A mission on its own, which isn't saved. `choice` is where yours start, see Setup.
func trial(id: String, with_seed: int = randi() % 100000 + 1, choice: Dictionary = {}) -> void:
	var it := MissionScreen.new()
	it.start(id, with_seed, choice)
	_swap(it)
	it.closed.connect(trials)
	it.again.connect(func() -> void: trial(id, randi() % 100000 + 1, {"start": it.mission.setup.get("start", "")}))


# --- The campaign ---


## A new one, straight into its first mission. What was saved is gone.
func begin() -> void:
	CampaignSave.erase()
	_campaign = Campaign.fresh(randi())
	_campaign.begin(_campaign.briefing().proposed)
	CampaignSave.write(_campaign)
	mission()


## Where it was left: in a mission, at its result, or on the road.
func go_on() -> void:
	if _campaign.mission and _campaign.mission.over == "":
		mission()
	else:
		road()


func road() -> void:
	var it := CampaignScreen.new()
	it.campaign = _campaign
	_swap(it)
	it.started.connect(mission)
	it.closed.connect(home)


func mission() -> void:
	var it := MissionScreen.new()
	it.campaign = _campaign
	it.open(_campaign.mission)
	_swap(it)
	it.closed.connect(home)
	it.ended.connect(func() -> void: it.open_sheet(ResultPage.close(_campaign, road)))
