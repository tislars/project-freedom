class_name Effects
extends RefCounted
## Pictures of battle: soft puffs and craters, painted once, and what is drawn with them.

const PUFF := 64
const HOLE := 96
const GLOW := 3  ## The puff that is only soft light.

static var puffs: ImageTexture = _paint_puffs()
static var holes: ImageTexture = _paint_holes()
static var billows: ImageTexture = _paint_billows()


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
				var a := smoothstep(0.0, 0.8, 0.95 - r + n * 0.6) * smoothstep(1.0, 0.75, r)
				var shade := clampf(0.8 + n * 0.45 - (v.x * 0.5 + v.y) * 0.2, 0.0, 1.0)
				image.set_pixel(x + i * PUFF, y, Color(shade, shade, shade, a))
			image.set_pixel(x + GLOW * PUFF, y, Color(1, 1, 1, pow(maxf(0.0, 1 - r), 1.6)))
	return ImageTexture.create_from_image(image)


## Round puffs side by side, bright where they are high. For the smoke shader.
static func _paint_billows() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	noise.frequency = 0.028
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.35
	return ImageTexture.create_from_image(noise.get_seamless_image(256, 256, true))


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


## A cloud over exactly these hexes. how: hex to how much of its smoke is there, 0 to 1. on needs the smoke shader.
static func smoke(on: CanvasItem, map: BattleMap, how: Dictionary) -> void:
	for h: int in how:
		var at := Ground.centre(h, map.width)
		var points := PackedVector2Array([at])
		var depth := PackedColorArray([Color(how[h], 0, 0, 1)])
		var corners := PackedInt32Array()
		# The cloud of smoke pots billows past its hex, or the tank on it would cover it.
		var wide := 1.0 if range(h * 6, h * 6 + 6).any(func(i: int) -> bool: return how.has(map.near[i])) else 2.1
		for d in 6:
			var side := map.near[h * 6 + d]
			var next := map.near[h * 6 + (d + 1) % 6]
			var a := -d * PI / 3
			points.append(at + Vector2.from_angle(a) * Ground.W / 2 * wide)
			depth.append(Color(how[h], 0, 0, 1.0 if how.has(side) else 0.0))
			points.append(at + Vector2.from_angle(a - PI / 6) * Ground.W / sqrt(3.0) * wide)
			depth.append(Color(how[h], 0, 0, 1.0 if how.has(side) and how.has(next) else 0.0))
		for i in 12:
			corners.append_array([0, i + 1, (i + 1) % 12 + 1])
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), corners, points, depth)


## One volley, from a to b. part runs from 0 to 1. Returns its light. kind is -1 when the player can't see who fires:
## then only dust at the target shows, the same for every weapon.
static func volley(on: CanvasItem, kind: int, a: Vector2, b: Vector2, part: float, salt: int) -> Array:
	var lights: Array = []
	var id: String = UnitType.all[kind].id if kind >= 0 else ""
	var heavy := id in ["tank", "atgun"]
	var v := (b - a).normalized()
	var muzzle := a + v * 34
	var end := b - v * 22 if kind >= 0 else b
	if heavy:
		var fly := part / 0.22
		if fly < 1:
			var p := muzzle.lerp(end, fly)
			on.draw_line(muzzle.lerp(p, maxf(0.0, fly - 0.35)), p, Color("ffcf85", 0.45), 3.0, true)
			on.draw_line(p - v * 16, p, Color("fff4cf"), 5.0, true)
			_glow(on, p, 14, Color("ffd27a", 0.8))
		# Smoke from the barrel, and the shell that lands.
		for i in 4:
			puff(on, muzzle + v * (6 + i * 9 * minf(1.0, part * 5)) + v.orthogonal() * (chance(salt, i) - 0.5) * 16 * part, 8 + 16 * part, Color(0.8, 0.78, 0.72, 0.6 * (1 - part)), i % 3)
		if part < 0.16 and not Weather.calm:
			_glow(on, muzzle, 32, Color("ffb450", 1 - part / 0.16))
			_glow(on, muzzle + v * 9, 17, Color("fff6d8", 1 - part / 0.16))
			lights.append([muzzle, 130.0, Color(1.0, 0.72, 0.35, 1 - part / 0.16)])
		if fly > 1:
			lights += blast(on, end, (part - 0.22) / 0.78, 0.6, salt)
		return lights
	# Per weapon: how many rounds, how long a round flies, its length and width.
	var gun: Array = {"mg": [12, 0.2, 20.0, 3.2], "scouts": [5, 0.17, 13.0, 2.0], "engineers": [4, 0.3, 7.0, 3.0]}.get(id, [3, 0.2, 14.0, 2.2])
	var rounds: int = gun[0]
	var flash := 0.0
	for i in rounds if kind >= 0 else 0:
		# A machine gun fires in bursts, rifles one by one.
		var start := (i * 0.03 + (i / 4) * 0.13) if id == "mg" else i * 0.68 / rounds + 0.06 * chance(salt, i)
		var s: float = (part - start) / gun[1]
		if s < 0:
			continue
		if s < 1:
			var p := muzzle.lerp(end, s) + v.orthogonal() * (chance(salt, i + 30) - 0.5) * 13 * s
			on.draw_line(p - v * gun[2], p, Color("ffc766", 0.4), gun[3] + 3, true)
			on.draw_line(p - v * gun[2] * 0.8, p, Color("ffeebb"), gun[3], true)
		flash = maxf(flash, 1 - s * 2.5)
	if flash > 0 and not Weather.calm:
		_glow(on, muzzle, 13 if id != "mg" else 19, Color("ffc460", flash))
		_glow(on, muzzle, 7, Color("fff6d8", flash))
		lights.append([muzzle, 75.0 if id != "mg" else 95.0, Color(1.0, 0.72, 0.35, 0.8 * flash)])
	if part > 0.17:
		for i in 5:
			var age := clampf((part - 0.17 - i * 0.12) / 0.4, 0, 1)
			if age > 0 and age < 1:
				var p := end + Vector2((chance(salt, i + 50) - 0.5) * 38, (chance(salt, i + 60) - 0.5) * 30 - age * 7)
				puff(on, p, 4 + age * 9, Color(0.72, 0.62, 0.45, 0.75 * (1 - age)), i % 3)
	return lights


