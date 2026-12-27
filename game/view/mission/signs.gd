class_name Signs
extends Control
## What is drawn over the level, always the same size and never hidden: strength, the closed eye, ? and !, the small tags, ears and eyes, and arrows to what is off the screen.
## It is told what to show and knows no rules. Tags look for a place where they cover no soldier, no sign and no other tag.

const SMALL := 38  ## Size of the chance on a small tag.
const PIP := 7.0
const FAR := 0.62  ## The zoom at which everything has its normal size.

var view: LevelView
var free := Rect2()  ## The part of the screen that no panel covers.
var panels: Array[Rect2] = []
var people: Array[Dictionary] = []  ## {"id", "view", "ours", "strength", "full", "sure", "may", "hidden", "mark", "hears", "pinned", "cold", "talks", "name", "way_home", "coat"}
var tags: Array[Dictionary] = []  ## {"id", "view", "text", "more", "sure", "back"}. `text` is his chance, `back` that of the enemy.
var steps: Array[Dictionary] = []  ## Eyes on a path: {"at": place in the picture, "sees"}, or with "paw" a dog that smells him there: 1, or that will in its turn: 0
var ghost: SoldierView
var hint: Dictionary = {}  ## At most one: {"text", "near": SoldierView, or "tag": id of the tag it is about, "above": room to leave over his head}
var hint_rect := Rect2()  ## Where that is drawn. Empty when it isn't in view, or has no place where it covers nobody.
var big := Rect2()  ## Where the large tag is, that no other may cover.
var buttons: Array[Dictionary] = []  ## Actions that have no place in the bar: {"at": place in the picture, "text", "action"}
var gaps: Array[Dictionary] = []  ## What was opened: {"at": place in the picture, "kind": "cut" or "unlock"}
var clouds: Array[Dictionary] = []  ## Smoke: {"at": place in the picture, "text": how long it stays}
var phone: Dictionary = {}  ## The telephone that calls the reinforcements: {"at": place in the picture, "cut"}
var uses: Array[Dictionary] = []  ## What stands there and can be used: {"at": place in the picture, "kind": a symbol, "hex"}
var seen: Array[Dictionary] = []  ## The parts of a path in their view, in the picture: {"way", "sees"}. Above everything, so that no wall hides them.
var orders: Array[Dictionary] = []  ## Rounds of observed enemies, in the picture: {"way", "stops", "noses", "clear"}. A dot for each turn.
var flags: Array[Dictionary] = []  ## {"at": place in the picture, "post"}: where they think you are, or someone's post in the alarm.
var notes: Array[Dictionary] = []  ## Names of places: {"at": place in the picture, "text"}
var news: Array[Dictionary] = []  ## Marks that just appeared: {"id", "age"}
var wedges: Dictionary = {}  ## The ways to turn a lane: {"at": centimetres, "ways": [directions], "far": centimetres}

var _places: Dictionary = {}  ## id -> the place its tag had, so that it doesn't jump about.
var _rects: Dictionary = {}  ## id -> Rect2 of its tag
var _hint_place: int = -1
var _marks: Dictionary = {}  ## id -> Rect2 of its ? or !, or of the coat that one of yours wears


var pen: Ink  ## Only while drawing.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	for one in news:
		one.age += delta
	if not news.is_empty():
		news = news.filter(func(one: Dictionary) -> bool: return one.age < 0.4)
		queue_redraw()
	for one in people:
		if (one.view as SoldierView).walking():
			queue_redraw()


func pop(id: int) -> void:
	news.append({"id": id, "age": 0.0})
	queue_redraw()


## The enemy whose tag is there, or -1.
func tag_at(screen: Vector2) -> int:
	for id: int in _rects:
		if (_rects[id] as Rect2).grow(6).has_point(screen):
			return id
	return -1


## The direction of the arrow that is there, or -1.
func wedge_at(picture: Vector2) -> int:
	if wedges.is_empty():
		return -1
	var way: Vector2 = LevelProjection.to_ground(picture) - wedges.at
	if way.length() < 70.0 or way.length() > wedges.far + 110.0:
		return -1
	var d := LevelProjection.direction(Vector2.ZERO, way)
	return d if d in wedges.ways else -1


