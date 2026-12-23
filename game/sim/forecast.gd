class_name Forecast
extends RefCounted
## Plays the coming turn with what one side knows. Exact if the enemy does what is assumed.

var before: Battle
var after: Battle
var outcomes: Dictionary = {}  ## Unit id to a short text, for units to which something happens.
var lines: PackedStringArray = []
var unsure: bool = false  ## Unidentified or old contacts could change this.


## orders: this side's new orders. assumed: orders the player drew for enemies. read: what scouts found.
static func make(battle: Battle, side: int, orders: Dictionary, assumed: Dictionary, read: Dictionary) -> Forecast:
	var f := Forecast.new()
	f.before = battle.view(side)
	f.after = f.before.copy()
	f.after.watching = true
	var all := orders.duplicate()
	for e in f.after.units:
		if e.side == side:
			continue
		var s: Sighting = battle.known[side][e.id]
		if s.kind < 0 or not s.seen:
			f.unsure = true
		if assumed.has(e.id):
			all[e.id] = assumed[e.id]
		elif read.has(e.id):
			var dir: int = read[e.id].dir
			all[e.id] = AI.carry_on(f.after, e, dir) if dir >= 0 else Order.hold()
		else:
			all[e.id] = AI.carry_on(f.after, e)
	f.after.resolve(all)
	f._tell(side)
	return f


func _tell(side: int) -> void:
	var text := {}
	for e in after.events:
		var id: int = e.get("unit", -1)
		match e.t:
			"state":
				text[id] = "%s, beat %d" % [e.state, e.beat]
			"destroyed":
				text[id] = "Lost, beat %d" % e.beat
			"stormed":
				text[e.target] = "Pushed back, beat %d" % e.beat
			"repelled":
				text[id] = "Assault fails, beat %d" % e.beat
	for u in after.units:
		var loss := before.unit(u.id).strength - u.strength
		if text.has(u.id):
			outcomes[u.id] = text[u.id]
		elif loss > 0:
			outcomes[u.id] = "-%d" % loss
	for mine in [false, true]:
		for u in after.units:
			if (u.side == side) == mine and text.has(u.id):
				lines.append("%s%s: %s" % ["" if mine else "Enemy ", u.name if mine else u.name.to_lower(), (text[u.id] as String).to_lower()])
	if after.owner != before.owner:
		lines.insert(0, "You take the objective" if after.owner == side else "You lose the objective")
