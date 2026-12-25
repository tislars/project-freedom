class_name Board
extends Control
## The map with units and orders on it, and the playback of a turn. Turns touches into signals.
## It draws what it is given: only what the player may know.

signal tapped(hex: int, offset: Vector2)
signal drawn(from: int, path: PackedInt32Array, done: bool)
signal laid(path: PackedInt32Array)  ## A finger went over these hexes to lay a fire lane.
signal slid(from: Vector2, to: Vector2, done: bool)  ## One finger moves the map, in places on the screen.

const SLOP := 16.0  ## Screen pixels, 2.4 mm: a finger that moves less is a tap.
const EDGE := 80.0  ## Screen pixels: an arrow this close to the edge pulls a large map along.
const PULL := 420.0  ## Screen pixels per second at most, about six hexes.
const LONGEST := 12.0  ## Seconds a turn may take at most.
const QUIET := 0.35  ## A beat in which nothing happens.
const WALK := 0.8
const SHOT := 0.9  ## One volley, from the muzzle to the target. It hits at LANDS of that.
const LANDS := 0.25
const APART := 0.26  ## Between volleys at the same target.
const SHELLING := 1.2
const SHELLS := ["barrage", "smoke", "strike", "blast"]  ## What takes that long.
const SIGNAL := 1.3  ## A light goes up.
const RADIO := 1.0  ## Someone is heard on the radio, halfway the turn.
const SLOWING := 1.2  ## The last seconds before a turn that stops halfway.
const BLAST := 1.6  ## A bridge goes up.
const LEAVING := 1.4  ## Units go out over an exit.
const SHUT := 2  ## Hexes around the middle of where the way home is closed.
const FACE := Vector2(-24, 20)  ## Where the portrait of a specialist sits on the base of a unit.
const FACE_SIZE := 15.0
const PAUSE := 0.55  ## After an important moment.

var map: BattleMap
var look: Dictionary  ## The light and weather of the battle.
var tokens: Dictionary = {}  ## Id to {side, kind, hex, facing, strength, suppression, state, dug, cut, seen, age, on, rider, skills}.
var arrows: Array[Dictionary] = []  ## {path, colour, width, dashed}
var ghosts: Array[Dictionary] = []
var notes: Array[Dictionary] = []  ## {hex, text, foe, below}
var shells: Array[Dictionary] = []  ## {from, to, beat, smoke}
var signals: Array[Dictionary] = []  ## {line, hexes}: who waits for whose signal and for what, and the area it is about.
var aims: Array[Dictionary] = []  ## {from, to, strong}: who was told to fire at whom.
var flights: Array[Dictionary] = []  ## {way, hexes, next}: the line of a plane of the player, what it strikes, and whether that is next turn.
var lining: bool = false  ## A drag from any hex draws the line of a plane.
var lanes: Array[Dictionary] = []  ## {from, path, side}: the fire lanes the player knows of.
var laning: bool = false  ## A finger over the lit hexes lays a fire lane.
var longest: int = FireLane.LENGTH  ## Of the lane that the finger lays.
var trenches := PackedInt32Array()  ## The hexes of trenches that units of the player left, ready for others.
var smoke: Dictionary = {}  ## Hexes with smoke now.
var bridges: PackedInt32Array  ## Built during the battle.
var wreck: int = -1  ## The bridge that was blown up.
var charge: Dictionary = {}  ## {hex, text}: the charge of the player that is still there.
var acting: bool = false  ## The hexes that light up are for the act of a specialist.
var fords := PackedInt32Array()  ## Where foot units of the player can wade this turn.
var wades: Array = []  ## For every frame of the playback, the fords that the player can see.
var sites: PackedInt32Array  ## Where a bridge will be built.
var entries: Array[Dictionary] = []  ## {hexes, side, text}: where units come in later.
var caches: Array[Dictionary] = []  ## {hex, seen}: supplies for whoever comes first.
var marks: Array[Dictionary] = []  ## {hex, state, text, side}: the side objectives of the telegram. state is ?, real or crossed.
var guns: Dictionary = {}  ## Hex to the empty gun there: {kind, facing, seen}.
var plan: Array[Dictionary] = []  ## Arrows to show during the playback: what the enemy wanted.
var lead: float = 0.0  ## Seconds to look at that plan before the first beat.
var lights: Array = []  ## Flashes of this moment: [place, radius, colour].
var sight: PackedByteArray  ## Per hex, 1 where the player sees the ground now. Empty: everywhere.
var sights: Array[PackedByteArray] = []  ## The same for every frame of the playback.
var smokes: Array[Dictionary] = []  ## Smoke for every frame of the playback.
var depots: Array = []  ## The hexes with a supply cache for every frame of the playback, as far as the player knows.
var lying: Array[Dictionary] = []  ## {id, hex, side, turns}: survivors of units that are lost.
var litters: Array = []  ## The same for every frame of the playback.
var empties: Array = []  ## The same guns for every frame of the playback.
var way_home := PackedInt32Array()  ## The way back of the selected unit.
var shut := PackedInt32Array()  ## Around where the way of units of the player is closed.
var selected: int = -1
var turning: bool = false  ## Show the handles to turn the selected unit.
var reach: Dictionary = {}  ## Hexes to light up.
var pale := PackedInt32Array()  ## What the selected enemy sees, or where it can be by now.
var eyes := PackedInt32Array()  ## Steps of the selected unit that an enemy sees.
var planning: bool = true
var blocked: bool = false  ## Two fingers are moving the map.
var large: bool = false  ## The map doesn't fit on the screen at the size to give orders on.
var movable: bool:  ## A finger moves the map: always on a large one, and on a normal one when zoomed in.
	get:
		return large or get_global_transform().get_scale().x > 1.001
var places: Array[PackedInt32Array] = []  ## The hexes of each place.
var names: PackedStringArray = []
var owners: PackedInt32Array  ## The side that holds each place.

var frames: Array[Dictionary] = []
var story: Array[Dictionary] = []
var clock: float = -1.0
var running: bool = false
var halting: bool = false  ## The playback slows down at its end, because the turn stops there.
var surprises: Array[Dictionary] = []  ## {hex, text}: what the player didn't expect in a stopped turn.
var _beats: Array[Dictionary] = []  ## When things happen in each beat, in seconds. See _schedule.
var _press: int = -1
var _press_at: Vector2
var _path: PackedInt32Array
var _dragging: bool = false
var _down: bool = false
var _down_at: Vector2  ## On the screen.
var _finger: Vector2  ## On the screen, while it draws an arrow.
var _nearest: Vector4  ## Per edge of the screen, how close an arrow has to come to pull the map along.
var _pulled: bool = false
var _sliding: bool = false
var _may_order: bool = false  ## A finger that came down during the playback never gives an order.
var _taken: Array[Rect2] = []  ## Where there is a label already.
var _discs: PackedVector2Array  ## The units a label should not cover.
var _names_at: PackedVector2Array  ## The middle of each place name.
var _names_free: PackedByteArray  ## 1 for a name with a free spot.
var _visited: Array = []  ## Every hex with a unit on it during the playback.
var _name_for: Array = []  ## The hexes the place names were put clear of.
var _smoke: Control  ## Under the units and orders.
var _grid: Control  ## The hexes, over the smoke. Drawn once, because there are many.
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
	_grid = Control.new()
	_grid.show_behind_parent = true
	_grid.size = size
	_grid.mouse_filter = MOUSE_FILTER_IGNORE
	_grid.draw.connect(func() -> void:
		var lines := Triangles.new()
		for h in map.count:
			lines.outline(Ground.hex_shape(at(h)), at(h), 0.0, Color("f4ecd4", 0.13))
		lines.draw(_grid))
	add_child(_grid)


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func at(h: int) -> Vector2:
	return Ground.centre(h, map.width)


func token_at(h: int) -> int:
	for id: int in tokens:
		if tokens[id].hex == h and tokens[id].get("on", -1) < 0:
			return id
	return -1