func tag_rect(id: int) -> Rect2:
	return _rects.get(id, Rect2())


## Everything on the map that must stay in sight, in pixels of the screen. Also for the tour.
func bodies() -> Array[Rect2]:
	var list: Array[Rect2] = []
	for one in people:
		list.append(body(one.view))
	if ghost:
		list.append(body(ghost))
	return list


func mark_rects() -> Array:
	return _marks.values()


func body(of: SoldierView) -> Rect2:
	var rect := of.body()
	return Rect2(view.to_screen(rect.position), rect.size * view.zoom())


func scale_now() -> float:
	return clampf(view.zoom() / FAR, 0.7, 1.15) * Comfort.size()


## Finds a place for something of this size near a soldier. `taken` are places with how bad it is to cover them: [Rect2, weight].
func find_place(near: Rect2, size_: Vector2, taken: Array, before: int = -1, pushes: Array = [0.0, 34.0, 80.0, 140.0]) -> Array:
	var middle := near.get_center()
	var least := INF
	var best := Rect2()
	var which := -1
	var spots: Array[Vector2] = []
	for push: float in pushes:
		spots.append_array([
			Vector2(middle.x - size_.x / 2, near.position.y - size_.y - 6 - push),
			Vector2(near.end.x + 8 + push, near.position.y - 14 - push * 0.4),
			Vector2(near.position.x - size_.x - 8 - push, near.position.y - 14 - push * 0.4),
			Vector2(near.end.x + push * 0.5, near.position.y - size_.y * 0.8 - push),
			Vector2(near.position.x - size_.x - push * 0.5, near.position.y - size_.y * 0.8 - push),
			Vector2(near.end.x + 8 + push, middle.y + push * 0.5),
			Vector2(near.position.x - size_.x - 8 - push, middle.y + push * 0.5),
			Vector2(middle.x - size_.x / 2, near.end.y + 8 + push)])
	for i in spots.size():
		var rect := Rect2(spots[i], size_)
		rect.position = rect.position.clamp(free.position + Vector2(6, 6), (free.end - size_ - Vector2(6, 6)).max(free.position))
		var cost := i * 1.5 + rect.get_center().distance_to(spots[i] + size_ / 2) * 0.5 - (12.0 if i == before else 0.0)
		for one: Array in taken:
			var over := rect.grow(3).intersection(one[0])
			if over.has_area():
				cost += (40.0 + over.get_area() * 0.05) * float(one[1])
		if cost < least:
			least = cost
			best = rect
			which = i
	return [best, which]


## What a tag may not cover: soldiers, signs and panels.
func obstacles() -> Array:
	var list: Array = []
	for one in people:
		list.append([body(one.view).grow_side(SIDE_TOP, (44 if one.name != "" else 20) * scale_now()), 4.0])
		if one.hears:
			list.append([Rect2(_ear(one, scale_now()), Vector2.ZERO).grow(18 * scale_now()), 4.0])
	for rect: Rect2 in _marks.values():
		list.append([rect, 5.0])
	if ghost:
		list.append([body(ghost), 4.0])
	for panel in panels:
		list.append([panel, 6.0])
	for d: int in wedges.get("ways", []):
		list.append([Rect2(view.to_screen(LevelProjection.to_picture(wedges.at + Vector2.from_angle(d * TAU / 6.0) * wedges.far)), Vector2.ZERO).grow(52), 5.0])
	for note in notes:
		list.append([note.get("rect", Rect2()), 3.0])
	for one in buttons:
		list.append([one.get("rect", Rect2()), 6.0])
	for cloud in clouds:
		list.append([_cloud_rect(cloud), 3.0])
	if not phone.is_empty():
		list.append([Rect2(view.to_screen(phone.at), Vector2.ZERO).grow(22 * scale_now()), 2.0])
	for one in uses:
		list.append([Rect2(view.to_screen(one.at), Vector2.ZERO).grow(18 * scale_now()), 2.0])
	for step in steps:
		var at := view.to_screen(step.at)
		list.append([Rect2(at - Vector2(16, 16), Vector2(32, 32)), 1.0])
	return list


