extends TestSuite
## The pictures of levels and soldiers, and the camera they share with the rules.

const CAMERA := [
	[0, 0, 0, 0.000, 0.000],
	[6480, 0, 0, 53.081, 28.472],
	[0, 4191, 0, -24.039, 26.299],
	[6480, 4191, 0, 29.042, 54.771],
	[2600, 1123, 320, 14.857, 16.414],
	[4880, 2165, 1200, 27.557, 27.314],
]
const TOOL := "run make levels"


func near(got: Vector2, want: Vector2, what: String, room: float = 0.6) -> void:
	yes(got.distance_to(want) <= room, "%s: got %s, want %s" % [what, got, want])


## Measured in Blender with tools/draw/camera.py, in metres: python tools/draw/check_camera.py
func test_the_camera_is_the_one_that_drew_the_level() -> void:
	for spot: Array in CAMERA:
		near(LevelProjection.to_picture(Vector2(spot[0], spot[1]), spot[2]) / LevelProjection.METRE, Vector2(spot[3], spot[4]), str(spot), 0.01)


func test_to_the_picture_and_back() -> void:
	for ground: Vector2 in [Vector2.ZERO, Vector2(6480, 0), Vector2(6480, 4191), Vector2(-200, 731)]:
		near(LevelProjection.to_ground(LevelProjection.to_picture(ground)), ground, "back on the ground")
	for row in 30:
		for column in 40:
			var hex := Vector2i(column, row)
			for off: Vector2 in [Vector2.ZERO, Vector2(70, 0), Vector2(-40, 60), Vector2(0, -80)]:
				same(LevelProjection.hex_at(LevelProjection.hex_centre(hex) + off), hex, "the hex under a point")


func test_directions_are_those_of_the_rules() -> void:
	for d in 6:
		same(LevelProjection.direction(Vector2.ZERO, Vector2(Level.DIRECTIONS[d])), d, "direction")
	var level := Level.named("village")
	for hex in level.count:
		same(LevelProjection.hex_centre(Vector2i(level.column(hex), level.row(hex))), Vector2(level.centre(hex)), "a hex centre")


func test_every_drawn_level_is_up_to_date() -> void:
	for id in DirAccess.get_directories_at(LevelView.FOLDER):
		var index := LevelView.read_index(id)
		same(index.hash, FileAccess.get_sha256("res://data/levels/%s.json" % id), "%s was changed after it was drawn: %s" % [id, TOOL])
		same(index.ppm, LevelProjection.METRE, "the scale")
		yes(index.w / index.ppm * index.height.ppm <= 4096 and index.h / index.ppm * index.height.ppm <= 4096, id + ": the heights fit in one texture")
		for file: String in [index.height.file] + index.tiles.map(func(t: Dictionary) -> String: return t.file) + index.houses.map(func(h: Dictionary) -> String: return h.file):
			yes(FileAccess.file_exists(LevelView.FOLDER + id + "/" + file), "%s: %s is there" % [id, file])
		var houses: Array = index.houses.map(func(h: Dictionary) -> String: return h.id)
		var want := Array(Level.named(id).houses)
		houses.sort()
		want.sort()
		same(houses, want, id + ": every house can open")


func test_the_village_is_drawn() -> void:
	yes("village" in DirAccess.get_directories_at(LevelView.FOLDER), TOOL)


