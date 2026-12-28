class_name MissionWords
extends RefCounted
## Turns what the rules say into one line of text for the bar.

const DOES := {"shoot": "fire", "suppress": "keep them down", "storm": "storm", "takedown": "take him down", "knock_out": "knock him out", "grenades": "throw", "distract": "throw the stone", "lane": "lay the lane", "rescue": "rescue him", "observe": "watch him and learn his orders", "charge": "lay the charge", "open": "open it", "set_off": "set it off", "work": "work on the big charge", "leave": "leave", "use": "use it",
		"knife": "throw the knife", "pull": "pull him in", "climb": "climb over", "trap": "lay the tripwire", "smoke": "throw the smoke", "cut_down": "shoot a hole in it", "go": "send him on", "fuse": "lay the charge", "patch": "patch him up", "coat": "put on his coat", "coat_off": "take it off", "hold": "hold them off"}
const PICKS := {"grenades": "Tap a marked hex to throw a grenade there.", "distract": "Tap a marked hex. Who hears the stone comes to look. Right next to him he only knocks.", "lane": "Tap a marked hex, then turn the lane with the arrows.", "charge": "Tap a marked hex to lay the charge there.", "open": "Tap what he has to open or cut.", "set_off": "Tap the charge that has to go off.", "work": "Tap where he stands to work on the big charge.", "leave": "Tap where he stands to leave.", "use": "Tap what he has to use.",
		"climb": "Tap the other side.", "trap": "Tap a marked hex to lay the tripwire there.", "smoke": "Tap a marked hex. Nobody sees through the smoke, yours neither.", "cut_down": "Tap a marked hex: a hole comes in what stands before it.", "fuse": "Tap a marked hex. It goes off by itself, after their second turn.", "coat": "Tap the man whose coat he takes.", "coat_off": "Tap where he stands to take the coat off.", "hold": "Tap where he stands to hold them off."}
const RESTS := {"grenades": "%d left", "distract": "lures them", "lane": "6 hexes", "charge": "%d left", "open": "next to him", "set_off": "the charge", "work": "lay it here", "leave": "over the edge", "use": "next to him", "observe": "his orders",
		"knife": "%d left", "pull": "to his hex", "climb": "over or through", "trap": "%d left", "smoke": "%d left", "cut_down": "hedge or wire", "go": "a friend", "rescue": "back with 3", "fuse": "%d left", "patch": "%d left", "coat": "look like them", "coat_off": "to sneak again", "hold": "others go home"}
## What it brings, when that isn't damage.
const BRINGS := {"knock_out": "wakes after your next turn", "suppress": "they can't watch, and hardly shoot", "lane": "pins and stops who enters", "observe": "you learn his orders", "charge": "set it off from next turn", "fuse": "goes off in two turns, by itself", "set_off": "goes off now", "leave": "he is home", "open": "open next turn", "trap": "for who steps on it",
		"go": "he may move once more", "patch": "3 strength back", "smoke": "nobody sees through it, for two turns", "cut_down": "makes a hole", "coat": "from afar he is one of them", "coat_off": "he can sneak again"}

## What to know of who wears one of their coats, see Coat.
const COAT := "%s wears their coat. From %d hexes he is one of them, nearer they look twice. He walks, never sneaks."
## Before he puts it on.
const COAT_ON := "He can't sneak in it. An attack, an old hand or the alarm ends it. Tap again to put it on."

## Whether he slips away after the enemy's turn, from where he is. Never who is too near.
const WAY_HOME := {"slip": ", and can slip away", "near": ", but too near them to slip away", "again": ", but someone is too near to slip away"}

## Their officer, when he is tapped.
const OFFICER := "%s. Without him the reserve stays where it is."

## Their tank, when it is tapped. What harms it, the rules say when you aim at it.
## {far} is how many hexes.
const DOG := "The dog smells you within {far} hexes, hidden or not, and follows where you walked. A stone distracts it for a turn."
const TANK := "A tank. You hear it everywhere, and near it nobody hears a small noise. It shoots only to its front, up to 12 hexes."