func _draw() -> void:
	pen = Ink.on(self)
	if view == null or view.index.is_empty():
		return
	var s := scale_now()
	_marks.clear()
	for one in people:
		_find_mark(one, s)
	for one in orders:
		_draw_order(one, s)
	for gap in gaps:
		var stamp := Rect2(view.to_screen(gap.at), Vector2.ZERO).grow(20 * s)
		if bodies().any(func(who: Rect2) -> bool: return who.intersects(stamp)):
			continue  # He stands in it.
		_draw_gap(view.to_screen(gap.at), gap.kind, s)
	if not phone.is_empty():
		var at := view.to_screen(phone.at)
		pen.draw_circle(at, 21 * s, Paper.of("sheet"))
		pen.draw_circle(at, 21 * s, Paper.of("ink" if phone.cut else "theirs"), false, 2.5)
		Symbols.draw(pen, "phone_cut" if phone.cut else "phone", at, 27 * s, Paper.of("ink" if phone.cut else "theirs"))
	for one in uses:
		var at := view.to_screen(one.at)
		pen.draw_circle(at, 17 * s, Paper.of("sheet"))
		pen.draw_circle(at, 17 * s, Paper.of("ink"), false, 2.0)
		Symbols.draw(pen, one.kind, at, 22 * s, Paper.of("ink"))
	for cloud in clouds:
		var rect := _cloud_rect(cloud)
		Paper.sheet(pen, rect, Paper.of("sheet", 0.92), Paper.of("ink"), 2.0, false)
		Symbols.write(pen, Vector2(rect.get_center().x, rect.end.y - 9 * Comfort.size()), cloud.text, Comfort.letters(24), Paper.of("ink"), Paper.bold, true)
	for flag in flags:
		_draw_flag(view.to_screen(flag.at), flag.post, s)
	_place_notes()
	for note in notes:
		_draw_note(note)
	for one in buttons:
		Paper.sheet(pen, one.rect, Paper.of("dark"), Paper.of("sheet"), 3.0)
		Paper.write(pen, Vector2(one.rect.get_center().x, one.rect.position.y + 42), one.text, Comfort.letters(30), Paper.of("on_dark"), Paper.bold, true)
	for d: int in wedges.get("ways", []):
		_draw_wedge(d)
	for part in seen:
		_draw_seen(part, s)
	for step in steps:
		var at := view.to_screen(step.at)
		if step.has("paw"):
			var now: bool = step.paw == 1
			pen.draw_circle(at, 19 * s, Paper.of("theirs" if now else "sheet"))
			pen.draw_circle(at, 19 * s, Paper.of("ink" if now else "theirs"), false, 2.0)
			Symbols.draw(pen, "paw", at, 25 * s, Paper.of("sheet" if now else "theirs"))
			continue
		var sees: bool = step.sees == 1  # Full and larger where he is seen.
		pen.draw_circle(at, (19 if sees else 13) * s, Paper.of("theirs" if sees else "sheet"))
		pen.draw_circle(at, (19 if sees else 13) * s, Paper.of("ink" if sees else "theirs"), false, 2.0)
		Paper.eye(pen, at, (23 if sees else 15) * s, Paper.of("sheet" if sees else "theirs"), 1.0 if sees else 0.65)
	for one in people:
		_draw_signs(one, s)
	_draw_tags(s)
	_draw_arrows()
	pen.done()


## A full red line where they see him, dots where they notice something, on a rim of paper.
func _draw_seen(part: Dictionary, s: float) -> void:
	var way := PackedVector2Array()
	for at: Vector2 in part.way:
		way.append(view.to_screen(at))
	pen.draw_polyline(way, Paper.of("sheet", 0.95), 16.0 * s)
	if part.sees == 1:
		pen.draw_polyline(way, Paper.of("theirs"), 9.0 * s)
		return
	for i in way.size() - 1:
		for t: float in [0.2, 0.7]:
			pen.draw_circle(way[i].lerp(way[i + 1], t), 5.0 * s, Paper.of("theirs"))