# --- Touch ---


func _gui_input(e: InputEvent) -> void:
	if blocked:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var place := get_global_transform() * (e.position as Vector2)
		if e.pressed:
			_down = true
			_down_at = place
			_sliding = false
			_may_order = planning
			_press = Ground.hex_at(e.position, map)
			_press_at = e.position
			_path = PackedInt32Array()
			_dragging = false
			_pulled = false
			_nearest = _to_edges(place) - Vector4.ONE * SLOP * 1.5
		elif _down:
			if _sliding:
				slid.emit(_down_at, place, true)
			elif _dragging and laning:
				laid.emit(_path)
			elif _dragging:
				drawn.emit(_press, _path, true)
				if _pulled:
					slid.emit(place, place, true)
			elif _press >= 0 and _may_order and planning:
				tapped.emit(_press, e.position - at(_press))
			_down = false
			_press = -1
			_sliding = false
	elif e is InputEventMouseMotion and _down and _may_order and _lanes_from(_press):
		_lay_to(e.position)
	elif e is InputEventMouseMotion and _down:
		if not _dragging and movable and not _orders_from(_press):
			var place := get_global_transform() * (e.position as Vector2)
			if not _sliding and place.distance_to(_down_at) >= SLOP:
				_sliding = true
				_down_at = _down_at.move_toward(place, SLOP)
			if _sliding:
				slid.emit(_down_at, place, false)
				_down_at = place
			return
		if not _may_order or _press < 0:
			return
		_finger = get_global_transform() * (e.position as Vector2)
		_draw_to(_tip())


## How far a place on the screen is from each edge: left, top, right, and the bar at the bottom.
func _to_edges(p: Vector2) -> Vector4:
	var room := get_viewport_rect().size - Vector2(0, Lens.BAR)
	return Vector4(p.x, p.y, room.x - p.x, room.y - p.y)


## Where on the map the finger draws. On a large map an arrow never ends out of view under the bar.
func _tip() -> Vector2:
	var p := _finger
	if large:
		p.y = minf(p.y, get_viewport_rect().size.y - Lens.BAR)
	return get_global_transform().affine_inverse() * p


## Draws the arrow on to where the finger is on the map.
func _draw_to(p: Vector2) -> void:
	var h := Ground.hex_at(p, map)
	if h < 0 or (not _dragging and (h == _press or p.distance_to(_press_at) < 24)):
		return
	if token_at(_press) < 0 and not lining:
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


## Does a drag from this hex lay a fire lane? From the gun too, because that is how other orders start.
func _lanes_from(h: int) -> bool:
	return laning and (reach.has(h) or (tokens.has(selected) and tokens[selected].hex == h))


## Adds the hexes under the finger to the lane, up to its length. Going back shortens it.
func _lay_to(p: Vector2) -> void:
	if not _dragging:
		if p.distance_to(_press_at) < 24:
			return
		_dragging = true
		if reach.has(_press):
			_path.append(_press)
	var from := at(_path[-1]) if not _path.is_empty() else _press_at
	var steps := ceili(from.distance_to(p) / (Ground.W / 4))
	for s in range(1, steps + 1):
		var h := Ground.hex_at(from.lerp(p, float(s) / steps), map)
		if h in _path:
			_path = _path.slice(0, _path.find(h) + 1)
		elif reach.has(h) and _path.size() < longest and (_path.is_empty() or map.gap(_path[-1], h) == 1):
			_path.append(h)
	queue_redraw()


## Moves a large map along while the finger holds an arrow near the edge of the screen, and draws the arrow on.
func _pull(delta: float) -> void:
	var away := _to_edges(_finger)
	var speed := Vector4.ZERO
	for i in 4:
		# A unit can stand near the edge already, so the finger has to come closer to it first.
		_nearest[i] = minf(EDGE, maxf(_nearest[i], away[i] - SLOP * 1.5))
		if away[i] < _nearest[i]:
			speed[i] = PULL * clampf(0.3 + 0.7 * (_nearest[i] - away[i]) / (EDGE * 0.6), 0.0, 1.0)
	var step := Vector2(speed.x - speed.z, speed.y - speed.w) * delta
	if step == Vector2.ZERO:
		return
	_pulled = true
	slid.emit(_finger, _finger + step, false)
	_draw_to(_tip())


## Does a drag from this hex give an order while zoomed in, or does it move the map? Only the selected unit takes
## one, because an accidental order replaces the old one.
func _orders_from(h: int) -> bool:
	var id := token_at(h) if h >= 0 else -1
	return _may_order and (lining or (id >= 0 and id == selected))


## On a large map the land around the hexes takes touches too, so you can move the map there.
func _has_point(p: Vector2) -> bool:
	return large or Rect2(Vector2.ZERO, size).has_point(p)


## Forgets the touch that was going on. Says whether it was drawing an arrow.
func let_go() -> bool:
	var was := _press >= 0 and _dragging
	_press = -1
	_dragging = false
	_down = false
	_sliding = false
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
	_beats = []
	for n in range(1, frames.size()):
		_beats.append(_schedule(n))
	var last := _beats.back() as Dictionary
	last.length += 0.5
	var all := 0.0
	for b in _beats:
		all += b.length
	var pace := minf(1.0, LONGEST / all)
	var from := 0.0
	for b in _beats:
		b.pace = pace
		b.from = from
		from += b.length * pace


