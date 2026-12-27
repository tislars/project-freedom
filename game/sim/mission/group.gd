class_name Group
extends RefCounted
## One enemy soldier, or two who walk together: what they noticed, and what they know. A group acts on nothing else.

var name: String
var mark: String = ""  ## "?" something is there, "!" it knows.
var place: int = -1  ## Where that was.
var noticed: int = 0  ## The turn it noticed something for the first time, 0 for never.
var saw: bool = false  ## It saw something there, and didn't just hear it. Then it searches, see Search.
var searched: PackedInt32Array = []  ## From where it has looked round in that search.
var found: int = 0  ## The turn in which it found you by itself, in its own turn. It doesn't shoot in that one.
var sent: bool = false  ## Somebody sent it to that place. It didn't notice anything itself.
var knows: Dictionary = {}  ## Who of yours it knows of: id -> the hex where it saw him last.
var dark: PackedInt32Array = []  ## The lamps that it knows are out, and went to look at.
# For the alarm.
var role: String = ""  ## "reserve", or "wave" for reinforcements. The others stand guard or walk a route.
var news: bool = false  ## It saw or heard you since its last call.
var reported: int = -1  ## Where it was when it last reported.
var body: String = ""  ## A group that is gone, of which it found a body. It tells at the start of its turn.
var body_at: int = -1
var counted: bool = false  ## It is gone, and that is known.
var observed: bool = false  ## You know its route and its alarm post.
var tells: bool = false  ## Who observes it learns where the job is, see Job.
var slips: String = ""  ## The name of whom it knows something about, until you hear it, see Talk.


func to_dict() -> Dictionary:
	return {"name": name, "mark": mark, "place": place, "noticed": noticed, "saw": saw, "sent": sent, "searched": Array(searched), "dark": Array(dark), "found": found, "role": role, "news": news, "reported": reported,
			"body": body, "body_at": body_at, "counted": counted, "observed": observed, "tells": tells, "slips": slips,
			"knows": knows.keys().map(func(id: int) -> Array: return [id, knows[id]])}


static func from_dict(d: Dictionary) -> Group:
	var g := Group.new()
	g.name = d.name
	g.mark = d.mark
	g.place = int(d.place)
	g.noticed = int(d.noticed)
	g.saw = d.get("saw", false)
	g.sent = d.get("sent", false)
	g.searched = PackedInt32Array(d.get("searched", []))
	g.dark = PackedInt32Array(d.get("dark", []))
	g.found = int(d.found)
	g.role = d.role
	g.news = d.news
	g.reported = int(d.reported)
	g.body = d.body
	g.body_at = int(d.body_at)
	g.counted = d.counted
	g.observed = d.observed
	g.tells = d.get("tells", false)
	g.slips = d.get("slips", "")
	for pair: Array in d.knows:
		g.knows[int(pair[0])] = int(pair[1])
	return g
