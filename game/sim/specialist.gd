class_name Specialist
extends RefCounted
## Someone with one trick, who goes along with a foot unit and can use it once per battle. Read from data/specialists.json.

const FORD_COST := 12  ## The movement points a ford takes: half speed.
const EARSHOT := 4  ## How far a noise carries, in hexes.

static var all: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/specialists.json"))

var who: int  ## Index in `all`.
var unit: int = -1  ## The unit he or she goes along with. In the enemy's view -1 until it saw the act.
var used: bool = false  ## In the enemy's view only true once it saw that.
var victim: int = -1  ## The enemy whose officer was taken: it can't get an order this turn. Its own side knows that too.
var noticed: bool = false  ## The enemy saw the act.
var shown: bool = false  ## The enemy saw the unit do it.


static func index(id: String) -> int:
	return all.find_custom(func(d: Dictionary) -> bool: return d.id == id)


## Who can come along on this side in this battle, as indexes. Nobody needs a ford over ice.
static func choices(scenario: Dictionary, side: int, weather: Conditions) -> PackedInt32Array:
	var found := PackedInt32Array()
	for id: String in scenario.get("specialists", [[], []])[side]:
		var i := index(id)
		if not (weather.ice and all[i].act == "ford"):
			found.append(i)
	return found


func copy() -> Specialist:
	var s := Specialist.new()
	s.who = who
	s.unit = unit
	s.used = used
	s.victim = victim
	s.noticed = noticed
	s.shown = shown
	return s


## What the other side knows of him or her.
func from_outside() -> Specialist:
	var s := Specialist.new()
	s.who = who
	s.used = noticed
	s.victim = victim
	s.noticed = noticed
	s.shown = shown
	if shown:
		s.unit = unit
	return s


func name() -> String:
	return all[who].name


func act() -> String:
	return all[who].act


## This person as this order leaves them: on turn 1 it can choose someone else, and another unit.
func after(b: Battle, side: int, o: Order) -> Specialist:
	if o == null or b.turn > 1 or o.path.size() != 2:
		return self
	var u := b.unit(o.path[1])
	if not o.path[0] in choices(b.data, side, b.conditions) or u == null or u.side != side or not u.type.foot:
		return self
	var s := copy()
	s.who = o.path[0]
	s.unit = o.path[1]
	return s


## Why the act can't be done on this hex now, or "" when it can.
func problem(b: Battle, h: int) -> String:
	if used:
		return "%s has done this already" % name()
	var u := b.unit(unit)
	if u == null or not u.alive:
		return "%s is gone" % name()
	if u.broken:
		return "%s is with a broken unit" % name()
	if h < 0 or h >= b.map.count:
		return "There is no such place"
	if act() == "officer":
		return "" if b.map.gap(u.hex, h) <= u.type.speed + 2 else "Too far away for %s" % name()
	if act() == "noise":
		return "" if b.map.gap(u.hex, h) <= EARSHOT else "Too far away to hear %s" % name()
	if b.map.gap(u.hex, h) != 1 or b.map.kinds[h] != "~":
		return "%s needs a river right next to this unit" % name()
	return ""


## The hexes where the act does something now. b: the view of his or her own side, so this tells nothing new.
func works_on(b: Battle) -> PackedInt32Array:
	return PackedInt32Array(range(b.map.count).filter(func(h: int) -> bool:
		return problem(b, h) == "" and (act() != "noise" or turned(b, h) >= 0) and (act() != "officer" or _has_officer(b, h))))


func _has_officer(b: Battle, h: int) -> bool:
	var e := b.unit_at(h, 1 - b.unit(unit).side)
	return e != null and e.type.foot


## At the end of a turn: is the unit beside this enemy, outside its front, and does no other enemy see it?
func reaches(b: Battle, e: Unit) -> bool:
	var u := b.unit(unit)
	if used or not u.alive or u.pinned() or u.broken or e == null or not e.alive or not e.type.foot:
		return false
	return b.map.gap(u.hex, e.hex) == 1 and not b.map.in_front(e.hex, e.facing, u.hex) and not b.units.any(func(f: Unit) -> bool: return f != e and f.side == e.side and f.alive and b.can_see(f, u))


## The way the enemy on this hex would face after the noise, or -1 when it takes no notice.
func turned(b: Battle, h: int) -> int:
	var u := b.unit(unit)
	var e := b.unit_at(h, 1 - u.side)
	if e == null or not e.type.foot or e.pinned() or e.broken or e.walking() or b._target(e) != null:
		return -1
	var off := posmod(b.map.toward(h, u.hex) - e.facing, 6)
	return posmod(e.facing + (1 if off <= 3 else 5), 6) if off > 0 else -1
