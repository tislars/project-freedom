extends SceneTree
## Repeats the trial of ADR-059 with the real rules of game/sim/mission/: four of yours against four or five in cover.
## The commander is the one of commander.gd.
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
						Commander.fight(m, s, not way.is_empty() and way[2], -1, [] as Array[Dictionary])
		m.end_turn()
	return m