## What to know when something happens for the first time, the most urgent first. At most 10 words.
const FIRST_TIMES := {"down": "Bring a friend next to him, to rescue him.", "knows": "He knows. Stop him, or get out of his sight.", "wonder": "He noticed something and comes to look. Stay hidden.", "report": "They report every %d turns. A missing man is noticed.", "talks": "He knows something. Observe him from near by.", "hold": "Hold any place to see who watches it."}


## `lamp` is that of the mission: someone who knows can still call the others while there is no alarm.
static func first_time(key: String, lamp_: Dictionary) -> String:
	if key == "knows" and lamp_.get("state", "alarm") != "alarm":
		return "He knows, and will call the others. Stop him first."
	return FIRST_TIMES[key] % int(Alarm.numbers.report) if key == "report" else FIRST_TIMES[key]


static func list(names: Array) -> String:
	if names.size() < 2:
		return "" if names.is_empty() else names[0]
	return "%s and %s" % [", ".join(names.slice(0, -1)), names[-1]]


## Someone who is chosen and hasn't tapped anything else yet.
static func chosen(s: Squad, can_move: bool, tags: int, hidden: bool, action: String = "shoot", way_home: String = "") -> String:
	if s.is_out():
		return "%s is out of the fight." % s.name
	var home: String = WAY_HOME.get(way_home, "")
	if s.acted and can_move:
		return "%s can still go. Tap the blue ground." % s.name
	if s.acted:
		return "%s is done for this turn%s." % [s.name, home]
	if s.coat and hidden and way_home == "":
		return COAT % [s.name, Coat.near() + 1]
	var state := " is pinned and can only crawl." if s.pinned else " is hidden%s." % home if hidden else " attacked from here, so he stays exposed until he moves." if s.is_marked() else ""
	var start := s.name + (state if state != "" else ":")
	if tags > 0 and action != "shoot":
		return start + (" Tap" if state != "" else " tap") + " who he should %s." % {"observe": "watch", "suppress": "keep down", "rescue": "rescue", "go": "send on", "patch": "patch up"}.get(action, "strike")
	if can_move and tags > 0:
		return start + (" Tap an enemy to shoot, or the blue ground to go." if state != "" else " tap an enemy to shoot, or the blue ground to go.")
	if can_move:
		return start + (" Tap" if state != "" else " tap") + " the blue ground to see a place. Dark blue is sneaking: nobody hears it."
	if tags > 0:
		return start + (" Tap" if state != "" else " tap") + " an enemy to shoot."
	return "%s has nobody to shoot at from here. End the turn, or try another action." % s.name


## The job in a few words, for under the lamp. `places` are the names of the places of the level.
static func job(m: Mission, places: Dictionary) -> String:
	var about := m.objective()
	if about.state != "" and about.get_out == 1:
		return ("Done. Get clear: hidden, and past the red line" if m.alarm and m.alarm.is_on() or not m.too_near().is_empty() else "Done. Stay hidden to slip away, or leave") if about.state == "done" else "It failed. Get everyone out"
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
			return "Free %s" % list(m.win.soldiers.map(func(one: Dictionary) -> String: return one.name))
		"break_out":
			return "Get out over the %s edge: %d of %d" % [m.win.edge, about.over, about.count]
	return ""


