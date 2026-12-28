class_name MissionScreen
extends Control
## The mission as you play it. The first tap shows, the second does (docs/INTERFACE.md, section 2).
## It asks the rules what may happen, draws the answer, and plays the events. It never works out a rule itself.

signal closed
signal again
signal ended  ## Only in the campaign: the player broke off, or it is won or lost and all of it has been shown.

const AGAIN := 0.3  ## Seconds. A second tap sooner than this doesn't count.
const NONE := -1
const GROUND: Array[String] = Plans.ON_GROUND  ## Actions that aim at a hex.
const FOR_FRIENDS: Array[String] = ["rescue", "go", "patch"]
const NO_CHANCE: Array[String] = ["observe", "go", "patch", "rescue"]  ## It says nothing that they are sure.
const BLAST := {"grenades": "blast", "trap": "blast", "charge": "blast_far", "fuse": "blast_far", "set_off": "blast_far"}

var mission: Mission
var campaign: Campaign  ## The campaign it belongs to. null for a mission on its own, which isn't saved.
var data: Dictionary
var view := LevelView.new()
var map: GroundMap
var marks := GroundMarks.new()
var ink := GroundInk.new()
var signs := Signs.new()
var watch := WatchInk.new()  ## The place that a finger was held on.
var effects := EffectsInk.new()
var tracks := TrackInk.new()
var weather: Weather  ## Rain or fog, on the map. null on an ordinary day.
var bar := MissionBar.new()
var big := BigTag.new()
var lamp := Lamp.new()
var menu := Button.new()
var sound := MissionSound.new()
var playback := Playback.new()

var views: Dictionary = {}  ## Soldier id -> SoldierView, of yours and every enemy you ever saw.
var shown: Dictionary = {}  ## Soldier id -> what the screen shows of him: {"strength", "pinned", "hidden", "coat", "mark", "known"}. During playback the mission is already ahead.

var selected: int = NONE
var action: String = "shoot"
var ghost: int = NONE  ## The hex of the place he may go to.
var target: int = NONE  ## A soldier, a hex or a lane, depending on the action.
var studied: int = NONE  ## An enemy that was tapped to look at.
var ending: bool = false  ## End turn was tapped once.
var running: bool = false  ## Turns run by themselves, see _on_ahead.
var ahead := BarCard.new()  ## Above End turn once that was tapped, while it is quiet.
var busy: bool = false
var lamp_now: Dictionary = {}  ## What the lamp shows, from Mission.lamp(). Empty without an alarm.
var plan: Dictionary = {}  ## What the rules say about what is shown now.

var _clock: float = 0.0
var _news: String = ""  ## The last thing the playback told.
var _stopped: bool = false  ## A tap while turns run.
var _steady := Steadiness.new()  ## To read out from the tablet, in the menu.
var _tapped_at: int = 0  ## When a finger came up, until its work is done.
var _shown_at: float = 0.0  ## When the preview came that a second tap would carry out.
var _ghost_view: SoldierView
var _before: Dictionary = {}  ## hex -> the houses that hide it
var _pale: Array[SoldierView] = []  ## Where enemies will be, and where you saw one last.
var _level_data: Dictionary
var _place_names: Dictionary = {}  ## Id of a place -> its name
var _looked: Dictionary = {}  ## The houses that one of yours looks into, or would from the place in the preview.
var _close: Dictionary = {}  ## For each action of close combat, who can be reached and from where: action -> {id: hex}.
var _pair := PairOffer.new()  ## Who could strike in the same moment.
var _places: PackedInt32Array = []  ## Where the chosen action can aim, when that is at the ground.
var _sheet: MissionPage  ## The menu, or a page over the map.
var clouds: Dictionary = {}  ## Hex -> SmokeView
var loads: Dictionary = {}  ## Hex -> LoadInk
var flocks: Dictionary = {}  ## Hex -> GeeseView
var _held: Dictionary = {}  ## Name -> SoldierView of who can be freed.
var _ways: Dictionary = {}  ## Soldier id -> the line of his round, in the picture.
var _is_kept: bool = true  ## Whether the last save worked.
var _hints: int = MissionSound.setting("hints", 0)  ## How many of the three hints have been done.
var _told: Array = MissionSound.setting("told", [])  ## Which hints about what happens have been read: the keys of MissionWords.FIRST_TIMES.
var _news_hint: String = ""  ## The one of those that is on the map now.
var _news_since: float = 0.0
var _saw_down: bool = false  ## The hint about a rescue was there, and stays until nobody is down.
var _reporters: PackedInt32Array = []  ## Who reported in the last enemy turn.


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## `choice` is how it begins, see Setup.
func start(mission_id: String, with_seed: int, choice: Dictionary = {}) -> void:
	open(Mission.start(mission_id, with_seed, choice))


func open(m: Mission) -> void:
	mission = m
	data = Setup.words(m)
	_level_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/%s.json" % m.level_id))
	for place: Dictionary in _level_data.get("places", []):
		_place_names[place.id] = place.name


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Paper.set_time(LevelView.read_index(mission.level_id).time)
	add_child(view)
	view.show_level(mission.level_id, sheets(mission))
	map = GroundMap.new(mission.level, view, _level_data)
	view.on_ground.add_child(map)
	view.on_ground.add_child(marks)
	view.on_ground.add_child(ink)
	view.add_tracks(tracks)
	if mission.day.id != "":
		weather = Weather.new(mission.day, view)
		view.add_weather(weather)
		lamp.day = "{%s} %s" % [mission.day.id, mission.day.name]
	var over := CanvasLayer.new()
	over.layer = 1
	add_child(over)
	for layer: Control in [signs, effects, watch, big, bar, lamp, menu, ahead]:
		over.add_child(layer)
	effects.view = view
	signs.view = view
	watch.signs = signs
	watch.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	effects.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	signs.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.text = "Menu"
	menu.custom_minimum_size = Vector2(120, Paper.TOUCH)
	PaperBox.paint(menu)
	menu.pressed.connect(_open_menu)
	add_child(sound)
	playback.screen = self
	playback.view = view
	playback.effects = effects
	playback.ink = ink
	playback.sound = sound
	add_child(playback)
	playback.said.connect(func(text: String) -> void:
		_news = text if text != "The enemy's turn" else ""
		if not running:
			bar.line = text)
	playback.changed.connect(_show_people)
	for s in mission.soldiers:
		_remember(s)
		if s.side == Squad.OURS:
			_welcome(s)
	bar.soldier_pressed.connect(_on_portrait)
	bar.action_pressed.connect(_on_action)
	bar.end_pressed.connect(_on_end_turn)
	ahead.fill({"heading": "Ahead", "below": "while quiet"})
	ahead.pressed.connect(_on_ahead)
	big.pressed.connect(_on_big)
	view.tapped.connect(_on_tap)
	view.on_hold = _on_hold
	view.moved.connect(_on_moved)
	resized.connect(_place)
	_place()
	_sync()
	_refresh()
	_first_look()
	if mission.day.id != "" and mission.turn == 1:
		bar.line = mission.day.words
	if campaign == null:
		_brief()
	elif _is_new():  # The others had their briefing on the route map.
		_open_first()


func _process(delta: float) -> void:
	_clock += delta
	_steady.frame(Time.get_ticks_usec())
	if _tapped_at > 0:
		_measure_tap.call_deferred(_tapped_at)  # After everything that the tap made draw itself again.
		_tapped_at = 0


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and not event.is_pressed() and not busy and _tapped_at == 0:
		_tapped_at = Time.get_ticks_usec()


## Not the tap that ends the turn: that wait belongs to the enemy.
func _measure_tap(since: int) -> void:
	if not _steady.runs():
		_steady.tap(Time.get_ticks_usec() - since)


func _exit_tree() -> void:
	DisplayServer.screen_set_keep_on(false)  # Also for who leaves during the enemy's turn.


func _place() -> void:
	var all := get_viewport_rect().size
	var k := Comfort.size()
	bar.scale = Vector2.ONE * k
	bar.position = Vector2(0, all.y - MissionBar.HIGH * k)
	bar.size = Vector2(all.x / k, MissionBar.HIGH)
	bar.arrange()
	lamp.scale = Vector2.ONE * k
	lamp.position = Vector2(14, 14)
	PaperBox.paint(menu)
	menu.size = Vector2(120, Paper.TOUCH) * k
	menu.position = Vector2(all.x - 14 - menu.size.x, 14)
	signs.free = room()
	ahead.scale = bar.scale
	ahead.size = bar.end.size
	ahead.position = bar.position + (bar.end.position - Vector2(0, MissionBar.LINE + ahead.size.y + 10)) * k
	signs.panels = [Rect2(lamp.position, lamp.size * k), Rect2(menu.position, menu.size)]
	_on_moved()


## The part of the screen where the level can be seen.
func room() -> Rect2:
	var all := get_viewport_rect().size
	return Rect2(0, 0, all.x, all.y - MissionBar.HIGH * Comfort.size())


## Where to look so that this place comes in the middle of the part that isn't under the bar.
func centred(ground: Vector2) -> Vector2:
	return LevelProjection.to_ground(LevelProjection.to_picture(ground) + Vector2(0, MissionBar.HIGH * Comfort.size() / 2 / view.zoom()))


## All of yours, and the nearest enemy if it fits: the first thing you see is somebody to deal with.
func _first_look() -> void:
	var ours := mission.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out())
	var foes := _foes()
	var middle := mission.level.centre(ours[0].hex)
	foes.sort_custom(func(a: Squad, b: Squad) -> bool: return (mission.level.centre(a.hex) - middle).length_squared() < (mission.level.centre(b.hex) - middle).length_squared())
	var box := Rect2(LevelProjection.to_picture(Vector2(middle)), Vector2.ZERO)
	for s: Squad in ours + foes.slice(0, 1):
		box = box.expand(LevelProjection.to_picture(Vector2(mission.level.centre(s.hex))))
	var fits := room().grow(-110).size / box.size.max(Vector2.ONE)
	view.zoom_to(clampf(minf(fits.x, fits.y), 0.46, LevelView.START_ZOOM))
	view.look_at_ground(centred(LevelProjection.to_ground(box.get_center())))


func _on_moved() -> void:
	if not busy:  # A hint may be about someone who comes into view, or goes out of it.
		_show_hint()
	signs.queue_redraw()
	watch.queue_redraw()
	effects.queue_redraw()
	_place_big()


# --- What is on the screen ---


## The pictures of everyone who can appear, so nobody has to be read during play.
static func sheets(m: Mission) -> Array[String]:
	var time: String = LevelView.read_index(m.level_id).time
	var files: Array[String] = []
	for s in m.soldiers:
		files.append(SoldierView.sheet("ours" if s.side == Squad.OURS else "enemy", look_of(s), time))
	var about := m.objective()
	for one: Dictionary in m.win.get("soldiers", []) + about.get("stray", []):
		files.append(SoldierView.sheet("ours", one.type, time))
	if not m.flocks.is_empty():
		files.append(GeeseView.SHEET)
	return files


