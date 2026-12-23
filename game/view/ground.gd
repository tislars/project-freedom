class_name Ground
extends Control
## Draws the terrain once, with plain shapes. The real art comes in phase 3.

const W := 65.3  ## Width of a hex.
const TOP := 5.0

var map: BattleMap
var place: String
var zone: PackedInt32Array


static func centre(h: int, width: int) -> Vector2:
	var r := h / width
	return Vector2((h % width + 0.5 + (r & 1) * 0.5) * W, (r * 0.8660 + 0.5774) * W + TOP)


static func hex_shape(at: Vector2, shrink: float = 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in 6:
		p.append(at + Vector2.from_angle(PI / 3 * k + PI / 6) * (W / sqrt(3.0) - shrink))
	return p


static func hex_at(p: Vector2, map: BattleMap) -> int:
	var best := W * 0.62
	var found := -1
	var row := int((p.y - TOP) / (W * 0.866))
	for r in range(maxi(0, row - 1), mini(map.height, row + 2)):
		var c0 := int(p.x / W)
		for c in range(maxi(0, c0 - 1), mini(map.width, c0 + 2)):
			var d := centre(r * map.width + c, map.width).distance_to(p)
			if d < best:
				best = d
				found = r * map.width + c
	return found


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	draw_rect(Rect2(-600, -100, map.width * W + 1300, 1500), Color("7d8059"))
	for h in map.count:
		var at := centre(h, map.width)
		if map.kinds[h] == ".":
			draw_colored_polygon(hex_shape(at + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)), -5), Color("878a62", rng.randf_range(0.0, 0.5)))
	# Hills: a shaded side, a light side and height lines.
	for part in 3:
		for h in map.count:
			if map.hill[h] == 1:
				var at := centre(h, map.width)
				match part:
					0: draw_circle(at + Vector2(7, 8), W * 0.66, Color("575839"), true, -1, true)
					1: draw_circle(at + Vector2(-2, -2), W * 0.62, Color("9b9469"), true, -1, true)
					2:
						draw_circle(at + Vector2(-5, -6), W * 0.47, Color("aca275"), true, -1, true)
	_net("~b", Color("8f8a63"), 38)
	_net("~b", Color("4d666a"), 29)
	_net("~b", Color("66817f"), 11)
	_net("=bv", Color("5f573f"), 13)
	_net("=bv", Color("c3b48c"), 8)
	for h in map.count:
		var at := centre(h, map.width)
		if map.kinds[h] == "b":
			draw_rect(Rect2(at.x - 25, at.y - 12, 50, 24), Color("4c4534"))
			draw_rect(Rect2(at.x - 25, at.y - 9, 50, 18), Color("a89a78"))
		if map.kinds[h] == "v":
			draw_circle(at, W * 0.56, Color("a09472"), true, -1, true)
	for h in map.count:
		var at := centre(h, map.width)
		if map.kinds[h] == "v":
			for spot: Vector2 in [Vector2(-19, -18), Vector2(13, -21), Vector2(-21, 15), Vector2(17, 17)]:
				var a := rng.randf_range(-0.3, 0.3)
				var size := Vector2(rng.randf_range(17, 23), rng.randf_range(11, 14))
				draw_set_transform(at + spot + Vector2(3, 4), a)
				draw_rect(Rect2(-size / 2, size), Color(0, 0, 0, 0.35))
				draw_set_transform(at + spot, a)
				var roof: Color = [Color("8a5946"), Color("7a6656"), Color("94664e")][rng.randi() % 3]
				draw_rect(Rect2(-size / 2, size), roof)
				draw_rect(Rect2(-size.x / 2, 0, size.x, size.y / 2), roof.darkened(0.25))
			draw_set_transform(Vector2.ZERO)
	var trees: Array[Array] = []
	for h in map.count:
		if map.kinds[h] == "f":
			for i in 15:
				trees.append([centre(h, map.width) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * W * 0.56, rng.randf_range(7, 11), rng.randf()])
	trees.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for t: Array in trees:
		draw_circle(t[0] + Vector2(4, 5), t[1], Color(0.08, 0.09, 0.04, 0.5))
	for t: Array in trees:
		draw_circle(t[0], t[1], Color("48522f").lerp(Color("5d6238"), t[2]))
		draw_circle(t[0] + Vector2(-2, -2.5), t[1] * 0.55, Color("717648").lerp(Color("83814f"), t[2]))
	# The objective.
	for z in zone:
		for d in 6:
			if not map.near[z * 6 + d] in zone:
				var a := -d * PI / 3
				var c := centre(z, map.width)
				draw_dashed_line(c + Vector2.from_angle(a - PI / 6) * W / sqrt(3), c + Vector2.from_angle(a + PI / 6) * W / sqrt(3), Color("f6e7b4"), 3.0, 8.0, true, true)
	var top := centre(zone[0], map.width)
	for z in zone:
		if centre(z, map.width).y < top.y:
			top = centre(z, map.width)
	draw_string_outline(Look.title, top + Vector2(-90, -76 if map.kinds[map.near[zone[0] * 6 + 1]] == "v" or map.kinds[map.near[zone[0] * 6 + 2]] == "v" else -48), place.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 180, 22, 6, Color("1d1a10", 0.7))
	draw_string(Look.title, top + Vector2(-90, -76 if map.kinds[map.near[zone[0] * 6 + 1]] == "v" or map.kinds[map.near[zone[0] * 6 + 2]] == "v" else -48), place.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color("f4ecd4"))


## Whether a third hex already joins these two, so three neighbours do not become a triangle.
func _shortcut(a: int, b: int, letters: String) -> bool:
	for m in range(a + 1, b):
		if map.gap(a, m) == 1 and map.gap(m, b) == 1 and letters.contains(map.kinds[m]):
			return true
	return false


## Lines between neighbours of these kinds: roads and rivers.
func _net(letters: String, colour: Color, thick: float) -> void:
	for h in map.count:
		if not letters.contains(map.kinds[h]):
			continue
		var at := centre(h, map.width)
		if map.kinds[h] != "v":
			draw_circle(at, thick / 2, colour, true, -1, true)
		for d in 6:
			var to := map.near[h * 6 + d]
			if to > h and letters.contains(map.kinds[to]) and not (map.kinds[h] == "v" and map.kinds[to] == "v") and not _shortcut(h, to, letters):
				draw_line(at, centre(to, map.width), colour, thick, true)
			# Off the map, so rivers and roads do not stop at the edge.
			if to < 0 and letters[0] == "=" and map.kinds[h] == "=":
				var out := {0: Vector2(60, 0), 3: Vector2(-60, 0), 1: Vector2(0, -60), 5: Vector2(0, 160)}
				if out.has(d) and not (d in [1, 5] and h / map.width not in [0, map.height - 1]):
					draw_line(at, at + out[d], colour, thick, true)
			if to < 0 and letters[0] == "~" and (d == 1 or d == 5):
				draw_line(at, at + Vector2(0, -60 if d == 1 else 160), colour, thick, true)