## The lamp of a mission with an alarm: how it stands, and what you can count on.
static func lamp(now: Dictionary) -> Array[String]:
	var head: String = {"quiet": "Quiet", "suspicious": "Suspicious", "alarm": "Alarm"}[now.state]
	var facts: PackedStringArray = []
	if now.state == "alarm":
		if now.get("stands", 0) == 1:
			facts.append("No officer, no reserve")
		facts.append("{hidden} Hidden %s{to}{wonder}" % _steps(now.unseen, now.unseen_most))
		if now.wave >= 0:
			facts.append("{men} Reinforcements %s" % ("come now" if now.wave == 0 else "in %d turn%s" % [now.wave, "" if now.wave == 1 else "s"]) + (", " + list(Array(now.from)) if not now.from.is_empty() else ""))
		elif now.cut == 1:
			facts.append("{phone_cut} No reinforcements")
	else:
		if now.get("searches", 0) == 1:
			facts.append("They search houses")
		if now.get("stands", 0) == 1:
			facts.append("No officer, no reserve")
		facts.append("Men missed %s{to}{alert}" % _steps(now.signs, now.signs_most))
		if now.report >= 0:
			facts.append("{fuse} Report %s" % ("after this turn" if now.report == 0 else "in %d turn%s" % [now.report, "" if now.report == 1 else "s"]))
		if now.cut == 1:
			facts.append("{phone_cut}")
	return [head, "   ".join(facts)]


## A flock of geese, when it is tapped.
static func geese(m: Mission, flock: int) -> String:
	if flock not in Geese.ready(m):
		return "These geese are worn out. They mind nobody until turn %d." % (m.flocks.filter(func(one: Dictionary) -> bool: return one.hex == flock)[0].till + 1)
	if not Geese.is_heeded(m):
		return "Geese. They cackle at who comes near, but nobody listens to them now."
	return "Geese. Walk within %d hexes, or sneak right beside them, and they cackle. Who hears it within %d hexes comes to look." % [Geese.numbers.walk, Geese.numbers.reach]


## The line of an action that also sets off geese.
static func geese_too(line: String, plan: Dictionary) -> String:
	var heard: bool = plan.noise.any(func(one: Dictionary) -> bool: return plan.cackles.any(func(flock: Dictionary) -> bool: return flock.at == one.at) and one.reach == Geese.numbers.reach)
	return ("It sets off the geese, heard up to %d hexes. " % Geese.numbers.reach if heard else "It sets off the geese, but nobody listens to them now. ") + line


## What stands there and can be used, when it is tapped. `what` is as in Use.what(), `many` the hexes a load hits.
static func thing(what: String, many: int = 0) -> String:
	if what == "lamp":
		return "A lamp. Someone next to it can put it out. Who looks at it then comes to light it again."
	if what == "logs":
		return "Logs on a stand. Someone next to them can let them roll once, over the %d hexes in front of them. It looks like an accident." % many
	if what == "hoist":
		return "A load of bricks on a hoist. Someone at the winch can let it drop once. It looks like an accident."
	if what == "lamp_out":
		return "This lamp is out. Any of them who looks this way comes to light it again."
	return "The church bell. Someone next to the rope can ring it once, and all within %d hexes come to look." % SquadType.number("use", "reach_bell")


## The word in the bar for using it, when that isn't `usual`.
static func uses(what: String, usual: String) -> String:
	return {"logs": "Roll", "hoist": "Drop"}.get(what, usual)


## Using it: its name on the large tag, what that brings, the line below, and for a lamp what takes the place of its noise. `goes` is whether he can still leave afterwards.
static func use(what: String, plan: Dictionary, goes: bool) -> Array[String]:
	if what == "lamp":
		var many: int = plan.notices.size()
		return ["Put out", "dark here, until someone lights it again", ("Nobody you know looks at it. " if many == 0 else "%s and comes to light it. " % ("One of them misses it" if many == 1 else "%d of them miss it" % many)).replace("them miss it and comes", "them miss it and come") + "Tap again to put it out.",
				"{silent} Silent, " + ("nobody you know looks" if many == 0 else "but %d will see it" % many)]
	if what in ["logs", "hoist"]:
		var come: int = plan.hears.size() + plan.notices.filter(func(id: int) -> bool: return id not in plan.hears).size()
		return [uses(what, ""), "looks like an accident", ("Nobody you know is there. " if plan.hits.is_empty() else "") + ("Nobody you know notices it. " if come == 0 else "One of them comes to look. " if come == 1 else "%d of them come to look. " % come) + ("He can still go after it. " if goes else "He has moved, so he can't get away. ") + "Tap again to let %s." % ("them roll" if what == "logs" else "it drop")]
	return ["Ring", "who hears it comes here to look", ("Nobody you know hears it. " if plan.hears.is_empty() else "They come here to look. ") + ("He can still go after it. Tap again to ring." if goes else "He has moved, so he can't get away. Tap again to ring.")]


