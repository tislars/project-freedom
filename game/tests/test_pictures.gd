extends TestSuite
## Reading and packing the drawn pictures, and what is remembered about a device that can't (ADR-064).

const FILE := "user://test_packing"


func guard(about: String = "1") -> PackGuard:
	return PackGuard.new(FILE, about)


func clean() -> void:
	DirAccess.remove_absolute(FILE)


func test_a_device_that_packs() -> void:
	clean()
	var first := guard()
	same([first.state, first.may_pack()], ["", true], "nothing is known yet")
	first.begin()
	same(FileAccess.get_file_as_string(FILE), "trying\n1\n", "written before the first picture")
	first.works()
	var next := guard()
	next.begin()
	same([next.state, next.may_pack(), FileAccess.get_file_as_string(FILE)], ["works", true, "works\n1\n"], "it stays that way")
	clean()


func test_a_device_that_crashed() -> void:
	clean()
	guard().begin()  # And it never came back.
	for i in 3:
		var next := guard()
		same([next.state, next.may_pack()], ["crashed", false], "start %d after it" % (i + 1))
	var newer := guard("2")
	same([newer.state, newer.may_pack()], ["", true], "a new version tries again")
	newer.begin()
	same(guard("2").state, "crashed", "and can crash again")
	clean()


func test_a_device_that_packs_wrong() -> void:
	clean()
	var first := guard()
	first.begin()
	first.went_wrong()
	same([guard().state, guard().may_pack()], ["wrong", false], "it isn't tried again")
	same(guard("2").may_pack(), true, "except by a new version")
	clean()


func test_a_damaged_file_counts_as_not_tried() -> void:
	for text: String in ["", "trying", "\n\n\n"]:
		var file := FileAccess.open(FILE, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		same([guard().state, guard().may_pack()], ["", true], "with %s in it" % [text.to_utf8_buffer()])
	clean()


func test_it_has_a_file_of_its_own() -> void:
	yes(PackGuard.FILE != "user://settings.cfg" and PackGuard.FILE != CampaignSave.PATH, "not the settings or the campaign")


## The guard needs the version, and Android shows the one of the preset.
func test_the_version_is_the_same_everywhere() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	same(ProjectSettings.get_setting("application/config/version"), presets.get_value("preset.0.options", "version/name"), "project.godot and export_presets.cfg")


func test_pictures_come_and_go() -> void:
	var mill := LevelView.pictures("millbrook")
	var two: Array[String] = [mill[0], mill[1]]
	Pictures.begin([] as Array[String])
	same(Pictures.missing(two + two), two, "each is missing once")
	Pictures.begin(two)
	while Pictures.go_on():
		OS.delay_msec(1)
	same(Pictures.missing(two), [] as Array[String], "a little at a time")
	Pictures.need([mill[1], mill[2]] as Array[String])
	same(Pictures.missing([mill[0], mill[1], mill[2]] as Array[String]), [mill[0]] as Array[String], "the others go")
	Pictures.begin([] as Array[String])
