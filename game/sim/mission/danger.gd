class_name Danger
extends RefCounted
## What a place means for who comes to stand there (design, section 7): which enemies you know of see, hear or smell him, and who can shoot at him. As they stand and look now, not where they will go.
## It can be asked of any hex, also far out of reach. It adds no rule: Senses, Nose and Plans answer, as they do for a preview.

const ORDINARY := "rifleman"  ## The type it is about when nobody is chosen.


## {"hex", "id", "problem", "by", "eyes", "hears", "smelled_by", "threats"}, see docs/MISSION-API.md.
## He has just walked there and is in the open or in cover, as the place has it. Who is there already is asked as he is now, and then nobody hears him walk.
static func at(m: Mission, hex: int, soldier: int) -> Dictionary:
	var s := _who(m, hex, soldier)
	var it := {"hex": hex, "id": s.id, "problem": "", "by": -1, "eyes": [], "hears": PackedInt32Array(), "smelled_by": PackedInt32Array(), "threats": []}
	if hex < 0 or hex >= m.level.count or not m.level.can_stand(hex):
		it.problem = "No place"
		return it
	for other in m.foes(s):  # Nobody else: an enemy you don't know there changes nothing.
		if m.level.distance(other.hex, hex) <= Tank.wide(other):
			it.problem = "Taken"
			it.by = other.id
			return it
	var is_there := s.id >= 0 and s.hex == hex
	var still := is_there and s.is_still()
	var low := is_there and s.is_low()
	if not m.is_open:
		for other in m.foes(s):
			var what := Senses.perceives(m, other, hex, still, low, -1, -1, s.coat)
			if what != Senses.NOTHING:
				it.eyes.append({"id": other.id, "sees": 1 if what == Senses.SEEN else 0})
			if not is_there and Senses.hears(m, other, m.day.noise_of("walk"), hex):
				it.hears.append(other.id)
		it.smelled_by = Nose.at(m, s, hex)
	it.threats = Plans.threats(m, s, hex, low)
	return it


## Whom it is about: who is chosen, else who of yours is there, else an ordinary soldier, with id -1.
static func _who(m: Mission, hex: int, soldier: int) -> Squad:
	if soldier >= 0:
		return m.soldiers[soldier]
	for other in m.soldiers:
		if other.side == Squad.OURS and other.hex == hex and not other.is_out():
			return other
	var s := Squad.new()
	s.id = -1
	s.side = Squad.OURS
	s.type = SquadType.all[ORDINARY]
	s.strength = s.type.strength
	s.hex = -1
	return s
