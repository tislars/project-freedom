class_name Forecast
extends RefCounted
## Plays the coming turn with what one side knows. Exact if the enemy does what is assumed.

const POSSIBLE := "Enemy reinforcements are possible"

var before: Battle
var after: Battle
var outcomes: Dictionary = {}  ## Unit id to a short text, for units to which something happens.
var reasons: Dictionary = {}  ## Unit id to a sentence: what happens to it, and why.
var lines: PackedStringArray = []
var trouble: Dictionary = {}  ## The worst that happens to each unit of this side, as Stopwatch.trouble tells it.
var _wrote: bool = false  ## This side writes papers this turn.
var unsure: bool = false  ## Unidentified or old contacts could change this.


## orders: this side's new orders. assumed: orders the player drew for enemies. read: what scouts found.
static func make(battle: Battle, side: int, orders: Dictionary, assumed: Dictionary, read: Dictionary) -> Forecast:
	var f := Forecast.new()
	f.before = battle.view(side)
	f.after = f.before.copy()
	f.after.watching = true
	for e in f.after.units:
		if e.side != side and (battle.known[side][e.id].kind < 0 or not battle.known[side][e.id].seen):
			f.unsure = true
	if f.before.engines(side) != "":
		f.unsure = true
		f.lines.append("An enemy plane comes from the %s. You don't know where it will strike" % f.before.engines(side))
	f._wrote = orders.has(Battle.satcheler(side))
	var all := _with_enemy(f.after, side, orders, assumed, read)
	f.after.after_beat = func() -> void: Stopwatch.worst(f.trouble, Stopwatch.trouble(f.after, side))
	if f.after.stopped():
		for e in f.after.units:
			if e.side != side and all.has(e.id):
				f.after.give(e, all[e.id])
		f.after.redirect(orders)
		f.after.play(Battle.BEATS)
	else:
		f.after.resolve(all)
	f.after.after_beat = Callable()
	f._tell(side)
	# Whether or not the enemy called something in, which this side can't know.
	if battle.data.has("supplies") and battle.turn < battle.last_turn():
		f.lines.append(POSSIBLE)
	return f


## These orders, and what the enemy is taken to do.
static func _with_enemy(b: Battle, side: int, orders: Dictionary, assumed: Dictionary, read: Dictionary) -> Dictionary:
	var all := orders.duplicate()
	for e in b.units:
		if e.side == side:
			continue
		if assumed.has(e.id):
			all[e.id] = assumed[e.id]
		elif read.has(e.id) and read[e.id].has("order"):
			all[e.id] = read[e.id].order
		elif read.has(e.id):
			var dir: int = read[e.id].dir
			all[e.id] = AI.carry_on(b, e, dir) if dir >= 0 else (e.order if read[e.id].type == Order.LANE else Order.hold())
		elif not e.walking():
			all[e.id] = AI.carry_on(b, e)
	return all


## Where everyone would be on this beat of this turn or the next (7 to 12), as if there were no charge.
static func at_beat(battle: Battle, side: int, orders: Dictionary, assumed: Dictionary, read: Dictionary, beat: int) -> Battle:
	var b := battle.view(side)
	var all := _with_enemy(b, side, orders, assumed, read)
	all.erase(Battle.fuser(side))
	var then: Array[Battle] = []
	b.after_beat = func() -> void: then.append(b.copy())
	b.resolve(all)
	if beat > Battle.BEATS and b.winner < 0:
		b.resolve(_with_enemy(b, side, {}, {}, {}))
	return then[mini(beat, then.size()) - 1]


