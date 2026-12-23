class_name Board
extends Control
## The map with units and orders on it, and the playback of a turn. Turns touches into signals.
## It draws what it is given: only what the player may know.

signal tapped(hex: int, offset: Vector2)
signal drawn(from: int, path: PackedInt32Array, done: bool)

const BEAT_TIME := 1.35

var map: BattleMap
var look: Dictionary  ## The light and weather of the battle.
var tokens: Dictionary = {}  ## Id to {side, kind, hex, facing, strength, suppression, state, dug, seen, age}.
var arrows: Array[Dictionary] = []  ## {path, colour, width, dashed}
var ghosts: Array[Dictionary] = []
var notes: Array[Dictionary] = []  ## {hex, text, foe, below}
var shells: Array[Dictionary] = []  ## {from, to, beat, smoke}
var aims: Array[Dictionary] = []  ## {from, to, strong}: who was told to fire at whom.
var smoke: Dictionary = {}  ## Hexes with smoke now.
var bridges: PackedInt32Array  ## Built during the battle.
var sites: PackedInt32Array  ## Where a bridge will be built.
var plan: Array[Dictionary] = []  ## Arrows to show during the playback: what the enemy wanted.
var lead: float = 0.0  ## Seconds to look at that plan before the first beat.
var lights: Array = []  ## Flashes of this moment: [place, radius, colour].
var sight: PackedByteArray  ## Per hex, 1 where the player sees the ground now. Empty: everywhere.
var sights: Array[PackedByteArray] = []  ## The same for every frame of the playback.
var smokes: Array[Dictionary] = []  ## Smoke for every frame of the playback.
var selected: int = -1
var turning: bool = false  ## Show the handles to turn the selected unit.
var reach: Dictionary = {}  ## Hexes to light up.
var planning: bool = true
var blocked: bool = false  ## Two fingers are moving the map.
var owner_side: int = 1
var zone: PackedInt32Array
var place: String

var frames: Array[Dictionary] = []
var story: Array[Dictionary] = []
var clock: float = -1.0
var running: bool = false
var _press: int = -1
var _press_at: Vector2
var _path: PackedInt32Array
var _dragging: bool = false
var _taken: Array[Rect2] = []  ## Where there is a label already.
var _discs: PackedVector2Array  ## The units a label should not cover.
var _name_at: Vector2
var _name_free: bool = true
var _visited: Array = []  ## Every hex with a unit on it during the playback.
var _name_for: Array = []  ## The hexes the place name was put clear of.
var _smoke: Control  ## Under the units and orders.
var _smoke_now: Dictionary = {}  ## Hex to how much smoke is there, 0 to 1.


func _ready() -> void:
	_smoke = Control.new()
	_smoke.show_behind_parent = true
	_smoke.size = size
	_smoke.mouse_filter = MOUSE_FILTER_IGNORE
	var light := Color(look.ambient)
	light = light.lerp(Color.WHITE * light.get_luminance(), 0.6).darkened(0.12 * look.get("dark", 0.0) + 0.16 * look.get("snow", 0.0))
	_smoke.material = Ground._shader("smoke", {"billows": Effects.billows, "light": light, "wind": Vector2(1.0, 0.35) * look.wind})
	_smoke.draw.connect(func() -> void: Effects.smoke(_smoke, map, _smoke_now))
	add_child(_smoke)


func at(h: int) -> Vector2:
	return Ground.centre(h, map.width)


func token_at(h: int) -> int:
	for id: int in tokens:
		if tokens[id].hex == h:
			return id
	return -1


# --- Touch ---


func _gui_input(e: InputEvent) -> void:
	if not planning or blocked:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = Ground.hex_at(e.position, map)
			_press_at = e.position
			_path = PackedInt32Array()
			_dragging = false
		elif _press >= 0:
			if _dragging:
				drawn.emit(_press, _path, true)
			else:
				tapped.emit(_press, e.position - at(_press))
			_press = -1
	elif e is InputEventMouseMotion and _press >= 0:
		var h := Ground.hex_at(e.position, map)
		if h < 0 or (not _dragging and (h == _press or e.position.distance_to(_press_at) < 24)):
			return
		if token_at(_press) < 0:
			return
		_dragging = true
		var last := _path[_path.size() - 1] if not _path.is_empty() else _press
		if h == last:
			return
		# Going back over the path shortens it.
		if h == _press:
			_path = PackedInt32Array()
		elif h in _path:
			_path = _path.slice(0, _path.find(h) + 1)
		else:
			_path.append(h)
		drawn.emit(_press, _path, false)


