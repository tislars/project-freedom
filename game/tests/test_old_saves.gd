extends TestSuite
## What the game up to v0.8 left behind goes once, and nothing else does.

const FOLDER := "user://test_old_saves/"
const FRONT := '{"version":3.0,"front":{"turn":2},"mine":{},"orders":{},"led":-1,"told":true}'


func put(files: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + file)
	for file: String in files:
		var f := FileAccess.open(FOLDER + file, FileAccess.WRITE)
		f.store_string(files[file])
		f.close()


func left() -> Array:
	return Array(DirAccess.get_files_at(FOLDER))


func test_old_saves_go_once() -> void:
	put({"battle.json": "{}", "battle.json.new": "{", "campaign-battle.json": "{}", "codebook.json": "{}", "codebook.json.broken-17": "x", "files.json": "{}", "forces.json": "{}",
			"campaign.json": FRONT, "campaign.json.new": FRONT, "settings.cfg": "[view]\n\nvolume=0.25\ncalm=true\n"})
	yes(OldSaves.remove(FOLDER), "there was something")
	same(left(), ["settings.cfg"], "only the settings are left")
	same(FileAccess.get_file_as_string(FOLDER + "settings.cfg"), "[view]\n\nvolume=0.25\ncalm=true\n", "as they were")
	yes(not OldSaves.remove(FOLDER), "the second time there is nothing")
	put({})


func test_a_campaign_stays() -> void:
	var c := Campaign.fresh(5)
	c.begin(c.briefing().proposed)
	put({"battle.json": "{}"})
	for i in 2:  # The second time there is one before it too.
		CampaignSave.write(c, FOLDER + "campaign.json")
	var before := left().filter(func(file: String) -> bool: return file != "battle.json").map(func(file: String) -> String: return file + FileAccess.get_md5(FOLDER + file))
	same(before.size(), 2, "the campaign and the one before")
	yes(OldSaves.remove(FOLDER), "the battle goes")
	same(left().map(func(file: String) -> String: return file + FileAccess.get_md5(FOLDER + file)), before, "the campaign is untouched")
	same(JSON.stringify(CampaignSave.read(FOLDER + "campaign.json").to_dict()), JSON.stringify(c.to_dict()), "and can go on")
	put({})


func test_what_is_not_surely_old_stays() -> void:
	var body := '{"game": "campaign", "version": 99, "number": 3, "sum": ""}\n{"front": 1}'
	put({"campaign.json": body, "campaign.json.old": "half a fi", "campaign.json.new": "{}", "my-battle.json": "{}", "battle.json.txt": "{}"})
	yes(not OldSaves.remove(FOLDER), "nothing goes")
	same(left().size(), 5, "all are still there")
	put({})
