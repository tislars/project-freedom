extends Control
## The way between the pages: home, the route map and the missions of the campaign, and the old battles.

var _screen: Control
var _campaign: Campaign


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE  # So a tap beside the panels reaches the level of a mission.
	RenderingServer.set_default_clear_color(Color("4d4f36"))
	get_tree().quit_on_go_back = false
	if SpeedTest.wanted():
		speed_test()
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
		home()


func _swap(to: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = to
	add_child(to)


## Only in a build made to measure the tablet (#158).
func speed_test() -> void:
	var test := SpeedTest.new()
	_swap(test)
	test.closed.connect(home)


func home() -> void:
	_campaign = CampaignSave.read()
	var it := Home.new()
	it.campaign = _campaign
	_swap(it)
	it.go_on.connect(go_on)
	it.begin.connect(begin)
	it.old.connect(old)
	it.quit.connect(get_tree().quit)


func old() -> void:
	var it := OldGame.new()
	_swap(it)
	it.closed.connect(home)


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