## Forgets the touch that was going on. Says whether it was drawing an arrow.
func let_go() -> bool:
	var was := _press >= 0 and _dragging
	_press = -1
	_dragging = false
	return was


# --- Playback ---


func play(new_frames: Array[Dictionary], events: Array[Dictionary]) -> void:
	frames = new_frames
	story = events
	clock = 0.0
	running = true
	planning = false
	var hexes := {}
	for f in frames:
		for id: int in f:
			hexes[f[id].hex] = true
	_visited = hexes.keys()


func length() -> float:
	return lead + (frames.size() - 1) * BEAT_TIME + 0.5


## The beat that is playing.
func beat() -> int:
	return clampi(int((clock - lead) / BEAT_TIME) + 1, 1, maxi(1, frames.size() - 1))


## How far that beat is, 0 to 1.
func part() -> float:
	return clampf((clock - lead) / BEAT_TIME - (beat() - 1), 0, 1)


func _process(delta: float) -> void:
	if clock >= 0 and running:
		clock += delta
		queue_redraw()


# --- Drawing ---


func _draw() -> void:
	if map == null:
		return
	lights = []
	_taken = []
	_discs = []
	for h in bridges:
		Ground.draw_bridge(self, at(h))
	if clock >= 0:
		_draw_playback()
		return
	if planning:
		for h in map.count:
			draw_polyline(_closed(Ground.hex_shape(at(h))), Color("f4ecd4", 0.13), 1.0, true)
	for h: int in reach:
		draw_colored_polygon(Ground.hex_shape(at(h)), Color("dfe7e8", 0.16))
	for s in shells:
		for h in map.count:
			if map.gap(h, s.to) <= 1:
				draw_colored_polygon(Ground.hex_shape(at(h), 2), Color(0.85, 0.86, 0.84, 0.4) if s.smoke else Color(Look.FOE, 0.28))
	for h in sites:
		Ground.draw_bridge(self, at(h), 0.5)
		draw_polyline(_closed(Ground.hex_shape(at(h), 3)), Look.ORDER, 3.0, true)
	_flag()
	_find_name_spot(tokens.values().map(func(t: Dictionary) -> int: return t.hex))
	_place_name(false)
	_arrows(arrows)
	for s in shells:
		_arc(at(s.from), at(s.to))
	_clouds(smoke, smoke, 1.0)
	for id: int in tokens:
		_shadow(at(tokens[id].hex), 1.0)
	for g in ghosts:
		_token(at(g.hex), g, 0.45)
	if selected >= 0 and tokens.has(selected):
		draw_polyline(_closed(Ground.hex_shape(at(tokens[selected].hex))), Color.WHITE, 3.5, true)
	var ids := tokens.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return tokens[a].hex < tokens[b].hex)
	for id: int in ids:
		_token(at(tokens[id].hex), tokens[id], 1.0)
	for a in aims:
		_aim(at(a.from), at(a.to), 1.0 if a.strong else 0.4)
	if turning and tokens.has(selected):
		var c := at(tokens[selected].hex)
		for d in 6:
			var v := Vector2.from_angle(-d * PI / 3)
			var on: bool = d == tokens[selected].facing
			draw_colored_polygon(PackedVector2Array([c + v * 53, c + v.rotated(0.3) * 38, c + v.rotated(-0.3) * 38]), Look.AMBER if on else Color(Look.ORDER, 0.85))
	_place_name(true)
	for id in ids:
		_sign(at(tokens[id].hex), tokens[id])
	for id in ids:
		var word: String = tokens[id].get("word", "")
		if word != "":
			var good: bool = word in ["Hurts", "Pins", "Softens"]
			_label(at(tokens[id].hex), [Vector2(0, -36)], word, Color("f3ecd6") if good else Color("8d8468"), Look.INK, 16)
	for id in ids:
		_state(at(tokens[id].hex), tokens[id])
	for n in notes:
		var home := Vector2(0, 38 if n.get("below", true) else -38)
		# A label may shift a little, but never so far that it seems to belong to another unit.
		# Without room it is left out: tapping the unit tells the same.
		_label(at(n.hex), [home, home + Vector2(28, 0), home - Vector2(28, 0)], n.text, Look.FOE if n.get("foe", false) else Color("1b1813"), Color("f3ecd6"), 15, false)


func _arrows(list: Array[Dictionary]) -> void:
	for a in list:
		var p := PackedVector2Array()
		for h: int in a.path:
			p.append(at(h))
		Look.arrow(self, p, a.colour, a.width, a.dashed)