## The names of places each lie beside their place, clear of everyone. Out of view they wait at the edge.
func _place_notes() -> void:
	var taken: Array = []
	for one in people:
		taken.append([body(one.view).grow_side(SIDE_TOP, 90 * scale_now()), 6.0])  # The numbers of a hit rise there.
	for rect: Rect2 in _marks.values():
		taken.append([rect, 6.0])
	for panel in panels:
		taken.append([panel.grow(4), 6.0])
	for one in buttons:
		var place := find_place(Rect2(view.to_screen(one.at), Vector2.ZERO).grow(44 * scale_now()), Vector2(maxf(Paper.wide(one.text, Comfort.letters(30)) + 36, 110), Paper.TOUCH), taken)
		one.rect = place[0]
		taken.append([one.rect, 8.0])
	for note in notes:
		var near := Rect2(view.to_screen(note.at), Vector2.ZERO).grow(62 * scale_now())
		var found := find_place(near, Vector2(Paper.wide(note.text, Comfort.letters(27)) + 26, 42 * Comfort.size()), taken, note.get("spot", -1))
		note.rect = found[0]
		for panel in panels:  # From far away every place ends in the same corner.
			if panel.grow(4).intersects(note.rect):
				note.rect.position.y = panel.end.y + 10
		for other in notes:
			if other == note:
				break
			if (other.rect as Rect2).grow(3).intersects(note.rect):
				note.rect.position.y = other.rect.end.y + 8
		note.spot = found[1]
		taken.append([note.rect, 6.0])


## The action whose button on the map was tapped, or "".
func button_at(screen: Vector2) -> String:
	for one in buttons:
		if one.has("rect") and (one.rect as Rect2).grow(6).has_point(screen):
			return one.action
	return ""


## Whether the stamp above the telephone was tapped.
func is_phone_at(screen: Vector2) -> bool:
	return not phone.is_empty() and view.to_screen(phone.at).distance_to(screen) < 34 * scale_now()


## The hex of the thing whose stamp was tapped, or -1.
func use_at(screen: Vector2) -> int:
	for one in uses:
		if view.to_screen(one.at).distance_to(screen) < 30 * scale_now():
			return one.hex
	return -1


func _cloud_rect(cloud: Dictionary) -> Rect2:
	var size_ := Vector2(Symbols.wide(cloud.text, Comfort.letters(24)) + 18, 34 * Comfort.size())
	return Rect2(view.to_screen(cloud.at) - size_ / 2, size_)


## A hole in a hedge or a wall, or a door that is open now: a small stamp with a way through.
func _draw_gap(at: Vector2, kind: String, s: float) -> void:
	pen.draw_circle(at, 21 * s, Paper.of("sheet"))
	pen.draw_circle(at, 21 * s, Paper.of("ink"), false, 2.5)
	if kind == "unlock":
		pen.draw_frame(Rect2(at + Vector2(-9, -12) * s, Vector2(18, 24) * s), Paper.of("ink"), 2.5)
		pen.draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -12) * s, at + Vector2(3, -7) * s, at + Vector2(3, 17) * s, at + Vector2(-9, 12) * s]), Paper.of("ink"))
		return
	for side: float in [-1.0, 1.0]:
		pen.draw_line(at + Vector2(12 * side, -10) * s, at + Vector2(12 * side, 10) * s, Paper.of("ink"), 4.0 * s)
	pen.draw_line(at + Vector2(0, 12) * s, at + Vector2(0, -4) * s, Paper.of("ours"), 4.0 * s)
	pen.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, -3) * s, at + Vector2(0, -13) * s, at + Vector2(7, -3) * s]), Paper.of("ours"))


## The round of an observed enemy: a pencil line over everything, for a tree would hide it, with a dot for each turn and a nose where he stops to look.
func _draw_order(one: Dictionary, s: float) -> void:
	var alpha := 1.0 if one.clear else 0.6
	var strokes := PackedVector2Array()
	for i: int in range(0, one.way.size() - 1):
		var a := view.to_screen(one.way[i])
		var b := view.to_screen(one.way[i + 1])
		strokes.append_array([a.lerp(b, 0.12), a.lerp(b, 0.62)])
	if not strokes.is_empty():
		pen.draw_multiline(strokes, Paper.of("sheet", alpha), (9.0 if one.clear else 6.0) * s)
		pen.draw_multiline(strokes, Paper.of("theirs", alpha), (4.5 if one.clear else 3.0) * s)
	for i: int in one.stops.size():
		var at := view.to_screen(one.stops[i])
		var r := (11.0 if one.clear else 7.0) * s
		if one.noses[i] != Vector2.ZERO:
			var way := (view.to_screen(one.stops[i] + one.noses[i]) - at).normalized()
			var side := way.orthogonal() * r * 0.9
			pen.draw_colored_polygon(PackedVector2Array([at + side, at + way * r * 2.8, at - side]), Paper.of("theirs", alpha))
		pen.draw_circle(at, r + 3.0, Paper.of("sheet", alpha))
		pen.draw_circle(at, r, Paper.of("theirs", alpha))


