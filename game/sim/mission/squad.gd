class_name Squad
extends RefCounted
## One soldier in a mission, yours or theirs.

const OURS := 0
const THEIRS := 1
const FREE := 0
const PINNED := 1  ## Hasn't begun a turn of its own side since.
const LAST_TURN := 2  ## Began this turn pinned, so it ends with this turn.

var id: int  ## Its place in Mission.soldiers.
var side: int
var type: SquadType
var name: String
var hex: int
var facing: int  ## 0 to 5, see Level.DIRECTIONS.
var strength: int
var pinned: int = FREE
var uses: Dictionary = {}  ## Action -> how often it can still do it, for actions that run out.
var lane: PackedInt32Array = []  ## The hexes of its fire lane.
var watching: bool = false  ## It shoots at the first enemy that moves in its front.
var attacked_by: PackedInt32Array = []  ## Who attacked it since its last turn.
# These start again when a turn of its own side starts.
var pace: String = ""  ## "walk" or "sneak" once it has moved.
var steps: int = 0  ## How many steps it has gone.
var moved: bool = false  ## Its move is over.
var acted: bool = false
var attacked: bool = false


func is_out() -> bool:
	return strength <= 0


## Whether it keeps its head down: crops and bushes only hide who does.
func is_low() -> bool:
	return pace != "walk" and not attacked


func start_turn() -> void:
	pace = ""
	steps = 0
	moved = false
	acted = false
	attacked = false
	watching = false
	lane = PackedInt32Array()
	if pinned == PINNED:
		pinned = LAST_TURN


func to_dict() -> Dictionary:
	return {"side": side, "type": type.id, "name": name, "hex": hex, "facing": facing, "strength": strength,
			"pinned": pinned, "uses": uses.duplicate(), "lane": Array(lane), "watching": watching, "attacked_by": Array(attacked_by),
			"pace": pace, "steps": steps, "moved": moved, "acted": acted, "attacked": attacked}


static func from_dict(d: Dictionary) -> Squad:
	var s := Squad.new()
	s.side = int(d.side)
	s.type = SquadType.all[d.type]
	s.name = d.name
	s.hex = int(d.hex)
	s.facing = int(d.facing)
	s.strength = int(d.strength)
	s.pinned = int(d.pinned)
	for action: String in d.uses:
		s.uses[action] = int(d.uses[action])
	s.lane = PackedInt32Array(d.lane)
	s.watching = d.watching
	s.attacked_by = PackedInt32Array(d.attacked_by)
	s.pace = d.pace
	s.steps = int(d.steps)
	s.moved = d.moved
	s.acted = d.acted
	s.attacked = d.attacked
	return s
