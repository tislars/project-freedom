class_name Soldier
extends RefCounted
## One of your task force, from mission to mission.

var name: String
var type: String  ## In data/units.json.
var skill: String = ""  ## What he chose as a veteran, for good. See Skills.
var quirk: String = ""  ## What sets him apart, from the start. See Quirks. Most have none.
var missions: int = 0  ## How many he came home from.
var bond: Dictionary = {}  ## With whom he strikes as one, see Bonds. Empty when with nobody.
var once: Array[Dictionary] = []  ## The bonds he had with who is lost now.
var is_wounded: bool = false  ## He was down in the last mission he was in: he rests one, or comes at half strength.


static func make(called: String, of_type: String, with_quirk: String = "") -> Soldier:
	var s := Soldier.new()
	s.name = called
	s.type = of_type
	s.quirk = with_quirk
	return s


## What he would start a mission with: all, or half of it, rounded up.
func strength() -> int:
	return hurt(type) if is_wounded else int(SquadType.all[type].strength)


## Half the strength of a type, rounded up.
static func hurt(of_type: String) -> int:
	@warning_ignore("integer_division")
	return (int(SquadType.all[of_type].strength) + 1) / 2


func to_dict() -> Dictionary:
	return {"name": name, "type": type, "skill": skill, "quirk": quirk, "missions": missions, "wounded": is_wounded, "bond": bond.duplicate(), "once": once.duplicate(true)}


static func from_dict(d: Dictionary) -> Soldier:
	var s := make(d.name, d.type, d.get("quirk", ""))  # Older saves have none.
	s.skill = Skills.WAS.get(d.skill, d.skill)
	s.missions = int(d.missions)
	s.is_wounded = d.wounded
	s.bond = d.get("bond", {}).duplicate()  # Older saves have none.
	s.once.assign(d.get("once", []).duplicate(true))
	return s
