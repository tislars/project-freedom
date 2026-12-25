class_name Group
extends RefCounted
## One enemy soldier, or two who walk together: what they noticed, and what they know. A group acts on nothing else.

var name: String
var mark: String = ""  ## "?" something is there, "!" it knows.
var place: int = -1  ## Where that was.
var noticed: int = 0  ## The turn it noticed something for the first time, 0 for never.
var found: int = 0  ## The turn in which it found you by itself, in its own turn. It doesn't shoot in that one.
var knows: Dictionary = {}  ## Who of yours it knows of: id -> the hex where it saw him last.


func to_dict() -> Dictionary:
	return {"name": name, "mark": mark, "place": place, "noticed": noticed, "found": found,
			"knows": knows.keys().map(func(id: int) -> Array: return [id, knows[id]])}


static func from_dict(d: Dictionary) -> Group:
	var g := Group.new()
	g.name = d.name
	g.mark = d.mark
	g.place = int(d.place)
	g.noticed = int(d.noticed)
	g.found = int(d.found)
	for pair: Array in d.knows:
		g.knows[int(pair[0])] = int(pair[1])
	return g
