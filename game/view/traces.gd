class_name Traces
extends Control
## What the battle leaves behind: craters, tank tracks, wrecks and burning houses. Only things the player
## could see, and without any effect on the rules.

const BURNS := 2  ## Turns that a house or wreck burns.

var ground: Ground
var marks: Array[Dictionary] = []  ## {kind, turn, beat} with hex, to or house.
var turn: int = 1
var beat: float = 0.0
var lights: Array = []
var _still: Control  ## What doesn't move, drawn only when something is added.
var _drawn: Array = []


func _ready() -> void:
	_still = Control.new()
	_still.show_behind_parent = true
	_still.mouse_filter = MOUSE_FILTER_IGNORE
	_still.draw.connect(_draw_still.bind(_still))
	add_child(_still)


## Remembers the traces of one turn. frames: what the player saw after each beat.
func add(battle: Battle, played: int, frames: Array[Dictionary], events: Array[Dictionary]) -> void:
	for e in events:
		var mark := {"turn": played, "beat": e.beat}
		match e.t:
			"barrage":
				for h in battle.map.count:
					if battle.map.gap(h, e.to) <= 1 and not battle.map.kinds[h] in ["~", "b"]:
						marks.append(mark.merged({"kind": "crater", "hex": h}))
				var near := range(ground.houses.size()).filter(func(i: int) -> bool: return battle.map.gap(ground.houses[i].hex, e.to) <= 1)
				if not near.is_empty():
					marks.append(mark.merged({"kind": "house", "house": near[(played * 7 + e.to) % near.size()]}))
			"move", "destroyed":
				var u := battle.unit(e.unit)
				var seen: bool = u.side == 0 or [e.beat - 1, e.beat].any(func(i: int) -> bool: return frames[i].has(u.id) and frames[i][u.id].seen)
				if e.t == "move":
					seen = u.side == 0 or [e.beat - 1, e.beat].all(func(i: int) -> bool: return frames[i].has(u.id) and frames[i][u.id].seen)
				if u.type.vehicle and seen:
					marks.append(mark.merged({"kind": "track", "unit": u.id, "hex": e.from, "to": e.to} if e.t == "move" else {"kind": "wreck", "hex": e.hex, "facing": u.facing}))


func _happened(m: Dictionary) -> bool:
	return m.turn < turn or (m.turn == turn and m.beat <= beat)


func _process(_delta: float) -> void:
	queue_redraw()
	if _drawn != [turn, beat, marks.size()]:
		_drawn = [turn, beat, marks.size()]
		_still.queue_redraw()


func _at(h: int) -> Vector2:
	return Ground.centre(h, ground.map.width)


func _draw() -> void:
	lights = []
	for m in marks:
		if m.kind in ["house", "wreck"] and _happened(m) and turn - m.turn <= BURNS:
			_burn(_place(m), m.get("house", m.get("hex", 0)))


func _place(m: Dictionary) -> Vector2:
	return ground.houses[m.house].at if m.kind == "house" else _at(m.hex) + Vector2(4, 6)


func _draw_still(on: Control) -> void:
	var look := ground.look
	var snow: bool = look.get("snow", 0.0) > 0
	# The ground is lit by a shader, and this lies on top of it.
	on.modulate = Color(look.ambient)
	var routes := {}  # Per tank the marks of one unbroken route.
	for m in marks:
		if not _happened(m):
			continue
		match m.kind:
			"track":
				var route: Array = routes.get(m.unit, [])
				if not route.is_empty() and route[-1].to != m.hex:
					_draw_tracks(on, route, snow)
					route = []
				routes[m.unit] = route + [m]
			"crater":
				_draw_crater(on, m, snow)
	for route: Array in routes.values():
		_draw_tracks(on, route, snow)
	for m in marks:
		if _happened(m):
			if m.kind == "house":
				_draw_ruin(on, m, snow)
			elif m.kind == "wreck":
				_draw_wreck(on, m)


## Older damage fades, but never disappears.
func _fade(m: Dictionary) -> float:
	return maxf(0.5, 1.0 - 0.1 * (turn - m.turn))