## Dust that jumps up from side to side on one hex of a fire lane.
static func rake(on: CanvasItem, p: Vector2, part: float, salt: int) -> void:
	for i in 9:
		var age := (part - i * 0.05) / 0.45
		if age > 0 and age < 1:
			var at := p + Vector2((i - 4) * 7.0, (chance(salt, i) - 0.5) * 40 - 24 * sqrt(age))
			puff(on, at, 10 + 14 * age, Color(0.96, 0.89, 0.72, minf(1.0, 1.6 * (1 - age))), i % 3)


## Shells on a hex and its neighbours, one after the other. The hexes of water throw up water.
static func barrage(on: CanvasItem, map: BattleMap, to: int, part: float) -> Array:
	var lights: Array = []
	for i in 7:
		var h: int = to if i == 6 else map.near[to * 6 + i]
		var k := (part - (i * 5 % 7) * 0.09) / 0.46
		if h >= 0 and k > 0 and k < 1:
			var p := Ground.centre(h, map.width) + Vector2(((i * 13) % 17) - 8, ((i * 7) % 15) - 7)
			lights += blast(on, p, k, 1.0, h, map.kinds[h] in ["~", "b"])
	return lights


## A plane strikes these hexes one after the other. -1 is a hex out of sight.
static func strike(on: CanvasItem, map: BattleMap, hexes: PackedInt32Array, part: float) -> Array:
	var lights: Array = []
	for i in hexes.size() * 2:
		var h := hexes[i / 2]
		var k := (part - i * 0.09) / 0.5
		if h >= 0 and k > 0 and k < 1:
			var p := Ground.centre(h, map.width) + Vector2(chance(h, i) - 0.5, chance(h, i + 9) - 0.5) * 34
			lights += blast(on, p, k, 1.0, h + i, map.kinds[h] in ["~", "b"])
	return lights


## The shadow of a plane that flies this way.
static func plane(on: CanvasItem, p: Vector2, angle: float) -> void:
	on.draw_set_transform(p, angle, Vector2.ONE * 1.5)
	for soft: Array in [[2.5, 0.16], [0.0, 0.34]]:
		var g: float = soft[0]
		var ink := Color(0.03, 0.03, 0.02, soft[1])
		on.draw_colored_polygon(PackedVector2Array([
			Vector2(30 + g, 0), Vector2(24, -4 - g), Vector2(15 + g, -5 - g), Vector2(12 + g, -42 - g), Vector2(1 - g, -42 - g), Vector2(-3 - g, -5 - g),
			Vector2(-22, -3 - g), Vector2(-24, -14 - g), Vector2(-32 - g, -14 - g), Vector2(-33 - g, 0),
			Vector2(-32 - g, 14 + g), Vector2(-24, 14 + g), Vector2(-22, 3 + g), Vector2(-3 - g, 5 + g), Vector2(1 - g, 42 + g), Vector2(12 + g, 42 + g),
			Vector2(15 + g, 5 + g), Vector2(24, 4 + g)]), ink)
	on.draw_set_transform(Vector2.ZERO)