## A pale flag: they think you are here. A small one is a post.
func _draw_flag(at: Vector2, post: bool, s: float) -> void:
	var k := s * (0.75 if post else 1.25)
	var alpha := 0.9 if post else 0.8
	pen.draw_line(at, at + Vector2(0, -74) * k, Paper.of("ink", alpha), 4.0 * k)
	var cloth := PackedVector2Array([at + Vector2(0, -74) * k, at + Vector2(24, -80) * k, at + Vector2(50, -70) * k, at + Vector2(46, -40) * k, at + Vector2(24, -46) * k, at + Vector2(0, -42) * k])
	pen.draw_colored_polygon(cloth, Paper.of("theirs" if post else "sheet", alpha))
	cloth.append(cloth[0])
	pen.draw_polyline(cloth, Paper.of("theirs" if not post else "ink", alpha), 2.5)
	if not post:
		Paper.write(pen, at + Vector2(25, -50) * k, "?", int(30 * k), Paper.of("theirs", alpha), Paper.title, true)


func note_rects() -> Array:
	return notes.filter(func(note: Dictionary) -> bool: return note.has("rect")).map(func(note: Dictionary) -> Rect2: return note.rect)


func _draw_note(note: Dictionary) -> void:
	var rect: Rect2 = note.rect
	var to := view.to_screen(note.at)
	var from := to.clamp(rect.position + Vector2(18, 4), rect.end - Vector2(18, 4))
	var side := (to - from).normalized().orthogonal() * 10
	if free.has_point(to):
		pen.draw_line(from, to, Paper.of("ink"), 3.0)
	else:
		pen.draw_colored_polygon(PackedVector2Array([from + side * 1.6, from + (to - from).normalized() * 42, from - side * 1.6]), Paper.of("ink"))
	Paper.sheet(pen, rect, Paper.of("sheet"), Paper.of("ink"), 2.5)
	Paper.write(pen, rect.position + Vector2(13, 30 * Comfort.size()), note.text, Comfort.letters(27), Paper.of("ink"))


func _draw_wedge(d: int) -> void:
	var way := Vector2.from_angle(d * TAU / 6.0)
	var side := way.orthogonal()
	var middle: Vector2 = wedges.at + way * wedges.far
	var points := PackedVector2Array()
	for p: Vector2 in [way * 90, way * -30 + side * 88, way * 0, way * -30 - side * 88]:
		points.append(view.to_screen(LevelProjection.to_picture(middle + p)))
	pen.draw_colored_polygon(points, Paper.of("ours"))
	points.append(points[0])
	pen.draw_polyline(points, Paper.of("sheet"), 3.0)


func _find_mark(one: Dictionary, s: float) -> void:
	var wears: bool = one.get("coat", false)
	if one.mark == "" and not wears:
		return
	var rect := body(one.view)
	var size_ := Vector2(44, 44) * s if wears else Vector2(38, 48) * s
	if wears and one.name != "":
		rect.position.y -= 26 * s  # Above his name.
	_marks[one.id] = Rect2(Vector2(rect.get_center().x - size_.x / 2, rect.position.y - 18 * s - size_.y), size_)