## The sheet he is drawn from. An old hand has his own, so you know him before you tap him.
static func look_of(s: Squad) -> String:
	return "old_hand" if s.stays else s.type.id.trim_prefix("enemy_")


## How the text calls someone.
func called(id: int, first: bool = false) -> String:
	if id < 0:
		return "Someone unseen" if first else "someone unseen"
	var s := mission.soldiers[id]
	return s.name if s.side == Squad.OURS else ("The " if first else "the ") + ("runner" if s.group.tells else "old hand" if s.stays else s.type.name.to_lower())


func _view_of(s: Squad) -> SoldierView:
	if not views.has(s.id):
		var one := SoldierView.new("ours" if s.side == Squad.OURS else "enemy", look_of(s), view.time)
		views[s.id] = one
		view.add_soldier(one)
	return views[s.id]


## An enemy comes into view.
func meet(id: int, hex: int, facing: int) -> SoldierView:
	var who := _view_of(mission.soldiers[id])
	who.show()
	who.place(Vector2(mission.level.centre(hex)), facing, rest_pose(id))
	who.modulate.a = 0.0
	who.create_tween().tween_property(who, "modulate:a", 1.0, 0.25)
	return who


## One of yours gets his place in the bar.
func _welcome(s: Squad) -> void:
	_view_of(s)
	bar.add_soldier(s.id, views[s.id], s.name, s.type.strength)


func place_name(id: String) -> String:
	return _place_names.get(id, "that place")


## Someone who was held, or waited on the way, is one of yours now.
func join(id: int) -> void:
	var s := mission.soldiers[id]
	_remember(s)
	if _held.has(s.name):
		_held[s.name].hide()
	_welcome(s)
	meet(id, s.hex, s.facing)


func rest_pose(id: int) -> String:
	var s := mission.soldiers[id]
	if shown[id].down > 0:
		return "down"
	if shown[id].strength <= 0:
		return "fallen"
	if shown[id].cold:
		return "down"
	if shown[id].pinned:
		return "pinned"
	if s.watching or s.id == mission.holder or not s.lane.is_empty() or shown[id].mark == "!":
		return "aim"
	return "crouch" if s.side == Squad.OURS and s.is_low() else "stand"


func _remember(s: Squad) -> void:
	shown[s.id] = {"home": s.fate == "home", "down": _turns_down(s.id), "strength": s.strength, "pinned": s.pinned != Squad.FREE, "cold": s.is_cold(), "hidden": s.side == Squad.OURS and not s.is_out() and mission.is_hidden(s.id),
			"coat": s.coat, "mark": s.group.mark if s.group else "", "known": s.side == Squad.OURS or s in mission.known(Squad.OURS)}


## How many turns there are left to rescue him, with this one. 0 when he isn't down.
func _turns_down(id: int) -> int:
	for one in mission.down():
		if one.id == id:
			return one.turns
	return 0


## Puts everyone where the rules say. After playback that changes nothing, unless an event was missed.
func _sync() -> void:
	for s in mission.soldiers:
		var was_known: bool = shown[s.id].known
		_remember(s)
		if s.fate == "home":
			if views.has(s.id):
				(views[s.id] as SoldierView).hide()
		elif s.side == Squad.OURS or shown[s.id].known:
			var who := _view_of(s)
			who.modulate.a = 1.0
			who.show()
			if s.is_out():
				who.take(rest_pose(s.id))
			else:
				who.place(Vector2(mission.level.centre(s.hex)), s.facing, rest_pose(s.id))
		elif views.has(s.id):
			(views[s.id] as SoldierView).visible = s.is_out() and (was_known or views[s.id].pose == "fallen")
	open_roofs()
	lamp_now = mission.lamp()
	show_things()
	_show_smoke()
	GeeseView.show_all(mission, view, flocks)
	_show_held()


## What lies on the ground, and what was opened or blown up.
func show_things() -> void:
	ink.things = []
	signs.gaps = []
	for one: Dictionary in mission.changes:
		match one.kind:
			"cut", "unlock":
				signs.gaps.append({"at": LevelProjection.to_picture(Vector2(one.x, one.y), 60.0), "kind": one.kind})
			"blast":
				ink.things.append({"kind": "crater", "at": Vector2(one.x, one.y)})
			"gone":
				for hex: int in one.hexes:
					ink.things.append({"kind": "gone", "at": Vector2(mission.level.centre(hex))})
	signs.phone = {} if mission.level.telephone < 0 or mission.alarm == null else {"at": LevelProjection.to_picture(Vector2(mission.level.centre(mission.level.telephone)), 560.0), "cut": mission.level.is_cut_off}
	signs.uses = []
	for hex in Use.things(mission):
		var what := Use.what(mission, hex)
		signs.uses.append({"at": LevelProjection.to_picture(Vector2(mission.level.lamps.get(hex, mission.level.centre(hex))), {"lamp": 400.0, "bell": 230.0}.get(what, 55.0)), "kind": what, "hex": hex})
	for hex: int in mission.level.dark_lamps:
		signs.uses.append({"at": LevelProjection.to_picture(Vector2(mission.level.dark_lamps[hex]), 400.0), "kind": "lamp_out", "hex": hex})
	map.show_light(mission.level.lit)
	for one: Dictionary in mission.charges:
		ink.things.append({"kind": "big" if one.job == 1 else "charge", "at": Vector2(mission.level.centre(one.hex))})
	for one: Dictionary in mission.traps:
		ink.things.append({"kind": "trap", "at": Vector2(mission.level.centre(one.hex))})
	var find := mission.loose_end()
	if find.get("state", "") == Finds.THERE:
		ink.things.append({"kind": find.kind, "at": Vector2(mission.level.centre(find.hex))})
	LoadInk.show_all(view, mission, loads)
	ink.queue_redraw()
	signs.queue_redraw()


## The clouds that hang there now, each with how long it stays.
func _show_smoke() -> void:
	var there := {}
	signs.clouds = []
	for one: Dictionary in mission.smokes:
		var left := int(one.till) - mission.turn + 1
		there[one.hex] = true
		smoke_at(one.hex).thin = left <= 1
		signs.clouds.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(one.hex)), SmokeView.HIGH + 60.0), "text": MissionWords.smoke_left(left)})
	for hex: int in clouds.keys():
		if not there.has(hex):
			clouds[hex].queue_free()
			clouds.erase(hex)


## The cloud on a hex. It is made when there is none yet.
func smoke_at(hex: int) -> SmokeView:
	if not clouds.has(hex):
		var points := PackedVector2Array()
		for one in Smoke.hexes(mission.level, hex):
			points.append(Vector2(mission.level.centre(one)))
		clouds[hex] = SmokeView.new(view, points)
	return clouds[hex]


## From a hex at the edge straight off the map.
func _way_off(hex: int) -> Vector2:
	var level := mission.level
	var sides := {Vector2.LEFT: level.column(hex), Vector2.RIGHT: level.cols - 1 - level.column(hex), Vector2.UP: level.row(hex), Vector2.DOWN: level.rows - 1 - level.row(hex)}
	var best := Vector2.LEFT
	for side: Vector2 in sides:
		if sides[side] < sides[best]:
			best = side
	return best


## Who can be freed sits there, in our colour.
func _show_held() -> void:
	var about := mission.objective()
	for one: Dictionary in about.get("held", []) + about.get("stray", []):
		if not _held.has(one.name):
			var who := SoldierView.new("ours", one.type, view.time)
			view.add_soldier(who)
			who.place(Vector2(mission.level.centre(one.hex)), one.facing, "crouch")
			_held[one.name] = who


## The houses that stand between the camera and someone on this hex, so that their roof would hide him.
func _houses_before(hex: int) -> PackedInt32Array:
	if not _before.has(hex):
		var found := PackedInt32Array()
		var level := mission.level
		var at := Vector2(level.centre(hex))
		var chest := LevelProjection.to_picture(at, 90.0)
		for other in level.house.size():
			var h: int = level.house[other]
			if h < 0 or h in found or h == level.house[hex] or level.distance(hex, other) > 6:
				continue
			var there := Vector2(level.centre(other))
			if LevelProjection.to_picture(there).y <= LevelProjection.to_picture(at).y:
				continue
			for height: float in [150.0, 250.0, 350.0, 450.0]:
				if LevelProjection.to_picture(there, height).distance_to(chest) < 70.0:
					found.append(h)
					break
		_before[hex] = found
	return _before[hex]


## Takes the roof off where one of yours is or looks in, and makes it pale over an enemy you know of, and before anyone who stands behind it.
func open_roofs(moving: int = NONE, to: int = NONE) -> void:
	var inside := _looked.duplicate()
	var known := {}
	for s in mission.soldiers:
		if not views.has(s.id) or s.is_out() or not shown[s.id].known:
			continue
		var hex := to if s.id == moving else mission.level.hex_at(Vector2i((views[s.id] as SoldierView).ground))
		if hex < 0:
			continue
		if mission.level.house[hex] >= 0:
			(inside if s.side == Squad.OURS else known)[mission.level.house[hex]] = true
		for h in _houses_before(hex):
			known[h] = true
	for h in mission.level.houses.size():
		view.open_roof(mission.level.houses[h], inside.has(h))
		view.pale_roof(mission.level.houses[h], known.has(h) and not inside.has(h))


func show_lanes() -> void:
	var lies := PackedInt32Array()
	for s in mission.soldiers:
		if s.side == Squad.OURS:
			lies.append_array(s.lane)
	map.show_marks({"lies": lies})


## The signs above everyone, from what is shown.
func _show_people() -> void:
	var harm := {}
	for hit: Dictionary in (plan.get("hits", []) if target != NONE else []):
		harm[hit.id] = [hit.min if plan.chance == 100 else 0, hit.max]
	var people: Array[Dictionary] = []
	var find := mission.loose_end()
	for s in mission.soldiers:
		var now: Dictionary = shown[s.id]
		if (now.strength > 0 or now.down > 0) and now.known and not now.home:
			var hurt: Array = harm.get(s.id, [0, 0])
			people.append({"id": s.id, "view": views[s.id], "ours": s.side == Squad.OURS, "strength": now.strength, "full": 0 if s.type.is_tank else s.type.strength, "sure": hurt[0], "may": hurt[1],
					"hidden": now.hidden, "coat": now.coat, "mark": now.mark, "talks": mission.knows_something(s.id), "pinned": now.pinned and not now.cold, "cold": now.cold, "hears": s.id in plan.get("hears", []), "name": s.name if s.id == selected or now.down > 0 else find.name if find.get("by", -1) == s.id else "Runner" if s.group and s.group.tells and not now.cold else "Dog" if s.type.nose > 0 and not now.cold else "", "down": now.down,
					"way_home": mission.way_home(s.id) if s.side == Squad.OURS and not busy else ""})
		if s.side == Squad.OURS and bar.soldiers.has(s.id):
			_show_card(s, now)
	signs.people = people
	signs.queue_redraw()
	_show_lamp(people.map(func(one: Dictionary) -> String: return one.mark))
	var out := mission.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS and shown[s.id].strength <= 0).size()
	if not busy:
		lamp.goal = MissionWords.job(mission, _place_names)
	if data.has("goal") and mission.objective().state == "":  # Afterwards there is something else to do.
		lamp.goal = data.goal % out if "%d" in data.goal else data.goal
	signs.panels[0] = Rect2(lamp.position, lamp.size * Comfort.size())
	_show_job()


