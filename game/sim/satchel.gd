class_name Satchel
extends RefCounted
## Papers about one place that a unit carries for the other side to find. They don't have to be true.

const LASTS := 3  ## Turns that what it says counts, after it is found.
const CLOSE := 3  ## How near to that place a reserve goes.
const BELIEVES := 2  ## The trust it takes to act on it.
const LOST_TRUST := 2  ## For a story that turns out false.
const MAIN := 4  ## This many units in sight are the main force, without scouts and broken ones.
const RISK := 6  ## How near an enemy must be before a commander has his papers carried.
const LIES := 2  ## Of every three papers that a commander writes.
const AROUND := 5  ## How near to a place they are to count there.

var place: int
var carrier: int = -1  ## By unit id. In a view, only of your own.
var written: int = 0  ## On which turn. In a view, only of your own.
var found: int = 0  ## On which turn. In a view, only of the other side's.
var caught: bool = false  ## The finder saw that it isn't true.
var there := PackedInt32Array()  ## The finder's units that were near that place already, by id.


func copy() -> Satchel:
	var s := Satchel.new()
	s.place = place
	s.carrier = carrier
	s.written = written
	s.found = found
	s.caught = caught
	s.there = there
	return s


## The sentence in papers of this side.
static func text(b: Battle, side: int, p: int) -> String:
	return ("The attack comes at %s." if side == b.attacker() else "We hold %s with everything we have.") % b.place_name(p)


## Why this side can't write these papers, or "" when it can.
static func problem(b: Battle, side: int, o: Order) -> String:
	if b.places.size() < 2:
		return "There is only one place to write about"
	if b.command[side] < Command.price("satchel"):
		return "You don't have the command points for papers"
	if o.target < 0 or o.target >= b.places.size():
		return "There is no such place"
	var u := b.unit(o.aim)
	if u == null or u.side != side or not u.alive or u.broken:
		return "One of your units that isn't broken has to carry it"
	return ""


## Pays for papers. They take the place of older ones that nobody has found. The other side keeps what it did find, so the
## writer never learns which of the two it was.
static func write(b: Battle, side: int, o: Order) -> void:
	if o == null or problem(b, side, o) != "":
		return
	var s := Satchel.new()
	s.place = o.target
	s.carrier = o.aim
	s.written = b.turn
	b.satchels[side] = s
	b.command[side] -= Command.price("satchel")


## Is an enemy next to the carrier of this side's papers, or is it broken or lost?
static func exposed(b: Battle, side: int) -> bool:
	var u := b.unit(b.satchels[side].carrier)
	if u == null or u.out:
		return false
	return not u.alive or u.broken or b.units.any(func(e: Unit) -> bool: return e.side != side and e.alive and not e.broken and b.map.gap(e.hex, u.hex) <= 1)


## After every beat.
static func search(b: Battle) -> void:
	for side in 2:
		var s: Satchel = b.satchels[side]
		if s == null or s.found > 0 or not exposed(b, side):
			continue
		s.found = b.turn
		for e in b.units:
			if e.side != side and e.alive and _gap(b, e.hex, s.place) <= CLOSE:
				s.there.append(e.id)
		b.finds[1 - side] = s
		b._say("papers", {"unit": s.carrier, "side": 1 - side, "hex": b.unit(s.carrier).hex})


## Whoever sees the main force of the writer at another place no longer believes it, and trusts him less.
## You have no trust: you judge papers yourself.
static func judge(b: Battle) -> void:
	for side in 2:
		if not counts(b, side) or b.trust[side] == 0:
			continue
		var s: Satchel = b.finds[side]
		var near: Array[int] = []
		near.resize(b.places.size())
		near.fill(0)
		for id: int in b.known[side]:
			var e: Sighting = b.known[side][id]
			if not e.seen or e.broken or e.kind == UnitType.SCOUTS:
				continue
			for p in b.places.size():
				near[p] += int(_gap(b, e.hex, p) <= AROUND)
		if near.max() >= MAIN and near.max() > near[s.place]:
			s.caught = true
			b.trust[side] = maxi(0, b.trust[side] - LOST_TRUST)


## Has this side found papers that still count?
static func counts(b: Battle, side: int) -> bool:
	var s: Satchel = b.finds[side]
	return s != null and s.found > 0 and not s.caught and b.turn > s.found and b.turn <= s.found + LASTS


## Does this side act on the papers it found?
static func believed(b: Battle, side: int) -> bool:
	return counts(b, side) and b.trust[side] >= BELIEVES


## What the writer knows of its papers: not whether they were found.
static func as_written(s: Satchel) -> Satchel:
	if s == null:
		return null
	var known := s.copy()
	known.found = 0
	known.caught = false
	known.there = PackedInt32Array()
	return known


## What the finder knows of them: not who carried them, or since when.
static func as_found(s: Satchel) -> Satchel:
	if s == null:
		return null
	var known := s.copy()
	known.carrier = -1
	known.written = 0
	return known


## The papers a commander writes now, or null while no enemy he knows of is close, or while older ones may still count.
## view: his own. The unit closest to that enemy carries them. The seed decides if they name the place with the most of
## his units, or with the fewest.
static func draft(view: Battle, side: int, seed_value: int) -> Order:
	var last := view.satchels[side]
	if view.places.size() < 2 or view.command[side] < Command.price("satchel") or (last != null and view.turn <= last.written + LASTS):
		return null
	var best := RISK + 1
	var carrier := -1
	var count: Array[int] = []
	count.resize(view.places.size())
	count.fill(0)
	for u in view.units:
		if u.side != side or u.broken:
			continue
		for p in count.size():
			count[p] += int(_gap(view, u.hex, p) <= AROUND)
		for e in view.units:
			if e.side != side and not e.broken and u.type.barrage == 0 and view.map.gap(u.hex, e.hex) < best:
				best = view.map.gap(u.hex, e.hex)
				carrier = u.id
	if carrier < 0:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var most := count.find(count.max())
	var least := count.rfind(count.min())
	return Order.satchel(carrier, least if rng.randi_range(1, 3) <= LIES else most)


static func _gap(b: Battle, h: int, p: int) -> int:
	return Array(b.places[p]).map(func(z: int) -> int: return b.map.gap(h, z)).min()
