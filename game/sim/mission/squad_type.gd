class_name SquadType
extends RefCounted
## The fixed values of a kind of soldier, read from data/units.json.

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
static var all: Dictionary = _load()  ## id -> SquadType

var id: String
var name: String
var strength: int
var speed: int
var reach: int  ## How far it shoots.
var damage_min: int
var damage_max: int
var actions: PackedStringArray
var is_tank: bool  ## See Tank.
var is_officer: bool  ## He sends the reserve, see Alarm.is_led().
var nose: int  ## How far the dog beside him smells, 0 for who has none. See Nose.


static func _load() -> Dictionary:
	var types := {}
	for d: Dictionary in data.types:
		var t := SquadType.new()
		t.id = d.id
		t.name = d.name
		t.strength = int(d.strength)
		t.speed = int(d.speed)
		t.reach = int(d.range)
		t.damage_min = int(d.damage[0])
		t.damage_max = int(d.damage[1])
		t.actions = PackedStringArray(d.actions)
		t.is_tank = d.get("tank", false)
		t.is_officer = d.get("officer", false)
		t.nose = int(d.get("nose", 0))
		types[t.id] = t
	return types


## How far it can sneak: half its speed, rounded up.
func sneak() -> int:
	@warning_ignore("integer_division")
	return (speed + 1) / 2


## How far anyone gets who is pinned.
static func crawl() -> int:
	return int(data.moving.crawl.most)


## A number of an action, such as number("storm", "damage").
static func number(action: String, what: String) -> int:
	return int(data.actions[action][what])
