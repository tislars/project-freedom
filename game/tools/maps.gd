extends SceneTree
## Paints every map in every condition it can have, for the menu: view/maps/*.webp.

const WIDTH := 1304
const QUALITY := 0.9
const IMPORT := "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.75\n"


func _initialize() -> void:
	Weather.calm = false
	await process_frame
	var made := {}
	for id: String in Battle.all():
		for sky: String in Battle.choices(Battle.load_data(id)):
			var file := MapPicture.path(id, sky)
			(await _paint(id, sky)).save_webp(file, true, QUALITY)
			if not FileAccess.file_exists(file + ".import"):
				FileAccess.open(file + ".import", FileAccess.WRITE).store_string(IMPORT)
			made["%s-%s" % [id, sky]] = MapPicture.source(id, sky)
			print(file)
	FileAccess.open(MapPicture.MADE, FileAccess.WRITE).store_string(JSON.stringify(made, "  ") + "\n")
	quit()


func _paint(id: String, sky: String) -> Image:
	var d := Battle.load_data(id)
	var ground := Ground.new()
	ground.map = BattleMap.new(d.rows)
	ground.landmark = d.landmark
	ground.look = Conditions.named(sky).look
	var wide := ground.map.width * Ground.W
	var zoom := WIDTH / wide
	var view := SubViewport.new()
	view.disable_3d = true
	view.size = Vector2i(WIDTH, roundi(ground.map.height * Ground.W * 0.866 * zoom))
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	ground.scale = Vector2.ONE * zoom
	view.add_child(ground)
	ground.build(Rect2(Ground.W / 4, 0, wide, view.size.y / zoom), 1.0)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	view.queue_free()
	return image
