extends TestSuite
## The menu shows pictures made beforehand. After a change to a map, `make maps` makes them again.


func test_every_map_has_its_pictures() -> void:
	var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapPicture.MADE))
	for id: String in Battle.all():
		for sky: String in Battle.choices(Battle.load_data(id)):
			yes(ResourceLoader.exists(MapPicture.path(id, sky)), "%s has a picture in %s" % [id, sky])
			same(made.get("%s-%s" % [id, sky]), MapPicture.source(id, sky), "%s in %s: run make maps" % [id, sky])
