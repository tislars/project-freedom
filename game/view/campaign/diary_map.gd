class_name DiaryMap
extends Control
## The small drawing on a page of the diary: the level, the ways yours walked in blue pencil, and a mark where somebody went down or was lost.
## It makes one small picture of the level's own, a few parts at a time while the page is there already. It goes when the page does.

signal turned(by: int)  ## A tap on the left half is a page back, on the right half one on.

const HALVED := 3  ## So often a side of the picture is halved: an eighth of its width.
const AT_ONCE := 2  ## Parts that are read at the same time. Each takes 4 MB until it is small.
const PALE := 0.72  ## So that the pencil stands out.

var _level: String
var _index: Dictionary
var _colours: Dictionary
var _ways: Array
var _marks: Array
var _cols: int
var _picture: Image
var _texture: ImageTexture
var _waiting: Array = []
var _reading: Array[Reading] = []


class Reading:
	var task: int
	var tile: Dictionary
	var picture: Image


## `page` is one of Campaign.diary().
static func make(page: Dictionary) -> DiaryMap:
	var it := DiaryMap.new()
	it._level = page.level
	it._index = LevelView.read_index(page.level)
	it._colours = Paper.NIGHT if it._index.time == "night" else Paper.DAY
	it._ways = page.ways
	it._marks = page.marks
	it._cols = page.cols
	it._picture = Image.create_empty(int(it._index.w) >> HALVED, int(it._index.h) >> HALVED, false, Image.FORMAT_RGBA8)
	it._picture.fill(LevelView.PAPER[it._index.time])  # Otherwise the edges of the parts show.
	it._texture = ImageTexture.create_from_image(it._picture)
	it._waiting = it._index.tiles.duplicate()
	return it


func _ready() -> void:
	resized.connect(queue_redraw)


func is_ready() -> bool:
	return _waiting.is_empty() and _reading.is_empty()


func _process(_delta: float) -> void:
	while _reading.size() < AT_ONCE and not _waiting.is_empty():
		var one := Reading.new()
		one.tile = _waiting.pop_front()
		var path := "%s%s/%s" % [LevelView.FOLDER, _level, one.tile.file]
		one.task = WorkerThreadPool.add_task(func() -> void: one.picture = _read(path))
		_reading.append(one)
	for one: Reading in _reading.duplicate():
		if WorkerThreadPool.is_task_completed(one.task):
			WorkerThreadPool.wait_for_task_completion(one.task)
			_reading.erase(one)
			_picture.blend_rect(one.picture, Rect2i(Vector2i.ZERO, one.picture.get_size()), Vector2i(int(one.tile.x) >> HALVED, int(one.tile.y) >> HALVED))
			if _reading.is_empty() or _waiting.is_empty() or _waiting.size() % 6 == 0:
				_texture.update(_picture)
				queue_redraw()
	if is_ready():
		set_process(false)


func _exit_tree() -> void:
	_waiting.clear()
	for one in _reading:
		WorkerThreadPool.wait_for_task_completion(one.task)
	_reading.clear()


static func _read(path: String) -> Image:
	var picture := Image.new()
	picture.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))
	picture.convert(Image.FORMAT_RGBA8)
	for i in HALVED:
		picture.shrink_x2()
	return picture


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		turned.emit(-1 if event.position.x < size.x / 2.0 else 1)


# --- The drawing ---


func _scale() -> float:
	return minf((size.x - 24) / float(_index.w), (size.y - 24) / float(_index.h))


## The middle of a hex, on the page.
func spot(hex: int) -> Vector2:
	@warning_ignore("integer_division")
	var ground := Vector2(Level.centre_of(hex % _cols, hex / _cols))
	var scale_ := _scale()
	return (LevelProjection.to_picture(ground) - Vector2(_index.x, _index.y)) * scale_ + (size - Vector2(_index.w, _index.h) * scale_) / 2.0


func _draw() -> void:
	var pen := Ink.on(self)
	Paper.sheet(pen, Rect2(Vector2.ZERO, size - Vector2(4, 5)), LevelView.PAPER[_index.time], Paper.of("ink"), 2.5)
	pen.done()
	var wide := Vector2(_index.w, _index.h) * _scale()
	draw_texture_rect(_texture, Rect2((size - wide) / 2.0, wide), false, Color(1, 1, 1, PALE))
	pen = Ink.on(self)
	for i in _ways.size():
		_draw_way(pen, _ways[i].hexes, i)
	for mark: Dictionary in _marks:
		_draw_mark(pen, mark)
	for mark: Dictionary in _marks:
		_draw_name(pen, mark)
	pen.done()


## Twice, a little beside itself, as a hand draws. Two who walked together lie next to each other.
func _draw_way(pen: Ink, hexes: Array, nth: int) -> void:
	var blue: Color = _colours.ours
	var beside := Vector2.from_angle(nth * 2.4) * 3.0
	var stops := PackedVector2Array()
	for hex: int in hexes:
		stops.append(spot(hex) + beside)
	pen.draw_circle(stops[0], 5.0, blue)
	if stops.size() < 2:
		return
	for again in 2:
		var line := PackedVector2Array()
		for i in stops.size() - 1:
			var a := stops[i]
			var b := stops[i + 1]
			for step in 6:
				var at := a.lerp(b, step / 6.0)
				at += (b - a).orthogonal().normalized() * sin(step / 6.0 * PI) * a.distance_to(b) * 0.05 * (1.0 if (i + nth) % 2 == 0 else -1.0)
				line.append(at + Vector2(sin(at.x * 0.31 + again * 2.0), cos(at.y * 0.37 + again * 2.0)) * (0.7 + again * 0.6))
		line.append(stops[-1])
		pen.draw_polyline(line, Color(blue, 0.9 if again == 0 else 0.4), 3.0 if again == 0 else 2.0)
	var way := (stops[-1] - stops[-2]).normalized()
	for turn: float in [2.6, -2.6]:
		pen.draw_line(stops[-1], stops[-1] + way.rotated(turn) * 13.0, blue, 3.0)


## A ring: he went down there. A cross: he is gone. In a ring too: they have him.
func _draw_mark(pen: Ink, mark: Dictionary) -> void:
	var at := spot(mark.hex)
	for rim: bool in [true, false]:
		var colour: Color = _colours.sheet if rim else _colours.ink
		var line := 9.0 if rim else 4.0
		if mark.what != "lost":
			pen.draw_circle(at, 13.0, colour, false, line)
		if mark.what != "down":
			var arm := 12.0 if mark.what == "lost" else 7.0
			for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
				pen.draw_line(at - d * arm, at + d * arm, colour, line)


func _draw_name(pen: Ink, mark: Dictionary) -> void:
	var letters := Comfort.letters(24)
	var wide := Paper.wide(mark.name, letters)
	var at := spot(mark.hex) + Vector2(-wide / 2.0, letters + 18.0)
	at.x = clampf(at.x, 12, size.x - wide - 16)
	if at.y > size.y - 14:
		at.y -= letters + 44.0
	pen.draw_text(Paper.bold, at, mark.name, letters, _colours.ink, 9, _colours.sheet)