## In a mission with an alarm the lamp is that of all of them. In the others it is the worst sign above a head.
func _show_lamp(marks: Array) -> void:
	sound.music.follow(lamp_now.get("state", ""))
	var turn := "Turn %d" % mission.turn
	if lamp_now.is_empty():
		lamp.state = "alert" if "!" in marks else "wonder" if "?" in marks else "quiet"
		if not busy:
			lamp.words = turn
		return
	lamp.state = {"quiet": "quiet", "suspicious": "wonder", "alarm": "alert"}[lamp_now.state]
	var words := MissionWords.lamp(lamp_now)
	lamp.words = "%s   %s" % [words[0], lamp.words.get_slice("   ", 1) if busy and "   " in lamp.words else turn]
	lamp.facts = words[1]
	signs.flags = signs.flags.filter(func(flag: Dictionary) -> bool: return flag.post)
	if lamp_now.flag >= 0 and lamp_now.state == "alarm":
		signs.flags.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(lamp_now.flag)) + Vector2(62, -20)), "post": false})


## The place that the mission is about: its name on the map, and a ring on each of its hexes.
func _show_job() -> void:
	var notes: Array[Dictionary] = []
	var about := mission.objective()
	ink.places = []
	if about.state == "" and mission.win.has("place"):
		var unsure: bool = about.get("unsure", 0) == 1  # Then it can be each of these: never say which.
		for id: String in mission.win.among if unsure else [mission.win.place]:
			var hexes: PackedInt32Array = mission.level.places.get(id, about.hexes)
			var middle := Vector2.ZERO
			for hex: int in hexes:
				ink.places.append(Vector2(mission.level.centre(hex)))
				middle += Vector2(mission.level.centre(hex)) / hexes.size()
			notes.append({"at": LevelProjection.to_picture(middle, 0.0), "text": str(_place_names.get(id, "Here")) + ("?" if unsure else "")})
	ink.exits = []
	ink.clear = _edge_of(mission.too_near()) if not busy else PackedVector2Array()
	if about.get_out == 1 and (about.state != "" or about.kind == "break_out"):
		for id: String in mission.level.edges:
			if not mission.exits.is_empty() and id not in mission.exits or about.kind == "break_out" and id != mission.win.edge:
				continue
			var hexes: PackedInt32Array = mission.level.edges[id]
			for hex in hexes:
				ink.exits.append({"at": Vector2(mission.level.centre(hex)), "way": _way_off(hex)})
			@warning_ignore("integer_division")
			notes.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(hexes[hexes.size() / 2]))), "text": "Way out" if mission.level.edges.size() == 1 else "Way out, %s" % id})
	if not about.get("held", []).is_empty() and mission.win.has("place"):
		notes.pop_front()  # The names of who is held there say enough.
	for one: Dictionary in about.get("held", []):
		notes.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(one.hex)), 60.0), "text": "%s, held here" % one.name})
	for one: Dictionary in about.get("stray", []):
		notes.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(one.hex)), 60.0), "text": ("%s, held here" if one.has("held") else "%s waits for you") % one.name})
	var find := mission.loose_end()
	if find.get("state", "") == Finds.THERE:
		notes.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(find.hex)), 60.0), "text": find.name})
	var heard := {}  # Whom you only heard of, those in one house together.
	for one in mission.told() if not busy else []:
		var where: String = "house %d" % one.inside if one.inside >= 0 else "hex %d" % one.hex
		heard[where] = heard.get(where, []) + [one]
	for where: String in heard:
		notes.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(heard[where][0].hex)), 150.0), "text": MissionWords.hearsay(mission, heard[where].map(func(one: Dictionary) -> int: return one.id))})
	if signs.notes.map(func(note: Dictionary) -> String: return note.text) != notes.map(func(note: Dictionary) -> String: return note.text):
		signs.notes = notes
	_show_dogs()
	ink.queue_redraw()


## How far each dog smells, always: from hex to hex, or as a ring that goes along while something plays. And where yours walked, as long as it can follow that.
func _show_dogs() -> void:
	ink.noses = []
	ink.sniffs = []
	ink.prints = []
	for s in mission.soldiers:
		if s.type.nose == 0:
			continue
		if busy:
			if shown[s.id].known and not shown[s.id].cold and shown[s.id].strength > 0 and views.has(s.id):
				ink.sniffs.append({"view": views[s.id], "far": (s.type.nose + 0.5) * Level.WIDE})
			continue
		ink.noses.append({"line": _edge_of(mission.nose_next(s.id)), "later": true})
		ink.noses.append({"line": _edge_of(mission.nose(s.id)), "later": false})
	for one in mission.trail_marks() if not busy else []:
		var way := PackedVector2Array()
		for hex: int in one.hexes:
			way.append(Vector2(mission.level.centre(hex)))
		ink.prints.append(way)


## The line round some hexes, in centimetres: two points for each side.
func _edge_of(hexes: PackedInt32Array) -> PackedVector2Array:
	var inside := {}
	for hex in hexes:
		inside[hex] = true
	var line := PackedVector2Array()
	for hex in hexes:
		var at := Vector2(mission.level.centre(hex))
		for d in 6:
			var step := Level.ODD[d] if mission.level.row(hex) & 1 else Level.EVEN[d]
			var other := mission.level.at(mission.level.column(hex) + step.x, mission.level.row(hex) + step.y)
			if other >= 0 and not inside.has(other):
				var half := (Vector2(mission.level.centre(other)) - at) / 2.0
				line.append(at + half + half.orthogonal() / sqrt(3.0))
				line.append(at + half - half.orthogonal() / sqrt(3.0))
	return line


func _show_card(s: Squad, now: Dictionary) -> void:
	var state := "{walk}{shoot}"  # What he can still do: move and act.
	if now.home:
		state = "home"
	elif now.down > 0:
		state = "down"
	elif now.strength <= 0:
		state = "out"
	elif now.pinned:
		state = "pinned"
	elif s.id == mission.holder:
		state = "stays"
	elif s.acted:
		state = "done" if not _can_still_go(s) else "{walk}"
	elif s.moved:
		state = "{shoot}"
	(bar.soldiers[s.id] as BarCard).fill({"strength": now.strength, "below": state, "pale": s.acted and not _can_still_go(s) or now.strength <= 0 or now.home, "warn": now.pinned or now.down > 0,
			"hidden_now": now.hidden and now.strength > 0 and not now.home, "chosen": s.id == selected})


## Opens the houses they look into, with what nobody sees there in shadow. With a place in the preview as it would be from there.
func _show_rooms() -> void:
	_looked = {}
	var unseen := PackedInt32Array()
	for room_ in mission.rooms(selected if ghost != NONE else -1, ghost if ghost != NONE else -1):
		_looked[room_.house] = true
		unseen.append_array(room_.unseen)
	map.show_unseen(unseen)
	open_roofs()


## Asks the rules again and draws the answer. After every tap, and when the playback is over. What was asked before and can't have changed is kept.
func _refresh() -> void:
	mission.kept(_show_all)


func _show_all() -> void:
	plan = {}
	_places = PackedInt32Array()
	signs.tags = []
	signs.steps = []
	signs.seen = []
	signs.big = Rect2()
	signs.wedges = {}
	effects.aim = PackedVector2Array()
	effects.aim_too = PackedVector2Array()
	ink.path = PackedVector2Array()
	ink.path_too = PackedVector2Array()
	signs.buttons = []
	ink.noises = []
	ink.routes = []
	ink.rings = []
	_show_flocks([])
	_show_tracks()
	_clear_pale()
	_show_orders()
	if not busy and mission.over == "":
		if selected == NONE:
			_show_overview()
		else:
			_show_chosen()
		_show_watch()
		_show_rooms()
	else:
		map.show_danger({})
		map.show_marks({"lies": map.shown(1).get("lies", PackedInt32Array())})
		big.close()
		bar.show_actions([])
	var looking: Array[SoldierView] = []
	for s in mission.soldiers:
		if s.side == Squad.OURS and shown[s.id].strength > 0 and shown[s.id].known and not shown[s.id].home:
			looking.append(views[s.id])
			ink.rings.append({"view": views[s.id], "look": "chosen" if s.id == selected else "ours"})
	if studied != NONE and views.has(studied):
		ink.rings.append({"view": views[studied], "look": "theirs"})
	if weather:
		weather.eyes = looking
	signs.ghost = _ghost_view
	ink.queue_redraw()
	effects.queue_redraw()
	_show_people()
	var left := _able().size()
	bar.end.fill({"below": "tap again" if ending else "%d can act" % left if left > 0 else "all done", "chosen": ending or (left == 0 and not busy), "pale": busy})
	ahead.visible = ending and not busy and mission.ahead() == ""
	signs.panels.resize(2)
	if ahead.visible:
		signs.panels.append(ahead.get_global_rect())
	_place_big()
	_show_hint()


## The place that a finger was held on. The tags make room for who watches it.
func _show_watch() -> void:
	if watch.hex == NONE:
		return
	signs.tags = []
	signs.buttons = []
	var it := mission.danger(watch.hex, selected)
	watch.open(it, Vector2(mission.level.centre(watch.hex)), views)
	bar.line = MissionWords.danger(mission, it, called)


## Where yours went through the crops in the rain.
func _show_tracks() -> void:
	var all: Array[Array] = []
	for one in mission.tracks if not busy else []:
		all.append(one.hexes.map(func(hex: int) -> Vector2: return Vector2(mission.level.centre(hex))))
	tracks.tracks = all


