extends SceneTree
## Repeats the trial of ADR-059 with the real rules of game/sim/mission/: four of yours against four or five in cover.
## The commander is simple: one soldier after the other, looking one action ahead. It doesn't plan for two, so a person may do better.
## Run it with game/tools/approaches.sh. Arguments: approach, fights, first seed.

const TURNS := 15
## Low walls and a hedge that look west, and some trees to get there.
const PLACE := {
	"name": "The trial", "cols": 30, "rows": 17,
	"lines": [
		{"kind": "low_wall", "points": [[2920, 706], [2920, 1262]]},
		{"kind": "low_wall", "points": [[3080, 1262], [3080, 1540]]},
		{"kind": "hedge", "points": [[3000, 1540], [3000, 1957]]},
	],
	"things": [
		{"kind": "tree", "x": 1520, "y": 636}, {"kind": "tree", "x": 1680, "y": 1192}, {"kind": "tree", "x": 1920, "y": 1609},
		{"kind": "tree", "x": 2240, "y": 914}, {"kind": "tree", "x": 2320, "y": 1331}, {"kind": "tree", "x": 2640, "y": 358},
		{"kind": "tree", "x": 3200, "y": 358}, {"kind": "tree", "x": 3280, "y": 2165}, {"kind": "tree", "x": 2720, "y": 2165},
	],
}
const ENEMIES := [["enemy_rifleman", 18, 5], ["enemy_gunner", 18, 7], ["enemy_rifleman", 19, 9], ["enemy_rifleman", 19, 12], ["enemy_rifleman", 22, 8]]
const TEAM: Array[String] = ["gunner", "rifleman", "rifleman", "scout"]
const FRONT := [[4, 8], [6, 6], [6, 10], [5, 12]]
const SIDE := [[6, 8], [19, 0], [22, 1], [21, 16]]
## Name: where they start, whether the enemy knows them, and whether they only shoot.
const WAYS := {
	"front-shoot": [FRONT, true, true],
	"front": [FRONT, true, false],
	"side": [SIDE, true, false],
	"side-hidden": [SIDE, false, false],
	"village": [],  # The mission village_fight as it is.
}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var way: Array = WAYS[args[0]]
	var level := Level.from_data(PLACE)
	for against: int in [4, 5] if not way.is_empty() else [4]:
		var won := 0
		var turns := 0
		var out := 0
		var lost := 0
		var fights := int(args[1])
		for i in fights:
			var m := _fight(level, way, against, i + 1)
			won += 1 if m.over == "won" else 0
			turns += mini(m.turn, TURNS)
			for s in m.soldiers:
				if s.side == Squad.OURS:
					lost += s.type.strength - s.strength
					out += 1 if s.is_out() else 0
		print("%-12s against %d: won %3d%%, turns %.1f, strength lost %.1f, soldiers out %.2f" % [args[0], against, won * 100 / fights, float(turns) / fights, float(lost) / fights, float(out) / fights])
	quit()


func _fight(level: Level, way: Array, against: int, with_seed: int) -> Mission:
	var m := Mission.start("village_fight", with_seed) if way.is_empty() else Mission.on(level, with_seed)
	if not way.is_empty():
		m.is_open = way[1]
		m.win = {"kind": "all_out"}
		for i in TEAM.size():
			m.add(Squad.OURS, TEAM[i], level.at(way[0][i][0], way[0][i][1]))
		for i in against:
			m.add(Squad.THEIRS, ENEMIES[i][0], level.at(ENEMIES[i][1], ENEMIES[i][2]), 3)
		m.look_round()
	while m.over == "" and m.turn <= TURNS:
		for s in m.soldiers:
			if s.side == Squad.OURS:
				for again in 2:  # Again when someone unknown stopped him.
					if not s.is_out() and not s.acted and not (again == 1 and s.moved):
						_play(m, s, not way.is_empty() and way[2])
		m.end_turn()
	return m


func _play(m: Mission, s: Squad, only_shoot: bool) -> void:
	var foes := m.foes(s)
	var reach := m.reach(s.id)
	var best := -1e9
	var choice: Array = [s.hex, "", 0]
	for hex: int in [s.hex] + Array(reach.hexes):
		var near := 99
		for other in foes:
			near = mini(near, m.level.distance(hex, other.hex))
		for old in m.remembered():
			near = mini(near, m.level.distance(hex, old.hex))
		if hex != s.hex and near > 1 and (hex * 7 + m.turn) % 3 > 0:
			continue  # A third of the hexes is enough to look at.
		var fear := 0.0
		for threat in Plans.threats(m, s, hex, false):
			fear += threat.chance / 100.0 * 4
		var base := -0.3 * fear - 0.1 * near
		if not m.is_open and Plans._hides(m, s, hex, true):
			base += 1.5
		if base > best:
			best = base
			choice = [hex, "", 0]
		for other in foes:
			for action in s.type.actions:
				if action not in ["shoot", "suppress", "storm", "takedown", "grenades"] or (only_shoot and action != "shoot"):
					continue
				if action in ["storm", "takedown"] and m.level.distance(hex, other.hex) > 1:
					continue
				var target := other.hex if action == "grenades" else other.id
				var plan := Plans.of(m, s, action, target, hex)
				if plan.problem != "":
					continue
				var worth := 0.0
				for hit: Dictionary in plan.hits:
					var harm: float = (hit.min + hit.max) / 2.0 + (4.0 if hit.min >= m.soldiers[hit.id].strength else 0.0)
					if hit.pins == 1 and m.soldiers[hit.id].pinned == Squad.FREE:
						harm += 3.0
					worth += harm * (plan.chance / 100.0) * (-1.5 if m.soldiers[hit.id].side == s.side else 1.0)
				if base + worth > best:
					best = base + worth
					choice = [hex, action, target]
	if choice[0] != s.hex:
		m.move(s.id, choice[0])
	if s.hex == choice[0] and choice[1] != "" and not s.is_out():
		m.act(s.id, choice[1], choice[2])