## Who gets home when one holds them off, what becomes of him, and the line below that. `becomes` is as in Campaign.if_he_holds(), `takes` what he found and would keep there.
static func hold(name: String, homes: Array, becomes: String, takes: String) -> Array[String]:
	var stays: String = "%s stays%s" % [name, {"missing": ", and is missing", "lost": ", and is lost for good"}.get(becomes, " behind")]
	return ["%s get%s home" % [list(homes) if homes.size() <= 3 else "The %d others" % homes.size(), "s" if homes.size() == 1 else ""], stays,
			"%s home. %s%s. Hold the tag to do it." % ["The others get" if homes.size() > 1 else homes[0] + " gets", stays, "" if takes == "" else ", with the %s" % takes.to_lower()]]


## So many of so many, as filled and open rounds.
static func _steps(done: int, most: int) -> String:
	return "{on}".repeat(mini(done, most)) + "{off}".repeat(maxi(0, most - done))


## The orders of an enemy that was observed. `stands`: you know that the reserve has no officer any more.
static func orders(o: Dictionary, stands: bool = false) -> String:
	var text := "stays there"
	if o.route.size() > 1:
		text = "walks round in %d turns, a dot for each" % o.route.size()
	elif not o.looks.is_empty():
		text = "stands there and looks round"
	if o.role == "reserve":
		text += ". Nobody sends him any more" if stands else ". Comes looking when they are called"
	elif o.alarm_post >= 0:
		text += ". The flag is his post in the alarm"
	return text


## What he let slip, from the event. Those men are on the map now.
static func slipped(m: Mission, e: Dictionary) -> String:
	if e.about.is_empty():
		return "He knows of nobody who is still there"
	var s := m.soldiers[e.about[0]]
	var inside: bool = m.level.house[e.hexes[0]] >= 0
	if s.group.role == "reserve":
		return "He lets slip where the reserve waits"
	if inside and s.route.size() < 2:
		return "He lets slip that a %s is in that house" % s.type.name.to_lower()
	return "He lets slip the round of another" if s.route.size() > 1 else "He lets slip where another stands"