## Puts what happens in a beat one after the other: moving, shells, then volleys, target by target. Each
## event gets its own start and length. By the rules it all happens at once, so this is only for the eye.
## It may only depend on what the player sees: a longer beat would give away a hidden enemy.
func _schedule(n: int) -> Dictionary:
	var was: Dictionary = frames[n - 1]
	var now: Dictionary = frames[n]
	var b := {"events": [] as Array[Dictionary], "hits": {}, "done": {}, "walk": 0.0}
	for e in story:
		if e.beat == n:
			b.events.append(e)
	var t := 0.0
	if now.keys().any(func(id: int) -> bool: return not was.has(id) or was[id].hex != now[id].hex):
		b.walk = WALK
		t = WALK
	for e: Dictionary in b.events:
		if e.t in ["stormed", "repelled"]:
			e.start = WALK * 0.5
			t = WALK + PAUSE
			b.done[e.target if e.t == "stormed" else e.unit] = e.start
	for e: Dictionary in b.events:
		if e.t in SHELLS:
			e.start = t
			e.length = SHELLING if e.t != "blast" else BLAST
			for id: int in now.keys() + was.keys():
				var u: Dictionary = now.get(id, was.get(id))
				if e.t in ["barrage", "blast"] and u.seen and map.gap(u.hex, e.to) <= 1:
					b.hits[id] = [{"at": t + (SHELLING * 0.45 if e.t == "barrage" else 0.1), "damage": 0, "shells": "shells" if e.t == "barrage" else "the blast"}]
				elif e.t == "strike" and u.seen and u.hex in e.hexes:
					b.hits[id] = [{"at": t + SHELLING * 0.45, "damage": 0, "shells": "a plane"}]
	if b.events.any(func(e: Dictionary) -> bool: return e.t in SHELLS):
		t += SHELLING
	var targets := {}
	for e: Dictionary in b.events:
		if e.t == "fire":
			targets[e.target] = targets.get(e.target, []) + [e]
	for e: Dictionary in b.events:
		if e.t == "lane":
			e.start = t
			e.length = SHOT
			for id: int in e.hits:
				if now.has(id) and now[id].seen:
					b.hits[id] = b.hits.get(id, []) + [{"at": t + SHOT * LANDS, "damage": 0}]
	if b.events.any(func(e: Dictionary) -> bool: return e.t == "lane"):
		t += SHOT
	for id: int in targets:
		for e: Dictionary in targets[id]:
			e.start = t
			e.length = SHOT
			b.hits[id] = b.hits.get(id, []) + [{"at": t + SHOT * LANDS, "damage": e.damage, "flank": e.flank}]
			t += APART
		t += APART / 2 + (PAUSE if _matters(id, n) else 0.0)
	for id: int in b.hits:
		b.done[id] = b.hits[id].back().at
		for x: int in now:
			if was.has(x) and was[x].get("on", -1) == id and now[x].suppression > was[x].suppression:
				b.done[x] = b.done[id]
		if not targets.has(id) and _matters(id, n):
			t = maxf(t, b.done[id] + PAUSE)
	for e: Dictionary in b.events:
		if e.t in ["state", "destroyed", "left"]:
			e.start = b.done.get(e.unit, WALK * 0.5)
	b.settled = maxf(b.walk, b.done.values().max() if not b.done.is_empty() else 0.0)
	if b.events.any(func(e: Dictionary) -> bool: return e.t in SHELLS):
		b.settled = maxf(b.settled, SHELLING * 0.45 + b.walk)
	for e: Dictionary in b.events:
		if e.has("length"):
			t = maxf(t, e.start + e.length)
	for e: Dictionary in b.events:
		if e.t == "signal":
			e.start = maxf(t, b.settled)
			e.length = SIGNAL
	if b.events.any(func(e: Dictionary) -> bool: return e.t == "signal"):
		t = maxf(t, b.settled) + SIGNAL
	for e: Dictionary in b.events:
		if e.t == "radio":
			e.start = maxf(t, b.settled)
	if b.events.any(func(e: Dictionary) -> bool: return e.t == "radio"):
		t = maxf(t, b.settled) + RADIO
	# Units leave the map after everything else, at the end of the turn.
	for e: Dictionary in b.events:
		if (e.t in ["out", "surrender"] and now.has(e.unit) and now[e.unit].seen) or e.has("token") or e.t in ["manned", "prize", "picked_up", "captured", "officer"]:
			e.start = maxf(t, b.settled)
		elif (e.t == "cache" and e.has("side")) or e.t in ["found", "pulled", "papers"]:
			e.start = b.walk
	if b.events.any(func(e: Dictionary) -> bool: return e.t in ["out", "arrive", "surrender", "manned", "prize", "picked_up", "captured", "officer"] and e.has("start")):
		t = maxf(t, b.settled) + LEAVING
	elif b.events.any(func(e: Dictionary) -> bool: return e.t in ["cache", "found", "pulled", "papers"] and e.has("start")):
		t = maxf(t, b.walk + LEAVING)
	if b.events.any(func(e: Dictionary) -> bool: return e.t == "flight"):
		t = maxf(t, WALK)
	b.length = maxf(t, b.settled) + 0.15 if t > 0 else QUIET
	b.settled = maxf(b.settled, b.length * 0.5)
	return b


## Does this unit become pinned or broken on this beat, or is it lost, and does the player see that?
func _matters(id: int, n: int) -> bool:
	var was: Dictionary = frames[n - 1].get(id, {})
	var now: Dictionary = frames[n].get(id, {})
	if not (was.get("seen", false) or now.get("seen", false)):
		return false
	return now.is_empty() or (now.state != "Steady" and now.state != was.get("state", "Steady"))


func length() -> float:
	return lead + (_beats[-1].from + _beats[-1].length * _beats[-1].pace if not _beats.is_empty() else 0.0)


## The second at which everything in this beat has landed.
func after_moves(n: int) -> float:
	return lead + _beats[n - 1].from + _beats[n - 1].settled * _beats[n - 1].pace


## The beat that is playing.
func beat() -> int:
	var n := 1
	while n < _beats.size() and clock - lead >= _beats[n].from:
		n += 1
	return n


## The seconds since that beat began, at the speed _schedule counts in.
func moment() -> float:
	var b := _beats[beat() - 1]
	return clampf((clock - lead - b.from) / b.pace, 0.0, b.length)


## How far that beat is, 0 to 1. After 0.6 everything has landed, so its traces are there.
func part() -> float:
	var b := _beats[beat() - 1]
	var t := moment()
	return 0.6 * t / b.settled if t <= b.settled else 0.6 + 0.4 * (t - b.settled) / maxf(0.01, b.length - b.settled)


func _process(delta: float) -> void:
	_grid.visible = planning
	if clock >= 0 and running:
		clock += delta * (clampf((length() - clock) / SLOWING, 0.25, 1.0) if halting else 1.0)
		queue_redraw()
	if large and _down and _dragging and not laning:
		_pull(delta)


## Everything that the player sees happen in this turn, as a part of the map. Only that: anything more would
## point at a hidden enemy.
func action() -> Rect2:
	var hexes := {}
	for n in range(1, frames.size()):
		var was: Dictionary = frames[n - 1]
		var now: Dictionary = frames[n]
		for id: int in now:
			if not was.has(id) or ["hex", "strength", "suppression"].any(func(key: String) -> bool: return was[id][key] != now[id][key]):
				hexes[now[id].hex] = true
				hexes[was.get(id, now[id]).hex] = true
		for e in story:
			if e.beat == n and e.t == "lane":
				for h: int in e.path:
					hexes[h] = true
				if now.has(e.unit) and now[e.unit].seen:
					hexes[e.from] = true
			if e.beat == n and e.t in ["fire", "barrage", "smoke", "signal", "blast", "manned", "picked_up", "officer"]:
				hexes[e.get("to", e.get("hex", -1))] = true
				if e.t == "fire" and now.has(e.unit) and now[e.unit].seen:
					hexes[e.from] = true
			elif e.beat == n and e.t == "strike":
				for h: int in e.hexes:
					hexes[h] = true
	hexes.erase(-1)
	if hexes.is_empty():
		return Rect2()
	var part := Rect2(at(hexes.keys()[0]), Vector2.ZERO)
	for h: int in hexes:
		part = part.expand(at(h))
	return part.grow(Ground.W * 1.5)


# --- Drawing ---


