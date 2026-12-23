extends SceneTree
## Runs every test_* function in tests/test_*.gd. Fails on a failed check or a script error.


func _init() -> void:
	var failed := 0
	var ran := 0
	var only := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or (not only.is_empty() and file not in only):
			continue
		var suite: TestSuite = load("res://tests/" + file).new()
		for m in suite.get_method_list():
			if (m.name as String).begins_with("test_"):
				suite.failures.clear()
				suite.call(m.name)
				ran += 1
				if suite.checks == 0:
					suite.failures.append("no checks ran")
				suite.checks = 0
				if not suite.failures.is_empty():
					failed += 1
					print("FAIL %s %s: %s" % [file, m.name, "; ".join(suite.failures)])
	print("%d tests, %d failed" % [ran, failed])
	quit(1 if failed > 0 or ran == 0 else 0)