func _closed(p: PackedVector2Array) -> PackedVector2Array:
	p.append(p[0])
	return p


func _flag() -> void:
	var c := Vector2.ZERO
	for z in zone:
		c += at(z) / zone.size()
	var p := c + Vector2(25, -31)
	draw_line(p, p + Vector2(0, 30), Color("1b1813"), 3.0, true)
	draw_colored_polygon(PackedVector2Array([p, p + Vector2(21, 6), p + Vector2(0, 13)]), Look.MINE if owner_side == 0 else Look.FOE)


## Looks for a place next to the village where no unit stands. During the playback that is a place where
## no unit comes, so the name stays put.
func _find_name_spot(hexes: Array) -> void:
	if hexes == _name_for:
		return
	_name_for = hexes
	var village := Rect2(at(zone[0]), Vector2.ZERO)
	for h in map.count:
		if h in zone or (map.kinds[h] == "v" and map.gap(h, zone[0]) <= 2):
			village = village.expand(at(h))
	var c := village.get_center()
	var half := Look.title.get_string_size(place.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2 + 6
	var up := village.size.y / 2 + 52
	var side := village.size.x / 2 + 40 + half
	_name_free = false
	_name_at = c - Vector2(0, up)
	for v: Vector2 in [Vector2(0, -up), Vector2(0, up), Vector2(-side, -up / 2), Vector2(side, -up / 2), Vector2(-side, up / 2), Vector2(side, up / 2), Vector2(-side, 0), Vector2(side, 0), Vector2(-side, -up), Vector2(side, -up), Vector2(-side, up), Vector2(side, up)]:
		var r := Rect2(c + v - Vector2(half, 14), Vector2(half * 2, 28))
		# Above a unit is room for its own label.
		if hexes.all(func(h: int) -> bool: return _clear_of(r, at(h), 34) and not r.intersects(Rect2(at(h) - Vector2(32, 64), Vector2(64, 64)))):
			_name_at = c + v
			_name_free = true
			return


## free: draw it on top, when it has a free spot. Without one it is faint, and under the units.
func _place_name(free: bool) -> void:
	if free != _name_free:
		return
	var alpha := 1.0 if free else 0.4
	var from := _name_at + Vector2(-110, 7)
	draw_string_outline(Look.title, from, place.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 220, 22, 6, Color("1d1a10", 0.7 * alpha))
	draw_string(Look.title, from, place.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 220, 22, Color("f4ecd4", alpha))
	if free:
		var w := Look.title.get_string_size(place.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		_taken.append(Rect2(_name_at - Vector2(w / 2, 11), Vector2(w, 22)))


static func _clear_of(r: Rect2, p: Vector2, radius: float) -> bool:
	return p.distance_to(p.clamp(r.position, r.end)) >= radius


## Writes a label at the first of these spots around p that covers no other label. rooms: how far it has to
## stay from the middle of each unit, tried in this order. When none fits it is left out, unless always is on.
func _label(p: Vector2, spots: Array[Vector2], text: String, fill: Color, ink: Color, size: int, always: bool = true, rooms: Array = [24, 13]) -> void:
	var half := Vector2(Look.body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2 + 7, size * 0.68)
	for room: float in rooms:
		for v in spots:
			var r := Rect2(p + v - half, half * 2)
			if not _taken.any(func(o: Rect2) -> bool: return o.intersects(r)) and Array(_discs).all(func(d: Vector2) -> bool: return _clear_of(r, d, room)):
				_taken.append(r)
				Look.tag(self, p + v, text, fill, ink, size)
				return
	if always:
		Look.tag(self, p + spots[0], text, fill, ink, size)


func _arc(a: Vector2, b: Vector2) -> void:
	var top := (a + b) / 2 - Vector2(0, 40 + a.distance_to(b) * 0.3)
	for i in range(2, 30):
		draw_circle(a.bezier_interpolate(top, top, b, i / 31.0), 2.6, Look.ORDER, true, -1, true)


## The smoke of two moments, and how far it is between them.
func _clouds(was: Dictionary, now: Dictionary, part: float) -> void:
	var how := {}
	for h: int in was.merged(now):
		how[h] = part if not was.has(h) else (1.0 if now.has(h) else 1 - part)
	_smoke.material.set_shader_parameter("calm", 1.0 if Weather.calm else 0.0)
	if how != _smoke_now:
		_smoke_now = how
		_smoke.queue_redraw()


func _aim(a: Vector2, b: Vector2, alpha: float) -> void:
	var v := (b - a).normalized()
	draw_dashed_line(a + v * 34, b - v * 40, Color(Look.AMBER, alpha), 3.0, 9.0, true, true)
	draw_arc(b, 40, 0, TAU, 32, Color(Look.AMBER, alpha), 3.0, true)


## Under every unit first: a soft shadow, which also calms the ground around the unit.
func _shadow(p: Vector2, alpha: float) -> void:
	draw_texture_rect(Ground.glow, Rect2(p - Vector2(56, 53), Vector2(116, 116)), false, Color(0.03, 0.03, 0.02, 0.85 * alpha))


func _token(p: Vector2, t: Dictionary, alpha: float) -> void:
	if alpha > 0.5:
		_discs.append(p)
	if not t.seen:
		# A contact: something was here.
		draw_circle(p, 23, Color("d9d0b6", 0.75 * alpha), true, -1, true)
		for i in 10:
			draw_arc(p, 24, i * TAU / 10, (i + 0.55) * TAU / 10, 5, Color(Look.FOE, alpha), 3.0, true)
		if t.kind < 0:
			draw_string(Look.title, p + Vector2(-20, 11), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 32, Color(Look.FOE, alpha))
		else:
			draw_texture_rect(Look.icons[t.kind], Rect2(p - Vector2(19, 19), Vector2(38, 38)), false, Color(0.45, 0.13, 0.1, 0.9 * alpha))
		return
	_base(p, t, alpha)
	_figure(p, t, alpha)
	_status(p, t, alpha)


## A light rim around a dark one: one of the two stands out on any ground.
func _base(p: Vector2, t: Dictionary, alpha: float) -> void:
	var foe: bool = t.side == 1
	draw_circle(p, 29.0, Color(Look.FOE_LIGHT if foe else Look.MINE_LIGHT, alpha), true, -1, true)
	draw_circle(p, 27, Color(0.05, 0.05, 0.045, alpha), true, -1, true)
	draw_circle(p, 25, Color(Look.FOE if foe else Look.MINE, alpha), true, -1, true)


func _figure(p: Vector2, t: Dictionary, alpha: float) -> void:
	draw_texture_rect(Look.icons[t.kind], Rect2(p - Vector2(21, 23), Vector2(42, 42)), false, Color(1, 1, 1, alpha))


func _status(p: Vector2, t: Dictionary, alpha: float) -> void:
	var light := Look.FOE_LIGHT if t.side == 1 else Look.MINE_LIGHT
	# Strength below: ten steps.
	for i in 10:
		var a := PI * 0.86 - i * PI * 0.72 / 10
		draw_arc(p, 22, a, a - PI * 0.055, 4, Color(light, alpha * (1.0 if i < t.strength else 0.2)), 4.0, true)
	# The front.
	var f: float = -t.facing * PI / 3
	draw_arc(p, 33, f - 0.98, f + 0.98, 18, Color(0.05, 0.05, 0.045, 0.75 * alpha), 8.0, true)
	draw_arc(p, 33, f - 0.94, f + 0.94, 18, Color(light, alpha), 4.0, true)
	if t.dug:
		draw_arc(p, 38, f - 0.94, f + 0.94, 18, Color("e2cf9a", alpha), 3.0, true)
	# Suppression above.
	if t.suppression > 0:
		var share := minf(1.0, t.suppression / 12.0)
		draw_arc(p, 22, -PI / 2 - share * 0.95, -PI / 2 + share * 0.95, 16, Color(Look.AMBER, alpha), 4.0, true)


## On the unit itself: pressed down for pinned, a crack for broken. Drawn after all units, so nothing covers it.
func _sign(p: Vector2, t: Dictionary) -> void:
	if not t.seen or t.state == "Steady":
		return
	var c := p + Vector2(0, -29)
	draw_circle(c, 12, Color("1b1813"), true, -1, true)
	if t.state == "Pinned":
		draw_circle(c, 10.5, Look.AMBER, true, -1, true)
		draw_line(c + Vector2(0, -7), c + Vector2(0, 0), Look.INK, 3.0, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -1), c + Vector2(5, -1), c + Vector2(0, 4)]), Look.INK)
		draw_line(c + Vector2(-6, 6), c + Vector2(6, 6), Look.INK, 2.5, true)
	else:
		draw_circle(c, 10.5, Color("f3ecd6"), true, -1, true)
		draw_polyline(PackedVector2Array([c + Vector2(3, -9), c + Vector2(-3, -2), c + Vector2(3, 1), c + Vector2(-3, 9)]), Look.FOE, 3.0, true)
	_taken.append(Rect2(c - Vector2(9, 9), Vector2(18, 18)))