func _draw() -> void:
	if map == null:
		return
	lights = []
	_taken = []
	_discs = []
	if wreck >= 0 and _is_wrecked():
		Ground.draw_wreck(self, at(wreck))
	for h in bridges:
		Ground.draw_bridge(self, at(h))
	if clock >= 0:
		_draw_playback()
		return
	for h in pale:
		draw_colored_polygon(Ground.hex_shape(at(h)), Color("fff0c0", 0.34))
	for h: int in reach:
		draw_colored_polygon(Ground.hex_shape(at(h)), Color("dfe7e8", 0.32 if laning else 0.16))
		if acting:
			draw_polyline(_closed(Ground.hex_shape(at(h), 3)), Look.ORDER, 3.0, true)
	_shut_areas()
	for s in shells:
		for h in map.count:
			if map.gap(h, s.to) <= 1:
				draw_colored_polygon(Ground.hex_shape(at(h), 2), Color(0.85, 0.86, 0.84, 0.4) if s.smoke else Color(Look.FOE, 0.28))
	for h in fords:
		_ford(at(h))
	for l in lanes:
		_lane(l.path, Look.FOE_LIGHT if l.side == 1 else Look.AMBER, l.from)
	if laning and _dragging:
		_lane(_path, Look.AMBER)
	for s in signals:
		for h: int in s.hexes:
			draw_colored_polygon(Ground.hex_shape(at(h), 2), Color(Look.FLARE, 0.3))
	for f in flights:
		for h: int in f.hexes:
			draw_colored_polygon(Ground.hex_shape(at(h), 2), Color(Look.FOE, 0.28))
	for h in sites:
		Ground.draw_bridge(self, at(h), 0.5)
		draw_polyline(_closed(Ground.hex_shape(at(h), 3)), Look.ORDER, 3.0, true)
	_entries()
	_side_objectives()
	for h in trenches:
		_trench(at(h))
	for c in caches:
		_crate(at(c.hex), c.seen)
	for h: int in guns:
		Miniatures.draw_empty(self, at(h), guns[h].kind, guns[h].facing, 1.0)
	for men in lying:
		if token_at(men.hex) < 0:
			_stretcher(_place_of(men, guns), men, 1.0)
	_flags()
	_find_name_spots(tokens.values().map(func(t: Dictionary) -> int: return t.hex))
	_place_names(false)
	_pencil(way_home)
	_arrows(arrows)
	for s in shells:
		_arc(at(s.from), at(s.to))
	for f in flights:
		_flight(f)
	_clouds(smoke, smoke, 1.0)
	if not charge.is_empty():
		_barrel(at(charge.hex) + Vector2(-20, 20))
	for id: int in tokens:
		_shadow(at(tokens[id].hex), 1.0)
	for g in ghosts:
		_token(at(g.hex), g, 0.45)
	if selected >= 0 and tokens.has(selected):
		draw_polyline(_closed(Ground.hex_shape(at(tokens[selected].hex))), Color.WHITE, 3.5, true)
	var ids := tokens.keys().filter(func(id: int) -> bool: return tokens[id].get("on", -1) < 0)
	ids.sort_custom(func(a: int, b: int) -> bool: return tokens[a].hex < tokens[b].hex)
	for id: int in ids:
		_token(at(tokens[id].hex), tokens[id], 1.0)
	for s in signals:
		for i in range(1, s.line.size()):
			draw_dashed_line(at(s.line[i - 1]), at(s.line[i]), Color(0, 0, 0, 0.45), 5.0, 10.0, true, true)
			draw_dashed_line(at(s.line[i - 1]), at(s.line[i]), Look.FLARE, 2.5, 10.0, true, true)
		Look.flare(self, at(s.line[1]) + Vector2(25, -25), 1.0)
	for s in surprises:
		draw_circle(at(s.hex), 44, Color(0, 0, 0, 0.4), false, 5.0, true)
		draw_circle(at(s.hex), 44, Color("fff6d8"), false, 2.5, true)
		lights.append([at(s.hex), 110.0, Color("fff6d8")])
	for a in aims:
		_aim(at(a.from), at(a.to), 1.0 if a.strong else 0.4)
	if turning and tokens.has(selected):
		var c := at(tokens[selected].hex)
		for d in 6:
			var v := Vector2.from_angle(-d * PI / 3)
			var on: bool = d == tokens[selected].facing
			draw_colored_polygon(PackedVector2Array([c + v * 53, c + v.rotated(0.3) * 38, c + v.rotated(-0.3) * 38]), Look.AMBER if on else Color(Look.ORDER, 0.85))
	for h in eyes:
		_eye(at(h))
	_place_names(true)
	_entry_names()
	_mark_names()
	_shut_names()
	for id in ids:
		_sign(at(tokens[id].hex), tokens[id])
		if guns.has(tokens[id].hex):
			_gun_below(at(tokens[id].hex), guns[tokens[id].hex].kind)
	for men in lying:
		if token_at(men.hex) >= 0:
			_men_below(at(men.hex), men)
	for id in ids:
		var word: String = tokens[id].get("word", "")
		if word != "":
			var good: bool = word in ["Hurts", "Pins", "Softens", "Breaks"]
			_label(at(tokens[id].hex), [Vector2(0, -36)], word, Color("f3ecd6") if good else Color("8d8468"), Look.INK, 16)
	for id in ids:
		_state(at(tokens[id].hex), tokens[id])
	for s in surprises:
		_label(at(s.hex), [Vector2(0, 56), Vector2(0, -56), Vector2(70, 0), Vector2(-70, 0)], s.text, Color("fff6d8"), Look.INK, 17)
	if not charge.is_empty():
		_label(at(charge.hex), [Vector2(0, 42), Vector2(0, -42)], charge.text, Look.AMBER, Look.INK, 16)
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


## The line of a plane, from edge to edge, with a mark on the first hex it strikes.
func _flight(f: Dictionary) -> void:
	Look.arrow(self, PackedVector2Array(Array(f.way).map(at)), Look.ORDER, 5.0, f.next)
	var p := at(f.hexes[0])
	var ahead := (at(f.way[-1]) - at(f.way[0])).normalized()
	for ink: Array in [[Color("1b1813"), 8.0], [Look.AMBER, 4.0]]:
		draw_arc(p, 34, 0, TAU, 40, ink[0], ink[1], true)
		if lining and f.next:
			for way: float in [-1.0, 1.0]:
				var tip := p + ahead * 52 * way
				draw_polyline(PackedVector2Array([tip + (ahead.orthogonal() * 9 - ahead * way * 9), tip, tip - (ahead.orthogonal() * 9 + ahead * way * 9)]), ink[0], ink[1], true)


## A fire lane: its hexes, and thin lines from the gun to both ends.
func _lane(path: PackedInt32Array, colour: Color, from: int = -1) -> void:
	for h in path:
		draw_colored_polygon(Ground.hex_shape(at(h), 3), Color(colour, 0.3))
		draw_polyline(_closed(Ground.hex_shape(at(h), 3)), colour, 3.0, true)
	if from >= 0:
		for h: int in [path[0], path[-1]]:
			draw_dashed_line(at(from), at(h), Color(colour, 0.8), 2.0, 9.0, true, true)


func _closed(p: PackedVector2Array) -> PackedVector2Array:
	p.append(p[0])
	return p


func _entries() -> void:
	for e in entries:
		var colour := Look.MINE_LIGHT if e.side == 0 else Look.FOE_LIGHT
		for h: int in e.hexes:
			draw_colored_polygon(Ground.hex_shape(at(h), 3), Color(colour, 0.25))
			draw_polyline(_closed(Ground.hex_shape(at(h), 3)), Color(colour, 0.8), 2.0, true)


func _eye(p: Vector2) -> void:
	var lid := PackedVector2Array()
	for i in 24:
		var a := i * TAU / 24
		lid.append(p + Vector2(cos(a) * 13, sin(a) * absf(sin(a)) * 8))
	draw_circle(p, 16, Color("f3ecd6"), true, -1, true)
	draw_polyline(_closed(lid), Look.FOE, 2.5, true)
	draw_circle(p, 4.5, Look.FOE, true, -1, true)


## The side objectives, drawn on the map by hand: a question mark, a ring around the real one, a cross through the others.
func _side_objectives() -> void:
	for m in marks:
		var p := at(m.hex)
		var line := Color("f4ecd4", 0.45 if m.state == "crossed" else 0.95)
		var dark := Color("1d1a10", line.a * 0.7)
		if m.state == "real":
			var ring := Look.AMBER if m.side < 0 else (Look.MINE_LIGHT if m.side == 0 else Look.FOE_LIGHT)
			draw_arc(p, 38, 0, TAU, 40, dark, 8.0, true)
			draw_arc(p, 38, 0, TAU, 40, ring, 4.5, true)
			draw_line(p + Vector2(-10, -14), p + Vector2(-10, 18), dark, 4.0, true)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-10, -16), p + Vector2(14, -8), p + Vector2(-10, 0)]), ring)
			continue
		draw_string_outline(Look.title, p + Vector2(-20, 14), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 42, 8, dark)
		draw_string(Look.title, p + Vector2(-20, 14), "?", HORIZONTAL_ALIGNMENT_CENTER, 40, 42, line)
		if m.state == "crossed":
			for x: float in [-1.0, 1.0]:
				draw_line(p + Vector2(-22 * x, -20), p + Vector2(22 * x, 20), Color("1d1a10", 0.6), 7.0, true)
				draw_line(p + Vector2(-22 * x, -20), p + Vector2(22 * x, 20), Color("f4ecd4", 0.9), 3.5, true)


func _mark_names() -> void:
	for m in marks:
		if m.text != "":
			_label(at(m.hex), [Vector2(0, 40), Vector2(0, -44), Vector2(0, 58)], m.text, Look.PAPER, Look.INK, 16)