## A shell that explodes: a flash, earth that flies up and falls, and smoke that stays a moment.
static func blast(on: CanvasItem, p: Vector2, part: float, size: float, salt: int, water: bool = false) -> Array:
	var earth := Color(0.72, 0.8, 0.84) if water else Color(0.42, 0.33, 0.22)
	var smoke_colour := Color(0.8, 0.86, 0.9) if water else Color(0.3, 0.26, 0.22)
	var gone := 1 - part
	for i in 6:
		var out := Vector2.from_angle((i + chance(salt, i)) * TAU / 6) * size * (6 + 26 * sqrt(part))
		puff(on, p + out + Vector2(0, -14 * part) * size, (15 + 19 * part) * size, Color(smoke_colour if i % 2 else earth, minf(1.0, gone * 1.5) * 0.85), i % 3)
	for i in 9:
		var way := Vector2.from_angle(chance(salt, i + 20) * TAU) * (20 + 26 * chance(salt, i + 30)) * size
		var up := sin(part * PI) * (16 + 18 * chance(salt, i + 40)) * size
		on.draw_circle(p + way * part - Vector2(0, up), (1.6 + 1.6 * chance(salt, i + 50)) * size, Color(earth.darkened(0.45), minf(1.0, gone * 3)))
	var fire := maxf(0.0, 1 - part / 0.4)
	if fire <= 0:
		return []
	puff(on, p, (20 + 26 * part) * size, Color(1.0, 0.55 + 0.3 * fire, 0.2, fire), salt % 3)
	_glow(on, p, 24 * size * (0.5 + part), Color("fff2c4", fire))
	if Weather.calm:
		return []
	_glow(on, p, 52 * size, Color(1.0, 0.6, 0.25, 0.7 * fire))
	return [[p, 125.0 * size, Color(1.0, 0.6, 0.25, fire)]]


## A signal: a light that goes up from here, hangs in the sky and goes out.
static func flare(on: CanvasItem, p: Vector2, part: float) -> Array:
	var up := minf(1.0, part / 0.3)
	var at := p - Vector2(0, 95 * (1 - (1 - up) * (1 - up)))
	var bright := 1.0 if part < 0.75 else (1 - part) / 0.25
	on.draw_line(p, at, Color(0.85, 0.85, 0.8, 0.5 * bright), 3.0, true)
	_glow(on, at, 16 + 30 * up, Color(Look.FLARE, 0.8 * bright))
	on.draw_circle(at, 6, Color(Color.WHITE, bright), true, -1, true)
	return [] if Weather.calm else [[at, 170.0 * up, Color(Look.FLARE, bright)]]


## Dust behind a vehicle that is at this part of its way.
static func trail(on: CanvasItem, way: PackedVector2Array, part: float, colour: Color) -> void:
	if Weather.calm or way.size() < 2:
		return
	var count := (way.size() - 1) * 5
	for i in count:
		var s := (i + 0.5) / count
		var age := (part - s) * (way.size() - 1) / 1.6
		if age <= 0 or age >= 1:
			continue
		var x := s * (way.size() - 1)
		var a := way[int(x)]
		var b := way[int(x) + 1]
		var p := a.lerp(b, x - int(x)) - (b - a).normalized() * 16 + (b - a).normalized().orthogonal() * (chance(i, int(a.x)) - 0.5) * 24
		puff(on, p + Vector2(0, -8 * age), 11 + 17 * age, Color(colour, 0.85 * (1 - age)), i % 3)


## Fire on a house or wreck, with a column of smoke that leans with the wind. Returns its light.
static func burn(on: CanvasItem, p: Vector2, time: float, wind: float, light: Color) -> Array:
	for i in 8:
		var age := fposmod(time * 0.14 + i / 8.0, 1.0)
		var up := Vector2(age * (30 + 22 * wind) + sin(i * 2.3 + age * 3) * 5, -age * 52)
		puff(on, p + up, 10 + age * 26, Color(Color(0.33, 0.31, 0.3) * light, 0.8 * (1 - age) * minf(1.0, age * 5)), i % 3)
	var flicker := 0.85 + 0.15 * sin(time * 9.0) * sin(time * 5.3)
	_glow(on, p, 24 * flicker, Color(1.0, 0.45, 0.12, 0.75))
	for i in 5:
		var age := fposmod(time * 1.1 + i / 5.0, 1.0)
		var at := p + Vector2((chance(i, 3) - 0.5) * 15 + sin(time * 5 + i * 2) * 1.5, 3 - age * 14)
		puff(on, at, 7.5 * (1 - age * 0.7), Color(1.0, 0.82 - age * 0.45, 0.35 - age * 0.25, 1 - age * 0.6), i % 3)
	return [[p, 85.0 * flicker, Color(1.0, 0.48, 0.16, 0.85)]]


static func _glow(on: CanvasItem, p: Vector2, radius: float, colour: Color) -> void:
	puff(on, p, radius, colour, GLOW)
