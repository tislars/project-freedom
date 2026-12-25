class_name HisFile
extends RefCounted
## What an enemy commander has written down about how you fight, and how he uses it. It only holds what his troops saw
## (Habits), and you can read all of it.

const LINES := {"pace": ["early", "late"], "groups": ["one", "two"], "lead": ["tanks", "infantry"]}
const KEEPS := 5
const SURE := 4  ## This many the same of the last five is a conviction.
const POST := 3  ## Hexes in front of his men where the unit stands that he prepares.
const UNTIL := 1  ## The last turn on which that unit waits there.
const ASIDE := 30  ## Movement points that a hex near the shortest way counts extra, to find the other way in.
const PLAIN := {"early": "an early attack", "late": "a late attack", "one": "one group", "two": "two groups", "tanks": "tanks in front", "infantry": "infantry in front"}
const FIT := {  ## Who he prepares, best first.
	"early": ["mg", "atgun", "rifles"], "late": ["tank", "rifles", "mg"], "one": ["mg", "tank", "rifles"], "two": ["rifles", "tank", "mg"],
	"tanks": ["atgun", "tank", "engineers"], "infantry": ["mg", "rifles", "tank"]}

var pages: Dictionary = {}  ## Line to its last marks, oldest first.


static func from_dict(d: Dictionary) -> HisFile:
	var f := HisFile.new()
	for line: String in LINES:
		var page: Variant = d.get(line, [])
		f.pages[line] = (page as Array).filter(func(m: Variant) -> bool: return m in LINES[line]).slice(-KEEPS) if page is Array else []
	return f


## What he is sure of on this line, or "".
func conviction(line: String) -> String:
	for mark: String in LINES[line]:
		if (pages[line] as Array).count(mark) >= SURE:
			return mark
	return ""


func convictions() -> Dictionary:
	var sure := {}
	for line: String in LINES:
		if conviction(line) != "":
			sure[line] = conviction(line)
	return sure


## What he is sure of, the surest first.
func surest() -> Array:
	var sure := convictions()
	var lines := sure.keys()
	lines.sort_custom(func(a: String, b: String) -> bool:
		var n := [pages[a].count(sure[a]), pages[b].count(sure[b])]
		return n[0] > n[1] if n[0] != n[1] else LINES.keys().find(a) < LINES.keys().find(b))
	return lines.map(func(line: String) -> String: return sure[line])


## Adds the marks of one battle. When he was sure and is wrong for the second time in a row, he tears out that page.
func add(marks: Dictionary) -> void:
	for line: String in marks:
		var page: Array = pages[line]
		var sure := conviction(line)
		if sure != "" and marks[line] != sure and page[-1] != sure:
			page.clear()
			continue
		page.append(marks[line])
		if page.size() > KEEPS:
			page.pop_front()


## Lets him count on the file in a battle where you have to take a place. scenario: see Front.scenario. For what he is most sure of,
## one of his units is ready. The briefing says all of it.
func prepare(scenario: Dictionary, who: String) -> void:
	var sure := convictions()
	if sure.is_empty() or int(scenario.attacker) != 0 or (scenario.places as Array).is_empty():
		return
	scenario.expects = sure
	var ready := ""
	for mark: String in surest():
		ready = _post(scenario, mark)
		if ready != "":
			break
	scenario.brief += " %s expects %s%s." % [who, Forecast._list(PackedStringArray(surest().map(func(mark: String) -> String: return PLAIN[mark]))), ready]


## Puts one unit where it is ready for this, but never the first, which holds the place. Returns how the briefing says that, or "" when he has
## nobody for it, or doesn't hold the region yet.
func _post(d: Dictionary, mark: String) -> String:
	var line: Array = d.enemy[0]
	var one := -1
	for kind: String in FIT[mark]:
		one = line.rfind_custom(func(e: Array) -> bool: return e[0] == kind)
		if one > 0:
			break
	var home: Array = line[0].slice(1, 3)
	if one < 1 or not (d.places as Array).any(func(p: Dictionary) -> bool: return home in p.hexes):
		return ""
	var unit: Array = line[one]
	if mark == "late":
		d.post = {"name": unit[3], "hex": [unit[1], unit[2]], "until": UNTIL}
		return ". His %s waits in reserve" % unit[3]
	var map := BattleMap.new(d.rows)
	var taken := line.map(func(e: Array) -> int: return map.at(int(e[1]), int(e[2])))
	var from := map.at(int(d.player[0][0][1]), int(d.player[0][0][2]))
	var to: int = taken[0]
	var foot := mark != "tanks"
	var way := BattleMap.route(map.flood(from, foot)[1], to)
	if mark == "two":
		var extra := PackedInt32Array()
		extra.resize(map.count)
		for h in map.count:
			if Array(way).any(func(w: int) -> bool: return map.gap(w, h) <= 1 and map.gap(w, to) > 1):
				extra[h] = ASIDE
		way = BattleMap.route(map.flood(from, foot, extra)[1], to)
	var kind := UnitType.all[UnitType.index(unit[0])]
	var spot := -1
	var best := 0
	for h in map.count:
		var off := Array(way).map(func(w: int) -> int: return map.gap(w, h)).min() as int if map.gap(h, to) <= POST else POST
		if off > 1 or h in taken or (map.foot_cost if kind.foot else map.wheel_cost)[h] == 0:
			continue
		var s := 100 + map.gap(h, to) * 4 - off * 2 + (map.cover[h] * 8 if kind.foot else 0)
		if s > best:
			best = s
			spot = h
	if spot < 0:
		return ""
	unit[1] = spot % map.width
	unit[2] = spot / map.width
	d.post = {"name": unit[3], "hex": [unit[1], unit[2]], "until": UNTIL}
	return ". His %s stands ready %s" % [unit[3], "on the other way in" if mark == "two" else "in front"]