## Nobody is chosen: all the red, and where they will be.
func _show_overview() -> void:
	big.close()
	bar.show_actions([])
	var dark := {}
	var light := {}
	for s in _foes():
		if studied == NONE or s.id == studied:
			_add_red(s.id, dark, light)
	map.show_danger({"dark": PackedInt32Array(dark.keys()), "light": PackedInt32Array(light.keys())})
	show_lanes()
	_show_next_places()
	if ending:
		bar.line = MissionWords.end(_able().map(func(s: Squad) -> String: return s.name), mission.down().filter(func(one: Dictionary) -> bool: return one.turns <= 1).map(func(one: Dictionary) -> String: return mission.soldiers[one.id].name),
				mission.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out() and not mission.risks(s.id).later.is_empty()).map(func(s: Squad) -> String: return s.name),
				mission.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out() and not (mission.risks(s.id).smells + mission.risks(s.id).trail).is_empty()).map(func(s: Squad) -> String: return s.name),
				mission.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not mission.risks(s.id).tracked.is_empty()).map(func(s: Squad) -> String: return s.name))
	elif studied != NONE:
		var orders := mission.orders(studied)
		if shown[studied].cold:
			bar.line = "%s is out cold. After your next turn he wakes. Finish him, or be gone." % called(studied, true) if mission.soldiers[studied].cold > mission.turn else "%s is out cold, but wakes after this turn. Finish him, or be gone." % called(studied, true)
		elif mission.soldiers[studied].stays:
			bar.line = "%s won't leave his post, whatever he hears. Strength %d, shoots up to %d hexes." % [called(studied, true), shown[studied].strength, mission.soldiers[studied].type.reach]
		elif mission.soldiers[studied].type.is_officer:
			bar.line = MissionWords.OFFICER % (called(studied, true) + ("" if orders.is_empty() else " " + MissionWords.orders(orders)))
		elif mission.soldiers[studied].type.is_tank:
			bar.line = MissionWords.TANK
		elif mission.soldiers[studied].type.nose > 0:
			bar.line = MissionWords.DOG.format({"far": mission.soldiers[studied].type.nose})
		elif orders.is_empty():
			bar.line = "%s: strength %d, shoots up to %d hexes. Hatched: sees you. Dots: notices something." % [called(studied, true), shown[studied].strength, mission.soldiers[studied].type.reach]
		else:
			bar.line = "%s %s." % [called(studied, true), MissionWords.orders(orders, lamp_now.get("stands", 0) == 1)]
		if mission.knows_something(studied) and not shown[studied].cold:
			bar.line = (bar.line + " He knows something: observe him from within %d hexes." if mission.soldiers[studied].type.is_officer else called(studied, true) + " knows something. Observe him from within %d hexes to hear it.") % SquadType.number("observe", "near")
	elif _able().is_empty():
		bar.line = "Everyone is done. End the turn."
	else:
		bar.line = "Tap one of your soldiers. %s can act." % MissionWords.list(_able().map(func(s: Squad) -> String: return s.name))


## The rounds of the enemies you observed. The one you look at is clear, with his post in the alarm.
func _show_orders() -> void:
	var rounds: Array[Dictionary] = []
	signs.flags = signs.flags.filter(func(flag: Dictionary) -> bool: return not flag.post)
	for s in mission.soldiers:
		var orders := mission.orders(s.id)
		if orders.is_empty() or (studied != NONE and s.id != studied):
			continue
		var it := {"way": _way_of(s.id, orders.route), "stops": [], "noses": [], "clear": s.id == studied}
		for stop: Dictionary in orders.route:
			var at := LevelProjection.to_picture(Vector2(mission.level.centre(stop.hex)))
			it.stops.append(at)
			it.noses.append(LevelProjection.to_picture(Vector2(mission.level.centre(stop.hex)) + Vector2(Level.DIRECTIONS[stop.facing])) - at if stop.facing >= 0 else Vector2.ZERO)
		rounds.append(it)
		if s.id == studied and orders.alarm_post >= 0:
			signs.flags.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(orders.alarm_post))), "post": true})
	signs.orders = rounds


## From stop to stop, round the houses.
func _way_of(id: int, stops: Array) -> PackedVector2Array:
	if not _ways.has(id):
		var way := PackedVector2Array()
		var free_ := PackedByteArray()
		free_.resize(mission.level.count)
		for i in stops.size() if stops.size() > 1 else 0:
			var to: int = stops[(i + 1) % stops.size()].hex
			var reach := Reach.find(mission.level, stops[i].hex, 60, 0, free_)
			for hex: int in reach.path(to) if reach.has(to) else PackedInt32Array([stops[i].hex, to]):
				var at := Vector2(mission.level.centre(hex))
				at = LevelProjection.to_picture(at)
				if way.is_empty() or way[-1] != at:
					way.append(at)
		_ways[id] = way
	return _ways[id]


func _add_red(id: int, dark: Dictionary, light: Dictionary, near: Dictionary = {}, smoke: int = -1) -> void:
	var red := mission.red(id, smoke, selected)
	for part: Array in [[red.dark, dark], [red.light, light]]:
		for hex: int in part[0]:
			if near.is_empty() or near.has(hex):
				part[1][hex] = true


## Pale shapes: where each enemy you know will be after its turn, and where you last saw one you lost.
func _show_next_places() -> void:
	for next in mission.ghosts():
		var s := mission.soldiers[next.id]
		if (studied != NONE and s.id != studied) or (next.hex == s.hex and next.facing == s.facing):
			continue
		var pale := _pale_soldier(s, next.hex, next.facing, 0.42)
		if next.path.size() > 1:
			var way := PackedVector2Array()
			for hex: int in next.path:
				way.append(Vector2(mission.level.centre(hex)))
			ink.routes.append(way)
		pale.pose = "stand"
	for last in mission.remembered():
		var pale := _pale_soldier(mission.soldiers[last.id], last.hex, last.facing, 0.3)
		ink.rings.append({"view": pale, "look": "gone"})


func _pale_soldier(s: Squad, hex: int, facing: int, alpha: float) -> SoldierView:
	var pale := SoldierView.new("ours" if s.side == Squad.OURS else "enemy", look_of(s), view.time)
	view.add_soldier(pale)
	pale.place(Vector2(mission.level.centre(hex)), facing)
	pale.modulate.a = alpha
	_pale.append(pale)
	return pale


func _clear_pale() -> void:
	for pale in _pale:
		view.people.remove_child(pale)
		pale.queue_free()
	_pale.clear()
	_ghost_view = null


## One is chosen: where he can go, a tag on whoever he can hit, and what the place or target in the preview would mean.
func _show_chosen() -> void:
	var s := mission.soldiers[selected]
	var from := ghost if ghost != NONE else NONE
	var reach := mission.reach(selected)
	var near := PackedInt32Array()
	var close := {}
	for hex in reach.hexes:
		if reach.pace(hex) == "sneak":
			near.append(hex)
		close[hex] = true
	var far := reach.hexes.duplicate()
	if not reach.hexes.is_empty():
		near.append(s.hex)
		far.append(s.hex)
	for hex: int in close.keys() + [s.hex]:
		for d in 6:
			var step := Level.ODD[d] if mission.level.row(hex) & 1 else Level.EVEN[d]
			var other := mission.level.at(mission.level.column(hex) + step.x, mission.level.row(hex) + step.y)
			if other >= 0:
				close[other] = true
	var dark := {}
	var light := {}
	for foe in _foes():
		if studied == NONE or foe.id == studied:
			_add_red(foe.id, dark, light, {} if foe.id == studied else close, target if action == "smoke" and target != NONE else -1)
	var aims := action in GROUND
	map.show_danger({"dark": PackedInt32Array(dark.keys()), "light": PackedInt32Array(light.keys()), "near": PackedInt32Array() if aims else near, "far": PackedInt32Array() if aims else far})

	_close = {}
	var offers := mission.actions(selected, from)
	for one in offers:
		if one.problem != "" and one.action in Plans.CLOSE:
			_close[one.action] = mission.within_reach(selected, one.action)
	_show_actions(offers, from)
	bar.line = ""
	if ghost != NONE:
		_show_ghost(s)
	if aims:
		_places = mission.places(selected, action, from)
		_show_places()
	if target != NONE:
		_show_target(s)
	else:
		big.close()
		if not aims:
			show_lanes()
	if target == NONE:  # Also when it turned out that it can't be done.
		_pair.clear()
	_show_tags(from)
	if bar.line == "":
		if aims:
			bar.line = MissionWords.PICKS[action]
		else:
			bar.line = MissionWords.chosen(s, not reach.hexes.is_empty(), signs.tags.filter(func(tag: Dictionary) -> bool: return tag.text != "").size(), shown[s.id].hidden, action, mission.way_home(s.id))


func _show_actions(offers: Array[Dictionary], from: int) -> void:
	var cards: Array[Dictionary] = []
	for one in offers:
		var best := 0
		if one.problem == "" and one.action not in GROUND and one.action not in NO_CHANCE:
			for tag in mission.targets(selected, from, one.action):
				best = maxi(best, tag.chance if tag.problem == "" else 0)
		var below: String = one.problem
		if one.problem == "":
			below = "%d%%" % best if best > 0 else (MissionWords.RESTS[one.action] % one.left if "%d" in MissionWords.RESTS[one.action] else MissionWords.RESTS[one.action])
		var goes: bool = not _close.get(one.action, {}).is_empty()  # He can, if he goes there first.
		if goes:
			below = "goes there"
		cards.append({"action": one.action, "symbol": Use.what(mission, mission.places(selected, "use", from)[0]) if one.action == "use" and one.problem == "" else one.action, "heading": MissionWords.uses(Use.what(mission, mission.places(selected, "use", from)[0]), one.name) if one.action == "use" and one.problem == "" else one.name, "below": below, "pale": one.problem != "" and not goes, "sure": best == 100, "chosen": one.action == action})
	bar.show_actions(cards)
	for one in offers:
		if one.action in bar.on_map and (one.problem == "" or not _close.get(one.action, {}).is_empty()) and action != one.action:
			var at := from if from != NONE else mission.soldiers[selected].hex
			if one.action == "rescue":
				at = mission.targets(selected, from, "rescue").filter(func(tag: Dictionary) -> bool: return tag.problem == "").map(func(tag: Dictionary) -> int: return mission.soldiers[tag.id].hex)[0]
			elif one.action in ["set_off", "use"]:
				at = mission.places(selected, one.action, from)[0]
			elif one.action == "knock_out":
				at = mission.soldiers[(_close.knock_out.keys() if _close.has("knock_out") else mission.targets(selected, from, "knock_out").filter(func(tag: Dictionary) -> bool: return tag.problem == "").map(func(tag: Dictionary) -> int: return tag.id))[0]].hex
			signs.buttons.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(at))), "text": one.name, "action": one.action})


