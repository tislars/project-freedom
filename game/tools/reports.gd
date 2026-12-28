extends SceneTree
## Prints the report of the enemy for each written way in tests/routes/, to read them critically. An argument is the beginning of the names to do: "-- halden", and "facts" shows what each is made of.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var begins := args[0] if not args.is_empty() and args[0] != "facts" else ""
	var place := 0
	for file in DirAccess.get_files_at("res://tests/routes"):
		if not file.begins_with(begins) or file.begins_with("village") or file.begins_with("bridge_guard"):
			continue
		var m := Route.play("res://tests/routes/" + file).m
		if m.over == "":
			m.give_up()
		var one := entry(m)
		print("%s, %s\n  %s" % [file.get_basename(), m.over, " ".join(ReportWords.of(one, 7, place))])
		if "facts" in args:
			print("  ", one.theirs)
		place += 1
	quit()


## What the campaign would keep of it, as far as a report needs it. The last who went down is missing.
static func entry(m: Mission) -> Dictionary:
	var fates := m.fates().map(func(d: Dictionary) -> Dictionary: return {"name": m.soldiers[d.id].name, "fate": "missing" if not m.left.is_empty() and d.id == m.left[0] else d.fate})
	return {"id": m.id, "won": m.over == "won", "soldiers": fates, "found": {}, "theirs": m.hearsay.facts(m)}
