class_name Day
extends RefCounted
## What kind of day it is (design, section 7): an ordinary one, or one that changes one rule for everyone in the mission. Its numbers and words are in data/units.json, "days".
## This is the only place where a mission has other senses than another. Ask `m.day`, and never change Senses.numbers for it: every mission shares those.

const FAR := 999  ## Further than any level.

static var all: Dictionary = _load()  ## Id -> Day, with "" for an ordinary one.

var id: String = ""
var name: String = ""  ## For beside the lamp.
var words: String = ""  ## The sentence on the page before the mission.
var help: String = ""  ## What it means, for in the mission.
var sight: int = FAR  ## Nobody sees further than so many hexes, yours nor theirs.
var hushes: bool = false  ## Nobody hears who walks.
var keeps_tracks: bool = false  ## Crops keep a track, see Tracks.


static func _load() -> Dictionary:
	var found := {"": Day.new()}
	for d: Dictionary in SquadType.data.days:
		var it := Day.new()
		it.id = d.id
		it.name = d.name
		it.words = d.words
		it.help = d.help
		it.sight = int(d.get("sight", FAR))
		it.hushes = d.get("hushes", false)
		it.keeps_tracks = d.get("tracks", false)
		found[it.id] = it
	return found


## An ordinary day when nobody knows of it, so an older save goes on.
static func named(id_: String) -> Day:
	return all.get(id_, all[""])


## How much noise someone makes who goes at this pace.
func noise_of(pace: String) -> int:
	return 0 if hushes else int(SquadType.data.moving[pace].noise)