func _show_ghost(s: Squad) -> void:
	plan = mission.preview(selected, "move", ghost)
	if plan.problem != "":
		ghost = NONE
		plan = {}
		return
	var way := PackedVector2Array()
	for hex: int in plan.path:
		way.append(Vector2(mission.level.centre(hex)))
	ink.path = way
	ink.sneaks = plan.pace == "sneak"
	_ghost_view = _pale_soldier(s, ghost, mission.level.direction(plan.path[-2], plan.path[-1]), 0.6)
	_ghost_view.take("crouch" if plan.pace == "sneak" else "stand")
	ink.rings.append({"view": _ghost_view, "look": "ours"})
	bar.line = MissionWords.place(mission, s, plan)
	_show_senses()


## The parts of a path in their view, from halfway the step before to halfway the step after. `at` is hex -> 1 they see him, 0 they notice something.
func _seen_parts(path: Array, at: Dictionary) -> Array[Dictionary]:
	var points := path.map(func(hex: int) -> Vector2: return LevelProjection.to_picture(Vector2(mission.level.centre(hex))))
	var parts: Array[Dictionary] = []
	for sure: int in [0, 1]:
		var way := PackedVector2Array()
		for i in range(1, points.size() + 1):
			if i < points.size() and at.get(path[i], -1) == sure:
				if way.is_empty():
					way.append((points[i - 1] + points[i]) / 2.0)
				way.append(points[i])
				if i < points.size() - 1:
					way.append((points[i] + points[i + 1]) / 2.0)
			elif not way.is_empty():
				parts.append({"way": way, "sees": sure})
				way = PackedVector2Array()
	return parts


## Eyes on steps in red, and how far it is heard.
func _show_senses() -> void:
	var steps: Array[Dictionary] = []
	var at := {}
	for eye: Dictionary in plan.eyes:
		at[eye.at] = maxi(at.get(eye.at, 0), eye.sees)
	for hex: int in at:
		steps.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(hex))), "sees": at[hex]})
	var end: int = plan.path[-1] if not Array(plan.path).is_empty() else mission.soldiers[selected].hex
	var risks := mission.risks(selected, plan) if ghost != NONE else {"smells": [], "trail": []}
	if not plan.get("smelled_by", PackedInt32Array()).is_empty() or not risks.smells.is_empty() or not risks.trail.is_empty():
		steps.append({"at": LevelProjection.to_picture(Vector2(mission.level.centre(end))) + Vector2(0, 34), "sees": 0, "paw": 0 if plan.get("smelled_by", PackedInt32Array()).is_empty() else 1})
	signs.steps = steps
	signs.seen = _seen_parts(Array(plan.path), at)
	_show_flocks(plan.get("cackles", []))
	ink.noises = []
	for one: Dictionary in plan.noise:
		if one.level < 3:
			ink.noises.append({"at": Vector2(mission.level.centre(one.at)), "far": float(one.reach) * Level.WIDE})


## How near he can come to these flocks, and their wings up.
func _show_flocks(cackles: Array) -> void:
	GeeseView.warn(flocks, cackles)
	ink.flocks = []
	for one: Dictionary in cackles:
		ink.flocks.append(_edge_of(Geese.hexes(mission, one.at, "walk")))


func _show_tags(from: int) -> void:
	var back := {}
	if ghost != NONE:
		for one: Dictionary in mission.preview(selected, "move", ghost).get("threats", []):
			if one.knows == 1:
				back[one.id] = "%d%%" % one.chance
	var tags: Array[Dictionary] = []
	var offers := {}
	if action not in GROUND:
		for one in mission.targets(selected, from, action):
			if one.problem == "":
				offers[one.id] = one
		var near: Dictionary = _close.get(action, {})
		for id: int in near:
			offers[id] = mission.preview(selected, action, id, near[id])
	else:
		if target != NONE:
			for hit: Dictionary in plan.get("hits", []):
				if mission.soldiers[hit.id].side == Squad.THEIRS:
					offers[hit.id] = {"chance": plan.chance, "min": hit.min, "max": hit.max, "hits": [hit], "ground": true}
	for foe in _foes():
		var one: Dictionary = offers.get(foe.id, {})
		if (one.is_empty() and not back.has(foe.id)) or (foe.id == target and big.visible and action not in GROUND):
			continue
		var sure: bool = one.get("chance", 0) == 100
		tags.append({"id": foe.id, "view": views[foe.id], "text": "" if one.is_empty() else "%d%%" % one.chance,
				"more": "" if one.is_empty() else MissionWords.damage(one, _puts_out(one)), "sure": sure, "back": back.get(foe.id, "")})
	if action in FOR_FRIENDS:
		for id: int in offers:
			if id != target or not big.visible:
				tags.append({"id": id, "view": views[id], "text": "{%s} %s" % [action, Plans.NAMES[action]], "more": "", "sure": false, "back": ""})
	signs.tags = _pair.add_tags(tags, views)


func _show_places() -> void:
	var hexes := {}
	for place in _places:
		@warning_ignore("integer_division")
		hexes[place / 6 if action == "lane" else place] = true
	var lies := PackedInt32Array()
	for s in mission.soldiers:
		if s.side == Squad.OURS:
			lies.append_array(s.lane)
	map.show_marks({"places": PackedInt32Array(hexes.keys()), "lies": lies, "touching": mission.touching(selected, action, ghost if ghost != NONE else -1) if action in ["distract", "grenades"] else PackedInt32Array()})


## The large tag, and what the target would mean.
func _show_target(s: Squad) -> void:
	var one := mission.preview(selected, action, target, ghost if ghost != NONE else -1)
	if one.problem != "":
		target = NONE
		big.close()
		bar.line = one.tip
		return
	plan = one
	_pair.look(mission, selected, action, target, ghost)
	_show_senses()
	var from := Vector2(mission.level.centre(plan.from))
	if plan.has("lies"):  # The body comes along.
		_pale_soldier(mission.soldiers[target], plan.lies, mission.soldiers[target].facing, 0.6).pose = "fallen"
		ink.routes.append(PackedVector2Array([Vector2(mission.level.centre(mission.soldiers[target].hex)), from]))
	var friends: Array = plan.hits.filter(func(hit: Dictionary) -> bool: return mission.soldiers[hit.id].side == Squad.OURS).map(func(hit: Dictionary) -> String: return mission.soldiers[hit.id].name)
	if action not in GROUND and action not in FOR_FRIENDS:
		effects.aim = PackedVector2Array([LevelProjection.to_picture(from, 95), LevelProjection.to_picture(Vector2(mission.level.centre(mission.soldiers[target].hex)), 95)])
	elif action in GROUND:
		var hexes := PackedInt32Array()
		if action == "lane":
			hexes = Plans.lane_hexes(mission, target)
		elif BLAST.has(action):
			var kind: String = {"trap": "grenades", "grenades": "grenades"}.get(action, "charge")
			var from_ := PackedInt32Array([target])
			for one_: Dictionary in mission.charges if action == "set_off" else []:
				if one_.hex == target:
					from_ = Works.hexes_of(mission, one_)
			for hex in mission.level.count:
				if Array(from_).any(func(centre: int) -> bool: return mission.level.distance(hex, centre) <= SquadType.number(kind, BLAST[action])):
					hexes.append(hex)
		elif action == "smoke":
			hexes = Smoke.hexes(mission.level, target)
		elif plan.has("hexes"):
			hexes = plan.hexes
		elif action not in ["work", "leave", "hold"]:  # Those are where he stands.
			hexes = PackedInt32Array([target])
		var marks: Dictionary = map.shown(1).duplicate()
		marks.shown = hexes
		if action == "lane":
			marks.erase("places")
			var ways: Array = range(6).filter(func(d: int) -> bool: return mission.lane_target(hexes[0], d) in _places and mission.lane_target(hexes[0], d) != target)
			signs.wedges = {"at": Vector2(mission.level.centre(hexes[0])), "ways": ways, "far": 220.0}
		map.show_marks(marks)
	var noise := MissionWords.noise(plan)
	if action in ["lane", "trap", "fuse"]:
		noise = "{silent} Silent until it %s" % ("fires" if action == "lane" else "goes off")
	var is_now: bool = action == "open" and plan.turns == 0
	var brings: String = MissionWords.BRINGS.get(action, "")
	if action == "work":
		brings = "then he must hold there" if plan.turns <= 1 else "%d turns, then he must hold there" % plan.turns
	elif is_now:
		brings = "open at once"
	elif action == "rescue":
		brings = "back with %d, next turn" % SquadType.number("rescue", "strength")
	elif action == "knock_out" and plan.max > 0:
		brings = "he won't wake up"
	elif plan.why == "hidden" and brings == "":
		brings = "{hidden} " + ("If nobody sees him" if plan.if_unseen == 1 else "From hiding")
	elif brings == "":
		brings = "" if plan.why == "always" else ("{pin} " if plan.why.begins_with("pinned") else "") + plan.why
	var used: Array[String] = []
	if action == "use":
		used = MissionWords.use(Use.what(mission, target), plan, ghost == NONE and not s.moved)
		brings = used[1]
		if used[0] == "Put out":
			noise = used[3]
	if plan.has("telephone"):
		brings = MissionWords.cut_brings(mission, action, is_now)
	var letter := brings.find("} ") + 2 if brings.begins_with("{") else 0
	brings = brings.left(letter) + brings.substr(letter, 1).to_upper() + brings.substr(letter + 1)
	var left_behind: Array = mission.down().map(func(one_: Dictionary) -> String: return mission.soldiers[one_.id].name) if action == "leave" else []
	var knocks := Plans.is_knock(mission, action, target, plan.from)
	var name_: String = "Knock" if knocks else used[0] if action == "use" else "Cut" if action == "open" and plan.has("telephone") else Plans.NAMES[action]
	if action == "coat_off":
		name_ = "Take it off"
	var plain: bool = plan.max == 0 and action not in ["suppress", "knock_out"]  # Nobody would ask how sure it is.
	big.open({"chance": name_ if plain else "%d%%" % plan.chance, "damage": MissionWords.damage(plan, _puts_out(plan)) if action not in ["lane", "knock_out"] or plan.max > 0 and action != "lane" else "", "action": "FINISH HIM" if action == "knock_out" and plan.max > 0 else "" if plain else name_.to_upper(),
			"why": brings, "noise": noise + (", if nobody sees him" if action == "knock_out" and plan.if_unseen == 1 else ""), "sure": plan.chance == 100 and not plain, "friends": friends if left_behind.is_empty() else left_behind, "hold": "%s stays behind: press and hold" % MissionWords.list(left_behind) if not left_behind.is_empty() else "Hits %s too: press and hold" % MissionWords.list(friends),
			"first": _pair.walks(ghost == NONE), "also": _pair.also()})
	bar.line = "%s is down and would be left behind. Hold the tag to do it anyway." % MissionWords.list(left_behind) if not left_behind.is_empty() else "This hits %s too. Hold the tag to do it anyway." % MissionWords.list(friends) if not friends.is_empty() else "Tap again to %s." % ("finish him" if action == "knock_out" and plan.max > 0 else MissionWords.DOES[action])
	if action == "distract":
		bar.line = "%sTap again to %s." % ["Nobody you know hears it. " if plan.hears.is_empty() else "", "knock" if knocks else "throw the stone"]
	elif action == "use" and friends.is_empty():
		bar.line = used[2]
	elif action == "grenades" and plan.hits.is_empty():
		bar.line = MissionWords.cut_line(mission, action) if plan.has("telephone") else "It hits nobody you know. Tap again to throw."
	elif action == "smoke":
		bar.line = MissionWords.smoke(plan.saves.map(func(id: int) -> String: return mission.soldiers[id].name))
	elif action == "open" and plan.has("telephone"):
		bar.line = MissionWords.cut_line(mission, action)
	elif not plan.seen_by.is_empty() and friends.is_empty():
		bar.line = "%s him fall, and will know. Tap again to do it anyway." % ("%s sees" % called(plan.seen_by[0], true) if plan.seen_by.size() == 1 else "%d of them see" % plan.seen_by.size())
	elif action == "observe" and mission.knows_something(target):
		bar.line = "He is near enough to hear what the man knows. Tap again to observe him." if plan.hears_it == 1 else "Tap again to learn his orders. Within %d hexes he also hears what the man knows." % SquadType.number("observe", "near")
	elif action == "pull":
		bar.line = "His body will lie where %s is. Tap again to pull him in." % s.name
	if action == "coat":
		bar.line = MissionWords.COAT_ON
	if action == "hold":
		var find := mission.loose_end()
		var words := MissionWords.hold(s.name, Array(plan.homes).map(func(id: int) -> String: return mission.soldiers[id].name), campaign.if_he_holds(s.id) if campaign else "", find.name if find.get("by", NONE) == s.id else "")
		big.open(big.ask.merged({"why": words[0], "noise": words[1], "friends": [s.name], "hold": "For good: press and hold"}, true))
		bar.line = words[2]
	if action == "rescue":
		bar.line = "Nobody shoots at %s until your next turn, but a second time down he is lost. Tap again to rescue him." % mission.soldiers[target].name
	if not plan.get("cackles", []).is_empty():
		bar.line = MissionWords.geese_too(bar.line, plan)
	_show_pair(s)


