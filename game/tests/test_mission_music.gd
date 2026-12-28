extends TestSuite
## The music (design, section 10) without its sound: which layers it goes to, and when it is silent. The time is made up here.


func music(state: String = "quiet") -> MissionMusic:
	var it := MissionMusic.new()
	it.follow(state)
	pass_time(it, 10.0)
	return it


func pass_time(it: MissionMusic, seconds: float) -> void:
	for i in roundi(seconds * 30):
		it.step(1 / 30.0)


func test_layers_follow_the_lamp() -> void:
	var it := music()
	same([it.levels, it.loud], [[1.0, 0.0, 0.0], 1.0], "quiet: one layer")
	it.follow("suspicious")
	pass_time(it, 1.0)
	yes(it.levels[1] > 0.2 and it.levels[1] < 0.5, "the next comes slowly: %s" % [it.levels])
	pass_time(it, 3.0)
	same(it.levels, [1.0, 1.0, 0.0], "suspicious: two")
	it.follow("alarm")
	pass_time(it, 1.6)
	same(it.levels, MissionMusic.MIX.alarm, "the alarm comes in faster, and the others step back")
	it.follow("quiet")
	pass_time(it, 4.0)
	same(it.levels, [1.0, 0.0, 0.0], "and back")
	it.free()


func test_no_alarm_is_quiet() -> void:
	var it := music("alarm")
	it.follow("")
	pass_time(it, 4.0)
	same(it.levels, [1.0, 0.0, 0.0], "a mission without an alarm has the quiet layer")
	it.free()


func test_silent_before_a_shot() -> void:
	var it := music("suspicious")
	it.hush(true)
	pass_time(it, 0.3)
	same(it.loud, 0.0, "silent within the breath before a shot")
	pass_time(it, 5.0)
	same(it.loud, 0.0, "as long as it takes")
	it.hush(false)
	pass_time(it, 3.0)
	same(it.loud, 1.0, "and back after it")
	it.free()


## The silence is the reward, so it stays when the wind is back.
func test_silent_after_a_takedown() -> void:
	var it := music()
	it.hush(true)
	it.rest()
	pass_time(it, 0.1)
	it.hush(false)
	pass_time(it, MissionMusic.REST - 0.5)
	same(it.loud, 0.0, "still silent when you are in control again")
	pass_time(it, 2.0)
	yes(it.loud > 0.0 and it.loud < 0.5, "then it returns slowly: %.2f" % it.loud)
	pass_time(it, 5.0)
	same(it.loud, 1.0, "until it is as it was")
	it.free()


## Somebody saw him fall. That is no reward any more.
func test_the_alarm_ends_the_silence() -> void:
	var it := music()
	it.hush(true)
	it.rest()
	pass_time(it, 1.0)
	it.follow("alarm")
	pass_time(it, 1.6)
	same([it.loud, it.levels], [1.0, MissionMusic.MIX.alarm], "the alarm is there at once")
	it.hush(true)
	pass_time(it, 0.3)
	it.follow("alarm")
	pass_time(it, 1.0)
	same(it.loud, 0.0, "but a shot in the alarm has its breath")
	it.free()


func test_the_end() -> void:
	var it := music("alarm")
	it.end()
	it.follow("quiet")
	it.hush(false)
	pass_time(it, 5.0)
	same(it.loud, 0.0, "after the mission it fades out, and stays out")
	same(it.step(1.0), false, "and there is nothing left to do")
	it.free()


func test_rests_when_nothing_changes() -> void:
	var it := music("suspicious")
	same(it.step(1.0), false, "no work in a mission that waits")
	it.follow("suspicious")
	same(it.step(1.0), false, "nor when the lamp says the same")
	it.free()


## They only fit on each other when they are equally long.
func test_the_layers_fit() -> void:
	for layer in MissionMusic.LAYERS:
		same((load("res://view/sounds/music_%s.ogg" % layer) as AudioStreamOggVorbis).get_length(), 60.0, layer)
