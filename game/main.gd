extends Control
## The way between the pages: home, the route map and the missions of the campaign, and the trials.

var _screen: Control
var _campaign: Campaign
var _awake: float = 0.0  ## Seconds that the screen is drawn again, also when nothing moves.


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
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN]:
		_awake = 1.0


## A still screen isn't drawn (ADR-086). After the tablet was away it may have lost its picture, so then it is.
func _process(delta: float) -> void:
	if _awake > 0.0:
		_awake -= delta
		queue_redraw()


## The Android back button: one step back, and out of the game only from the first page.
func back() -> void:
	if ReportPage.shut():
		return
	if _screen.has_method("back"):
		_screen.call("back")
	else:
		_screen.emit_signal("closed")


func _swap(to: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = to
	add_child(to)


## Has the pictures of a level ready before `then` is called, with how long it took. If that takes a while there is a page meanwhile, and `leave` is the way back from it.
func _unfold(title: String, level: String, sheets: Array[String], leave: Callable, then: Callable) -> void:
	var paths := LevelView.pictures(level) + sheets
	if not OpeningPage.is_needed(paths):
		then.call(0)
		return
	var page := OpeningPage.new(title, LevelView.read_index(level).time, paths)
	_swap(page)
	page.closed.connect(leave)
	page.opened.connect(func() -> void:
		if _screen == page:  # Not if you left it in the same frame.
			then.call(page.took))


## Does the tablet draw fast enough (#158)? From the trials, or at once in a build made for it.
func speed_test(after: Callable = trials) -> void:
	_unfold("Speed test", SpeedTest.LEVEL, SpeedTest.sheets(), after, func(took: int) -> void:
		var test := SpeedTest.new()
		test.opening = took
		_swap(test)
		test.closed.connect(after))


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
	var m := Mission.start(id, with_seed, choice)
	_unfold(Setup.read(id).name, m.level_id, MissionScreen.sheets(m), trials, func(_took: int) -> void:
		var it := MissionScreen.new()
		it.open(m)
		_swap(it)
		it.closed.connect(trials)
		it.again.connect(func() -> void: trial(id, randi() % 100000 + 1, {"start": it.mission.setup.get("start", "")})))


# --- The campaign ---


## A new one. Once one has ended, you first choose who goes. Until then what was saved stays.
func begin() -> void:
	if not CampaignSave.has_ended():
		begin_with([])
		return
	var it := SixPage.new()
	_swap(it)
	it.chosen.connect(begin_with)
	it.closed.connect(home)


## Straight into its first mission. What was saved is gone. Nobody chosen: the usual six.
func begin_with(names: Array) -> void:
	CampaignSave.erase()
	_campaign = Campaign.fresh(randi(), Campaign.story, names)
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
	var m := _campaign.mission
	_unfold(Setup.read(m.id).name, m.level_id, MissionScreen.sheets(m), home, func(_took: int) -> void:
		var it := MissionScreen.new()
		it.campaign = _campaign
		it.open(m)
		_swap(it)
		it.closed.connect(home)
		it.ended.connect(func() -> void: it.open_sheet(ResultPage.close(_campaign, road))))