## The same in words, where there is room.
func _state(p: Vector2, t: Dictionary) -> void:
	if t.seen and t.state != "Steady" and not t.has("word"):
		_label(p, [Vector2(0, -53), Vector2(0, 40)], t.state, Look.AMBER if t.state == "Pinned" else Color("f3ecd6"), Look.INK, 15, false, [24])


func _draw_playback() -> void:
	var number := beat()
	var share := part()
	var was: Dictionary = frames[number - 1]
	var now: Dictionary = frames[number]
	var go := smoothstep(0.0, 0.5, share)
	_flag()
	_find_name_spot(_visited)
	_place_name(false)
	_arrows(plan)
	_clouds(smokes[number - 1], smokes[number], smoothstep(0.4, 0.9, share))
	var spots := {}
	var shown := {}
	for id: int in now:
		var t: Dictionary = now[id]
		var way := PackedVector2Array([at(was[id].hex if was.has(id) else t.hex)])
		for e in story:
			if e.t == "move" and e.beat == number and e.unit == id and was.has(id):
				way.append(at(e.to))
		if way.size() == 1 and was.has(id):
			way.append(at(t.hex))
		var x := go * (way.size() - 1)
		var i := mini(int(x), maxi(0, way.size() - 2))
		if t.seen and was.has(id) and was[id].seen and UnitType.all[t.kind].engine:
			Effects.trail(self, way, go, Color(look.dust))
		spots[id] = way[i].lerp(way[i + 1], x - i) if way.size() > 1 else way[0]
	for id: int in now:
		_shadow(spots[id], 1.0)
	for id: int in was:
		if not now.has(id):
			_token(at(was[id].hex), was[id], maxf(0.0, 1.0 - share * 1.4))
	for id: int in now:
		# Losses show when the shots land.
		var t: Dictionary = now[id]
		if share < 0.75 and was.has(id) and was[id].seen == t.seen:
			t = t.duplicate()
			for key: String in ["strength", "suppression", "state"]:
				t[key] = was[id][key]
			if go < 0.5:
				t.facing = was[id].facing
		_token(spots[id], t, 1.0 if was.has(id) else clampf(share * 2, 0.0, 1.0))
		shown[id] = t
	var events := story.filter(func(e: Dictionary) -> bool: return e.beat == number)
	for e: Dictionary in events:
		_draw_event(e, share, spots, now)
	_place_name(true)
	for id: int in shown:
		_sign(spots[id], shown[id])
	for e: Dictionary in events:
		_draw_words(e, share, spots, was, now)
	for id: int in shown:
		_state(spots[id], shown[id])