func _draw_tracks(on: Control, route: Array, snow: bool) -> void:
	var points := PackedVector2Array([_at(route[0].hex)])
	for m: Dictionary in route:
		points.append(_at(m.to))
	var line := Look.smooth(points)
	for side: float in [-8.0, 8.0]:
		var belt := PackedVector2Array()
		for i in line.size():
			belt.append(line[i] + (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal() * side)
		for i in route.size():
			var part := belt.slice(i * 8, i * 8 + 9)
			var faded := _fade(route[i])
			on.draw_polyline(part, Color("5d5748" if snow else "3b3020", (0.6 if snow else 0.5) * faded), 5.5, true)
			var cleats := PackedVector2Array()
			for s in part.size() - 1:
				var across := (part[s + 1] - part[s]).normalized().orthogonal() * 2.5
				for n in 2:
					var p := part[s].lerp(part[s + 1], n / 2.0)
					cleats.append_array([p - across, p + across])
			on.draw_multiline(cleats, Color("241c12", 0.3 * faded), 1.4)


func _draw_crater(on: Control, m: Dictionary, snow: bool) -> void:
	var n: int = m.hex * 7 + m.turn * 31
	var faded := _fade(m)
	var middle := _at(m.hex)
	var night := cos(deg_to_rad(ground.look.sun_angle)) > 0
	var wood: bool = ground.map.kinds[m.hex] == "f"
	if wood:
		Effects.puff(on, middle, 34, Color("5a4a31", 0.85 * faded), n % 3)
	elif snow:
		Effects.puff(on, middle, 30, Color("6b6253", 0.45 * faded), n % 3)
	for i in 1 + n % 2:
		var away := Vector2.from_angle((Effects.chance(n) + i * 0.38) * TAU) * (9.0 if i == 0 else 25.0)
		var size := (20.0 if i == 0 else 11.0) + Effects.chance(n, i + 1) * 9
		on.draw_set_transform(middle + away, 0.0, Vector2(-1 if night else 1, 1))
		Effects.crater(on, Vector2.ZERO, size, Color(1, 1, 1, faded), (n + i) % 3)
	on.draw_set_transform(Vector2.ZERO)
	if wood:
		for i in 4:
			var out := Vector2.from_angle((Effects.chance(n, 9) + i * 0.27) * TAU)
			var a := middle + out * 15
			var b := middle + out.rotated(0.35) * (27 + 7 * Effects.chance(n, i + 10))
			on.draw_line(a + Vector2(2, 2.5), b + Vector2(2, 2.5), Color(0.05, 0.05, 0.03, 0.5 * faded), 4.0, true)
			on.draw_line(a, b, Color("6d5638", faded), 3.0, true)
			on.draw_circle(a, 2.3, Color("b09468", faded), true, -1, true)


## Broken walls around rubble and burnt beams.
func _draw_ruin(on: Control, m: Dictionary, snow: bool) -> void:
	var h: Dictionary = ground.houses[m.house]
	var half: Vector2 = h.size / 2
	Effects.puff(on, h.at + Vector2(3, 0), half.x * 2.1, Color("14100c", 0.6 * _fade(m)), m.house % 3)
	on.draw_set_transform(h.at, h.angle)
	on.draw_rect(Rect2(-half - Vector2.ONE, h.size + Vector2(2, 2)), Color("1a1511"))
	for i in 12:
		var p := Vector2(Effects.chance(m.house, i) * 2 - 1, Effects.chance(m.house, i + 20) * 2 - 1) * (half + Vector2(2, 2))
		var stone := Vector2.ONE * (2.0 + 2.5 * Effects.chance(m.house, i + 40))
		on.draw_rect(Rect2(p - stone / 2, stone), [Color("6b4a3b"), Color("4a4038"), Color("80766a")][i % 3])
	for i in 3:
		var x := lerpf(-half.x, half.x, 0.2 + i * 0.28)
		on.draw_line(Vector2(x, -half.y), Vector2(x + 5 * Effects.chance(m.house, i + 60), half.y * (0.2 + 0.7 * Effects.chance(m.house, i + 70))), Color("0b0907"), 1.8)
	var wall := Color("a9a59c") if snow else Color("8d8271")
	var corners: Array[Vector2] = [-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
	for i in 4:
		var to := corners[(i + 1) % 4]
		on.draw_line(corners[i], corners[i].lerp(to, 0.25 + 0.3 * Effects.chance(m.house, i + 80)), wall, 2.2)
		on.draw_line(to.lerp(corners[i], 0.12 + 0.18 * Effects.chance(m.house, i + 90)), to, wall.darkened(0.2), 2.2)
	on.draw_set_transform(Vector2.ZERO)


func _draw_wreck(on: Control, m: Dictionary) -> void:
	var p := _place(m)
	Effects.puff(on, p, 34, Color("100d09", 0.65 * _fade(m)), m.hex % 3)
	on.draw_set_transform(p, -m.facing * PI / 3 + 0.25)
	on.draw_rect(Rect2(-16, -11, 33, 24), Color(0, 0, 0, 0.35))
	for y: float in [-12.0, 6.5]:
		on.draw_rect(Rect2(-17, y, 34, 5.5), Color("15120e"))
		for i in 8:
			on.draw_rect(Rect2(-16 + i * 4.2, y + 0.8, 1.6, 4), Color("39332a"))
	on.draw_rect(Rect2(-15, -7, 29, 14), Color("332a20"))
	on.draw_rect(Rect2(-15, -7, 29, 2), Color("5a4732"))
	on.draw_rect(Rect2(-13, -3.5, 6, 7), Color("0c0a08"))
	on.draw_set_transform(p + Vector2(3, -2), -m.facing * PI / 3 + 0.85)
	on.draw_line(Vector2(4, 0), Vector2(22, 0), Color("15120e"), 3.4, true)
	on.draw_circle(Vector2.ZERO, 7.5, Color("15120e"), true, -1, true)
	on.draw_circle(Vector2(-0.5, -0.8), 6, Color("4a3a29"), true, -1, true)
	on.draw_circle(Vector2(-1, 0), 2.4, Color("0c0a08"), true, -1, true)
	on.draw_set_transform(Vector2.ZERO)


func _burn(p: Vector2, number: int) -> void:
	var t := 0.0 if Weather.calm else Time.get_ticks_msec() / 1000.0 + number * 1.7
	for i in 9:
		var age := fposmod(t * 0.16 + i / 9.0, 1.0)
		draw_circle(p + Vector2(age * 62 + sin(i * 2.3) * 5, -age * 40), 6 + age * 19, Color(0.13, 0.12, 0.11, 0.34 * (1 - age) * minf(1.0, age * 6)), true, -1, true)
	var flicker := 0.85 + 0.15 * sin(t * 9.0) * sin(t * 5.3)
	draw_circle(p, 7.5 * flicker, Color("e2732a", 0.85), true, -1, true)
	draw_circle(p + Vector2(sin(t * 7) * 1.5, -2), 4.2 * flicker, Color("ffe2a0"), true, -1, true)
	lights.append([p, 85.0 * flicker, Color(1.0, 0.48, 0.16, 0.85)])
