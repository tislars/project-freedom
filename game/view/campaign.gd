class_name Campaign
extends RefCounted
## The campaign that is being played, and its save: the front, and what the player has planned this week.
## Saved after every order, march and battle, so leaving at any moment loses nothing that was decided.

const SAVE := "user://campaign.json"
const BATTLE := "user://campaign-battle.json"  ## The battle the player leads, saved like any other.
const FILES := "user://files.json"  ## What each commander has on you. It goes on in the next campaign against him.
const VERSION := 1  ## Goes up when an older campaign can't go on.
const NOBODY := -1

var front: Front  ## The truth. While you plan, as it was when the week began: that is all the enemy may see.
var mine: Front  ## While you plan: the same, with your columns split and joined.
var orders: Dictionary = {}  ## Your column id to the regions on its way.
var led: int = NOBODY  ## The region of the battle you lead this week.
var told: bool = true  ## The report of the last week has been read.
var file: HisFile  ## What this commander has on you.


static func begin(seed_number: int) -> Campaign:
	var c := Campaign.new()
	c.front = Front.create(Front.load_data(), seed_number)
	c.mine = c.front.copy()
	c._open_file()
	DirAccess.remove_absolute(BATTLE)
	c.save()
	return c


## The saved campaign, or null.
static func resume() -> Campaign:
	var d := BattleScreen.stored(SAVE)
	if d.get("version") != float(VERSION):
		return null
	var c := Campaign.new()
	var data := Front.load_data()
	c.front = Front.from_dict(data, d.front)
	c.mine = Front.from_dict(data, d.mine)
	for key: String in d.orders:
		c.orders[int(key)] = PackedInt32Array(d.orders[key])
	c.led = int(d.led)
	c.told = d.told
	c._open_file()
	return c


static func outdated() -> bool:
	var d := BattleScreen.stored(SAVE)
	return not d.is_empty() and d.get("version") != float(VERSION)


func save() -> void:
	var ways := {}
	for id: int in orders:
		ways[str(id)] = Array(orders[id])
	BattleScreen.store(SAVE, {"version": VERSION, "front": front.to_dict(), "mine": mine.to_dict(), "orders": ways, "led": led, "told": told})


static func forget() -> void:
	DirAccess.remove_absolute(SAVE)
	DirAccess.remove_absolute(BATTLE)


## What comes now: "battles", "report" or "plan".
func phase() -> String:
	if not front.fights.is_empty():
		return "battles"
	return "plan" if told else "report"


func commander() -> Dictionary:
	return front.leader()


## Does the enemy hold the radio post? Then it plans after you, because it hears where one of your columns goes.
func overheard() -> bool:
	return front.holders[front.prize("radio")] == 1


## Sends a column this way, or lets it stay. Returns why it can't.
func send(id: int, path: PackedInt32Array) -> String:
	var no := mine.problem(mine.column(id), path)
	if no == "":
		if path.is_empty():
			orders.erase(id)
		else:
			orders[id] = path
		save()
	return no


## Moves units to another column in their region, or to a new one (to: -1). Returns why they can't.
func regroup(id: int, names: Array, to: int) -> String:
	var no := mine.regroup_problem(id, names, to)
	if no == "":
		mine.regroup(id, names, to)
		# Foot units can't follow the way that engines were going.
		for key: int in orders.keys():
			if mine.column(key).is_empty() or mine.problem(mine.column(key), orders[key]) != "":
				orders.erase(key)
		save()
	return no


## Your unit with this name.
func veteran(unit_name: String) -> Array:
	return _find(mine, unit_name)


static func _find(f: Front, unit_name: String) -> Array:
	for c in f.columns + f.away:
		for u: Array in c.units:
			if c.side == 0 and u[1] == unit_name:
				return u
	return []


## Can this unit choose a path? It can still change its mind until the march.
func can_choose(unit_name: String) -> bool:
	return _find(front, unit_name) in front.ready_to_learn(0)


func choose(unit_name: String, path: String) -> void:
	if can_choose(unit_name) and Skill.paths(veteran(unit_name)[0]).any(func(p: Dictionary) -> bool: return p.id == path):
		veteran(unit_name)[4] = path
		save()


func march(enemy_orders: Dictionary) -> void:
	mine.march(orders.merged(enemy_orders))
	front = mine
	mine = front.copy()
	orders = {}
	led = NOBODY
	told = false
	save()


func lead(r: int) -> void:
	led = r
	save()


func settle(r: int, won: int, left: Array[Dictionary]) -> void:
	front.settle(r, won, left)
	mine = front.copy()
	save()


func read_report() -> void:
	told = true
	save()


# --- His file on you ---


func _open_file() -> void:
	var page: Variant = BattleScreen.stored(FILES).get(commander().name)
	file = HisFile.from_dict(page if page is Dictionary else {})


## Adds what his troops saw in a battle that you led.
func write_down(marks: Dictionary) -> void:
	file.add(marks)
	var all := BattleScreen.stored(FILES)
	all[commander().name] = file.pages
	BattleScreen.store(FILES, all)


## The battle in this region as you lead it: he counts on what is in his file.
func scenario(r: int) -> Dictionary:
	var d := front.scenario(r)
	file.prepare(d, commander().name)
	return d