## Roughly where the way home is closed: an area, because the player may not know by whom.
func _shut_areas() -> void:
	var hexes := {}
	for middle in shut:
		for h in map.count:
			if map.gap(h, middle) <= SHUT:
				hexes[h] = true
	for h: int in hexes:
		var p := at(h)
		draw_colored_polygon(Ground.hex_shape(p), Color(Look.INK, 0.2))
		for i in range(-1, 2):
			var c := p + Vector2(i * 20, 0)
			draw_line(c + Vector2(-9, 12), c + Vector2(9, -12), Color(Look.AMBER, 0.7), 2.5, true)


func _shut_names() -> void:
	for middle in shut:
		_label(at(middle), [Vector2.ZERO, Vector2(0, 45), Vector2(0, -45), Vector2(0, 90), Vector2(0, -90)], "Way home closed around here", Look.AMBER, Look.INK, 16)


func _pencil(way: PackedInt32Array) -> void:
	if way.size() < 2:
		return
	var points := PackedVector2Array()
	for h in way:
		points.append(at(h))
	var line := Look.smooth(points)
	draw_polyline(line, Color(Look.INK, 0.8), 6.5, true)
	draw_polyline(line, Look.ORDER, 2.5, true)


## A row of stones across the river, with ripples.
func _ford(p: Vector2) -> void:
	draw_colored_polygon(Ground.hex_shape(p, 4), Color("cfe0dc", 0.22))
	for i in 5:
		var c := p + Vector2(-32 + i * 16, 5 if i % 2 == 0 else -5)
		draw_arc(c + Vector2(0, 2), 9, 0.2, PI - 0.2, 8, Color("e8f0f2", 0.75), 1.8, true)
		draw_circle(c, 6.5, Color("2a2a24"), true, -1, true)
		draw_circle(c - Vector2(0, 1), 5.2, Color("a59c86"), true, -1, true)


func _crate(p: Vector2, seen: bool) -> void:
	var alpha := 1.0 if seen else 0.6
	draw_rect(Rect2(p - Vector2(20, 15), Vector2(40, 32)), Color("f3ecd6", alpha))
	draw_rect(Rect2(p - Vector2(18, 13), Vector2(36, 28)), Color("2a2116", alpha))
	for y: float in [-11.0, -2.0, 7.0]:
		draw_rect(Rect2(p + Vector2(-16, y), Vector2(32, 7)), Color("a8803f", alpha))
	for x: float in [-11.0, 7.0]:
		draw_rect(Rect2(p + Vector2(x, -13), Vector2(4, 28)), Color("5b431f", alpha))


func _barrel(p: Vector2) -> void:
	draw_rect(Rect2(p - Vector2(12, 13), Vector2(24, 27)), Color("f3ecd6"))
	draw_rect(Rect2(p - Vector2(10, 11), Vector2(20, 23)), Color("8d2f22"))
	for y: float in [-6.0, 5.0]:
		draw_rect(Rect2(p + Vector2(-10, y), Vector2(20, 3)), Color("2a2116"))
	draw_polyline(PackedVector2Array([p + Vector2(0, -12), p + Vector2(4, -19), p + Vector2(10, -18)]), Color("f3ecd6"), 3.0, true)
	draw_circle(p + Vector2(11, -18), 4, Look.AMBER, true, -1, true)


## Has the bridge gone up by this moment of the playback?
func _is_wrecked() -> bool:
	for e in story:
		if clock >= 0 and e.t == "blast":
			return beat() > e.beat or (beat() == e.beat and moment() > e.start + 0.15)
	return true


## A mark on a unit that covers an empty gun.
func _gun_below(p: Vector2, kind: int) -> void:
	draw_circle(p + Vector2(-25, 22), 14, Color("1b1813"), true, -1, true)
	draw_texture_rect(Look.icons[kind], Rect2(p + Vector2(-37, 10), Vector2(24, 24)), false)


## Beside a gun on the same hex, and those of both sides apart.
func _place_of(men: Dictionary, others: Dictionary) -> Vector2:
	return at(men.hex) + Vector2(0, (-12 if men.side == 0 else 12) + (24 if others.has(men.hex) else 0))


## A flat stretcher, with a dot for each turn that they still lie there.
func _stretcher(p: Vector2, men: Dictionary, alpha: float) -> void:
	for y: float in [-8.0, 8.0]:
		draw_line(p + Vector2(-25, y), p + Vector2(25, y), Color("1b1813", alpha), 6.0, true)
		draw_line(p + Vector2(-24, y), p + Vector2(24, y), Color("c9a86a", alpha), 3.0, true)
	draw_rect(Rect2(p - Vector2(19, 9), Vector2(38, 18)), Color("f3ecd6", alpha))
	draw_rect(Rect2(p - Vector2(17, 7), Vector2(34, 14)), Color(Look.MINE if men.side == 0 else Look.FOE, alpha))
	for i in Battle.LIE_TURNS:
		var c := p + Vector2(-7 + 14 * i, 0)
		draw_circle(c, 5, Color("1b1813", alpha), true, -1, true)
		draw_circle(c, 3.5, Color(Look.AMBER if i < men.turns else Color("5a5444"), alpha), true, -1, true)


## A mark on a unit that covers survivors.
func _men_below(p: Vector2, men: Dictionary) -> void:
	draw_set_transform(p + Vector2(27, 14 if men.side == 0 else 28), 0.0, Vector2.ONE * 0.6)
	_stretcher(Vector2.ZERO, men, 1.0)
	draw_set_transform(Vector2.ZERO)


func _entry_names() -> void:
	for e in entries:
		if e.text == "":
			continue
		var middle := Vector2.ZERO
		for h: int in e.hexes:
			middle += at(h) / (e.hexes as PackedInt32Array).size()
		_label(middle, [Vector2.ZERO, Vector2(0, 28), Vector2(0, -28)], e.text, Look.MINE if e.side == 0 else Look.FOE, Color("f3ecd6"), 16)


func _flags() -> void:
	for i in places.size():
		var c := Vector2.ZERO
		for z in places[i]:
			c += at(z) / places[i].size()
		var p := c + Vector2(25, -31)
		draw_line(p, p + Vector2(0, 30), Color("1b1813"), 3.0, true)
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(21, 6), p + Vector2(0, 13)]), Look.MINE if owners[i] == 0 else Look.FOE)


## Looks for a spot next to each village where no unit stands. During the playback that is a spot where
## no unit comes, so the names stay put.
func _find_name_spots(hexes: Array) -> void:
	if hexes == _name_for and _names_at.size() == places.size():
		return
	_name_for = hexes
	_names_at = []
	_names_free = []
	for i in places.size():
		_find_name_spot(places[i], names[i], hexes)


