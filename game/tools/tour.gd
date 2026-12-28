extends SceneTree
## Plays one part of the real game with real touches, and saves pictures to out/. The parts are in mission_tour.gd, campaign_tour.gd, feel_tour.gd, watch_tour.gd, day_tour.gd and home_tour.gd.

var start: Control  ## The game.


func _initialize() -> void:
	var part: String = OS.get_cmdline_user_args()[0]
	if part == "home":
		HomeTour.leave_old_saves()  # Before the game starts.
	start = load("res://main.tscn").instantiate()
	root.add_child(start)
	_tour(part)


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)


func _tour(part: String) -> void:
	await create_timer(0.5).timeout
	await process_frame
	match part:
		"home":
			await HomeTour.new(self, start).play()
		"feel":
			await FeelTour.new(self, start).play()
		"watch":
			await WatchTour.new(self, start).play()
		"campaign":
			await CampaignTour.new(self, start).play()
		"ending":
			await CampaignTour.new(self, start).play_ending()
		"day":
			await DayTour.new(self, start).play()
		"comfort":
			await CampaignTour.new(self, start).play_comfort()
		"hold":
			await CampaignTour.new(self, start).play_hold()
		"finds":
			await CampaignTour.new(self, start).play_finds()
		"mission":
			await MissionTour.new(self, start).play()
		"stealth":
			await MissionTour.new(self, start).play_stealth()
		"close":
			await MissionTour.new(self, start).play_close()
		"bridge":
			await MissionTour.new(self, start).play_bridge()
		"jobs":
			await MissionTour.new(self, start).play_jobs()
		"road":
			await MissionTour.new(self, start).play_road()
		"tank":
			await MissionTour.new(self, start).play_tank()
		"coat":
			await MissionTour.new(self, start).play_coat()
		"dog":
			await MissionTour.new(self, start).play_dog()
		"village":
			await MissionTour.new(self, start).play_village()
		"patrols":
			await MissionTour.new(self, start).play_patrols()
		"skills":
			await MissionTour.new(self, start).play_skills()
		_:
			check(false, "there is a part " + part)
	quit()
