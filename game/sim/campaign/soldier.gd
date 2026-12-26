class_name Soldier
extends RefCounted
## One of your task force, from mission to mission.

var name: String
var type: String  ## In data/units.json.
var skill: String = ""  ## What he chose as a veteran, for good. See Skills.
var missions: int = 0  ## How many he came home from.
var is_wounded: bool = false  ## He was down in the last mission he was in: he rests one, or comes at half strength.


static func make(called: String, of_type: String) -> Soldier:
	var s := Soldier.new()
	s.name = called
	s.type = of_type
	return s


## What he would start a mission with: all, or half of it, rounded up.
func strength() -> int:
	var full: int = SquadType.all[type].strength
	@warning_ignore("integer_division")
	return (full + 1) / 2 if is_wounded else full


func to_dict() -> Dictionary:
	return {"name": name, "type": type, "skill": skill, "missions": missions, "wounded": is_wounded}


static func from_dict(d: Dictionary) -> Soldier:
	var s := make(d.name, d.type)
	s.skill = Skills.WAS.get(d.skill, d.skill)
	s.missions = int(d.missions)
	s.is_wounded = d.wounded
	return s
