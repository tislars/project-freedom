extends TestSuite
## The one file that keeps the campaign (ADR-061).

const Way := preload("res://tests/test_campaign.gd")
const FILE := "user://test_campaign.json"


static func store(path: String, text: String) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


static func text(c: Campaign) -> String:
	return JSON.stringify(c.to_dict()) if c else "nothing"


## A campaign in the middle of its second mission.
static func going() -> Campaign:
	var c := Way.fresh()
	c.begin(Array(c.briefing().proposed))
	Way.end(c, true, {"Harker": "wounded"})
	c.begin(Array(c.briefing().proposed))
	c.mission.end_turn()
	return c


func test_it_goes_on_where_it_was() -> void:
	CampaignSave.erase(FILE)
	same([CampaignSave.read(FILE), CampaignSave.why(FILE)], [null, "none"], "nothing yet")
	var c := going()
	yes(CampaignSave.write(c, FILE), "written")
	var back := CampaignSave.read(FILE, c.data)
	same([text(back), CampaignSave.why(FILE, c.data)], [text(c), ""], "everything is back")
	same(JSON.stringify(back.mission.end_turn()), JSON.stringify(c.mission.end_turn()), "and goes on the same")
	yes(not FileAccess.file_exists(FILE + CampaignSave.NEW), "nothing is left lying about")
	CampaignSave.erase(FILE)
	same(CampaignSave.why(FILE), "none", "gone")


func test_killed_halfway() -> void:
	CampaignSave.erase(FILE)
	var c := going()
	CampaignSave.write(c, FILE)
	var first := text(c)
	c.mission.end_turn()
	CampaignSave.write(c, FILE)
	var second := text(c)
	var whole := FileAccess.get_file_as_string(FILE)
	same(text(CampaignSave.read(FILE, c.data)), second, "the last one")
	# While the next was being written.
	for length: int in [0, 1, 40, whole.length() / 2, whole.length() - 1]:
		store(FILE + CampaignSave.NEW, whole.left(length))
		same(text(CampaignSave.read(FILE, c.data)), second, "half a file beside it, %d" % length)
	# Between the two renames.
	store(FILE + CampaignSave.NEW, whole)
	DirAccess.remove_absolute(FILE)
	same(text(CampaignSave.read(FILE, c.data)), second, "the new one hasn't taken its place yet")
	DirAccess.remove_absolute(FILE + CampaignSave.NEW)
	same(text(CampaignSave.read(FILE, c.data)), first, "the one before is still there")
	var back := CampaignSave.read(FILE, c.data)
	yes(CampaignSave.write(back, FILE), "and it goes on from there")
	same(text(CampaignSave.read(FILE, c.data)), first, "as the newest")
	CampaignSave.erase(FILE)


func test_a_broken_file_never_crashes() -> void:
	CampaignSave.erase(FILE)
	var c := going()
	CampaignSave.write(c, FILE)
	var whole := FileAccess.get_file_as_string(FILE)
	CampaignSave.erase(FILE)
	for bad: String in ["", "\n", "{}", "{}\n{}", "[1,2]\n[3]", "null\nnull", "hello\nworld", whole.left(whole.length() / 2), whole.replace("Corin", "Coran"), whole.replace("\"seed\"", "\"sead\""), "{\"game\":\"campaign\",\"version\":1,\"number\":\"x\"}\n{}"]:
		store(FILE, bad)
		same([CampaignSave.read(FILE, c.data), CampaignSave.why(FILE, c.data)], [null, "broken"], bad.left(20))
	var raw := FileAccess.open(FILE, FileAccess.WRITE)
	raw.store_buffer(PackedByteArray([0, 255, 10, 200, 0, 7]))
	raw.close()
	same(CampaignSave.why(FILE, c.data), "broken", "bytes that are no text")
	yes(CampaignSave.write(c, FILE), "a new one can be written over it")
	same(text(CampaignSave.read(FILE, c.data)), text(c), "and read")
	CampaignSave.erase(FILE)


func test_another_version_is_left_alone() -> void:
	CampaignSave.erase(FILE)
	var c := going()
	CampaignSave.write(c, FILE)
	store(FILE, FileAccess.get_file_as_string(FILE).replace("\"version\":%d,\"number\"" % CampaignSave.VERSION, "\"version\":99,\"number\"").replace("\"number\":1,\"sum\":", "\"number\":1,\"sum\":"))
	var line := FileAccess.get_file_as_string(FILE).get_slice("\n", 0)
	var head: Dictionary = JSON.parse_string(line)
	head.version = 99
	store(FILE, JSON.stringify(head) + "\n{\"something\": \"else\"}")
	same([CampaignSave.read(FILE, c.data), CampaignSave.why(FILE, c.data)], [null, "old"], "it says so")
	CampaignSave.erase(FILE)


func test_a_campaign_that_no_longer_fits() -> void:
	CampaignSave.erase(FILE)
	var c := going()
	c.at = "atlantis"
	CampaignSave.write(c, FILE)
	same([CampaignSave.read(FILE, c.data), CampaignSave.why(FILE, c.data)], [null, "old"], "a mission that is gone")
	CampaignSave.erase(FILE)


func test_a_mission_on_a_changed_level_begins_again() -> void:
	var c := going()
	var d: Dictionary = JSON.parse_string(text(c))
	d.level = "something else"
	var back := Campaign.from_dict(d, c.data)
	same([back.mission, back.at, back.begin(Array(back.briefing().proposed))], [null, "halden", ""], "from its briefing")
	d.level = c.to_dict().level
	d.mission.version = 1
	same(Campaign.from_dict(d, c.data).mission, null, "also when the rules have changed")


func test_it_stays_away_from_what_isnt_its_own() -> void:
	var names := RegEx.create_from_string("user://[a-z_.]+")
	for file in DirAccess.get_files_at("res://sim/campaign"):
		if file.ends_with(".gd"):
			for found in names.search_all(FileAccess.get_file_as_string("res://sim/campaign/" + file)):
				same(found.get_string(), "user://campaign.json", file)
	yes(CampaignSave.PATH != "user://settings.cfg", "one file of its own")
