class_name Habits
extends RefCounted
## They learn (design, section 9): how you did a mission, and what the enemy changes in the next one because of it. One habit at a time, for one mission.
## What counts for which habit is in data/units.json, "habits", and what a mission has prepared for it in its own file, "learned" (docs/MISSION-API.md).

const PAIRS := "pairs"  ## You took men in silence: a lone patrol walks as a pair.
const OLD_HAND := "old_hand"  ## You threw stones: an old hand stands where a guard stood.
const SOONER := "sooner"  ## You shot and blew things up: the reinforcements come a turn sooner.
const LOOKS := "looks"  ## You touched nobody: a guard who stood still looks round.

static var all: Array = SquadType.data.habits  ## In the order that counts when two are equal.


## What you did most in a mission that is over, or "" when nothing stands out.
## Two men taken weigh as much as five shots, because that is what each habit needs at least ("least"). The one that has that the most times over counts, and the first of the table when they are equal.
static func of(m: Mission) -> String:
	var most := ""
	var count := 0
	var least := 1
	for d: Dictionary in all:
		if d.has("deeds"):
			var times := _times(m, d.deeds)
			if times >= int(d.least) and times * least > count * int(d.least):
				most = d.id
				count = times
				least = int(d.least)
	return LOOKS if most == "" and not _has_attacked(m) else most


static func _times(m: Mission, deeds: Array) -> int:
	return deeds.reduce(func(sum: int, what: String) -> int: return sum + int(m.did.get(what, 0)), 0)


## Whether yours laid a hand on anyone. A stone or the big charge is no attack.
static func _has_attacked(m: Mission) -> bool:
	return _times(m, _about(PAIRS).deeds + _about(SOONER).deeds) > 0


## Changes a filled mission (Setup.fill) for a habit. False when it has nothing prepared for it, and then it changes nothing.
## After a rest it comes on top: so first the rest, then this.
static func adapt(filled: Dictionary, habit: String) -> bool:
	if habit == SOONER:
		if not filled.has("learned") or filled.get("alarm", {}).get("wave", []).is_empty():  # Halden comes too early to be learnt against.
			return false
		filled.alarm = filled.alarm.duplicate(true)
		filled.alarm.early = int(filled.alarm.get("early", 0)) + int(_about(SOONER).early)
		return true
	var patches: Array = filled.get("learned", {}).get(habit, [])
	if patches.is_empty():
		return false
	filled.enemies = filled.enemies.duplicate(true)  # Those of a set are still the ones that were read.
	for patch: Dictionary in patches:
		for d: Dictionary in filled.enemies:
			if d.get("name", "") == patch.name:
				_change(d, patch)
	return true


## What a patch leaves out stays as it is, and null takes something away.
static func _change(enemy: Dictionary, patch: Dictionary) -> void:
	for key: String in patch:
		if patch[key] == null:
			enemy.erase(key)
		else:
			enemy[key] = patch[key]


## What the briefing says about it, in one sentence. "" for no habit.
static func words(habit: String) -> String:
	return _about(habit).get("words", "")


static func _about(habit: String) -> Dictionary:
	for d: Dictionary in all:
		if d.id == habit:
			return d
	return {}