static func _list(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + " and " + names[names.size() - 1]


## Without its number, which would tell how many there are.
static func _enemy_name(u: Unit) -> String:
	return u.name.to_lower() if u.name in ["Engine noise", "Unknown unit"] else u.type.name.to_lower()


## Where this unit is when the shells land on this beat.
func _hex_on(id: int, beat: int) -> int:
	var h := before.unit(id).hex
	for e in after.events:
		if e.t == "move" and e.unit == id and e.beat <= beat:
			h = e.to
	return h


## The last important thing that happens to a unit, and who did it.
func _reason(u: Unit, side: int, loss: int) -> String:
	var mine := u.side == side
	var last := {}
	for e in after.events:
		if (e.t in ["state", "destroyed", "repelled", "surrender"] and e.unit == u.id) or (e.t == "stormed" and e.target == u.id):
			last = e
	var until: int = last.get("beat", Battle.BEATS)
	var by: PackedStringArray = []
	var whose := ""
	var flank := false
	for e in after.events:
		var hit: bool = e.t == "fire" and (e.target == u.id or (u.rode >= 0 and e.target == u.rode))
		if e.t == "lane":
			hit = u.id in e.hits
		if e.t in ["barrage", "blast"]:
			hit = after.map.gap(e.to, _hex_on(u.id, e.beat)) <= 1
		if e.t == "strike" and e.beat <= until and _hex_on(u.id, e.beat) in e.hexes:
			if by.is_empty():
				whose = "your "
			by.append("plane")
		if hit and e.beat <= until:
			var from := before.unit(e.unit) if e.has("unit") else null
			var who := from.type.name.to_lower() if from != null else "charge"
			if by.is_empty():
				whose = "your " if side == (from.side if from != null else 1 - before.attacker()) else "the enemy "
			if not who in by:
				by.append(who)
			flank = flank or e.get("flank", false)
	var cause := " by " + whose + _list(by) if not by.is_empty() else ""
	if last.is_empty():
		return "loses %d strength%s." % [loss, cause.replace(" by ", " to ")]
	match last.t:
		"destroyed":
			return "destroyed on beat %d%s." % [until, cause]
		"surrender":
			return "surrenders at the end of this turn: broken, and still cut off."
		"stormed":
			if last.surprise:
				return "stormed from behind on beat %d." % until + ("" if mine else " That fails if the enemy has noticed your unit in the last turns.")
			return "stormed and pushed back on beat %d." % until
		"repelled":
			if last.noticed:
				return "the assault fails on beat %d. The enemy isn't pinned by then, and has noticed it." % until
			return "the assault fails on beat %d, because the enemy isn't pinned by then." % until
	if last.state == "Pinned":
		return "pinned on beat %d%s. Then it can't move%s" % [until, cause, ", and can be stormed." if mine else ", and you can storm it."]
	if last.state == "Broken":
		return "breaks on beat %d%s%s. It falls back and ignores orders." % [until, cause, ", hit from the side" if flank else (", cut off from home" if before.unit(u.id).cut > 0 else "")]
	return "recovers on beat %d." % until


## Units that lose their way home this turn.
func _tell_cut_off(side: int) -> void:
	var count := [0, 0]
	for u in after.units:
		var was := before.unit(u.id)
		if was == null or not u.alive:
			continue
		if u.side == side and was.cut > 0 and u.cut == 0:
			unsure = true  # Whoever closes the way may be out of sight.
		if was.cut > 0 or u.cut == 0:
			continue
		count[u.side] += 1
		var why := "its way home is closed at the end of this turn. Then fire from the front can break it too."
		outcomes[u.id] = outcomes[u.id] + ", cut off" if outcomes.has(u.id) else "Cut off"
		reasons[u.id] = reasons[u.id] + " Also " + why if reasons.has(u.id) else "Forecast: " + why
	if count[side] > 0:
		lines.append("%d of your units %s cut off" % [count[side], "is" if count[side] == 1 else "are"])
	if count[1 - side] > 0:
		lines.append("You cut off %d enemy unit%s" % [count[1 - side], "" if count[1 - side] == 1 else "s"])


## Units that end the turn where survivors lie.
func _tell_picked_up(side: int) -> void:
	for e in after.events:
		if e.t != "picked_up":
			continue
		var u := after.unit(e.unit)
		var lost := before.unit(e.lost)
		var who: String = "the survivors" + (" of " + (lost.name if lost != null else before.wounded[e.lost].name) if e.from == side else "")
		var why := "picks up %s at the end of this turn%s." % [who, ", and gets %d strength" % e.gain if e.gain > 0 else ""]
		var what := "picks up survivors"
		if e.from != u.side:
			why = "takes %s prisoner. They tell where up to %d %s are." % [who, Battle.TOLD, "more enemies" if u.side == side else "of your units"]
			what = "takes prisoners"
		if outcomes.has(u.id):
			outcomes[u.id] += ", " + what
			reasons[u.id] += " Also " + why
		else:
			outcomes[u.id] = what.left(1).to_upper() + what.substr(1)
			reasons[u.id] = "Forecast: " + why
		lines.append("%s: %s" % [u.name if u.side == side else "Enemy " + _enemy_name(u), what])


## Units of this side that end the turn waiting behind a friend.
func _tell_blocked(side: int) -> void:
	for u in after.units:
		if u.side != side or not u.alive or not u.walking():
			continue
		var wait := {}
		for e in after.events:
			if e.get("unit", -1) != u.id:
				continue
			if e.t == "move":
				wait = {}
			elif e.t == "blocked" and wait.is_empty():
				wait = e
		if wait.is_empty():
			continue
		var friend := after.unit(wait.by).name
		var why := "blocked by %s on beat %d. It waits until the way is free." % [friend, wait.beat]
		if outcomes.has(u.id):
			outcomes[u.id] += ", blocked"
			reasons[u.id] += " Also " + why
		else:
			outcomes[u.id] = "Blocked, beat %d" % wait.beat
			reasons[u.id] = "Forecast: " + why
		lines.append("%s: blocked by %s, beat %d" % [u.name, friend, wait.beat])


func _tell(side: int) -> void:
	var text := {}
	var gained := {}  # Unit id to the strength it gets from survivors.
	var waiting := 0
	var broke := false
	for e in after.events:
		var id: int = e.get("unit", -1)
		match e.t:
			"state":
				text[id] = "%s, beat %d" % [e.state, e.beat]
			"destroyed":
				text[id] = "Lost, beat %d" % e.beat
			"surrender":
				text[id] = "Surrenders"
			"stormed":
				text[e.target] = ("Surprised, beat %d" if e.surprise else "Pushed back, beat %d") % e.beat
			"bridge":
				text[id] = "Bridge ready"
			"out":
				text[id] = "Gets out"
			"officer":
				text[id] = "Loses its officer"
			"manned":
				text[id] = "Mans the gun"
			"repelled":
				text[id] = "Assault fails, beat %d" % e.beat
			"signal":
				lines.append("Signal on beat %d" % e.beat)
			"no_plane":
				lines.append("No command points left for your plane: it won't come")
			"blast":
				lines.append("The bridge goes up on beat %d" % e.beat)
			"pulled":
				lines.append("The charge is pulled out on beat %d" % e.beat)
			"picked_up":
				gained[id] = gained.get(id, 0) + e.gain
			"papers":
				if _wrote or not Satchel.exposed(before, side):
					lines.append("The enemy will find your papers on beat %d" % e.beat)
			"waited":
				waiting += 1
				broke = e.broke
				text.get_or_add(id, "No signal")
			"off":
				text.get_or_add(id, "Gets off, beat %d" % e.beat)
	if waiting > 0:
		lines.append("No %s: %d unit%s will wait" % ["command points left for a signal" if broke else "signal", waiting, "" if waiting == 1 else "s"])
	for u in after.units:
		if before.unit(u.id) == null:
			continue  # It has just arrived.
		var loss: int = before.unit(u.id).strength + gained.get(u.id, 0) - u.strength
		if u.alive and u.on >= 0:
			text.get_or_add(u.id, "No room")
		if text.has(u.id):
			outcomes[u.id] = text[u.id]
		elif loss > 0:
			outcomes[u.id] = "-%d" % loss
		if outcomes.has(u.id):
			var done: String = {"Loses its officer": "its officer is taken, so it can't get a new order next turn. That fails if an enemy you don't know of sees who does it.", "Bridge ready": "the bridge is ready at the end of this turn.", "Mans the gun": "it has the gun at the end of this turn.", "Gets out": "it leaves the map at the end of this turn, and counts.", "No signal": ("no command points are left for the signal" if broke else "the signal doesn't come") + ", so it stays here and doesn't fire.", "No room": "there is no free hex to get off, so it stays on the tank."}.get(outcomes[u.id], "")
			if (outcomes[u.id] as String).begins_with("Gets off"):
				done = "it %s, and does nothing else this turn." % (outcomes[u.id] as String).to_lower().replace("off, beat", "off the tank on beat")
			reasons[u.id] = "Forecast: " + (done if done != "" else _reason(u, side, loss))
			if done != "" and loss > 0:
				outcomes[u.id] += ", -%d" % loss
				reasons[u.id] += " But it " + _reason(u, side, loss)
	for e in after.events:
		if e.t == "starts":
			var more: String = reasons.get(e.unit, "").trim_prefix("Forecast: ")
			reasons[e.unit] = "Forecast: signal on beat %d, so it starts on beat %d. %s" % [e.beat, e.beat + 1, more.left(1).to_upper() + more.substr(1)]
	for e in after.events:
		if e.t == "gun_left" and reasons.has(e.unit):
			reasons[e.unit] += " Its gun stays behind."
	_tell_picked_up(side)
	_tell_blocked(side)
	_tell_cut_off(side)
	for mine in [false, true]:
		for u in after.units:
			if (u.side == side) == mine and text.has(u.id):
				lines.append("%s%s: %s" % ["" if mine else "Enemy ", u.name if mine else _enemy_name(u), (text[u.id] as String).to_lower()])
	if before.data.has("supplies"):
		_tell_arrivals(side)
	if after.leaver == side:
		lines.insert(0, _tell_retreat())
		return
	if after.out > before.out:
		_tell_out(side)
		return
	var taken: PackedStringArray = []
	var lost: PackedStringArray = []
	var hexes := PackedInt32Array()
	for p in after.places.size():
		if after.owners[p] != before.owners[p]:
			(taken if after.owners[p] == side else lost).append(after.place_name(p))
		if after.owners[p] == side and (after.winner == side or before.owners[p] != side):
			hexes.append_array(after.places[p])
	if not lost.is_empty():
		lines.insert(0, "You lose " + _list(lost))
	if after.winner != side and taken.is_empty():
		return
	var what := "You win" if after.winner == side else "You take " + _list(taken)
	if after.winner == 1 - side or (after.winner != side and side == before.attacker() and not before.in_time()):
		lines.insert(0, what + ", but too late to win")
		return
	var rival := _can_still_come(side, hexes)
	lines.insert(0, what + " if the enemy does nothing new" + (". Their %s can still get there" % _enemy_name(rival) if rival != null else ""))


## This side's own units that it called in.
func _tell_arrivals(side: int) -> void:
	var came := after.units.filter(func(u: Unit) -> bool: return u.side == side and before.unit(u.id) == null).size()
	var waiting: int = after.expected(side).reduce(func(n: int, g: Dictionary) -> int: return n + (g.units as Array).size(), 0)
	var said: PackedStringArray = []
	if came > 0:
		said.append("%d new unit%s" % [came, " arrives" if came == 1 else "s arrive"])
	if waiting > 0:
		said.append("%d wait%s for room" % [waiting, "s" if waiting == 1 else ""])
	if not said.is_empty():
		lines.insert(0, ", ".join(said))


## For the side that broke off.
func _tell_retreat() -> String:
	if after.winner < 0:
		return "%d more of your units must get out over your edge" % after.to_save
	return "You withdraw in good order" if after.withdrawn else "You lose, because too few of your units get out"


func _tell_out(side: int) -> void:
	var n := after.out - before.out
	var hexes := PackedInt32Array(after.units.filter(func(u: Unit) -> bool: return u.out).map(func(u: Unit) -> int: return u.hex))
	var mine := side == after.attacker()
	var what := ("%d of your units" % n if mine else "%d enemy unit%s" % [n, "" if n == 1 else "s"]) + (" gets out" if n == 1 else " get out")
	if after.winner >= 0:
		what += ", and you %s" % ("win" if after.winner == side else "lose")
	var rival := _can_still_come(side, hexes) if mine else null
	lines.insert(0, what + " if the enemy does nothing new" + (". Their %s can still get there" % _enemy_name(rival) if rival != null else ""))


## The enemy in sight that can be in one of these hexes soonest this turn, or null.
func _can_still_come(side: int, hexes: PackedInt32Array) -> Unit:
	var best: int = BattleMap.FAR
	var found: Unit = null
	for e in before.units:
		if e.side == side or not e.fired or e.broken or e.pinned():
			continue
		var later := after.unit(e.id)
		if not later.alive or later.broken or later.pinned():
			continue
		var cost: PackedInt32Array = before.map.flood(e.hex, e.type.foot)[0]
		for z in hexes:
			if cost[z] <= (e.type.speed + 1) * (Battle.BEATS - (Battle.STOP if before.stopped() else 0)) and cost[z] < best and after.unit_at(z, side) == null:
				best = cost[z]
				found = e
	return found