## The friend who strikes at the same moment, or who could.
func _show_pair(s: Squad) -> void:
	bar.line = _pair.words(bar.line, plan.seen_by, s.name, called)
	if _pair.chosen.is_empty():
		return
	var friend := mission.soldiers[_pair.chosen.id]
	var other := mission.soldiers[_pair.chosen.target]
	var from: int = _pair.plan.second.from
	if from != friend.hex:
		_show_friend(friend, _pair.plan.second)
	effects.aim_too = PackedVector2Array([LevelProjection.to_picture(Vector2(mission.level.centre(from)), 95), LevelProjection.to_picture(Vector2(mission.level.centre(other.hex)), 95)])
	if _pair.plan.second.has("lies"):
		_pale_soldier(other, from, other.facing, 0.6).pose = "fallen"


## The way of the friend who goes there too, his ghost, and how far he is heard.
func _show_friend(friend: Squad, way: Dictionary) -> void:
	ink.path_too = PackedVector2Array(Array(way.path).map(func(hex: int) -> Vector2: return Vector2(mission.level.centre(hex))))
	ink.sneaks_too = way.pace == "sneak"
	var pale := _pale_soldier(friend, way.from, mission.level.direction(way.path[-2], way.path[-1]), 0.6)
	pale.take("crouch" if way.pace == "sneak" else "stand")
	ink.rings.append({"view": pale, "look": "ours"})
	for one: Dictionary in way.noise:
		if one.level < 3:
			ink.noises.append({"at": Vector2(mission.level.centre(one.at)), "far": float(one.reach) * Level.WIDE})


## Whether a hit is the end of the one enemy it is for.
func _puts_out(one: Dictionary) -> bool:
	return one.hits.size() == 1 and one.hits[0].min >= mission.soldiers[one.hits[0].id].strength


func _place_big() -> void:
	if not big.visible:
		return
	var near := Rect2()
	if action in GROUND:
		@warning_ignore("integer_division")
		var hex := target / 6 if action == "lane" else target
		near = Rect2(view.to_screen(LevelProjection.to_picture(Vector2(mission.level.centre(hex)))), Vector2.ZERO).grow(46)
	elif views.has(target):
		near = signs.body(views[target]).grow_side(SIDE_TOP, 22)
	var found := signs.find_place(near, big.size * Comfort.size(), signs.obstacles())
	big.position = found[0].get_center() - big.size / 2.0  # It grows round its middle.
	signs.big = found[0]
	signs.queue_redraw()


func _foes() -> Array[Squad]:
	return mission.known(Squad.OURS).filter(func(s: Squad) -> bool: return s.side == Squad.THEIRS)


## Who rang the bell or let something fall may still leave.
func _can_still_go(s: Squad) -> bool:
	return s.rang and not mission.reach(s.id).hexes.is_empty()


## Yours who can still do something.
func _able() -> Array[Squad]:
	return mission.soldiers.filter(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out() and not s.acted)


# --- Taps ---


func _forget() -> void:
	ghost = NONE
	target = NONE
	studied = NONE
	ending = false


## Whether a second tap on what is shown counts by now.
func _is_again() -> bool:
	return _clock - _shown_at >= AGAIN


func _preview() -> void:
	_shown_at = _clock
	sound.make("pencil")
	_refresh()


## A finger is held still on the ground: who sees, hears or can shoot at someone there. What was shown before goes, so the next tap can't do anything that isn't shown.
func _on_hold(ground: Vector2) -> bool:
	var hex := mission.level.hex_at(Vector2i(ground))
	if busy or mission.over != "" or hex < 0:
		return false
	_forget()
	watch.hex = hex
	if "hold" not in _told:
		_tell("hold")
	_preview()
	return true


## Whether something was put away.
func _put_away() -> bool:
	if watch.hex == NONE:
		return false
	watch.close()
	_refresh()
	return true


func _on_portrait(id: int) -> void:
	if busy:
		_hurry()
		return
	_has_read()
	var was := selected
	select(id)
	if was == id or not room().grow(-24).encloses(signs.body(views[id])):
		view.look_at_ground(centred((views[id] as SoldierView).ground), 0.3)


## Brings two places into view together, if they aren't. When both don't fit the second one counts.
func _show_both(a: Vector2, b: Vector2) -> void:
	var inside := room().grow(-90)
	if inside.has_point(view.to_screen(LevelProjection.to_picture(b))):
		return
	var far := (LevelProjection.to_picture(a) - LevelProjection.to_picture(b)).abs() * view.zoom()
	view.look_at_ground(centred((a + b) / 2 if far.x < inside.size.x and far.y < inside.size.y else b), 0.3)


func select(id: int) -> void:
	_forget()
	selected = id
	action = "shoot"
	_learnt(1)
	_preview()
	_keep_in_view()


## Whoever is chosen has someone to shoot at in view, if there is anyone.
func _keep_in_view() -> void:
	if selected == NONE:
		return
	var at := (views[selected] as SoldierView).ground
	var able := signs.tags.filter(func(tag: Dictionary) -> bool: return tag.text != "").map(func(tag: Dictionary) -> Vector2: return (tag.view as SoldierView).ground)
	var inside := room().grow(-60)
	if able.is_empty() or able.any(func(there: Vector2) -> bool: return inside.has_point(view.to_screen(LevelProjection.to_picture(there)))):
		_show_squad([views[selected]])
		return
	able.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(at) < b.distance_squared_to(at))
	_show_both(at, able[0])


## Moves the view when one of these stands at the edge or outside it.
func _show_squad(who: Array) -> void:
	var inside := room().grow(-110)
	if who.is_empty() or who.all(func(one: SoldierView) -> bool: return inside.has_point(view.to_screen(one.position))):
		return
	var sum := Vector2.ZERO
	for one: SoldierView in who:
		sum += one.ground
	view.look_at_ground(centred(sum / who.size()), 0.3)


func _on_action(which: String) -> void:
	if busy:
		_hurry()
		return
	_has_read()
	if selected == NONE:
		return
	var from := ghost if ghost != NONE else -1
	var offers: Array[Dictionary] = mission.kept(mission.actions.bind(selected, from))
	for one in offers:
		if one.action == which and one.problem != "" and _close.get(which, {}).is_empty():
			target = NONE
			_refresh()
			bar.line = one.tip
			sound.make("pencil", 0.8)
			return
	ending = false
	studied = NONE
	target = NONE
	action = "shoot" if which == action and which != "shoot" else which
	if action not in GROUND:
		var able: Array = mission.kept(mission.targets.bind(selected, from, action)).filter(func(tag: Dictionary) -> bool: return tag.problem == "")
		var near: Dictionary = _close.get(action, {})
		if able.is_empty() and near.size() == 1:
			able = [{"id": near.keys()[0]}]
			ghost = near.values()[0]
			from = ghost
		if able.size() == 1:
			target = able[0].id
			_show_both(Vector2(mission.level.centre(from if from >= 0 else mission.soldiers[selected].hex)), (views[target] as SoldierView).ground)
	elif action != "lane":
		var where: PackedInt32Array = mission.kept(mission.places.bind(selected, action, from))
		if where.size() == 1:
			target = where[0]
			_show_both(Vector2(mission.level.centre(from if from >= 0 else mission.soldiers[selected].hex)), Vector2(mission.level.centre(target)))
	_preview()


func _on_end_turn() -> void:
	if busy:
		_hurry()
		return
	_has_read()
	if mission.over != "":
		return
	if ending and _is_again():
		_end_turn()
		return
	if ending:
		return
	selected = NONE
	_forget()
	ending = true
	_preview()


## A tap while something plays: faster, and no more turns by themselves after this one.
func _hurry() -> void:
	playback.hurry()
	_stopped = true


## Turns run by themselves while it is quiet. The rules say when that ends.
func _on_ahead() -> void:
	if busy:
		_hurry()
		return
	if not ending or not _is_again() or mission.ahead() != "":
		return
	running = true
	_stopped = false
	_steady.clear()
	playback.least = 2.0
	var why := ""
	while why == "":
		bar.line = "Turn %d. Tap anywhere to stop." % mission.turn
		selected = NONE
		_news = ""
		var events := _their_turn()
		await _play(events, true)
		_after()
		if mission.over != "" or not _is_kept:
			break
		why = "You stopped here" if _stopped else mission.ahead(events)
		if why == "Something changed" and _news != "":
			why = _news
	playback.least = 1.0
	running = false
	if mission.over == "" and _is_kept:
		_show_squad(_able().map(func(s: Squad) -> SoldierView: return views[s.id]))
		_refresh()
		bar.line = "Turn %d. %s. Your turn." % [mission.turn, why]


