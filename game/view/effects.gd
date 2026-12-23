class_name Effects
extends RefCounted
## Pictures of battle: soft puffs and craters, painted once, and what is drawn with them.

const PUFF := 64
const HOLE := 96
const GLOW := 3  ## The puff that is only soft light.

static var puffs: ImageTexture = _paint_puffs()
static var holes: ImageTexture = _paint_holes()


## Three clouds with lit tops and ragged edges, and a round glow.
static func _paint_puffs() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var image := Image.create_empty(PUFF * 4, PUFF, false, Image.FORMAT_RGBA8)
	for y in PUFF:
		for x in PUFF:
			var v := (Vector2(x, y) + Vector2(0.5, 0.5)) / PUFF * 2 - Vector2.ONE
			var r := v.length()
			for i in 3:
				var n := noise.get_noise_2d(x + i * 400, y)
				var a := smoothstep(0.0, 0.62, 0.86 - r + n * 0.75) * smoothstep(1.0, 0.8, r)
				var shade := clampf(0.8 + n * 0.45 - (v.x * 0.5 + v.y) * 0.2, 0.0, 1.0)
				image.set_pixel(x + i * PUFF, y, Color(shade, shade, shade, a))
			image.set_pixel(x + GLOW * PUFF, y, Color(1, 1, 1, pow(maxf(0.0, 1 - r), 1.6)))
	return ImageTexture.create_from_image(image)


## Three craters with thrown-up earth, lit from the left. The colour of the earth is mixed in while drawing.
static func _paint_holes() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	noise.fractal_octaves = 2
	var image := Image.create_empty(HOLE * 3, HOLE, false, Image.FORMAT_RGBA8)
	var sun := Vector2(-0.78, -0.62)
	for i in 3:
		for y in HOLE:
			for x in HOLE:
				var v := (Vector2(x, y) + Vector2(0.5, 0.5)) / HOLE * 2 - Vector2.ONE
				var way := v.normalized()
				var uneven := noise.get_noise_2d(way.x * 14 + i * 300, way.y * 14)
				var grain := noise.get_noise_2d(x * 3.1, y * 3.1 + i * 300)
				var r := v.length() / (0.34 + uneven * 0.12)
				# Rays of earth, longer in some directions.
				var rays := noise.get_noise_2d(way.x * 45 + i * 300, way.y * 45 + 90)
				var reach := clampf(2.1 + rays * 1.6, 1.5, 2.8)
				var a := (1 - smoothstep(1.0, reach, r)) * (0.85 + grain * 0.4) * smoothstep(1.0, 0.85, v.length())
				var c := Color("94794f").lightened(clampf(way.dot(sun) * 0.3, 0.0, 1.0)).darkened(clampf(-way.dot(sun) * 0.35 - grain * 0.3, 0.0, 1.0))
				if r < 1.0:
					# Inside, the side under the sun is in the shade.
					c = Color("6a5438").lerp(Color("1d150d"), clampf(0.55 + way.dot(sun) * r * 0.6 - r * r * 0.25, 0, 1))
					a = 0.96
				image.set_pixel(x + i * HOLE, y, Color(c, clampf(a, 0, 1)))
	return ImageTexture.create_from_image(image)


## The same number between 0 and 1 for the same thing, so a replay looks the same.
static func chance(n: int, salt: int = 0) -> float:
	return fposmod(sin(n * 127.1 + salt * 311.7) * 43758.5453, 1.0)


static func puff(on: CanvasItem, p: Vector2, radius: float, colour: Color, which: int) -> void:
	on.draw_texture_rect_region(puffs, Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2), Rect2(which * PUFF, 0, PUFF, PUFF), colour)


static func crater(on: CanvasItem, p: Vector2, radius: float, colour: Color, which: int) -> void:
	on.draw_texture_rect_region(holes, Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2), Rect2(which * HOLE, 0, HOLE, HOLE), colour)