func _draw_event(e: Dictionary, part: float, spots: Dictionary, now: Dictionary) -> void:
	var shot := (part - 0.5) / 0.35
	match e.t:
		"fire":
			if shot < 0 or shot > 1:
				return
			var b: Vector2 = spots.get(e.target, at(e.to))
			var a := at(e.from)
			var known: bool = now.has(e.unit) and now[e.unit].seen
			lights += Effects.volley(self, now[e.unit].kind if known else -1, a, b, shot, e.unit * 7 + e.beat)
		"barrage":
			var s := (part - 0.3) / 0.5
			if s < 0 or s > 1:
				return
			lights += Effects.barrage(self, map, e.to, s)


## What an event says, over all units.
func _draw_words(e: Dictionary, part: float, spots: Dictionary, was: Dictionary, now: Dictionary) -> void:
	var paper := Color("f3ecd6")
	match e.t:
		"fire":
			var shot := (part - 0.5) / 0.35
			if e.damage > 0 and shot >= 0 and shot <= 1:
				var side := 26 if e.flank else -26
				_label(spots.get(e.target, at(e.to)) - Vector2(0, shot * 14), [Vector2(side, -26), Vector2(side * 1.8, 0)], "-%d%s" % [e.damage, " flank" if e.flank else ""], Look.FOE, paper, 17)
		"stormed", "repelled":
			if part > 0.3:
				var foe: bool = (was.get(e.unit, now.get(e.unit, {"side": 0})) as Dictionary).side == 1
				_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "Stormed" if e.t == "stormed" else "Assault fails", Look.FOE if foe else Look.MINE, paper, 17)
		"destroyed":
			if part > 0.7 and (was.has(e.unit) or now.has(e.unit)):
				_label(at(e.hex), [Vector2.ZERO], "Destroyed", Color("1b1813"), paper, 17)
		"left":
			if was.has(e.unit):
				_label(at(e.hex), [Vector2.ZERO], "Left the field", Color("1b1813"), paper, 17)
