class_name TestSuite
extends RefCounted

var failures: PackedStringArray = []
var checks: int = 0


func same(got: Variant, want: Variant, what: String) -> void:
	checks += 1
	if got != want:
		failures.append("%s: got %s, want %s" % [what, got, want])


func yes(ok: bool, what: String) -> void:
	same(ok, true, what)


## An open field with some changed hexes: {Vector2i(column, row): letter}.
static func field(changes: Dictionary = {}, more: Dictionary = {}, weather: String = "summer") -> Battle:
	var rows: Array = []
	for r in 12:
		var row := ""
		for c in 16:
			row += changes.get(Vector2i(c, r), ".")
		rows.append(row)
	var b := Battle.new()
	b.data = {"attacker": 0, "turns": 8, "immediate": true, "places": [{"name": "Halden", "hexes": [[15, 0]]}]}
	b.data.merge(more, true)
	b.conditions = Conditions.named(weather)
	b.map = BattleMap.new(rows, b.conditions)
	b.mark_places()
	b.command.fill(Command.start(b.last_turn()))
	return b


static func put(b: Battle, side: int, type: String, c: int, r: int, facing: int = -1) -> Unit:
	return b.add(side, UnitType.index(type), b.map.at(c, r), facing if facing >= 0 else (0 if side == 0 else 3))


static func way(b: Battle, list: Array) -> PackedInt32Array:
	var p := PackedInt32Array()
	for v: Vector2i in list:
		p.append(b.map.at(v.x, v.y))
	return p
