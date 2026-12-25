class_name UnitType
extends RefCounted
## The fixed values of a kind of unit, read from data/units.json.

const RIFLES := 0
const MG := 1
const SCOUTS := 2
const TANK := 3
const MORTAR := 4
const ANTI_TANK := 5
const ENGINEERS := 6
const CREW := 7  ## Of a gun that it left behind.

static var all: Array[UnitType] = _load()

var id: String
var name: String
var speed: int
var min_range: int
var range_max: int
var soft: int
var hard: int
var press: int  ## Extra suppression on units without armour, on top of its attack.
var armour: int
var sight: int
var sight_cover: int
var blind: int  ## How far it sees a quiet enemy outside its front.
var blind_cover: int
var watch: int  ## How far in front it closes the way home of enemies, in hexes.
var foot: bool
var vehicle: bool
var engine: bool
var barrage: int
var lane: int  ## The suppression its fire lane adds on a beat, 0 when it can't lay one.
var builds: bool  ## Can make bridges.
var rides: bool  ## Can climb on a tank.
var gun: bool  ## Its crew can leave it behind, and others can man it.
var mans: bool  ## Can man an empty gun.
var takes: bool  ## Can take a place, and not only hold it.
var worth: int
var cost: int  ## In supplies, 0 when it is not for sale.
var role: String  ## What it is good for, in one line.
var beat: String  ## How to fight it, in one line.


static func _load() -> Array[UnitType]:
	var list: Array[UnitType] = []
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json")):
		var t := UnitType.new()
		t.id = d.id
		t.name = d.name
		t.speed = int(d.speed)
		t.min_range = int(d.min_range)
		t.range_max = int(d.range)
		t.soft = int(d.soft)
		t.hard = int(d.hard)
		t.press = int(d.get("press", 0))
		t.armour = int(d.armour)
		t.sight = int(d.sight)
		t.sight_cover = int(d.sight_cover)
		t.blind = int(d.blind)
		t.blind_cover = int(d.blind_cover)
		t.watch = int(d.get("watch", 0))
		t.foot = d.foot
		t.vehicle = d.vehicle
		t.engine = d.engine
		t.barrage = int(d.get("barrage", 0))
		t.lane = int(d.get("lane", 0))
		t.builds = d.get("builds", false)
		t.rides = d.get("rides", false)
		t.gun = d.get("gun", false)
		t.mans = d.get("mans", false)
		t.takes = d.get("takes", true)
		t.worth = int(d.worth)
		t.cost = int(d.get("cost", 0))
		t.role = d.role
		t.beat = d.beat
		list.append(t)
	return list


static func index(type_id: String) -> int:
	for i in all.size():
		if all[i].id == type_id:
			return i
	push_error("Unknown unit type " + type_id)
	return -1
