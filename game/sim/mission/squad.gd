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
var skill: String = ""  ## What he learnt as a veteran, see Skills. Only for yours.
var quirk: String = ""  ## What sets him apart from others of his type, see Quirks. Only for yours.
var bond: String = ""  ## The name of who he can strike as one with, see Bond. Only for yours.
var struck: bool = false  ## They did, in this mission, or his friend came once more for it in vain.
var ears: int = 0  ## So far he hears enemies, also through walls.
var uses: Dictionary = {}  ## Action -> how often it can still do it, for actions that run out.
var lane: PackedInt32Array = []  ## The hexes of its fire lane.
var watching: bool = false  ## It shoots at the first enemy that moves in its front.
var attacked_by: PackedInt32Array = []  ## Who attacked it since its last turn.
var fallen: bool = false  ## It was down once. The next time is the last. Only for yours, like the next three.
var down_till: int = 0  ## It lies there to be rescued until the end of this turn, 0 when it isn't down.
var fate: String = ""  ## "home" when it is out of there, "lost" when it is gone for good.
var spared: bool = false  ## It was rescued just now: nobody shoots at it until its own side's next turn. Only for yours.
var exposed: bool = false  ## The enemy knows it is there. Only for yours.
var gave_away: int = -1  ## The hex from which it attacked last. Until it leaves that, it stays exposed. -1 once it is hidden again. Only for yours.
var coat: bool = false  ## He wears one of theirs, see Coat. Only for yours.
var spotted: bool = false  ## You know where it is. Only for theirs, like the next three.
var last_hex: int = -1  ## Where you saw it last, -1 for never.
var last_facing: int = 0
var last_turn: int = 0
var told: bool = false  ## You heard where it is, and haven't seen it since, see Talk.
var crushed: bool = false  ## A load came down on him, see Loads.
var group: Group = null  ## Only for theirs, like the rest.
var cold: int = 0  ## Knocked out: it lies there, pinned, and notices nothing, until the enemy's turn with this number. 0 when it is awake.
var post: int  ## Where it belongs.
var post_facing: int
var lured: int = 0  ## Until the end of this turn a stone holds the attention of his dog, see Nose.
var stays: bool = false  ## An old hand: he never takes a step, whatever he hears. You know him by his long coat.
var route: Array[Vector2i] = []  ## The stops of a patrol, one for each turn: the hex, and where it looks there or -1. A guard has none.
var looks: PackedInt32Array = []  ## Where a guard looks, one for each turn. Empty: always the same way.
var alarm_post := Vector2i(-1, -1)  ## Where a patrol goes in the alarm: the hex, and where it looks there.
var step: int = 0  ## Which stop or look it is at, or on its way to.
var errand: String = ""  ## "go" to see what it noticed, "search" near there, "back" to its post or route.
var search: int = 0  ## How many turns it still searches, see Search.
# These start again when a turn of its own side starts.
var pace: String = ""  ## "walk" or "sneak" once it has moved.
var steps: int = 0  ## How many steps it has gone.
var again: int = 0  ## A friend had him go a second time: how many steps the first took, at least 1.
var moved: bool = false  ## Its move is over.
var acted: bool = false
var attacked: bool = false
var rang: bool = false  ## His action was the church bell, or a load that fell. After that he may still go, see Use.


## Whether this is one of the actions he has: of his type, or what he learnt.
func can(action: String) -> bool:
	return action in actions() or (action == skill and skill != "")


## Those of his type that he can do.
func actions() -> Array:
	var without: Array = Quirks.of(quirk).get("without", [])
	return Array(type.actions).filter(func(action: String) -> bool: return action not in without)


## A number of an action, as it is for him.
func number(action: String, what: String) -> int:
	return int(Quirks.of(quirk).get("numbers", {}).get(action, {}).get(what, SquadType.data.actions[action][what]))


## How far he can sneak. In their coat he doesn't: who creeps is no friend.
func sneak() -> int:
	return 0 if coat else type.sneak() + int(Quirks.of(quirk).get("sneak", 0))


## Whether he can suppress right after a sneak.
func guns_on() -> bool:
	return Quirks.of(quirk).get("guns_on", false)


## How often he can still do it, -1 for no limit.
func left(action: String) -> int:
	return uses.get(SquadType.data.actions[action].get("takes", action), -1)


## For the start of a mission.
func take(what: String) -> void:
	quirk = what
	ears = int(Quirks.of(quirk).get("hears", 0))
	for action: String in uses.keys():
		if can(action):
			uses[action] = number(action, "uses")
		else:
			uses.erase(action)


