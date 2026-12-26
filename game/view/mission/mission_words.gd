class_name MissionWords
extends RefCounted
## Turns what the rules say into one line of text for the bar.

const DOES := {"shoot": "fire", "suppress": "keep them down", "storm": "storm", "takedown": "take him down", "grenades": "throw", "distract": "throw the stone", "lane": "lay the lane", "rescue": "rescue him", "observe": "watch him and learn his orders", "charge": "lay the charge", "open": "open it", "set_off": "set it off", "work": "work on the big charge", "leave": "leave",
		"knife": "throw the knife", "stow": "hide the body", "climb": "climb over", "trap": "lay the tripwire", "cut_down": "shoot a hole in it", "go": "send him on", "fuse": "lay the charge", "patch": "patch him up"}
const PICKS := {"grenades": "Tap a marked hex to throw a grenade there.", "distract": "Tap a marked hex. Who hears the stone comes to look.", "lane": "Tap a marked hex, then turn the lane with the arrows.", "charge": "Tap a marked hex to lay the charge there.", "open": "Tap what he has to open.", "set_off": "Tap the charge that has to go off.", "work": "Tap where he stands to work on the big charge.", "leave": "Tap where he stands to leave.",
		"stow": "Tap the body that has to go.", "climb": "Tap the other side.", "trap": "Tap a marked hex to lay the tripwire there.", "cut_down": "Tap a marked hex: a hole comes in what stands before it.", "fuse": "Tap a marked hex. It goes off by itself, after their next turn."}
const RESTS := {"grenades": "%d left", "distract": "stone", "lane": "6 hexes", "charge": "%d left", "open": "next to him", "set_off": "charge", "work": "place it", "leave": "over the edge", "observe": "his orders",
		"knife": "%d left", "stow": "next to him", "climb": "over or through", "trap": "%d left", "cut_down": "hedge or wire", "go": "a friend", "fuse": "%d left", "patch": "%d left"}
## What it brings, when that isn't damage.
const BRINGS := {"observe": "you learn his orders", "charge": "set it off from next turn", "fuse": "goes off in two turns, by itself", "set_off": "goes off now", "leave": "he is home", "open": "open next turn", "trap": "for who steps on it",
		"stow": "nobody will find him", "go": "he may move once more", "patch": "3 strength back", "cut_down": "makes a hole"}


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


## The job in a few words, for under the lamp. `places` are the names of the places of the level.
static func job(m: Mission, places: Dictionary) -> String:
	var about := m.objective()
	if about.state != "" and about.get_out == 1:
		return "Done. Get everyone out" if about.state == "done" else "It failed. Get everyone out"
	var names: Array = (m.win.among if about.get("unsure", 0) == 1 else [m.win.get("place", "")]).map(func(id: String) -> String:
		var name: String = places.get(id, "")
		return name.left(1).to_lower() + name.substr(1))
	var there := " or ".join(PackedStringArray(names))
	match about.kind:
		"all_out":
			return "Take them all out"
		"take":
			return "Take %s, and hold it for one turn" % there
		"blow_up":
			return "The charge lies there: set it off" if about.ready == 1 else "Blow up %s" % there
		"free":
			return "Free %s" % list(about.held.map(func(one: Dictionary) -> String: return one.name))
		"break_out":
			return "Get out over the %s edge: %d of %d" % [m.win.edge, about.over, about.count]
	return ""


## The lamp of a mission with an alarm: how it stands, and what you can count on.
static func lamp(now: Dictionary) -> Array[String]:
	var head: String = {"quiet": "Quiet", "suspicious": "Suspicious", "alarm": "Alarm"}[now.state]
	var facts: PackedStringArray = []
	if now.state == "alarm":
		facts.append("Unseen %d of %d" % [mini(now.unseen, now.unseen_most), now.unseen_most])
		if now.wave >= 0:
			facts.append("Reinforcements %s" % ("come now" if now.wave == 0 else "in %d turn%s" % [now.wave, "" if now.wave == 1 else "s"]))
	else:
		facts.append("Groups missed: %d of %d" % [now.signs, now.signs_most])
		if now.report >= 0:
			facts.append("Report %s" % ("after this turn" if now.report == 0 else "in %d" % now.report))
	return [head, "   ".join(facts)]


## The orders of an enemy that was observed.
static func orders(o: Dictionary) -> String:
	var text := "stays there"
	if o.route.size() > 1:
		text = "walks round in %d turns, a dot for each" % o.route.size()
	elif not o.looks.is_empty():
		text = "stands there and looks round"
	if o.role == "reserve":
		text += ". Comes looking when they are called"
	elif o.alarm_post >= 0:
		text += ". The flag is his post in the alarm"
	return text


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
	elif plan.eyes.any(func(eye: Dictionary) -> bool: return eye.at == plan.path[-1] and eye.sees == 1):
		text += ", and stands in view there"
	if m.level.is_night and not m.level.is_dark(plan.path[-1]):
		text += ", in the light"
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
