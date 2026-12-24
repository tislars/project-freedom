class_name MapPicture
extends RefCounted
## Pictures of the maps for the menu, made by tools/maps.gd, one per map and condition.

const MADE := "res://data/map_pictures.json"  ## What each picture was made from.


static func path(id: String, sky: String) -> String:
	return "res://view/maps/%s-%s.webp" % [id, sky]


static func of(id: String, sky: String) -> Texture2D:
	return load(path(id, sky))


## Changes when the map or its light does. shortcut: a change in how land is painted goes unnoticed, so run
## `make maps` after that too.
static func source(id: String, sky: String) -> String:
	var d := Battle.load_data(id)
	return JSON.stringify([d.rows, d.landmark, Conditions.named(sky).look]).md5_text()
