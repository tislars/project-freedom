class_name FrontMap
extends Control
## The painted map of the campaign: regions, roads, columns and the arrows of a week. Turns touches into signals.
## It is given one side's view of the campaign, never the campaign itself.

signal tapped(id: int, region: int)  ## A column, or else a region. -1 for neither.
signal drawn(id: int, to: int, over: int, done: bool)  ## A finger drags a column to this region, last over that one.
signal played

const WIDE := 1600.0
const CARD := 66.0  ## Height of a column, enough for a finger.
const CELL := 54.0  ## Width per unit.
const PAD := 8.0
const APART := 18.0  ## Between rows of columns, with room for a note.
const ROW := 480.0  ## Columns next to each other in one region.
const NEAR := 235.0  ## A finger this close to a village means that region.
const MARCH := 2.6  ## Seconds that the arrows of a week move.
const PAPER := Color("d9d0b6", 0.9)

static var _land: BattleMap
static var _data: Dictionary

var view: Front
var orders: Dictionary = {}  ## Your column id to the regions on its way.
var tip: Dictionary = {}  ## What the radio post heard.
var selected: int = -1
var region: int = -1  ## The region that is lit up.
var planning: bool = false
var clock: float = -1.0
var _places: PackedVector2Array = []
var _roads: Dictionary = {}  ## Vector2i(a, b) to a line, a < b.
var _cards: Dictionary = {}  ## Column id to {rect, column, late}.
var _before: Front
var _was: Dictionary = {}
var _held: int = -1
var _down := Vector2.ZERO
var _finger := Vector2.ZERO
var _dragging: bool = false
var _to: int = -1
var _over: int = -1
var _pulse: float = 0.0


func _ready() -> void:
	if _land == null:
		_data = Battle.load_data("theatre")
		_land = BattleMap.new(_data.rows)
	size = get_viewport_rect().size
	var ground := Ground.new()
	ground.map = _land
	ground.places = _data.places
	ground.look = Conditions.named("summer").look
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	var zoom := WIDE / ((_land.width + 0.5) * Ground.W)
	var left := (size.x - WIDE) / 2
	ground.scale = Vector2.ONE * zoom
	ground.position.x = left
	add_child(ground)
	ground.build(Rect2(-left / zoom, 0, size.x / zoom, size.y / zoom))
	var top := Control.new()
	top.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.draw.connect(_draw_on.bind(top))
	add_child(top)
	draw.connect(top.queue_redraw)
	var spot := func(h: int) -> Vector2: return ground.position + Ground.centre(h, _land.width) * zoom
	for p: Dictionary in _data.places:
		_places.append(spot.call(_land.at(int(p.hexes[0][0]), int(p.hexes[0][1]))))
	for a in view.holders.size():
		for b in view.links(a):
			if a < b:
				_roads[Vector2i(a, b)] = Look.smooth(PackedVector2Array(_road(a, b).map(spot)))


func _village(r: int) -> int:
	var h: Array = _data.places[r].hexes[0]
	return _land.at(int(h[0]), int(h[1]))


## The hexes of the painted road between two villages.
func _road(a: int, b: int) -> Array:
	var others := range(_data.places.size()).filter(func(r: int) -> bool: return r != a and r != b).map(_village)
	var before := {_village(a): -1}
	var queue := [_village(a)]
	for h: int in queue:  # Grows while it is walked through.
		for to in _land.near.slice(h * 6, h * 6 + 6):
			if to >= 0 and not before.has(to) and _land.kinds[to] in ["=", "b", "v"] and not to in others:
				before[to] = h
				queue.append(to)
	var way := []
	var at := _village(b)
	while at >= 0:
		way.push_front(at)
		at = before.get(at, -1)
	return way


func place(r: int) -> Vector2:
	return _places[r]


func card(id: int) -> Rect2:
	return _cards[id].rect if _cards.has(id) else Rect2()


## Shows this view. Call it after every change.
func refresh(new_view: Front) -> void:
	view = new_view
	_cards = _lay_out(view)
	queue_redraw()


