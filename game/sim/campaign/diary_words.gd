class_name DiaryWords
extends RefCounted
## Makes two to four short sentences of what the diary kept of a mission, the most telling first. The sentences are in data/diary.json: "one" for one name, "many" for more, "none" for nobody.
## The same page always says the same, and two pages after each other don't repeat a sentence when there is another.

const LEAST := 2
const MOST := 4

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/diary.json"))


## `one` is an entry of Campaign.history. An older one has no diary: then what it does have is told.
static func of(one: Dictionary, seed_number: int, place: int) -> Array[String]:
	var told: Array[Dictionary] = _tell(one)
	var fill := "went_on" if one.won else "nothing_more"
	if told.size() < LEAST:
		told.append({"say": fill})
	var list: Array[String] = []
	for it in told.slice(0, MOST):
		list.append(_sentence(it, data.did.get(one.id, data.did[""]), Odds.draw(seed_number, 5000 + data.say.keys().find(it.say)) % 100 + place))
	return list


## Where somebody went down or was lost, once for each: {"name", "hex", "what"}.
static func marks(one: Dictionary) -> Array:
	var found := {}
	var missing := _with_fate(one, "missing")
	for n: Dictionary in _notes(one):
		if n.what in ["down", "lost", "stayed"]:
			found[n.who] = {"name": n.who, "hex": n.hex, "what": n.what if n.what == "down" else "missing" if n.who in missing else "lost"}
	return found.values()


## What there is to say, the most telling first: {"say", "who", "by", "where"}.
static func _tell(one: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var kept: Dictionary = one.get("diary", {})
	var by_what := {}
	for n: Dictionary in _notes(one):
		if not by_what.has(n.what):
			by_what[n.what] = []
		by_what[n.what].append(n)
	var missing := _with_fate(one, "missing")
	var lost: Array = by_what.get("lost", []).map(func(n: Dictionary) -> String: return n.who)
	for name: String in _with_fate(one, "lost"):
		if name not in lost:
			lost.append(name)
	var stayed: Array = by_what.get("stayed", []).map(func(n: Dictionary) -> String: return n.who)
	for name: String in stayed:
		list.append({"say": "stayed_missing" if name in missing else "stayed_lost", "who": [name], "where": _where(by_what.stayed, name)})
	lost = lost.filter(func(name: String) -> bool: return name not in missing and name not in stayed)
	missing = missing.filter(func(name: String) -> bool: return name not in stayed)
	var gone := lost + missing + stayed
	if not lost.is_empty():
		list.append({"say": "lost", "who": lost, "where": _where(by_what.get("lost", []), lost[0])})
	for name: String in missing:
		list.append({"say": "missing", "who": [name], "where": _where(by_what.get("lost", []), name)})
	var found: Dictionary = one.get("found", {})
	if found.get("fate", "") == "held":
		list.append({"say": "held", "who": [found.name]})
	var downs: Array = by_what.get("down", []).filter(func(n: Dictionary) -> bool: return n.who not in gone)
	if downs.size() > 1:
		list.append({"say": "down", "who": downs.map(func(n: Dictionary) -> String: return n.who)})
	elif downs.size() == 1:
		var back: Array = by_what.get("rescued", []).filter(func(n: Dictionary) -> bool: return n.who == downs[0].who)
		list.append({"say": "carried" if back.is_empty() else "rescued", "who": [downs[0].who], "by": "" if back.is_empty() else back[0].by, "where": _where(downs, downs[0].who)})
	var job: Array = by_what.get("job", [])
	var broke_off := by_what.has("broke_off")
	if not one.won:
		var homes: Array = one.get("soldiers", []).filter(func(s: Dictionary) -> bool: return s.fate in ["home", "wounded"])
		list.append({"say": "vain" if not job.is_empty() else "broke_off" if broke_off else "nobody" if homes.is_empty() and one.has("soldiers") and not by_what.has("home") else "failed"})
	for n: Dictionary in by_what.get("found", []):
		if n.who not in gone:
			list.append({"say": "found", "who": [n.who]})
	var joined: Array = by_what.get("joined", []).map(func(n: Dictionary) -> String: return n.who) if by_what.has("joined") else [one.joined] if one.get("joined", "") != "" else []
	joined = joined.filter(func(name: String) -> bool: return name not in gone)
	if not joined.is_empty():
		list.append({"say": "joined", "who": joined})
	for b: Dictionary in one.get("bonds", []):
		list.append({"say": "bond", "who": [b.by, b.who]})
	if by_what.has("alarm"):
		var why: String = by_what.alarm[0].why
		list.append({"say": "alarm" if why == "" else "alarm_" + why, "who": [by_what.alarm[0].who] if by_what.alarm[0].who != "" else []})
	if one.won:
		list.append({"say": "job", "who": job[0].who if not job.is_empty() else []})
	for n: Dictionary in by_what.get("took", []):
		if n.who not in gone:
			list.append({"say": "took_" + n.find, "who": [n.who]})
	if kept.get("whole", false) and kept.unseen:
		list.append({"say": "unseen"})
	var hurt := _with_fate(one, "wounded").filter(func(name: String) -> bool: return not by_what.get("down", []).any(func(n: Dictionary) -> bool: return n.who == name))
	if not hurt.is_empty():
		list.append({"say": "hurt", "who": hurt})
	var home: Array = by_what.get("home", [])
	if not broke_off and stayed.is_empty() and home.size() > 1 and home[-1].turn > home[-2].turn and home[-1].how != "carried":
		list.append({"say": "last_" + home[-1].how, "who": [home[-1].who]})
	if gone.is_empty() and found.get("fate", "") != "held" and not one.get("soldiers", []).is_empty():
		list.append({"say": "all_home"})
	return list


static func _notes(one: Dictionary) -> Array:
	return one.get("diary", {}).get("notes", [])


static func _with_fate(one: Dictionary, fate: String) -> Array:
	return one.get("soldiers", []).filter(func(s: Dictionary) -> bool: return s.fate == fate).map(func(s: Dictionary) -> String: return s.name)


static func _where(notes: Array, name: String) -> String:
	for n: Dictionary in notes:
		if n.who == name:
			return n.where
	return ""


## "in inn" becomes " in the inn". "" when there is nothing to name.
static func _spot(where: String) -> String:
	var id := where.get_slice(" ", 1)
	if where.begins_with("on "):
		return " " + data.ground[id] if data.ground.has(id) else ""
	return " %s %s" % [where.get_slice(" ", 0), data.houses[id]] if data.houses.has(id) else ""


static func _sentence(it: Dictionary, did: String, number: int) -> String:
	var who: Array = it.get("who", [])
	var ways: Array = data.say[it.say]["none" if who.is_empty() else "one" if who.size() == 1 else "many"]
	return (ways[number % ways.size()] as String).format({"who": list_of(who), "by": it.get("by", ""), "where": _spot(it.get("where", "")), "did": did})


static func list_of(names: Array) -> String:
	if names.size() < 2:
		return "" if names.is_empty() else names[0]
	return "%s and %s" % [", ".join(PackedStringArray(names.slice(0, -1))), names[-1]]
