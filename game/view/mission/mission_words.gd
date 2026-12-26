class_name MissionWords
extends RefCounted
## Turns what the rules say into one line of text for the bar.

const DOES := {"shoot": "fire", "suppress": "keep them down", "storm": "storm", "takedown": "take him down", "grenades": "throw", "distract": "throw the stone", "lane": "lay the lane", "rescue": "rescue him", "observe": "watch him and learn his orders", "charge": "lay the charge", "open": "open it", "set_off": "set it off", "work": "place the big charge", "leave": "leave"}
const PICKS := {"grenades": "Tap a marked hex to throw a grenade there.", "distract": "Tap a marked hex. Who hears the stone comes to look.", "lane": "Tap a marked hex, then turn the lane with the arrows.", "charge": "Tap a marked hex to lay the charge there.", "open": "Tap what he has to open.", "set_off": "Tap the charge that has to go off."}
const RESTS := {"grenades": "%d left", "distract": "stone", "lane": "6 hexes", "charge": "%d left", "open": "next to him", "set_off": "charge", "work": "place it", "leave": "over the edge"}


static func list(names: Array) -> String:
	if names.size() < 2:
		return "" if names.is_empty() else names[0]
	return "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]


## Someone who is chosen and hasn't tapped anything else yet.
static func chosen(s: Squad, can_move: bool, tags: int, hidden: bool) -> String:
	if s.is_out():
		return "%s is out of the fight." % s.name
	if s.acted:
		return "%s is done for this turn." % s.name
	var state := " is pinned and can only crawl." if s.pinned else " is hidden." if hidden else ""
	var start := s.name + (state if state != "" else ":")
	if can_move and tags > 0:
		return start + (" Tap an enemy to shoot, or the blue ground to go." if state != "" else " tap an enemy to shoot, or the blue ground to go.")
	if can_move:
		return start + (" Tap" if state != "" else " tap") + " the blue ground to see a place. Dark blue is sneaking."
	if tags > 0:
		return start + (" Tap" if state != "" else " tap") + " an enemy to shoot."
	return "%s has nobody to shoot at from here. End the turn, or try another action." % s.name


## One of yours who lies there.
static func down(name: String, turns: int) -> String:
	return "%s is down. Someone next to him can rescue him, %s." % [name, "but only this turn" if turns <= 1 else "within %d turns" % turns]


## A place he may go to.
static func place(m: Mission, s: Squad, plan: Dictionary) -> String:
	var parts: PackedStringArray = ["%s %s there" % [s.name, "sneaks" if plan.pace == "sneak" else "walks"]]
	var sees := count(plan.eyes.filter(func(eye: Dictionary) -> bool: return eye.sees == 1))
	var notice := count(plan.eyes) - sees
	if plan.watchers.size() > 0:
		parts.append("%s shoot on the way" % ("one will" if plan.watchers.size() == 1 else "%d will" % plan.watchers.size()))
	if sees > 0:
		parts.append("%s him" % ("one sees" if sees == 1 else "%d see" % sees))
	elif notice > 0:
		parts.append("%s something" % ("one notices" if notice == 1 else "%d notice" % notice))
	if plan.hears.size() > 0:
		parts.append("%s him" % ("one hears" if plan.hears.size() == 1 else "%d hear" % plan.hears.size()))
	var text := ", ".join(parts)
	var aware: Array = plan.threats.filter(func(one: Dictionary) -> bool: return one.knows == 1)
	if not aware.is_empty():
		text += ". %s can shoot at him" % ("One" if aware.size() == 1 else str(aware.size()))
	elif plan.hidden == 1:
		text += ", and is hidden"
	return text + ". Tap again to go."


## How many different enemies are in a list.
static func count(list_: Array) -> int:
	var ids := {}
	for one: Dictionary in list_:
		ids[one.id] = true
	return ids.size()


static func noise(plan: Dictionary) -> Array:
	var most := 0
	for one: Dictionary in plan.noise:
		most = maxi(most, one.level)
	if most == 0:
		return ["Silent", 0]
	if most == 3:
		return ["Heard by everyone", 3]
	return ["Heard by %s" % ("nobody you know" if plan.hears.is_empty() else str(plan.hears.size())), most]


static func damage(plan: Dictionary) -> String:
	if plan.max == 0:
		return "pins %d" % plan.hits.size() if plan.hits.any(func(hit: Dictionary) -> bool: return hit.pins == 1) else ""
	var text := str(plan.max) if plan.min == plan.max else "%d-%d" % [plan.min, plan.max]
	return text + (", pins" if plan.get("hits", []).any(func(hit: Dictionary) -> bool: return hit.pins == 1) else "")


## Who can still do something, for End turn.
static func end(able: Array, dying: Array = []) -> String:
	if not dying.is_empty():
		return "%s will be lost if you end the turn now. Tap again to do it." % list(dying)
	if able.is_empty():
		return "Everyone is done. Tap again to end the turn."
	return "%s can still act. Tap again to end the turn." % list(able)