func test_every_soldier_has_every_frame() -> void:
	var data := SoldierView.data()
	var fewer := {"old_hand": ["stand", "aim", "shoot", "hit", "pinned", "down", "fallen"], "officer": ["stand", "walk", "aim", "shoot", "hit", "pinned", "down", "fallen"], "handler": ["stand", "walk", "aim", "shoot", "hit", "pinned", "down", "fallen"]}
	for side: String in ["ours", "enemy"]:
		for kind: String in ["rifleman", "gunner", "scout", "engineer"] if side == "ours" else ["rifleman", "gunner", "old_hand", "officer", "handler"]:
			for time: String in ["day"] if kind in ["officer", "handler"] else ["day", "night"]:
				var id := "%s-%s-%s" % [side, kind, time]
				var sheet := Pictures.one(SoldierView.sheet(side, kind, time)).get_size()
				yes(sheet.x <= 4096 and sheet.y <= 4096, id + " fits on a tablet")
				for pose: String in fewer.get(kind, ["stand", "crouch", "walk", "sneak", "aim", "shoot", "throw", "hit", "strike", "work", "pinned", "down", "fallen"]):
					var rounds: Array = data.sheets[id][pose]
					same(rounds.size(), 6, "%s %s has six directions" % [id, pose])
					for frames: Array in rounds:
						same(frames.size(), 8 if pose in ["walk", "sneak"] else 1, "%s %s frames" % [id, pose])
						for f: Array in frames:
							yes(Rect2(Vector2.ZERO, sheet).encloses(Rect2(f[0], f[1], f[2], f[3])), "%s %s is on the sheet" % [id, pose])
							yes(Rect2(Vector2.ZERO, sheet).encloses(Rect2(f[6], f[7], f[8], f[9])), "the shadow of %s %s is on the sheet" % [id, pose])
							yes(Rect2(0, 0, f[2], f[3]).grow(24).has_point(Vector2(f[4], f[5])), "%s %s has his feet in the frame" % [id, pose])


func test_every_type_in_the_rules_has_a_sheet() -> void:
	for type: String in SquadType.all:
		var side := "enemy" if type.begins_with("enemy_") else "ours"
		for time: String in ["day"] if SquadType.all[type].is_tank or SquadType.all[type].is_officer or SquadType.all[type].nose > 0 else ["day", "night"]:
			yes(FileAccess.file_exists(SoldierView.sheet(side, type.trim_prefix("enemy_"), time)), "%s by %s is drawn" % [type, time])


## Geese too.
func test_the_geese_are_drawn() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GeeseView.FOLDER + "geese.json"))
	var sheet := Pictures.one(GeeseView.SHEET).get_size()
	for look: String in ["calm", "up_1", "up_2", "asleep"]:
		var f: Array = data.frames[look]
		yes(f.size() == 12 and Rect2(Vector2.ZERO, sheet).encloses(Rect2(f[0], f[1], f[2], f[3])) and Rect2(Vector2.ZERO, sheet).encloses(Rect2(f[6], f[7], f[8], f[9])), look + " is on the sheet")


## A tank, an officer, a dog and geese have pictures by day alone.
func test_no_tank_officer_dog_or_geese_by_night() -> void:
	for file in DirAccess.get_files_at("res://data/missions"):
		var id := file.get_basename()
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/" + file))
		var text := JSON.stringify(data)
		yes("enemy_tank" not in text and "enemy_officer" not in text and "enemy_handler" not in text and not data.has("geese") or not Level.named(data.level).is_night, id)


## A block of ASTC is 4 x 4 pixels.
func test_pictures_fit_in_blocks() -> void:
	for id in DirAccess.get_directories_at(LevelView.FOLDER):
		var index := LevelView.read_index(id)
		for one: Dictionary in index.tiles + index.houses:
			yes(int(one.w) % 4 == 0 and int(one.h) % 4 == 0, "%s: %s is a multiple of 4" % [id, one.file])


func test_he_walks_to_the_end_of_his_path() -> void:
	var soldier := SoldierView.new("ours", "scout")
	var seen: Array[int] = []
	soldier.stepped.connect(func(i: int) -> void: seen.append(i))
	soldier.place(Vector2(80, 80), 0)
	soldier.walk(PackedVector2Array([Vector2(80, 80), Vector2(240, 80), Vector2(320, 219)]), true)
	same(soldier.pose, "sneak", "his pose on the way")
	for i in 100:
		soldier._process(0.05)
	same([soldier.ground, soldier.facing, soldier.pose, seen], [Vector2(320, 219), 1, "crouch", [0, 1, 2]], "where he ends")
	soldier.free()