## Your columns below a village, the enemy's above it. Those that come later wait at the railhead.
func _lay_out(v: Front) -> Dictionary:
	var all := {}
	for r in v.holders.size():
		for side in 2:
			var list: Array = v.columns_in(r, side).map(func(c: Dictionary) -> Array: return [c, false])
			if r == v.railhead(side):
				list.append_array(v.away.filter(func(c: Dictionary) -> bool: return c.side == side).map(func(c: Dictionary) -> Array: return [c, true]))
			var rows: Array[Array] = [[]]
			var wide := 0.0
			for item: Array in list:
				var w: float = (item[0].units as Array).size() * CELL + PAD * 2
				if wide > 0 and wide + w > ROW:
					rows.append([])
					wide = 0
				rows[-1].append([item, w])
				wide += w + PAD
			for i in rows.size():
				var line: float = rows[i].reduce(func(sum: float, x: Array) -> float: return sum + x[1] + PAD, -PAD)
				var x := clampf(_places[r].x - line / 2, 14, maxf(14, size.x - 14 - line))
				var y := _places[r].y + (46 + i * (CARD + APART) if side == 0 else -62 - CARD - i * (CARD + APART))
				for item: Array in rows[i]:
					all[item[0][0].id] = {"rect": Rect2(x, y, item[1], CARD), "column": item[0][0], "late": item[0][1]}
					x += item[1] + PAD
	return all


## Moves all columns from where they were to where they are. Only what is in both views moves: the rest fades.
func play(before: Front, after: Front) -> void:
	_before = before
	_was = _lay_out(before)
	refresh(after)
	tip = {}
	selected = -1
	region = -1
	clock = 0.0


func _process(delta: float) -> void:
	if clock >= 0:
		clock += delta
		queue_redraw()
		if clock > MARCH:
			clock = -1.0
			orders = {}
			played.emit()
	elif not view.fights.is_empty():
		_pulse += delta
		queue_redraw()


# --- Touches ---


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = e.position
			_held = _card_at(e.position)
			_dragging = false
			_to = -1
			_over = -1
		elif _dragging:
			_dragging = false
			drawn.emit(_held, _to, _over, true)
			queue_redraw()
		else:
			tapped.emit(_card_at(e.position), region_at(e.position))
	elif e is InputEventMouseMotion and _held >= 0 and planning and _mine(_held) and (_dragging or e.position.distance_to(_down) > Board.SLOP) and e.button_mask != 0:
		_dragging = true
		_finger = e.position
		var r := region_at(e.position)
		if r != _to:
			if _to >= 0:
				_over = _to
			_to = r
		drawn.emit(_held, _to, _over, false)
		queue_redraw()


func _mine(id: int) -> bool:
	return _cards.has(id) and not _cards[id].late and _cards[id].column.side == 0


func _card_at(p: Vector2) -> int:
	for id: int in _cards:
		if (_cards[id].rect as Rect2).has_point(p):
			return id
	return -1


func region_at(p: Vector2) -> int:
	var best := -1
	for r in _places.size():
		if p.distance_to(_places[r]) < NEAR and (best < 0 or p.distance_to(_places[r]) < p.distance_to(_places[best])):
			best = r
	return best


# --- Drawing ---