func _draw_signs(one: Dictionary, s: float) -> void:
	var rect := body(one.view)
	if one.get("down", 0) > 0:
		_draw_down(one, rect, s)
		return
	var pips: int = one.full
	if pips == 0:  # A tank: it is whole, or it burns.
		return
	var wide := pips * PIP * s
	var at := Vector2(rect.get_center().x - wide / 2, rect.position.y - 12 * s)
	var colour := Paper.of("ours" if one.ours else "theirs")
	pen.draw_rect(Rect2(at - Vector2(3, 3) * s, Vector2(wide, 9 * s) + Vector2(5, 6) * s), Paper.of("sheet", 0.95))
	for i in pips:
		var pip := Rect2(at + Vector2(i * PIP * s, 0), Vector2((PIP - 1.6) * s, 9 * s))
		if i >= one.strength:
			pen.draw_rect(pip, Paper.of("faint", 0.35))
		elif i >= one.strength - int(one.sure):
			pen.draw_rect(pip, Paper.of("ink"))  # Gone for certain.
		elif i >= one.strength - int(one.may):
			pen.draw_rect(pip, Paper.of("faint", 0.35))
			pen.draw_line(pip.position + Vector2(0, pip.size.y), pip.position + Vector2(pip.size.x, 0), Paper.of("ink"), 2.0 * s)
		else:
			pen.draw_rect(pip, colour)
	if one.get("name", "") != "":
		Paper.write_on_map(pen, Vector2(rect.get_center().x, at.y - 12 * s), one.name, int(27 * s), colour)
	if one.hidden:
		var eye := at + Vector2(-17 * s, 3 * s)
		pen.draw_circle(eye, 15 * s, Paper.of("sheet", 0.95))
		Paper.eye(pen, eye + Vector2(0, -3 * s), 19 * s, colour, 0.0)
	var beside := wide + 15 * s
	if one.pinned:
		_draw_stamp("pin", at + Vector2(beside, 4 * s), s)
		beside += 32 * s
	if one.get("way_home", "") in ["slip", "near", "again"]:  # Struck through when someone is too near.
		var out := at + Vector2(beside + 2 * s, 3 * s)
		_draw_stamp("leave", out, s, "ours" if one.way_home == "slip" else "faint")
		if one.way_home != "slip":
			pen.draw_line(out + Vector2(-12, 11) * s, out + Vector2(12, -11) * s, Paper.of("theirs"), 4.0 * s)
	if one.get("cold", false):
		Paper.write_on_map(pen, Vector2(rect.get_center().x, at.y - 12 * s), "Out cold", int(27 * s), colour)
		_draw_stamp("knock_out", at + Vector2(wide + 15 * s, 4 * s), s)
	if one.get("talks", false):
		_draw_stamp("talk", at + Vector2(-17, 4) * s, s, "theirs")
	if one.hears:
		var ear := _ear(one, s)
		pen.draw_circle(ear, 18 * s, Paper.of("sheet", 0.95))
		pen.draw_circle(ear, 18 * s, Paper.of("theirs"), false, 2.0)
		Paper.ear(pen, ear, 26 * s, Paper.of("theirs"))
	if _marks.has(one.id):
		var grow := 1.0
		for new in news:
			if new.id == one.id:
				grow = 1.0 + 1.1 * (1.0 - new.age / 0.4)
		if one.get("coat", false):
			_draw_coat(_marks[one.id], grow)
		else:
			_draw_mark(_marks[one.id], one.mark, grow)


## He is still yours: their coat, in your blue.
func _draw_coat(rect: Rect2, grow: float) -> void:
	var r := rect.size.x / 2 * grow
	pen.draw_circle(rect.get_center(), r, Paper.of("sheet"))
	pen.draw_circle(rect.get_center(), r, Paper.of("ours"), false, 3.0)
	Symbols.draw(pen, "coat", rect.get_center(), r * 1.35, Paper.of("ours"))


func _ear(one: Dictionary, s: float) -> Vector2:
	var rect := body(one.view)
	return Vector2(rect.end.x + 12 * s, rect.position.y + 22 * s)


## Down: a note with his name and how long he can still be rescued, as a dot for each turn.
func _draw_down(one: Dictionary, rect: Rect2, s: float) -> void:
	var text: String = "%s is down" % one.name
	var size_ := int(27 * s)
	var wide: float = Paper.wide(text, size_) + 24 * s + 18 * s * one.down
	var note := Rect2(rect.get_center().x - wide / 2, rect.position.y - 46 * s, wide, 38 * s)
	Paper.sheet(pen, note, Paper.of("ours"), Paper.of("sheet"), 2.5)
	Paper.write(pen, note.position + Vector2(10 * s, 28 * s), text, size_, Paper.of("sheet"))
	for i: int in one.down:
		pen.draw_circle(Vector2(note.end.x - (14 + 18 * i) * s, note.get_center().y), 6 * s, Paper.of("sheet"))


