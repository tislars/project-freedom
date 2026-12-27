class_name HomeTour
extends RefCounted
## The tour's part `home`: the first start after an update from the old game, the page with trials, and the speed test.

const OLD: Array[String] = ["battle.json", "campaign.json", "campaign-battle.json", "codebook.json", "files.json", "forces.json"]
const SETTINGS := "[view]\n\nvolume=0.25\ncalm=true\n"

var tour: SceneTree  ## tools/tour.gd
var start: Control  ## The game.
var f: Fingers


func _init(tour_: SceneTree, start_: Control) -> void:
	tour = tour_
	start = start_
	f = Fingers.new(tour)
	f.out = "res://../out/tour-22-"


## What v0.8 leaves on a tablet.
static func leave_old_saves() -> void:
	for file in OLD:
		_store(file, '{"version":3.0,"front":{"turn":2}}')
	_store("settings.cfg", SETTINGS)


static func _store(file: String, text: String) -> void:
	var it := FileAccess.open("user://" + file, FileAccess.WRITE)
	it.store_string(text)
	it.close()


func play() -> void:
	await _after_an_update()
	await _the_trials()
	await _beside_a_campaign()


func check(ok: bool, what: String) -> void:
	tour.check(ok, what)


func says(text: String) -> bool:
	return start._screen.find_children("*", "Label", true, false).any(func(one: Label) -> bool: return text in one.text)


func press(text: String) -> void:
	await f.press(start._screen.buttons[text])
	await f.wait(0.3)
	await f.unfolded(start)


func settings_are_kept() -> bool:
	return FileAccess.get_file_as_string("user://settings.cfg") == SETTINGS


func _after_an_update() -> void:
	check(start._screen is Home and says("old battles are gone"), "the home page says that the old battles are gone")
	check(not says("damaged") and not says("another version"), "and nothing else is wrong")
	check(start._screen.buttons.keys() == ["Begin", Home.TRIALS], "you can begin: %s" % [start._screen.buttons.keys()])
	check(OLD.all(func(file: String) -> bool: return not FileAccess.file_exists("user://" + file)), "the old saves are gone")
	check(settings_are_kept(), "the settings are as they were")
	await f.picture("after-update")


func _the_trials() -> void:
	await press(Home.TRIALS)
	check(start._screen is TrialsPage, "the trials have a page")
	await f.picture("trials")
	await f.press(start._screen.buttons["The bridge guard"])
	check(start._screen is OpeningPage, "a page says that the map is unfolded")
	await f.picture("unfolding")
	await f.tap(Vector2(800, 500))
	check(start._screen is OpeningPage, "a tap does nothing there")
	start.back()
	await f.wait(0.3)
	check(start._screen is TrialsPage, "and back goes back")
	await press("The bridge guard")
	check(start._screen is MissionScreen and start._screen.mission.id == "bridge_guard" and start._screen.campaign == null, "a tap opens a trial")
	start.back()
	await f.wait(0.3)
	check(start._screen is TrialsPage, "back leads to the trials")
	await press(TrialsPage.SPEED)
	check(start._screen is SpeedTest, "the speed test starts")
	check(Engine.max_fps == 30 and "held at 30" in start._screen._label.text and DisplayServer.screen_is_kept_on(), "at 30 frames a second, and the screen stays on")
	await f.wait(2.0)
	await f.picture("speed-test")
	await f.press(start._screen.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.text == "Areas")[0])
	await f.wait(0.5)
	check(not start._screen.map.visible and "areas off" in start._screen._label.text, "the areas can be turned off, to see what they cost")
	start.back()
	await f.wait(0.3)
	check(start._screen is TrialsPage and Engine.max_fps == 30 and OS.low_processor_usage_mode and not DisplayServer.screen_is_kept_on(), "back leads to the trials, at 30 frames a second, and still when nothing moves")
	await press("Back")
	check(start._screen is Home and not says("old battles"), "the message comes only once")
	await f.picture("first")


## A battle of the old game next to a campaign of the new one.
func _beside_a_campaign() -> void:
	start.begin()
	await f.wait(0.3)
	var saved := FileAccess.get_file_as_bytes(CampaignSave.PATH)
	_store("battle.json", "{}")
	start.home()
	await f.wait(0.3)
	check(says("old battles are gone") and start._screen.buttons.has("Continue"), "the old battle goes, the campaign can go on")
	check(saved.size() > 0 and FileAccess.get_file_as_bytes(CampaignSave.PATH) == saved, "and its save is untouched")
	check(settings_are_kept(), "as are the settings")
	await f.picture("both")
	start.home()
	await f.wait(0.3)
	check(not says("old battles"), "and that is said only once")
	Pictures.begin([] as Array[String])  # As if the app has just started.
	await f.press(start._screen.buttons["Continue"])
	check(start._screen is OpeningPage and says("The mill"), "Continue unfolds the map as well")
	var page: OpeningPage = start._screen
	start.home()
	page.opened.emit()  # It was ready in the same frame.
	check(start._screen is Home, "who leaves that page stays where he went")
	await f.wait(0.1)
	await f.press(start._screen.buttons["Continue"])
	await f.unfolded(start)
	check(start._screen is MissionScreen, "and then the mission is there")
	CampaignSave.erase()
