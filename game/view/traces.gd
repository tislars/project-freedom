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
					marks.append(mark.merged({"kind": "track", "hex": e.from, "to": e.to} if e.t == "move" else {"kind": "wreck", "hex": e.hex}))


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
	var snow: bool = ground.look.get("snow", 0.0) > 0
	for m in marks:
		if m.kind == "track" and _happened(m):
			var v := (_at(m.to) - _at(m.hex)).normalized().orthogonal() * 7
			for side in [-1, 1]:
				on.draw_dashed_line(_at(m.hex) + v * side, _at(m.to) + v * side, Color("3a3222", 0.4 if snow else 0.3), 3.5, 3.0)
	for m in marks:
		if m.kind == "crater" and _happened(m):
			var p := _at(m.hex) + Vector2((m.hex * 13 + m.turn * 5) % 31 - 15, (m.hex * 7 + m.turn * 11) % 27 - 13)
			on.draw_circle(p, 10, Color("4a3e2a", 0.35), true, -1, true)
			on.draw_circle(p, 6.5, Color("231c12", 0.6), true, -1, true)
			on.draw_arc(p, 7, PI * 0.1, PI * 0.9, 10, Color("a3936a", 0.45), 1.5, true)
	for m in marks:
		if not _happened(m) or not m.kind in ["house", "wreck"]:
			continue
		var p := _place(m)
		if m.kind == "house":
			var h: Dictionary = ground.houses[m.house]
			on.draw_set_transform(p, h.angle)
			on.draw_rect(Rect2(-h.size / 2, h.size), Color("1e1813", 0.88))
			on.draw_rect(Rect2(-h.size / 2 + Vector2(3, 3), h.size - Vector2(6, 6)), Color("3b3027"))
			on.draw_set_transform(Vector2.ZERO)
		else:
			on.draw_set_transform(p, 0.3)
			on.draw_rect(Rect2(-15, -9, 30, 18), Color("17140f"))
			on.draw_rect(Rect2(-6, -6, 13, 12), Color("2e2820"))
			on.draw_line(Vector2(5, 0), Vector2(20, -4), Color("17140f"), 3.0)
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
