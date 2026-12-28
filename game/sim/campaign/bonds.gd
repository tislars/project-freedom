class_name Bonds
extends RefCounted
## Who has a bond with whom, ADR-107: one of yours saved another in a mission, and both got home from it. It lasts for the rest of the campaign, or until one of them is lost. What it gives is in Bond.
## A soldier keeps it as {"with", "saved": whether he was the one who did it, "how": "rescued" or "freed", "mission"}, and those that are over in `once`.


## A mission that counts is over, and the team is as it is after it. New bonds, the first counts, and then the end of those with who is gone. Returns the new ones: {"by", "who", "how"}.
static func after(c: Campaign, id: String) -> Array[Dictionary]:
	var home := {}
	for one in c.mission.fates():
		if one.fate in ["home", "wounded"]:
			home[c.mission.soldiers[one.id].name] = true
	var made: Array[Dictionary] = []
	for one in c.mission.saved:
		var by := c._named(one.by, c.team)
		var who := c._named(one.who, c.team)
		if by and who and home.has(by.name) and home.has(who.name) and by.bond.is_empty() and who.bond.is_empty():
			by.bond = {"with": who.name, "saved": true, "how": one.how, "mission": id}
			who.bond = {"with": by.name, "saved": false, "how": one.how, "mission": id}
			made.append(one.duplicate())
	for s in c.team:
		if not s.bond.is_empty() and c._named(s.bond.with, c.team) == null and s.bond.with != c.missing.get("name", ""):
			_end(s)
	if not c.missing.get("bond", {}).is_empty() and c._named(c.missing.bond.with, c.team) == null:
		var him := Soldier.from_dict(c.missing)
		_end(him)
		c.missing.merge(him.to_dict(), true)
	return made


static func _end(s: Soldier) -> void:
	s.once.append(s.bond)
	s.bond = {}


## For his page: {"with", "story", "does"}, two sentences, "short": one for where there is no room, and "sleeps": his friend is missing. Empty without a bond.
static func about(c: Campaign, s: Soldier) -> Dictionary:
	if s.bond.is_empty():
		return {}
	var sleeps: bool = s.bond.with == c.missing.get("name", "")
	return {"with": s.bond.with, "story": _story(c, s.bond), "sleeps": sleeps, "short": "Strikes as one with %s." % s.bond.with,
			"does": "They strike as one, but not while %s is missing." % s.bond.with if sleeps else "Once in a mission he and %s strike as one: the one calls, and the other comes, even if he has moved already." % s.bond.with}


## What he remembers of who is lost.
static func memories(c: Campaign, s: Soldier) -> Array[String]:
	var list: Array[String] = []
	for one in s.once:
		list.append(_story(c, one))
	return list


static func _story(c: Campaign, bond: Dictionary) -> String:
	var how: String = {"rescued": "{a} carried {b} home from {place}.", "freed": "{a} got {b} out of {place}."}[bond.how]
	var place: String = c.node(bond.mission).place
	return how.format({"a": "He", "b": bond.with, "place": place} if bond.saved else {"a": bond.with, "b": "him", "place": place})