## The name on the map of men you only heard of, in one house.
static func hearsay(m: Mission, ids: Array) -> String:
	var s := m.soldiers[ids[0]]
	var who: String = "Reserve" if s.group.role == "reserve" else s.type.name
	return who if ids.size() == 1 else "%s: %d men" % [who, ids.size()]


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
	if not plan.get("cackles", []).is_empty():
		parts.append("sets off the geese")
	if plan.hears.size() > 0:
		parts.append("%s %s" % ["one hears" if plan.hears.size() == 1 else "%d hear" % plan.hears.size(), "him" if plan.get("cackles", []).is_empty() else "it"])
	if not plan.get("smelled_by", PackedInt32Array()).is_empty():
		parts.append("the dog smells him")
	var text := ", ".join(parts)
	var risks := m.risks(s.id, plan)
	var aware: Array = plan.threats.filter(func(one: Dictionary) -> bool: return one.knows == 1)
	if not aware.is_empty():
		text += ". %s can shoot at him" % ("One" if aware.size() == 1 else str(aware.size()))
		if not risks.lost.is_empty():
			text += ", and one you lost sight of was looking there"
	elif not risks.lost.is_empty():
		text += ". One you lost sight of was looking there"
	elif not risks.later.is_empty():
		text += ". Hidden for now, but one is coming by"
	elif not risks.smells.is_empty():
		text += ". The dog comes by, and will smell him"
	elif not risks.trail.is_empty():
		text += ". The dog comes by, and will follow his trail"
	elif plan.hidden == 1 and not risks.near.is_empty():
		text += ". One you lost sight of was close by"
	elif plan.hidden == 1 and not _is_blind(m, s, plan.path[-1]):
		text += {"slip": ". He can slip away from there", "near": ". Hidden, but too near them to slip away"}.get(m.way_home(s.id, plan), ". He stays hidden")
	elif plan.eyes.any(func(eye: Dictionary) -> bool: return eye.at == plan.path[-1] and eye.sees == 1):
		text += ", and stands in view there"
	if plan.hidden == 1 and m.is_searched(plan.path[-1]):
		text += ". They will search that house"
	if m.level.is_night:
		text += ", in the dark" if m.level.is_dark(plan.path[-1]) else ", in the light"
	if not risks.tracked.is_empty():
		text += ". %s will see his track" % ("One" if risks.tracked.size() == 1 else str(risks.tracked.size()))
	elif not plan.track.is_empty():
		text += ". He leaves a track"
	for room: Dictionary in m.rooms(s.id, plan.path[-1]):
		if room.house == m.level.house[plan.path[-1]]:
			if _is_blind(m, s, plan.path[-1]):
				text += ". Nobody has looked inside yet" if not m.rooms().any(func(now: Dictionary) -> bool: return now.house == room.house) else ". Nobody sees that part of the room"
		elif not m.rooms().any(func(now: Dictionary) -> bool: return now.house == room.house and now.unseen.size() <= room.unseen.size()):
			text += ". From there he looks inside"
			break
	var find := m.loose_end()
	if find.get("state", "") == Finds.THERE and find.hex == plan.path[-1]:
		text += ". He takes the %s along" % (find.name as String).to_lower()
	return text + ". Tap again to go."


## Whether he would step into a part of a room that nobody of yours sees now, so someone may be there.
static func _is_blind(m: Mission, s: Squad, hex: int) -> bool:
	return m.level.house[hex] >= 0 and not m.is_open and not m.soldiers.any(func(o: Squad) -> bool: return o.side == s.side and not o.is_out() and (o.hex == hex or m.sees(o.hex, hex, false)))


## How many different enemies are in a list.
static func count(list_: Array) -> int:
	var ids := {}
	for one: Dictionary in list_:
		ids[one.id] = true
	return ids.size()


static func noise(plan: Dictionary) -> String:
	var most := 0
	for one: Dictionary in plan.noise:
		most = maxi(most, one.level)
	if most == 0:
		return "{silent} Silent"
	return "{ear} Heard by %s" % ("everyone" if most == 3 else "nobody you know" if plan.hears.is_empty() else str(plan.hears.size()))


const COUNTS: Array[String] = ["nobody", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]


static func _many(n: int, one: String, more: String) -> String:
	return "%s %s" % [COUNTS[n] if n < COUNTS.size() else str(n), one if n == 1 else more]


## A place that a finger was held on, from Mission.danger(). `called` gives the name of an enemy.
static func danger(m: Mission, it: Dictionary, called: Callable) -> String:
	if it.problem == "Taken":
		return "%s stands there." % called.call(it.by, true)
	if it.problem != "":
		return "Nobody can stand there."
	var who: String = m.soldiers[it.id].name if it.id >= 0 else "a soldier"
	var parts: PackedStringArray = []
	var see: int = it.eyes.filter(func(eye: Dictionary) -> bool: return eye.sees == 1).size()
	if see > 0:
		parts.append(_many(see, "sees", "see"))
	if it.eyes.size() > see:
		parts.append(_many(it.eyes.size() - see, "notices", "notice"))
	if not it.hears.is_empty():
		parts.append(_many(it.hears.size(), "hears", "hear"))
	if not it.smelled_by.is_empty():
		parts.append("the dog smells")
	var text := "Nobody you know %s %s here" % ["can shoot at" if m.is_open else "sees or hears", who]
	for i in parts.size():
		parts[i] += " " + (who if i == 0 else "him") + (" walk" if " hear" in parts[i] else "") + (" here" if i == 0 else "")
	if not parts.is_empty():
		text = ", ".join(parts)
		text = text.left(1).to_upper() + text.substr(1)
	if it.threats.is_empty():
		return text + "."
	var best: int = it.threats[0].chance
	var shoots := "%s can shoot: %d%%." % [called.call(it.threats[0].id, true), best] if it.threats.size() == 1 else "%s can shoot, at most %d%%." % [_many(it.threats.size(), "", "").strip_edges().capitalize(), best]
	return shoots if m.is_open else "%s. %s" % [text, shoots]


