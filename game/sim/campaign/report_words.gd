class_name ReportWords
extends RefCounted
## The report that the enemy writes after a mission, in two to four short sentences: what became of the job, what they first noticed, how many they think you were, and who is gone. It is made of Hearsay.facts(), and all words are in data/report.json.
## The same mission always gives the same report, and two after each other don't repeat a sentence when there is another.

const LEAST := 3  ## Of what there is to say. Below this something is added.
const MOST := 4  ## Sentences.

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/report.json"))


## `one` is an entry of Campaign.history. Empty when it has no facts, as in an older save.
static func of(one: Dictionary, seed_number: int, place: int) -> Array[String]:
	var chosen: Array[Dictionary] = []
	var room := MOST
	for it in _tell(one):  # The most telling first, as long as there is room.
		var ways: Array = it.ways
		var number := _number(it.get("count", 0))
		it.text = (ways[(Odds.draw(seed_number, 6000 + (it.key as String).hash() % 1000) + place) % ways.size()] as String).format({"where": DiaryWords._spot(it.get("where", "")), "number": number, "Number": number.capitalize()})
		var long: int = it.text.count(".")
		if long <= room and (not it.has("fills") or chosen.size() < LEAST):
			room -= long
			chosen.append(it)
	chosen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	return Array(chosen.map(func(it: Dictionary) -> String: return it.text), TYPE_STRING, "", null)


## How many they think you were, a key of "how_many". Without anything loud it is what they saw. With it, the more noise, faces and dead, the more of you.
static func guess(facts: Dictionary, is_known: bool) -> String:
	if not is_known:
		return "nobody"
	if facts.loud == 0 and not facts.alone:
		return "one" if facts.seen < 2 else "few"
	var rule: Dictionary = data.guess
	var worth := int(rule.place) * int(facts.loud) + int(rule.face) * int(facts.seen) + int(rule.man) * int(facts.men)
	var found := ""
	for step: Array in rule.from:
		if worth >= int(step[0]):
			found = step[1]
	return found


## What there is to say, the most telling first: {"key", "ways", "at"}, its place on the page, "where" and "count" for what is in it, and "fills" when it is only for a short report.
static func _tell(one: Dictionary) -> Array[Dictionary]:
	var facts: Dictionary = one.get("theirs", {})
	var list: Array[Dictionary] = []
	if facts.is_empty():
		return list
	var held: int = one.get("soldiers", []).filter(func(s: Dictionary) -> bool: return s.fate == "missing").size()
	var fell: int = facts.fell - held
	var is_known: bool = facts.sure or held + fell > 0
	var job: Dictionary = data["done" if facts.done else "undone"]
	var id: String = one.id if job.has(one.id) else ""
	list.append({"key": "tried", "ways": data.tried, "at": 0} if facts.tried else {"key": "job " + id, "ways": job[id]["known" if is_known else "nobody"], "at": 0})
	if held > 0:
		list.append({"key": "held", "ways": data.held, "at": 4})
	if fell > 0:
		list.append(_count("killed", fell, 5))
	var men: int = facts.men
	if men > 0 and not is_known:
		list.append(_count("gone", men, 3))
	if facts.why != "none" or is_known:
		var why: String = facts.why if facts.why != "none" else ""
		var is_hard: bool = is_known and data.first.has(why)
		var set_: Dictionary = data.first if is_hard else data.soft
		list.append({"key": ("first " if is_hard else "soft ") + why, "ways": set_.get(why, set_[""]), "at": 1, "where": facts.where})
	list.append({"key": "how_many", "ways": data.how_many[guess(facts, is_known)], "at": 2})
	if is_known and men > (1 if facts.why in ["body", "fall"] else 0):  # One was told of already.
		list.append(_count("dead", men, 3))
	var his: String = one.get("found", {}).get("fate", "")
	if his != "":
		var what := "kept" if his == "held" else "freed"
		list.append({"key": what, "ways": data[what], "at": 6})
	if held + fell == 0:
		var more := "closed" if not is_known else "searched" if facts.done else "pleased"
		list.append({"key": more, "ways": data[more], "at": 7, "fills": true})
	return list


static func _count(key: String, count: int, at: int) -> Dictionary:
	return {"key": key, "ways": data[key]["one" if count == 1 else "many"], "count": count, "at": at}


static func _number(count: int) -> String:
	return data.numbers[count] if count < data.numbers.size() else "many"