## How he is, beside his strength.
func _draw_stamp(symbol: String, at: Vector2, s: float, colour: String = "ink") -> void:
	pen.draw_circle(at, 15 * s, Paper.of("sheet", 0.95))
	Symbols.draw(pen, symbol, at, 22 * s, Paper.of(colour))


## Drawn by hand and unlike each other in form, not only in sign: ? is an open round, ! a filled one with points.
func _draw_mark(rect: Rect2, mark: String, grow: float) -> void:
	var at := rect.get_center()
	var r := rect.size.y * 0.5 * grow
	var points := PackedVector2Array()
	if mark == "!":
		for i in 18:
			points.append(at + Vector2.from_angle(i * TAU / 18 + 0.1) * r * (1.12 if i % 2 == 0 else 0.86))
		pen.draw_colored_polygon(points, Paper.of("theirs"))
	else:
		for i in 14:
			points.append(at + Vector2.from_angle(i * TAU / 14) * r * (0.92 + 0.05 * sin(i * 5.0)))
		pen.draw_colored_polygon(points, Paper.of("sheet"))
	points.append(points[0])
	pen.draw_polyline(points, Paper.of("ink" if mark == "!" else "theirs"), 3.0)
	var size_ := int(rect.size.y * 0.86 * grow)
	Paper.write(pen, at + Vector2(0, size_ * 0.35), mark, size_, Paper.of("sheet" if mark == "!" else "theirs"), Paper.title, true)


func _tag_size(tag: Dictionary, s: float) -> Vector2:
	var wide := Symbols.wide(tag.text, int(SMALL * s)) if tag.text != "" else 0.0
	if tag.more != "":
		wide += Symbols.wide(tag.more, int(26 * s)) + 8 * s
	var high := 46.0 * s if tag.text != "" else 6.0 * s
	if tag.back != "":
		wide = maxf(wide, Paper.wide(tag.back, int(27 * s)) + 30 * s)
		high += 32 * s
	return Vector2(wide + 22 * s, high)


func _draw_tags(s: float) -> void:
	_rects.clear()
	var taken := obstacles()
	if big.has_area():
		taken.append([big, 6.0])
	var in_view := tags.filter(func(tag: Dictionary) -> bool: return free.grow(40).has_point(body(tag.view).get_center()))
	in_view.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return body(a.view).position.y > body(b.view).position.y)
	for tag: Dictionary in in_view:
		var near := body(tag.view).grow_side(SIDE_TOP, 20 * s)
		if _marks.has(tag.id):
			near = near.merge(_marks[tag.id])
		var found := find_place(near, _tag_size(tag, s), taken, _places.get(tag.id, -1))
		_places[tag.id] = found[1]
		_rects[tag.id] = found[0]
		taken.append([found[0], 6.0])
	for tag: Dictionary in in_view:
		_draw_tag(tag, _rects[tag.id], s)
	hint_rect = Rect2()
	if not hint.is_empty():
		_draw_hint(taken)


## A note with a pointer to what it is about.
func _draw_hint(taken: Array) -> void:
	var about: Rect2 = _rects.get(hint.tag, Rect2()) if hint.has("tag") else body(hint.near).grow_side(SIDE_TOP, hint.get("above", 20) * scale_now())  # Not over his strength.
	if not about.has_area() or not free.intersects(about):
		return
	var size_ := Vector2(Paper.wide(hint.text, Comfort.letters(28)) + 36, 54 * Comfort.size())
	var found := find_place(about.grow(26), size_, taken, _hint_place, [0.0, 34.0, 80.0, 140.0, 220.0, 320.0])
	_hint_place = found[1]
	var rect: Rect2 = found[0]
	if (bodies() + _marks.values()).any(func(other: Rect2) -> bool: return other.intersects(rect)):
		return
	hint_rect = rect
	var middle := rect.get_center()
	var to := middle.clamp(about.position, about.end)
	var from := to.clamp(rect.position + Vector2(20, 4), rect.end - Vector2(20, 4))
	var side := (to - from).normalized().orthogonal() * 13
	pen.draw_colored_polygon(PackedVector2Array([from + side, to, from - side]), Paper.of("ours"))
	Paper.sheet(pen, rect, Paper.of("ours"), Paper.of("ink"), 2.5)
	Paper.write(pen, rect.position + Vector2(18, 37 * Comfort.size()), hint.text, Comfort.letters(28), Paper.of("sheet"))