func _find_name_spot(zone: PackedInt32Array, place: String, hexes: Array) -> void:
	var village := Rect2(at(zone[0]), Vector2.ZERO)
	for h in map.count:
		if h in zone or (map.kinds[h] == "v" and map.gap(h, zone[0]) <= 2):
			village = village.expand(at(h))
	var c := village.get_center()
	var half := Look.title.get_string_size(place.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2 + 6
	var up := village.size.y / 2 + 52
	var side := village.size.x / 2 + 40 + half
	_names_free.append(0)
	_names_at.append(c - Vector2(0, up))
	for v: Vector2 in [Vector2(0, -up), Vector2(0, up), Vector2(-side, -up / 2), Vector2(side, -up / 2), Vector2(-side, up / 2), Vector2(side, up / 2), Vector2(-side, 0), Vector2(side, 0), Vector2(-side, -up), Vector2(side, -up), Vector2(-side, up), Vector2(side, up)]:
		var r := Rect2(c + v - Vector2(half, 14), Vector2(half * 2, 28))
		# Above a unit is room for its own label.
		if hexes.all(func(h: int) -> bool: return _clear_of(r, at(h), 34) and not r.intersects(Rect2(at(h) - Vector2(32, 64), Vector2(64, 64)))):
			_names_at[-1] = c + v
			_names_free[-1] = 1
			return


## free: draw those with a free spot, on top. The others are faint, and under the units.
func _place_names(free: bool) -> void:
	var alpha := 1.0 if free else 0.4
	for i in places.size():
		if free != (_names_free[i] == 1):
			continue
		var text := names[i].to_upper()
		var from := _names_at[i] + Vector2(-110, 7)
		draw_string_outline(Look.title, from, text, HORIZONTAL_ALIGNMENT_CENTER, 220, 22, 6, Color("1d1a10", 0.7 * alpha))
		draw_string(Look.title, from, text, HORIZONTAL_ALIGNMENT_CENTER, 220, 22, Color("f4ecd4", alpha))
		if free:
			var w := Look.title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			_taken.append(Rect2(_names_at[i] - Vector2(w / 2, 11), Vector2(w, 22)))


static func _clear_of(r: Rect2, p: Vector2, radius: float) -> bool:
	return p.distance_to(p.clamp(r.position, r.end)) >= radius


## Writes a label at the first of these spots around p that covers no other label. rooms: how far it has to
## stay from the middle of each unit, tried in this order. When none fits it is left out, unless always is on.
func _label(p: Vector2, spots: Array[Vector2], text: String, fill: Color, ink: Color, size: int, always: bool = true, rooms: Array = [24, 13, 0]) -> void:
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
	if not t.get("skills", []).is_empty():
		_stripes(p + Vector2(24, 20), t.skills.size(), alpha)
	if t.has("rider"):
		_passenger(p + Vector2(-23, -21), t, alpha)
	if t.has("aide"):
		Portrait.draw(self, p + FACE, FACE_SIZE, t.aide, t.side, alpha * (0.55 if t.get("aide_done", false) else 1.0))


## The line of an empty trench.
func _trench(p: Vector2) -> void:
	var line := PackedVector2Array(range(7).map(func(i: int) -> Vector2: return p + Vector2(i * 9 - 27, 14 if i % 2 == 0 else 22)))
	draw_polyline(line, Color(0, 0, 0, 0.5), 7.0, true)
	draw_polyline(line, Color("e2cf9a"), 3.0, true)


## A stripe for each thing that this unit has learned.
func _stripes(p: Vector2, n: int, alpha: float) -> void:
	draw_circle(p, 11, Color(0.05, 0.05, 0.045, alpha), true, -1, true)
	for i in n:
		var c := p + Vector2(0, (i - (n - 1) / 2.0) * 6 + 1)
		draw_polyline(PackedVector2Array([c + Vector2(-6, 2), c + Vector2(0, -3), c + Vector2(6, 2)]), Color("e2cf9a", alpha), 2.6, true)


## Who sits on a tank, as a small base on the edge of its own.
func _passenger(p: Vector2, t: Dictionary, alpha: float) -> void:
	var foe: bool = t.side == 1
	draw_circle(p, 16, Color((Look.FOE_LIGHT if foe else Look.MINE_LIGHT).lightened(0.5), alpha), true, -1, true)
	draw_circle(p, 14, Color(Look.FOE if foe else Look.MINE, alpha), true, -1, true)
	draw_texture_rect(Look.icons[t.rider], Rect2(p - Vector2(12, 12), Vector2(24, 24)), false, Color(1, 1, 1, alpha))


## A light rim around a dark one: one of the two stands out on any ground.
func _base(p: Vector2, t: Dictionary, alpha: float) -> void:
	var foe: bool = t.side == 1
	var rim := Color((Look.FOE_LIGHT if foe else Look.MINE_LIGHT).lightened(0.5), alpha)
	if t.get("cut", false):
		# A broken ring: this unit is cut off.
		draw_circle(p, 31, Color(0.05, 0.05, 0.045, alpha), true, -1, true)
		for i in 6:
			draw_arc(p, 28.6, (i + 0.2) * TAU / 6, (i + 0.8) * TAU / 6, 8, rim, 4.6, true)
	else:
		draw_circle(p, 29.6, rim, true, -1, true)
	draw_circle(p, 26.5, Color(0.05, 0.05, 0.045, alpha), true, -1, true)
	draw_circle(p, 24.5, Color(Look.FOE if foe else Look.MINE, alpha), true, -1, true)


## What a unit is doing at this moment of the beat.
func _pose(id: int, t: Dictionary, plays: Dictionary, time: float) -> String:
	for e: Dictionary in plays.events:
		if e.get("unit", -1) != id:
			continue
		if e.t == "move" and time < plays.walk:
			return "move"
		if e.has("length") and time >= e.start and time <= e.start + e.length:
			return "fire"
	# Under fire it ducks.
	return "stand" if t.state == "Steady" and t.get("duck", 0.0) < 0.3 else "pinned"


func _figure(p: Vector2, t: Dictionary, alpha: float) -> void:
	draw_circle(p, 20, Color("cbbf98", alpha), true, -1, true)
	Miniatures.draw(self, p, t.kind, t.side, t.get("pose", "stand" if t.state == "Steady" else "pinned"), t.facing, alpha)


func _status(p: Vector2, t: Dictionary, alpha: float) -> void:
	var light := Look.FOE_LIGHT if t.side == 1 else Look.MINE_LIGHT
	# Strength below: ten steps.
	for i in 10:
		var a := PI * 0.86 - i * PI * 0.72 / 10
		draw_arc(p, 22, a, a - PI * 0.055, 4, Color(light, alpha * (1.0 if i < t.strength else 0.2)), 4.0, true)
	# The front.
	var f: float = -t.facing * PI / 3
	draw_arc(p, 33.75, f - 0.98, f + 0.98, 18, Color(0.05, 0.05, 0.045, 0.75 * alpha), 6.5, true)
	draw_arc(p, 33.5, f - 0.94, f + 0.94, 18, Color(light, alpha), 4.0, true)
	if t.dug:
		draw_arc(p, 38, f - 0.94, f + 0.94, 18, Color("e2cf9a", alpha), 3.0, true)
	# Suppression above.
	if t.suppression > 0:
		var share := minf(1.0, t.suppression / 12.0)
		draw_arc(p, 22, -PI / 2 - share * 0.95, -PI / 2 + share * 0.95, 16, Color(Look.AMBER, alpha), 4.0 + 3.0 * maxf(0.0, t.get("duck", 0.0)), true)


## On the unit itself: pressed down for pinned, a crack for broken. Drawn after all units, so nothing covers it.
func _sign(p: Vector2, t: Dictionary) -> void:
	if not t.seen or t.state == "Steady":
		return
	# A new one starts large.
	draw_set_transform(p + Vector2(0, -29), 0.0, Vector2.ONE * (1.0 + 1.2 * t.get("fresh", 0.0)))
	var c := Vector2.ZERO
	draw_circle(c, 12, Color("1b1813"), true, -1, true)
	if t.state == "Pinned":
		draw_circle(c, 10.5, Look.AMBER, true, -1, true)
		draw_line(c + Vector2(0, -7), c + Vector2(0, 0), Look.INK, 3.0, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -1), c + Vector2(5, -1), c + Vector2(0, 4)]), Look.INK)
		draw_line(c + Vector2(-6, 6), c + Vector2(6, 6), Look.INK, 2.5, true)
	else:
		draw_circle(c, 10.5, Color("f3ecd6"), true, -1, true)
		draw_polyline(PackedVector2Array([c + Vector2(3, -9), c + Vector2(-3, -2), c + Vector2(3, 1), c + Vector2(-3, 9)]), Look.FOE, 3.0, true)
	draw_set_transform(Vector2.ZERO)
	_taken.append(Rect2(p - Vector2(9, 38), Vector2(18, 18)))