func _on_big() -> void:
	if busy:
		_hurry()
	elif target != NONE and _is_again():
		_has_read()
		_act()


func _on_tap(ground: Vector2, picture: Vector2) -> void:
	if busy:
		_hurry()
		return
	var was_held := _put_away()
	_has_read()
	if mission.over != "":
		return
	var hex := mission.level.hex_at(Vector2i(ground))
	if action == "lane" and target != NONE:
		var arrow := signs.wedge_at(picture)
		if arrow >= 0:
			@warning_ignore("integer_division")
			var other := mission.lane_target(target / 6, arrow)
			if other in _places and other != target:
				target = other
				_preview()
				return
	var button := signs.button_at(view.to_screen(picture))
	if button != "":
		_on_action(button)
		return
	var who := _who_at(picture, hex)
	if who == NONE and signs.is_phone_at(view.to_screen(picture)):
		hex = mission.level.telephone
	var thing := signs.use_at(view.to_screen(picture)) if who == NONE else -1
	if thing >= 0:
		if action == "use" and thing in _places:
			_tap_ground(thing)
			return
		_refresh()
		bar.line = MissionWords.thing("lamp_out" if mission.level.dark_lamps.has(thing) else Use.what(mission, thing), mission.level.loads[thing].hits.size() if mission.level.loads.has(thing) else 0)
		return
	if who == NONE and _tap_flock(picture, hex):
		return
	if who == NONE:
		_tap_ground(hex, was_held)
	elif mission.soldiers[who].is_down():
		_tap_down(who)
	elif mission.soldiers[who].side == Squad.THEIRS:
		_tap_enemy(who)
	elif action in GROUND and selected != NONE and mission.soldiers[who].hex in _places:
		_tap_ground(mission.soldiers[who].hex)
	elif action in ["go", "patch"] and who != selected and mission.targets(selected, ghost if ghost != NONE else -1, action).any(func(tag: Dictionary) -> bool: return tag.id == who and tag.problem == ""):
		_tap_enemy(who)
	else:
		select(who)


## The line says what a flock does, and the ground how near you can come. False when the finger is on a place where something can be done.
func _tap_flock(picture: Vector2, hex: int) -> bool:
	var flock := hex if flocks.has(hex) else GeeseView.touched(flocks, picture)
	if flock < 0 or selected != NONE and (hex in _places if action in GROUND else hex == ghost or mission.reach(selected).has(hex)):
		return false
	_refresh()
	bar.line = MissionWords.geese(mission, flock)
	if flock in Geese.ready(mission):
		ink.flocks = [_edge_of(Geese.hexes(mission, flock, "walk"))]
		ink.queue_redraw()
	return true


## Who was tapped: by his tag, by his body, or by the hex he is on. Not when the finger is on a free hex next to him.
func _who_at(picture: Vector2, hex: int) -> int:
	var tag := signs.tag_at(view.to_screen(picture))
	if tag != NONE and action not in GROUND:
		return tag
	var best := NONE
	var least := INF
	var goes := selected != NONE and (hex in _places if action in GROUND else hex == ghost or mission.reach(selected).has(hex))
	if _ghost_view and _ghost_view.touches(picture, 0.0):
		return NONE
	for s in mission.soldiers:
		if not views.has(s.id) or not shown[s.id].known or shown[s.id].home or shown[s.id].strength <= 0 and shown[s.id].down == 0:
			continue
		var one: SoldierView = views[s.id]
		if mission.level.distance(s.hex, hex) <= Tank.wide(s):
			return s.id
		if s.type.is_tank and goes:  # What it covers in the picture is wide.
			continue
		if one.touches(picture, 0.0 if goes else 24.0):
			var far := one.body().get_center().distance_to(picture)
			if far < least:
				least = far
				best = s.id
	return best


## One of yours who is down: whoever is chosen rescues him, or the line says what it takes.
func _tap_down(id: int) -> void:
	if selected != NONE and selected != id and not mission.soldiers[selected].acted:
		if action != "rescue":
			_forget_target()
			action = "rescue"
		_tap_enemy(id)
		return
	_refresh()
	bar.line = MissionWords.down(mission.soldiers[id].name, shown[id].down)


func _forget_target() -> void:
	target = NONE
	ending = false


func _tap_enemy(id: int) -> void:
	if selected == NONE:
		var was := studied
		_forget()
		studied = NONE if was == id else id
		_preview()
		return
	if action in GROUND:
		_tap_ground(_hex_for(id))
		return
	if target != NONE and _pair.has(id) and _pair.chosen.get("target", NONE) != id:
		_pair.choose(id)
		_show_both(Vector2(mission.level.centre(mission.soldiers[target].hex)), (views[id] as SoldierView).ground)
		_preview()
		return
	if target == id or target != NONE and _pair.has(id):
		if _is_again() and big.ask.get("friends", []).is_empty():
			_act()
		return
	for tag in mission.targets(selected, ghost if ghost != NONE else -1, action):
		if tag.id == id:
			ending = false
			var near: Dictionary = _close.get(action, {})
			if tag.problem == "" or near.has(id):
				studied = NONE
				if tag.problem != "":
					ghost = near[id]  # He goes there first.
				target = id
				_preview()
			else:
				target = NONE
				studied = id if mission.soldiers[id].side == Squad.THEIRS else NONE
				if action == "rescue":
					action = "shoot"
				_preview()
				bar.line = "%s. %s" % [tag.problem, tag.tip]


## The hex to aim at when a soldier is tapped: his own, or the nearest that also does it.
func _hex_for(id: int) -> int:
	var at := mission.soldiers[id].hex
	if action == "lane" or at in _places:
		return at
	var best := at
	var least := 99
	for hex in _places:
		if mission.level.distance(hex, at) < least:
			least = mission.level.distance(hex, at)
			best = hex
	return best if least <= 1 + Tank.wide(mission.soldiers[id]) else at


## `was_held`: this tap put away what a finger was held on, so beside everything it does nothing more.
func _tap_ground(hex: int, was_held: bool = false) -> void:
	ending = false
	studied = NONE
	var is_phone := hex >= 0 and hex == mission.level.telephone and mission.alarm != null
	if is_phone and not (selected != NONE and action in GROUND and hex in _places):
		_refresh()
		bar.line = MissionWords.telephone(mission)
		return
	if selected == NONE:
		_refresh()
		return
	if _ghost_view and target == NONE and action not in GROUND and hex != ghost and _ghost_view.touches(view.to_picture(get_viewport().get_mouse_position()), 0.0) and not mission.reach(selected).has(hex):
		hex = ghost
	if action in GROUND and hex >= 0 and _aim_at(hex):
		return
	if hex >= 0 and hex == ghost:
		if _is_again():
			if target != NONE:
				target = NONE
				_preview()
			else:
				_move()
		return
	if hex >= 0 and mission.reach(selected).has(hex) and action not in GROUND:
		target = NONE
		ghost = hex
		_preview()
		return
	if was_held:
		return
	if ghost != NONE or target != NONE or action != "shoot":
		_forget()
		action = "shoot"
	else:
		selected = NONE
	_refresh()


## An action on the ground: shows it, or does it. False when it can't go there.
func _aim_at(hex: int) -> bool:
	if action == "lane":
		if target != NONE and hex in Plans.lane_hexes(mission, target):
			if _is_again():
				_act()
			return true
		var best := _best_lane(hex)
		if best == NONE:
			return false
		target = best
	elif hex in _places:
		if target == hex:
			if _is_again() and big.ask.get("friends", []).is_empty():
				_act()
			return true
		target = hex
	else:
		return false
	_preview()
	return true


## Of the lanes that can start here the one that lies most across his view, because then most have to cross it.
func _best_lane(hex: int) -> int:
	var from := mission.level.centre(ghost if ghost != NONE else mission.soldiers[selected].hex)
	var way := Vector2(mission.level.centre(hex) - from).normalized()
	var best := NONE
	var least := INF
	for d in 6:
		var one := mission.lane_target(hex, d)
		if one in _places:
			var along := absf(way.dot(Vector2(Level.DIRECTIONS[d]).normalized())) + d * 0.001
			if along < least:
				least = along
				best = one
	return best


# --- Doing it ---


## The rules work out the enemy's turn. The clock runs from before that until it has been played.
func _their_turn() -> Array[Dictionary]:
	_steady.begin(Time.get_ticks_usec())
	var events := mission.end_turn()
	_steady.thought(Time.get_ticks_usec())
	return events


func _play(events: Array[Dictionary], theirs: bool = false) -> void:
	busy = true
	DisplayServer.screen_set_keep_on(theirs)  # You only watch now, so the tablet must not go to sleep.
	_keep()
	effects.lines.clear()
	for s in mission.soldiers:  # Who came during this: the events show them.
		if not shown.has(s.id):
			_remember(s)
			shown[s.id].known = false
	var who := selected
	var kept := action
	_forget()
	_refresh()
	if theirs:
		_reporters = PackedInt32Array(events.filter(func(e: Dictionary) -> bool: return e.kind == "report").map(func(e: Dictionary) -> int: return e.id))
	await playback.play(events, theirs)
	_steady.stop()
	DisplayServer.screen_set_keep_on(false)
	busy = false
	_sync()
	selected = who
	action = kept
	if theirs:
		effects.lines = playback.shots.duplicate()


## Before anything of it is shown, so that nothing can be undone by closing the game (ADR-061).
func _keep() -> void:
	_is_kept = campaign == null or CampaignSave.write(campaign)


func _move() -> void:
	var hex := ghost
	_learnt(2)
	await _play(mission.move(selected, hex))
	_after()


## With a place in the preview he goes there first, and only acts if nothing came in between.
func _act() -> void:
	var what := action
	var at := target
	var from := ghost
	var promised := plan
	var with := _pair.chosen
	if _pair.is_as_one():
		await _as_one(what, at, with)
		return
	if from != NONE:
		await _play(mission.move(selected, from))
		var now := mission.preview(selected, what, at)
		if mission.over != "" or mission.soldiers[selected].hex != from or now.problem != "" or now.chance < promised.chance:
			_after()
			if mission.over == "" and selected != NONE:
				bar.line = "Something changed on the way. %s waits for you." % mission.soldiers[selected].name
			return
	_learnt(3)
	var events := mission.act(selected, what, at) if with.is_empty() else mission.act_together(selected, what, at, with)
	await _play(events)
	_after()
	if what == "observe" and mission.over == "":  # That is what he did it for.
		var slips := events.filter(func(e: Dictionary) -> bool: return e.kind == "slipped")
		studied = at if slips.is_empty() else NONE
		_refresh()
		if not slips.is_empty():
			bar.line = MissionWords.slipped(mission, slips[0]) + "."