func _draw_tag(tag: Dictionary, rect: Rect2, s: float) -> void:
	var from := body(tag.view)
	var to := Vector2(from.get_center().x, from.position.y + 10)
	if _marks.has(tag.id):  # Never through the sign above him.
		to.y = (_marks[tag.id] as Rect2).position.y
	var near := to.clamp(rect.position, rect.end)
	if near.distance_to(to) > 34 * s:
		pen.draw_line(near, to, Paper.of("ink", 0.7), 2.0)
	var fill := Paper.of("dark" if tag.sure else "sheet")
	var ink := Paper.of("on_dark" if tag.sure else "ink")
	Paper.sheet(pen, rect, fill, Paper.of("ink" if tag.text != "" else "theirs"), 2.5)
	if tag.sure:  # The double edge.
		var inner := Paper.outline(rect.grow(-4), 0.8)
		inner.append(inner[0])
		pen.draw_polyline(inner, ink, 1.6)
	var base := rect.position + Vector2(11 * s, 36 * s)
	if tag.text != "":
		Symbols.write(pen, base, tag.text, int(SMALL * s), ink)
		if tag.more != "":
			Symbols.write(pen, base + Vector2(Symbols.wide(tag.text, int(SMALL * s)) + 8 * s, 0), tag.more, int(26 * s), ink, Paper.bold)
	if tag.back != "":
		var y := rect.end.y - 21 * s
		if tag.sure:
			pen.draw_rect(Rect2(rect.position.x + 5, rect.end.y - 37 * s, rect.size.x - 10, 32 * s), Paper.of("sheet"))
		elif tag.text != "":
			pen.draw_line(Vector2(rect.position.x + 6, y - 15 * s), Vector2(rect.end.x - 6, y - 15 * s), Paper.of("faint"), 1.5)
		Paper.arrow_back(pen, Vector2(rect.position.x + 20 * s, y), 18 * s, Paper.of("theirs"))
		Paper.write(pen, Vector2(rect.position.x + 36 * s, y + 9 * s), tag.back, int(27 * s), Paper.of("theirs"))


## At the edge of the screen, for a ? or ! that is out of view.
func _draw_arrows() -> void:
	var used: Array = _marks.values() + bodies()
	for one in people:
		var at := view.to_screen((one.view as SoldierView).position)
		var down: bool = one.get("down", 0) > 0
		if (one.mark == "" and not down) or free.grow(30).has_point(at):
			continue
		var room := free.grow(-44)
		var edge := at.clamp(room.position, room.end)
		for i in 6:  # They stay apart, also from the marks in view and the panels.
			if (used + panels).any(func(rect: Rect2) -> bool: return rect.grow(24).has_point(edge)):
				edge = (edge + (Vector2(0, -58) if absf(at.x - edge.x) > absf(at.y - edge.y) else Vector2(-58, 0))).clamp(room.position, room.end)
		used.append(Rect2(edge - Vector2(20, 25), Vector2(40, 50)))
		var way := (at - edge).normalized()
		var side := way.orthogonal()
		var tip := PackedVector2Array([edge + way * 42, edge + way * 22 + side * 24, edge + way * 22 - side * 24, edge + way * 42])
		pen.draw_polyline(tip, Paper.of("sheet"), 6.0)  # A rim, or it is lost on the red.
		pen.draw_colored_polygon(tip.slice(0, 3), Paper.of("ours" if down else "theirs"))
		if down:
			var text: String = "%s is down" % one.name
			var wide := Paper.wide(text, 27) + 20
			var note := Rect2(Vector2(clampf(edge.x - wide / 2, free.position.x + 6, free.end.x - wide - 30), edge.y - 20), Vector2(wide, 40))
			Paper.sheet(pen, note, Paper.of("ours"), Paper.of("sheet"), 2.5)
			Paper.write(pen, note.position + Vector2(10, 29), text, 27, Paper.of("sheet"))
		else:
			_draw_mark(Rect2(edge - Vector2(20, 25), Vector2(40, 50)), one.mark, 1.0)