## The same in words, where there is room.
func _state(p: Vector2, t: Dictionary) -> void:
	if t.seen and t.state != "Steady" and not t.has("word"):
		_label(p, [Vector2(0, -53), Vector2(0, 40)], t.state, Look.AMBER if t.state == "Pinned" else Color("f3ecd6"), Look.INK, 15, false, [24])


func _draw_playback() -> void:
	var number := beat()
	var plays := _beats[number - 1]
	var t := moment()
	var was: Dictionary = frames[number - 1]
	var now: Dictionary = frames[number]
	var go := smoothstep(0.0, maxf(0.01, plays.walk), t)
	if not wades.is_empty():
		for h: int in wades[number]:
			_ford(at(h))
	_entries()
	_side_objectives()
	if not depots.is_empty():
		for h: int in depots[number - 1]:
			if h in depots[number] or t < plays.walk:
				_crate(at(h), sights.is_empty() or sights[number - 1][h] == 1)
	var manned := {}  # Unit to how far it is with its gun, 0 to 1.
	for e: Dictionary in plays.events:
		if e.t == "manned" and t > e.start:
			manned[e.unit] = smoothstep(0.0, 0.7, (t - e.start) / LEAVING)
	if not empties.is_empty():
		var lie: Dictionary = empties[number]
		for h: int in lie:
			var crew := was.keys().filter(func(id: int) -> bool: return was[id].hex == h)
			if (empties[number - 1].has(h) or crew.is_empty() or t >= plays.done.get(crew[0], 0.0)) and not manned.keys().any(func(id: int) -> bool: return now[id].hex == h):
				Miniatures.draw_empty(self, at(h), lie[h].kind, lie[h].facing, 1.0)
		for h: int in empties[number - 1]:
			if not lie.has(h) and t < plays.settled:
				Miniatures.draw_empty(self, at(h), empties[number - 1][h].kind, empties[number - 1][h].facing, 1.0)
	_draw_lying(number, t, plays)
	_flags()
	_find_name_spots(_visited)
	_place_names(false)
	_arrows(plan)
	_clouds(smokes[number - 1], smokes[number], smoothstep(0.4, 0.9, part()))
	var spots := {}
	var shown := {}
	for id: int in now:
		var way := PackedVector2Array([at(was[id].hex if was.has(id) else now[id].hex)])
		for e: Dictionary in plays.events:
			if e.t == "move" and e.unit == id and was.has(id):
				way.append(at(e.to))
		if way.size() == 1 and was.has(id):
			way.append(at(now[id].hex))
		var x := (smoothstep(0.0, 0.3, t - plays.done[id]) if _thrown(id, was, now, plays) else go) * (way.size() - 1)
		var i := mini(int(x), maxi(0, way.size() - 2))
		if now[id].seen and was.has(id) and was[id].seen and UnitType.all[now[id].kind].engine:
			Effects.trail(self, way, go, Color(look.dust))
		spots[id] = way[i].lerp(way[i + 1], x - i) if way.size() > 1 else way[0]
	var leaving := {}  # Id to how far it is, 0 to 1.
	for e: Dictionary in plays.events:
		if e.t == "surrender" and e.has("start") and t > e.start:
			leaving[e.unit] = smoothstep(0.5, 1.0, (t - e.start) / LEAVING)
		if e.t == "out" and e.has("start") and t > e.start:
			leaving[e.unit] = smoothstep(0.0, 0.7, (t - e.start) / LEAVING)
			spots[e.unit] += Vector2((1 if (now[e.unit].side == 0) != e.get("home", false) else -1) * Ground.W * leaving[e.unit], 0)
	for id: int in now:
		_shadow(spots[id], 1.0 - leaving.get(id, 0.0))
	for e: Dictionary in plays.events:
		if e.t == "flight":
			_plane(e, plays, t)
	for id: int in was:
		if not now.has(id):
			spots[id] = at(was[id].hex)
			_token(spots[id], _struck(id, was[id], was[id], plays, t), 1.0 - smoothstep(0.0, 0.5, t - plays.done.get(id, 0.0)))
	for id: int in now:
		# Riders are drawn on their tank.
		if now[id].get("on", -1) >= 0 and (go >= 1 or was.get(id, now[id]).on >= 0):
			continue
		if _thrown(id, was, now, plays) and t < plays.done[id]:
			continue
		var token := _struck(id, was.get(id, now[id]), now[id], plays, t)
		if go < 0.5 and was.has(id):
			token.facing = was[id].facing
		token.pose = _pose(id, token, plays, t)
		if was.has(id):
			var thrown := now.keys().any(func(x: int) -> bool: return was.has(x) and was[x].get("on", -1) == id and _thrown(x, was, now, plays) and t < plays.done[x])
			if thrown:
				token.rider = was[id].rider
			elif go < 1 and not was[id].has("rider"):
				token.erase("rider")
		if leaving.has(id):
			token.pose = "pinned" if token.state == "Broken" else "move"
		if manned.has(id):
			_man_gun(spots[id], token, manned[id], plays.events.filter(func(e: Dictionary) -> bool: return e.t == "manned" and e.unit == id)[0].kind)
			shown[id] = token
			continue
		_token(spots[id], token, 1.0 - leaving[id] if leaving.has(id) else (1.0 if was.has(id) else clampf(t * 3, 0.0, 1.0)))
		if leaving.get(id, 0.0) < 1:
			shown[id] = token
	for e: Dictionary in plays.events:
		if e.has("token") and t > e.start:
			var come := smoothstep(0.0, 0.7, (t - e.start) / LEAVING)
			_shadow(at(e.hex), come)
			_token(at(e.hex) + Vector2((-1 if e.token.side == 0 else 1) * Ground.W * (1 - come), 0), e.token, come)
	for e: Dictionary in plays.events:
		if e.has("length") and t >= e.start and t <= e.start + e.length:
			_draw_event(e, (t - e.start) / e.length, spots, now)
	_place_names(true)
	_entry_names()
	for id: int in shown:
		_sign(spots[id], shown[id])
	for e: Dictionary in plays.events:
		_draw_words(e, t, plays, spots, shown)
	for id: int in shown:
		_state(spots[id], shown[id])


## Did a hit on its tank throw this rider off on this beat? Then it falls when that hit lands.
func _thrown(id: int, was: Dictionary, now: Dictionary, plays: Dictionary) -> bool:
	return plays.done.has(id) and was.has(id) and was[id].get("on", -1) >= 0 and now[id].get("on", -1) < 0


## Survivors show once their unit is gone, and go with whoever picks them up.
func _draw_lying(number: int, t: float, plays: Dictionary) -> void:
	if litters.is_empty():
		return
	var before := (litters[number - 1] as Array).map(func(men: Dictionary) -> int: return men.id)
	for men: Dictionary in litters[number]:
		if not men.id in before and t < plays.done.get(men.id, 0.0):
			continue
		var alpha := 1.0
		for e: Dictionary in plays.events:
			if e.t == "picked_up" and e.lost == men.id:
				alpha = 1.0 - smoothstep(0.3, 1.0, (t - e.start) / LEAVING)
		_stretcher(_place_of(men, empties[number]), men, alpha)


## The men go to the gun, and a base in their colour slides under it.
func _man_gun(p: Vector2, t: Dictionary, part: float, kind: int) -> void:
	_token(p, t, 1.0 - part)
	t.kind = kind
	if part < 1:
		_base(p - Vector2(Ground.W * (1 - part), 0), t, part)
		Miniatures.draw_empty(self, p, kind, t.facing, 1.0)
	else:
		_token(p, t, 1.0)