## Two who go there first and then strike. The rules stop it when something comes in between.
func _as_one(what: String, at: int, with: Dictionary) -> void:
	_learnt(3)
	var both: Array[Squad] = [mission.soldiers[selected], mission.soldiers[with.id]]
	var events := mission.act_as_one(selected, what, at, with)
	await _play(events)
	_after()
	if mission.over == "" and not events.any(func(e: Dictionary) -> bool: return e.kind == "together"):
		bar.line = "Something changed on the way, so they didn't strike.%s" % ("" if both[0].struck or both.any(func(s: Squad) -> bool: return s.is_out()) else " They can still do it later.")


func _after() -> void:
	if mission.over != "":
		selected = NONE
		_refresh()
		bar.hide()  # Nothing to do there any more, and the page has the same faces.
		_finish()
		return
	if selected != NONE and (mission.soldiers[selected].acted and not _can_still_go(mission.soldiers[selected]) or mission.soldiers[selected].is_out()):
		selected = NONE
	action = "shoot"
	_shown_at = _clock
	_refresh()
	if not _is_kept:
		bar.line = "This couldn't be saved. Is the tablet full?"
	_keep_in_view()


func _end_turn() -> void:
	selected = NONE
	_steady.clear()
	await _play(_their_turn(), true)
	_after()
	if mission.over != "":
		return
	_show_squad(_able().map(func(s: Squad) -> SoldierView: return views[s.id]))
	if mission.over == "" and not playback.shots.is_empty():
		var hits := playback.shots.filter(func(shot: Dictionary) -> bool: return shot.hit).size()
		bar.line = "%d %s at you, %d hit. Your turn." % [playback.shots.size(), "shot" if playback.shots.size() == 1 else "shots", hits]


# --- Pages ---


func open_sheet(page: MissionPage) -> void:
	_close_sheet()
	_sheet = page
	_show_hint()
	var top := CanvasLayer.new()
	top.layer = 2
	add_child(top)
	top.add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sound.make("paper")


func _close_sheet() -> void:
	if is_instance_valid(_sheet):
		_sheet.get_parent().queue_free()
	_sheet = null
	_show_hint()


## The job in a sentence, and where to start when there is a choice. The map behind it shows the start that is chosen.
func _brief() -> void:
	var lines: Array = [data.get("briefing", "")]
	var starts := Setup.starts(mission.id)
	if starts.size() > 1:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		for one: Dictionary in starts:
			var is_it: bool = one.id == mission.setup.get("start", "")
			var b := PaperBox.paint(Button.new(), 26, is_it)
			b.text = one.name
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.pressed.connect(_start_from.bind(one.id))
			row.add_child(b)
			if is_it:
				lines.append(one.text)
		lines.insert(1, row)
	lines.append("This is a trial: it isn't saved.")
	open_sheet(MissionPage.make(mission.name, lines, [["Start", _close_sheet], ["Back", closed.emit]], 760.0))


## Whether this is the very first mission, and nothing has been done in it yet.
func _is_new() -> bool:
	return campaign.at == campaign.data.first and mission.turn == 1 and mission.soldiers.all(func(s: Squad) -> bool: return not s.moved and not s.acted)


## The job of the first mission, in the words of the route map.
func _open_first() -> void:
	var page := campaign.briefing()
	open_sheet(MissionPage.make(page.name, [Paper.label(page.job, 30, Paper.bold), page.text, "%s go." % MissionWords.list(page.proposed)], [["Start", _close_sheet]], 760.0))


## Another place to start from, before the first move.
func _start_from(id: String) -> void:
	var choice := mission.setup.duplicate()
	choice.start = id
	mission = Mission.start(mission.id, mission.seed_number, choice)
	for one: SoldierView in views.values():
		one.hide()
	for s in mission.soldiers:
		_remember(s)
	_sync()
	_refresh()
	_first_look()
	_brief()


## How it ended: who is hurt and who is lost, and no other numbers than the turn.
func _finish() -> void:
	sound.music.end()
	if campaign:
		ended.emit()
		return
	var lost: Array = []
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for one in mission.fates():
		var who := mission.soldiers[one.id]
		var card := BarCard.new()
		card.mouse_filter = MOUSE_FILTER_IGNORE
		card.custom_minimum_size = Vector2(158, 112)
		card.face = views[one.id]
		card.fill({"heading": who.name, "full": who.type.strength, "strength": who.strength if one.fate != "lost" else 0, "below": one.fate, "pale": one.fate == "lost", "warn": one.fate != "home"})
		row.add_child(card)
		if one.fate == "lost" and one.id != mission.holder:
			lost.append(who.name)
	var won := mission.over == "won"
	var text: String = data.get("won" if won else "lost", "It worked." if won else "Nobody is left.")
	if won:
		text += " It took %d turns." % mission.turn if mission.turn > 1 else ""
		if mission.holder >= 0:
			text += " " + ResultPage.stayed(mission.soldiers[mission.holder].name, "")
		if mission.holder < 0 or not lost.is_empty():
			text += " Everyone comes home." if lost.is_empty() else " %s won't come home." % MissionWords.list(lost)
	open_sheet(MissionPage.make("Won" if won else "Lost", [text, row], [["Again", again.emit], ["Back", closed.emit]]))


## The Android back button.
func back() -> void:
	if not is_instance_valid(_sheet):
		_open_menu()
	elif mission.over != "" or mission.turn == 1 and _sheet.buttons.has("Start"):
		closed.emit()
	else:
		_close_sheet()


func _open_menu() -> void:
	var lines := SettingsPage.lines(func() -> void:
		sound.music.apply()
		_place()
		_refresh()
		_open_menu())
	if mission.day.id != "":
		lines.append(mission.day.help)
	if _steady.words() != "":
		lines.append(Paper.label(_steady.words(), 21, Paper.plain, "faint"))
	if campaign:
		open_sheet(MissionPage.make("Menu", lines + ["Everything you do is saved at once."], [["Continue", _close_sheet], ["Symbols", _open_key], ["Leave", closed.emit], ["Break off", _ask_to_break_off]], 860.0))
	else:
		open_sheet(MissionPage.make("Menu", lines + ["Breaking off ends the trial. It isn't saved."], [["Continue", _close_sheet], ["Symbols", _open_key], ["Break off", closed.emit]], 860.0))


func _open_key() -> void:
	open_sheet(MissionPage.make("Symbols", [SymbolKey.new(mission.day.keeps_tracks)], [["Continue", _close_sheet], ["Back", _open_menu]], 1000.0))


## It can't be undone, so it says first what it costs.
func _ask_to_break_off() -> void:
	var text := "It counts as failed. Who is down stays behind, and whom they know of comes home wounded."
	if campaign.again >= 0:
		text = "You played this one before, so it changes nothing."
	open_sheet(MissionPage.make("Break off?", [text], [["Go on", _close_sheet], ["Break off", func() -> void:
		mission.give_up()
		sound.music.end()
		_keep()
		_close_sheet()
		ended.emit()]], 760.0))


# --- Hints ---


## At most one at a time, on the map, and gone for good once it has been done or read. What just happened goes before how to do something.
func _show_hint() -> void:
	signs.hint = {}
	signs.queue_redraw()
	if _saw_down and mission.down().is_empty():
		_saw_down = false
		_tell("down")
	if busy or is_instance_valid(_sheet) or mission.over != "" or watch.hex != NONE:
		return
	var news := _find_news()
	if news.get("key", "") != _news_hint:
		_news_hint = news.get("key", "")
		_news_since = _clock
	if not news.is_empty():
		_saw_down = _saw_down or news.key == "down"
		signs.hint = {"text": news.text, "near": views[news.id], "above": 78 if news.key in ["report", "down"] else 20}  # The word "Reports" or "Down" is still there.
		return
	if _hints >= 3:
		return
	if _hints == 0 and selected == NONE and not ending:
		var able := _able()  # The first is the scout, who can show how to sneak.
		if not able.is_empty():
			signs.hint = {"text": "Tap %s to choose him." % able[0].name, "near": views[able[0].id]}
	elif _hints <= 1 and selected != NONE and ghost == NONE and target == NONE and action == "shoot" and not mission.reach(selected).hexes.is_empty():
		signs.hint = {"text": "Tap dark blue ground to sneak. Tap again to go.", "near": views[selected]}
	elif selected != NONE and target == NONE:
		for tag in signs.tags:
			if tag.text != "":
				signs.hint = {"text": "Your chance to hit. Tap it, then tap again.", "tag": tag.id}


## The next hint, once this one has been done: 1 someone is chosen, 2 someone has moved, 3 someone has acted.
func _learnt(step: int) -> void:
	if step > _hints:
		_hints = step
		MissionSound.keep("hints", _hints)


## Something that happened for the first time, to someone in view: {"key", "id", "text"}. Empty when there is nothing to tell.
func _find_news() -> Dictionary:
	if _told.size() >= MissionWords.FIRST_TIMES.size():
		return {}
	var who := {"down": mission.down().map(func(one: Dictionary) -> int: return one.id), "report": Array(_reporters), "knows": [], "wonder": [],
			"talks": _foes().filter(func(s: Squad) -> bool: return mission.knows_something(s.id) and not s.is_cold()).map(func(s: Squad) -> int: return s.id) if _able().any(func(s: Squad) -> bool: return s.can("observe")) else [],
			"hold": [selected] if _hints >= 3 and mission.turn > 1 and selected != NONE and ghost == NONE and target == NONE and action == "shoot" and not mission.reach(selected).hexes.is_empty() and not _foes().is_empty() else []}
	if not mission.soldiers.any(func(s: Squad) -> bool: return s.side == Squad.OURS and not s.is_out()):
		who.down = []  # Nobody is left to rescue him.
	for s in _foes():
		if s.group.mark != "" and not s.is_cold() and not (s.stays and s.group.mark == "?"):  # An old hand doesn't come to look.
			who["knows" if s.group.mark == "!" else "wonder"].append(s.id)
	for key: String in MissionWords.FIRST_TIMES:
		for id: int in who[key] if key not in _told else []:
			if views.has(id) and shown[id].known and not (key == "report" and mission.soldiers[id].is_out()) and room().grow(-30).has_point(signs.body(views[id]).get_center()):
				return {"key": key, "id": id, "text": MissionWords.first_time(key, mission.lamp())}
	return {}


## A tap puts away what was told, if there was time to read it. Only a rescue puts away the one about a rescue.
func _has_read() -> void:
	_put_away()
	if _news_hint not in ["", "down"] and signs.hint_rect.has_area() and _clock - _news_since >= 1.0:
		_tell(_news_hint)


func _tell(key: String) -> void:
	_news_hint = ""
	_told.append(key)
	MissionSound.keep("told", _told)
