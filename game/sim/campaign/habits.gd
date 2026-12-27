class_name Habits
extends RefCounted
## They learn (design, section 9): how you did a mission, and what the enemy changes in the next one because of it. One habit at a time, for one mission.

const PAIRS := "pairs"  ## You took men in silence: a lone patrol walks as a pair.
const OLD_HAND := "old_hand"  ## You threw stones: an old hand stands where a guard stood.
const SOONER := "sooner"  ## You shot and blew things up: the reinforcements come a turn sooner.
const LOOKS := "looks"  ## You touched nobody: a guard who stood still looks round.


## What you did most in a mission that is over, or "" when nothing stands out.
static func of(_m: Mission) -> String:
	return ""


## Changes a filled mission (Setup.fill) for a habit. False when it has nothing prepared for it, and then it changes nothing.
static func adapt(_filled: Dictionary, _habit: String) -> bool:
	return false


## What the briefing says about it, in one sentence. "" for no habit.
static func words(_habit: String) -> String:
	return ""