## What smoke would bring yours. `names` are those nobody can shoot at any more then.
static func smoke(names: Array) -> String:
	return ("Nobody you know can shoot at %s then. " % list(names) if not names.is_empty() else "Nobody sees through it, yours neither. ") + "Tap again to throw the smoke."


## How long a cloud still hangs there.
static func smoke_left(turns: int) -> String:
	return "{smoke} %d turn%s" % [turns, "" if turns == 1 else "s"]


## What a hit takes, as it rises from him afterwards. `puts_out`: it is the end of him.
static func damage(plan: Dictionary, puts_out: bool = false) -> String:
	if plan.max == 0:
		return "{pin}" + (" x%d" % plan.hits.size() if plan.hits.size() > 1 else "") if plan.hits.any(func(hit: Dictionary) -> bool: return hit.pins == 1) else ""
	if puts_out:
		return "{out}"
	var text := "-%d" % plan.max if plan.min == plan.max else "-%d to -%d" % [plan.min, plan.max]
	return text + (" {pin}" if plan.get("hits", []).any(func(hit: Dictionary) -> bool: return hit.pins == 1) else "")


## Their telephone, when it is tapped.
static func telephone(m: Mission) -> String:
	if m.level.is_cut_off:
		return "Their telephone is dead." + (" But the reinforcements were called before that." if m.lamp().get("wave", -1) >= 0 else " Nobody can call reinforcements.")
	return "Their telephone. In the alarm it calls reinforcements. An engineer cuts it with Open, any blast breaks it."


## What breaking their telephone with an action brings, on the large tag. Who was called before still comes.
static func cut_brings(m: Mission, action: String, now: bool = false) -> String:
	if m.lamp().get("wave", -1) >= 0:
		return "{phone_cut} too late: they are on their way"
	return "{phone_cut} no reinforcements" + ("" if now or action in ["grenades", "set_off"] else " from next turn" if action == "open" else " once it goes off")


## And the line below it.
static func cut_line(m: Mission, action: String) -> String:
	if action != "open":
		return "It breaks their telephone. Tap again to throw."
	var now := m.lamp()
	if now.get("state", Alarm.ALARM) == Alarm.ALARM:
		return "In silence. Tap again to cut it."
	if now.signs + 1 >= now.signs_most:
		return "At their next report they find it dead, and that is the alarm. Tap again to cut it."
	return "At their next report they miss it, and come to look. Tap again to cut it."


## Who can still do something, for End turn.
static func end(able: Array, dying: Array = [], risky: Array = [], smelled: Array = [], tracked: Array = []) -> String:
	if not dying.is_empty():
		return "%s will be lost if you end the turn now. Tap again to do it." % list(dying)
	if not risky.is_empty():
		return "One is coming by where %s hide%s. Tap again to end the turn." % [list(risky), "s" if risky.size() == 1 else ""]
	if not smelled.is_empty():
		return "The dog will smell %s or where he walked. Tap again to end the turn." % list(smelled)
	if not tracked.is_empty():
		return "One will see the track of %s. Tap again to end the turn." % list(tracked)
	if able.is_empty():
		return "Everyone is done. Tap again to end the turn."
	return "%s can still act. Tap again to end the turn." % list(able)