## The shadow of a plane on the land. It is over the mark at the moment that its strike begins.
func _plane(e: Dictionary, plays: Dictionary, t: float) -> void:
	var last: int = e.hexes.size() - 1
	var x: float = last * t / plays.length
	for s: Dictionary in plays.events:
		if s.t == "strike" and s.side == e.side:
			var mark: int = e.hexes.find(Array(s.hexes).filter(func(h: int) -> bool: return h >= 0)[0])
			if mark >= 0:
				x = mark * t / maxf(0.01, s.start) if t < s.start else mark + (last - mark) * (t - s.start) / (plays.length - s.start)
	var a: int = e.hexes[int(x)]
	var b: int = e.hexes[mini(int(x) + 1, last)]
	if a >= 0 and b >= 0:
		Effects.plane(self, at(a).lerp(at(b), x - int(x)), -e.dir * PI / 3)


## A unit as it looks at this moment of the beat: each hit counts when it lands.
func _struck(id: int, was: Dictionary, now: Dictionary, plays: Dictionary, t: float) -> Dictionary:
	var token := now.duplicate()
	if was.seen != now.seen:
		return token
	var done: float = plays.done.get(id, plays.walk)
	if t < done:
		for key: String in ["strength", "suppression", "state", "kind"]:
			token[key] = was[key]
	var hits: Array = plays.hits.get(id, [])
	var landed := 0.0
	for hit: Dictionary in hits:
		landed += smoothstep(0.0, 0.25, t - hit.at) / hits.size()
		if t >= hit.at:
			token.duck = maxf(token.get("duck", 0.0), 1.0 - (t - hit.at) / 0.4)
			if t < done:
				token.strength = maxi(now.strength, token.strength - hit.damage)
	if not hits.is_empty():
		token.suppression = lerpf(was.suppression, now.suppression, landed)
	if t >= done and token.state != was.state:
		token.fresh = maxf(0.0, 1.0 - (t - done) / 0.3)
	return token


## part: how far this event is, 0 to 1. A volley hits at LANDS.
func _draw_event(e: Dictionary, part: float, spots: Dictionary, now: Dictionary) -> void:
	match e.t:
		"fire":
			var b: Vector2 = spots.get(e.target, at(e.to))
			var a := at(e.from)
			var known: bool = now.has(e.unit) and now[e.unit].seen
			lights += Effects.volley(self, now[e.unit].kind if known else -1, a, b, part, e.unit * 7 + e.beat)
		"lane":
			var known: bool = now.has(e.unit) and now[e.unit].seen
			var way: PackedInt32Array = e.path
			for i in way.size():
				Effects.rake(self, at(way[i]), (part - 0.1 - i * 0.12) / 0.66, e.unit * 7 + e.beat * 3 + i)
			if known:
				# One burst that sweeps along the lane.
				var x := clampf(part / 0.8, 0.0, 1.0) * (way.size() - 1)
				var i := mini(int(x), way.size() - 2)
				lights += Effects.volley(self, UnitType.MG, at(e.from), at(way[i]).lerp(at(way[i + 1]), x - i), part, e.unit * 7 + e.beat)
		"barrage":
			lights += Effects.barrage(self, map, e.to, part)
		"strike":
			lights += Effects.strike(self, map, e.hexes, part)
		"blast":
			for i in 3:
				var k := part * 1.4 - i * 0.15
				if k > 0 and k < 1:
					lights += Effects.blast(self, at(e.hex) + Vector2([0, -24, 22][i], [0, 9, -10][i]), k, [2.4, 1.5, 1.5][i], e.hex + i, i > 0)
		"signal":
			lights += Effects.flare(self, spots.get(e.unit, at(e.hex)), part)


## What an event says, over all units. t: the seconds since the beat began.
func _draw_words(e: Dictionary, t: float, plays: Dictionary, spots: Dictionary, shown: Dictionary) -> void:
	var paper := Color("f3ecd6")
	if not e.has("start") or t < e.start:
		return
	match e.t:
		"fire":
			var age: float = (t - e.start - SHOT * LANDS) / 0.8
			if e.damage > 0 and age >= 0 and age <= 1:
				var side := 26 if e.flank else -26
				_label(spots.get(e.target, at(e.to)) - Vector2(0, age * 14), [Vector2(side, -26), Vector2(side * 1.8, 0), Vector2(-side * 1.8, 0), Vector2(0, 42), Vector2(0, -62)], "-%d%s" % [e.damage, " flank" if e.flank else ""], Look.FOE, paper, 17)
		"state":
			if e.state == "Broken" and shown.has(e.unit) and shown[e.unit].seen:
				var shelled := (plays.hits.get(e.unit, []) as Array).filter(func(h: Dictionary) -> bool: return h.has("shells"))
				var why: String = shelled[0].shells if not shelled.is_empty() else ("fire, cut off" if shown[e.unit].get("cut", false) and not plays.hits.get(e.unit, []).any(func(h: Dictionary) -> bool: return h.get("flank", false)) else "fire from the side")
				_label(spots[e.unit], [Vector2(0, -53), Vector2(0, 42), Vector2(0, -78)], "Broken by " + why, paper, Look.INK, 16)
				shown[e.unit].word = ""
		"stormed", "repelled":
			var foe: bool = frames[e.beat - 1].get(e.unit, frames[e.beat].get(e.unit, {"side": 0})).side == 1
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], ("Stormed from behind" if e.surprise else "Stormed") if e.t == "stormed" else ("Noticed: assault fails" if e.noticed else "Assault fails"), Look.FOE if foe else Look.MINE, paper, 17)
		"out":
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "Got out", Look.FOE if frames[-1][e.unit].side == 1 else Look.MINE, paper, 17)
		"surrender":
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "Surrenders", Look.FOE if frames[-1][e.unit].side == 1 else Look.MINE, paper, 17)
		"signal":
			_label(at(e.hex), [Vector2(0, 42), Vector2(0, -52)], "Signal" if e.side == 0 else "Enemy signal", Look.MINE if e.side == 0 else Look.FOE, paper, 17)
		"radio":
			_label(at(e.hex), [Vector2(0, 42), Vector2(0, -52)], "New orders" if e.side == 0 else "Enemy gives new orders", Look.MINE if e.side == 0 else Look.FOE, paper, 17)
		"prize":
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "You have it" if e.side == 0 else "The enemy has it", Look.MINE if e.side == 0 else Look.FOE, paper, 17)
		"blast", "found", "pulled":
			_label(at(e.hex), [Vector2(0, -58), Vector2(0, 46)], {"blast": "The bridge is gone", "found": "Finds the charge", "pulled": "The charge is pulled out"}[e.t], Look.AMBER, Look.INK, 17)
		"officer":
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 42)], "Its officer is gone", Look.AMBER, Look.INK, 17)
		"cache":
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "You take the supplies" if e.side == 0 else "Enemy takes the supplies", Look.MINE if e.side == 0 else Look.FOE, paper, 17)
		"papers":
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "You find papers" if e.side == 0 else "Enemy finds your papers", Look.MINE if e.side == 0 else Look.FOE, paper, 17)
		"manned":
			var foe: bool = frames[-1][e.unit].side == 1
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "Enemy mans the gun" if foe else "Mans the gun", Look.FOE if foe else Look.MINE, paper, 17)
		"picked_up":
			var foe: bool = frames[-1][e.unit].side == 1
			var what := "picks up survivors" if foe == (e.from == 1) else "takes prisoners"
			_label(at(e.hex), [Vector2(0, -52), Vector2(0, 40)], "Enemy " + what if foe else what.left(1).to_upper() + what.substr(1), Look.FOE if foe else Look.MINE, paper, 17)
		"captured":
			_label(at(e.hex), [Vector2(0, 40), Vector2(0, -52)], "Prisoners" if e.side == 1 else "Captured", Look.MINE if e.side == 1 else Look.FOE, paper, 17)
		"arrive":
			_label(at(e.hex), [Vector2(0, -38), Vector2(0, 40)], "New", Look.MINE if e.token.side == 0 else Look.FOE, paper, 15)
		"destroyed", "left":
			if t < e.start + 1.2:
				_label(at(e.hex), [Vector2.ZERO], "Destroyed" if e.t == "destroyed" else "Left the field", Color("1b1813"), paper, 17)
