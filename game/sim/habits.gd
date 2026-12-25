class_name Habits
extends RefCounted
## Probe.

var raw := {"storm": 0, "lead3": "-", "lead4": "-", "lead5": "-", "leadmove": "-", "fire": "-", "shell": 0, "smoke": 0, "most": [], "move": []}
var _best := 0
var _bestm := 0


func see(b: Battle) -> void:
	var book := b.known[1]
	var seen := func(id: int) -> bool: return book.has(id) and book[id].seen
	for e in b.events:
		if e.beat != b.beat:
			continue
		if e.t in ["stormed", "repelled"] and b.unit(e.unit).side == 0 and seen.call(e.unit) and raw.storm == 0:
			raw.storm = b.turn
		if e.t in ["barrage", "smoke"] and b.unit(e.unit).side == 0 and raw[{"barrage": "shell", "smoke": "smoke"}[e.t]] == 0:
			raw[{"barrage": "shell", "smoke": "smoke"}[e.t]] = b.turn
		if e.t == "fire" and b.unit(e.unit).side == 0 and raw.fire == "-" and seen.call(e.unit):
			raw.fire = b.unit(e.unit).type.id
			raw.tf = b.turn
	var hexes := PackedInt32Array()
	var moving := PackedInt32Array()
	for u in b.units:
		if u.side == 1 or not u.alive or not seen.call(u.id) or u.kind == UnitType.SCOUTS or u.broken:
			continue
		hexes.append(u.hex)
		if u.moved or u.order.type == Order.ASSAULT:
			moving.append(u.hex)
		if u.moved:
			if raw.leadmove == "-":
				raw.leadmove = u.type.id
			var d := 99
			for e in b.units:
				if e.side == 1 and e.alive:
					d = mini(d, b.map.gap(u.hex, e.hex))
			for n in [3, 4, 5]:
				if d <= n and raw["lead%d" % n] == "-":
					raw["lead%d" % n] = u.type.id
					raw["t%d" % n] = b.turn
	if hexes.size() > _best:
		_best = hexes.size()
		raw.most = [b.turn, [2, 3, 4].map(func(l: int) -> Array: return _groups(b, hexes, l))]
	if moving.size() > _bestm:
		_bestm = moving.size()
		raw.move = [b.turn, [2, 3, 4].map(func(l: int) -> Array: return _groups(b, moving, l))]


func _groups(b: Battle, hexes: PackedInt32Array, link: int) -> Array:
	var left := Array(hexes)
	var sizes := []
	while not left.is_empty():
		var group := [left.pop_back()]
		var i := 0
		while i < group.size():
			for h: int in left.duplicate():
				if b.map.gap(h, group[i]) <= link:
					left.erase(h)
					group.append(h)
			i += 1
		sizes.append(group.size())
	sizes.sort()
	sizes.reverse()
	return sizes