func learn(what: String) -> void:
	skill = what
	if SquadType.data.actions.get(what, {}).has("uses"):
		uses[what] = SquadType.number(what, "uses")


## It does nothing any more: down, lost or already home.
func is_out() -> bool:
	return strength <= 0 or fate != ""


func is_cold() -> bool:
	return cold > 0 and not is_out()


func is_down() -> bool:
	return down_till > 0


## Whether it takes up its hex. Who is down does too, but nobody else who is out.
func is_there() -> bool:
	return not is_out() or is_down()


## Whether it keeps its head down: crops and bushes only hide who does.
func is_low() -> bool:
	return pace != "walk" and not attacked


## Whether they know the place he attacked from, and he is still there.
func is_marked() -> bool:
	return exposed and hex == gave_away


## Not moved and not attacked.
func is_still() -> bool:
	return pace == "" and not attacked


func start_turn() -> void:
	pace = ""
	steps = 0
	again = 0
	moved = false
	acted = false
	attacked = false
	rang = false
	spared = false
	watching = false
	lane = PackedInt32Array()
	if pinned == PINNED:
		pinned = LAST_TURN


func to_dict() -> Dictionary:
	return {"side": side, "type": type.id, "name": name, "skill": skill, "quirk": quirk, "bond": bond, "struck": struck, "hex": hex, "facing": facing, "strength": strength,
			"pinned": pinned, "uses": uses.duplicate(), "lane": Array(lane), "watching": watching, "attacked_by": Array(attacked_by),
			"spared": spared, "exposed": exposed, "gave_away": gave_away, "fallen": fallen, "down_till": down_till, "fate": fate, "coat": coat, "spotted": spotted, "last_hex": last_hex, "last_facing": last_facing, "last_turn": last_turn, "told": told,
			"group": group.name if group else "", "cold": cold, "crushed": crushed, "lured": lured, "post": post, "post_facing": post_facing, "stays": stays, "looks": Array(looks), "alarm_post": [alarm_post.x, alarm_post.y], "step": step, "errand": errand, "search": search,
			"route": route.map(func(stop: Vector2i) -> Array: return [stop.x, stop.y]),
			"pace": pace, "steps": steps, "again": again, "moved": moved, "acted": acted, "attacked": attacked, "rang": rang}


static func from_dict(d: Dictionary) -> Squad:
	var s := Squad.new()
	s.side = int(d.side)
	s.type = SquadType.all[d.type]
	s.name = d.name
	s.skill = d.skill
	s.quirk = d.get("quirk", "")  # Older saves have none.
	s.bond = d.get("bond", "")  # Nor these.
	s.struck = d.get("struck", false)
	s.ears = int(Quirks.of(s.quirk).get("hears", 0))
	s.hex = int(d.hex)
	s.facing = int(d.facing)
	s.strength = int(d.strength)
	s.pinned = int(d.pinned)
	for action: String in d.uses:
		s.uses[action] = int(d.uses[action])
	s.lane = PackedInt32Array(d.lane)
	s.watching = d.watching
	s.attacked_by = PackedInt32Array(d.attacked_by)
	s.spared = d.get("spared", false)
	s.exposed = d.exposed
	s.gave_away = int(d.gave_away)
	s.fallen = d.fallen
	s.down_till = int(d.down_till)
	s.fate = d.fate
	s.coat = d.get("coat", false)  # Older saves have none.
	s.spotted = d.spotted
	s.last_hex = int(d.last_hex)
	s.last_facing = int(d.last_facing)
	s.last_turn = int(d.last_turn)
	s.told = d.get("told", false)
	s.cold = int(d.get("cold", 0))
	s.crushed = d.get("crushed", false)
	s.lured = int(d.get("lured", 0))
	s.post = int(d.post)
	s.post_facing = int(d.post_facing)
	s.stays = d.get("stays", false)
	s.looks = PackedInt32Array(d.looks)
	s.alarm_post = Vector2i(int(d.alarm_post[0]), int(d.alarm_post[1]))
	s.step = int(d.step)
	s.errand = d.errand
	s.search = int(d.get("search", 0))
	for stop: Array in d.route:
		s.route.append(Vector2i(int(stop[0]), int(stop[1])))
	s.pace = d.pace
	s.steps = int(d.steps)
	s.again = int(d.again)
	s.moved = d.moved
	s.acted = d.acted
	s.attacked = d.attacked
	s.rang = d.get("rang", false)
	return s
