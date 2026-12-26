extends SceneTree
## Checks a build from the inside: whether every mission starts and all its pictures are in the pack. The game reads those as plain files, so a wrong filter in export_presets.cfg only shows here.
## Run it with game/tools/build.sh, which plays it on the pack instead of on the files of the project.


func _init() -> void:
	var failed := 0
	var ids := Array(Campaign.story.missions).map(func(one: Dictionary) -> String: return one.id)
	for id: String in ids + ["village_fight", "bridge_guard"]:
		var m := Mission.start(id, 1)
		var paths := LevelView.pictures(m.level_id) + MissionScreen.sheets(m)
		var missing := paths.filter(func(path: String) -> bool: return not FileAccess.file_exists(path) or Pictures.one(path) == null)
		failed += 1 if missing.size() > 0 or m.soldiers.is_empty() else 0
		print("%s %s: %d pictures, missing %s" % ["FAIL" if missing.size() > 0 else "ok", id, paths.size(), missing])
	quit(1 if failed > 0 else 0)
