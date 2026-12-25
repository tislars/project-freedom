class_name Squad
extends RefCounted
## One soldier in a mission, yours or theirs.

const OURS := 0
const THEIRS := 1

var id: int  ## Its place in Mission.soldiers.
var side: int
var type: SquadType
var name: String
var hex: int
var facing: int  ## 0 to 5, see Level.DIRECTIONS.
var strength: int
# These three start again when a turn of its own side starts.
var pace: String = ""  ## "walk" or "sneak" once it has moved.
var acted: bool = false
var attacked: bool = false


func is_out() -> bool:
	return strength <= 0


## Whether it keeps its head down: crops and bushes only hide who does.
func is_low() -> bool:
	return pace != "walk" and not attacked


func start_turn() -> void:
	pace = ""
	acted = false
	attacked = false


func to_dict() -> Dictionary:
	return {"side": side, "type": type.id, "name": name, "hex": hex, "facing": facing, "strength": strength,
			"pace": pace, "acted": acted, "attacked": attacked}


static func from_dict(d: Dictionary) -> Squad:
	var s := Squad.new()
	s.side = int(d.side)
	s.type = SquadType.all[d.type]
	s.name = d.name
	s.hex = int(d.hex)
	s.facing = int(d.facing)
	s.strength = int(d.strength)
	s.pace = d.pace
	s.acted = d.acted
	s.attacked = d.attacked
	return s