func _draw_on(on: Control) -> void:
	var now := _before if clock >= 0 else view
	var part := smoothstep(0.15, 0.9, clock / MARCH) if clock >= 0 else 0.0
	_draw_roads(on, now)
	if clock < 0:
		_draw_cards(on, 1)
	_draw_arrows(on, part)
	for r in _places.size():
		_draw_region(on, r, now)
	if clock >= 0:
		for id: int in _was.merged(_cards):
			if _was.has(id) and _cards.has(id):
				var from: Rect2 = _was[id].rect
				var way := _way(id, _was, orders.get(id, PackedInt32Array()), (_cards[id].rect as Rect2).get_center())
				_draw_card(on, Rect2(_along(way, part) - from.size / 2, from.size), _was[id], now, 1.0)
			elif _was.has(id):
				_draw_card(on, _was[id].rect, _was[id], now, 1.0 - part)
			else:
				_draw_card(on, _cards[id].rect, _cards[id], view, part)
		return
	_draw_cards(on, 0)
	for r in view.fights:
		_draw_fight(on, _places[r] - Vector2(Look.title.get_string_size(view.region_name(r).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x / 2 + 42, 0), r == region)


## The enemy's lie under the arrows, so you see where an arrow ends, and yours on top.
func _draw_cards(on: Control, side: int) -> void:
	for id: int in _cards:
		if _cards[id].column.side == side:
			_draw_card(on, _cards[id].rect, _cards[id], view, 1.0)


## Supply runs over the roads between regions that a side has linked to its railhead.
func _draw_roads(on: Control, now: Front) -> void:
	var safe := [now.supplied(0), now.supplied(1)]
	for key: Vector2i in _roads:
		var line: PackedVector2Array = _roads[key]
		var side := 0 if key.x in safe[0] and key.y in safe[0] else (1 if key.x in safe[1] and key.y in safe[1] else -1)
		if side < 0:
			for i in range(0, line.size() - 2, 6):
				on.draw_polyline(line.slice(i, mini(i + 4, line.size())), Color(Look.INK, 0.4), 4.0, true)
			continue
		on.draw_polyline(line, Color(0, 0, 0, 0.3), 9.0, true)
		on.draw_polyline(line, Look.MINE.lightened(0.25) if side == 0 else Look.FOE.lightened(0.12), 5.0, true)


func _draw_region(on: Control, r: int, now: Front) -> void:
	var p := _places[r]
	var holder := now.holders[r]
	var colour: Color = [Look.INK, Look.MINE, Look.FOE][holder + 1]
	if r == region:
		on.draw_circle(p, 78, Color(Look.ORDER, 0.22), true, -1, true)
		on.draw_circle(p, 78, Color(Look.ORDER, 0.9), false, 3.0, true)
	if holder >= 0:
		var pole := p + Vector2(34, -48)
		on.draw_line(pole, pole + Vector2(0, 36), Color("1b1813"), 3.0, true)
		on.draw_colored_polygon(PackedVector2Array([pole, pole + Vector2(27, 8), pole + Vector2(0, 17)]) if holder == 0 else PackedVector2Array([pole, pole + Vector2(25, 0), pole + Vector2(18, 8), pole + Vector2(25, 16), pole + Vector2(0, 16)]), colour)
	var text := now.region_name(r).to_upper()
	on.draw_string_outline(Look.title, p + Vector2(-150, 14), text, HORIZONTAL_ALIGNMENT_CENTER, 300, 27, 8, Color("1d1a10", 0.8))
	on.draw_string(Look.title, p + Vector2(-150, 14), text, HORIZONTAL_ALIGNMENT_CENTER, 300, 27, Color("f4ecd4"))
	Look.tag(on, p + Vector2(0, 34), about(now, r), colour, Color("f3ecd6"), 17)


## What a region is, and whose.
static func about(f: Front, r: int) -> String:
	var whose: String = ["nobody's", "yours", "the enemy's"][f.holders[r] + 1]
	for side in 2:
		if r == f.railhead(side):
			return "%s railhead%s" % [["Your", "Enemy"][side], "" if f.holders[r] == side else ", " + whose]
	if f.data.regions[r].has("prize"):
		return "%s, %s" % [{"railway": "Railway", "radio": "Radio post"}[f.data.regions[r].prize], whose]
	return whose.capitalize() if f.holders[r] != 1 else "The enemy's"


func _way(id: int, cards: Dictionary, path: PackedInt32Array, end: Vector2) -> PackedVector2Array:
	var way := PackedVector2Array([(cards[id].rect as Rect2).get_center()])
	for r in path.slice(0, -1):
		way.append(_places[r])
	way.append(end)
	return way


static func _along(way: PackedVector2Array, part: float) -> Vector2:
	var whole := 0.0
	for i in way.size() - 1:
		whole += way[i].distance_to(way[i + 1])
	var left := whole * part
	for i in way.size() - 1:
		var step := way[i].distance_to(way[i + 1])
		if left <= step and step > 0:
			return way[i].lerp(way[i + 1], left / step)
		left -= step
	return way[-1]


func _draw_arrows(on: Control, part: float) -> void:
	if clock >= 0:
		for id: int in _was:
			if _cards.has(id) and _was[id].column.at != _cards[id].column.at:
				var foe: bool = _was[id].column.side == 1
				var path: PackedInt32Array = orders.get(id, PackedInt32Array())
				Look.arrow(on, _way(id, _was, path, (_cards[id].rect as Rect2).get_center()), Color(Look.FOE_LIGHT if foe else Look.ORDER, 1.0 - part * 0.6), 8.0)
		return
	if not tip.is_empty() and not (tip.path as PackedInt32Array).is_empty():
		var way := PackedVector2Array([_places[tip.at] + Vector2(0, -30)])
		for r: int in tip.path:
			way.append(_places[r] + Vector2(0, -30))
		way[-1] = way[-1].move_toward(way[-2], 60)
		Look.arrow(on, way, Color("e0705c"), 9.0, true)
	for id: int in _cards:
		if not _mine(id) or (_dragging and id == _held):
			continue
		if orders.has(id):
			_draw_order(on, id, orders[id])
	if _dragging:
		if _to >= 0 and orders.has(_held) and orders[_held][-1] == _to:
			_draw_order(on, _held, orders[_held])
		elif _to != _cards[_held].column.at:
			Look.arrow(on, PackedVector2Array([(_cards[_held].rect as Rect2).get_center(), _finger]), Color(Look.ORDER, 0.5), 7.0, true)


func _draw_order(on: Control, id: int, path: PackedInt32Array) -> void:
	var goal := _places[path[-1]]
	var way := _way(id, _cards, path, goal)
	way[-1] = goal.move_toward(way[-2], 66)
	Look.arrow(on, way, Look.ORDER, 11.0 if id == selected else 8.0)


func _draw_card(on: Control, r: Rect2, c: Dictionary, now: Front, alpha: float) -> void:
	var column: Dictionary = c.column
	var ink := Look.MINE if column.side == 0 else Look.FOE
	if c.late:
		alpha *= 0.6
	on.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.3 * alpha))
	on.draw_rect(r, Color(PAPER, PAPER.a * alpha))
	on.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), Color(ink, alpha))
	on.draw_rect(r, Color(Color.WHITE if column.id == selected else ink, alpha), false, 4.0 if column.id == selected else 2.0)
	for i in (column.units as Array).size():
		var u: Array = column.units[i]
		var p := r.position + Vector2(PAD + CELL * (i + 0.5) + 2, 27)
		on.draw_set_transform(p, 0, Vector2.ONE * 0.92)
		Miniatures.draw(on, Vector2.ZERO, UnitType.index(u[0]), column.side, "stand", 0 if column.side == 0 else 3, alpha)
		on.draw_set_transform(Vector2.ZERO)
		on.draw_string(Look.body, p + Vector2(-CELL / 2, 35), str(int(u[2])), HORIZONTAL_ALIGNMENT_CENTER, CELL, 18, Color(Look.INK, alpha))
	var note := ""
	if c.late:
		note = ("Prisoners" if column.caught > 0 else "Reserves") + (", week %d" % (int(column.back) + 1) if column.back < int(now.data.weeks) else "")
	elif not column.at in now.fights and not column.at in now.supplied(column.side):
		note = "No supply"
	if note != "":
		Look.tag(on, Vector2(r.get_center().x, r.end.y + 8), note, Color(Look.AMBER, alpha) if not c.late else Color("1b1813", alpha), Color(Look.INK if not c.late else Color("f3ecd6"), alpha), 15)


## Two crossed swords where a battle has to be fought.
func _draw_fight(on: Control, p: Vector2, lit: bool) -> void:
	var grow := 30.0 + 3.0 * sin(_pulse * 4.0)
	on.draw_circle(p, grow, Color("1b1813"), true, -1, true)
	on.draw_circle(p, grow - 3, Look.AMBER if lit else Look.PAPER, true, -1, true)
	for side: float in [-1.0, 1.0]:
		var v := Vector2(side, -1).normalized()
		on.draw_line(p - v * 17, p + v * 19, Look.INK, 5.0, true)
		on.draw_line(p - v * 9 + v.orthogonal() * 8, p - v * 9 - v.orthogonal() * 8, Look.INK, 4.0, true)
