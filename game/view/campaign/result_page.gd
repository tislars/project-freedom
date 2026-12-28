class_name ResultPage
extends RefCounted
## What a mission of the campaign did: who comes home, who is hurt or lost, who joins, and which road you take. No statistics.


## Closes the mission that is over, saves that, and only then makes the page. `go_on` is what its button does.
static func close(c: Campaign, go_on: Callable) -> MissionPage:
	var words := Setup.words(c.mission)
	var types := {}
	for s in c.mission.soldiers:
		types[s.name] = s.type.id
	var gone: Array = []  # Who was met on the way and didn't make it.
	for one in c.mission.fates().slice(c.came.size()):
		if one.fate == "lost" and c.mission.soldiers[one.id].name != c.held_there(c.again).get("name", ""):
			gone.append(c.mission.soldiers[one.id].name)
	var page := c.close()
	CampaignSave.write(c)
	var lines: Array = [words.get("won" if page.won else "lost", "")]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for one: Dictionary in page.soldiers:
		row.add_child(_card(one, types[one.name]))
	lines.append(row)
	if page.stayed != "":
		var his: Array = page.soldiers.filter(func(one: Dictionary) -> bool: return one.name == page.stayed)
		lines.append(stayed(page.stayed, "" if page.again else "lost" if his.is_empty() else his[0].fate))
		gone.erase(page.stayed)
	for one: Dictionary in page.soldiers:
		if one.fate == "missing" and one.name != page.stayed:
			lines.append("%s was still alive when the others left. They have him now, and perhaps we can free him." % one.name)
	if not page.found.is_empty() and page.found.name != page.stayed:
		lines.append(of_him(page.found))
	if page.joined != "":
		var hurt := c.roster().any(func(s: Dictionary) -> bool: return s.name == page.joined and s.wounded)
		lines.append("%s joins you%s." % [page.joined, ", wounded" if hurt else ""])
	for one: Dictionary in page.bonds:
		lines.append("%s got %s out. From now on they strike as one." % [one.by, one.who])
	if not page.brought.is_empty():
		lines.append(page.brought.text)
	if not gone.is_empty():
		lines.append("You met %s, who didn't make it home." % MissionWords.list(gone))
	if page.again:
		lines.append("You played it another way, so nothing changes on the road.")
	elif page.over == "":
		var next := c.told(page.next)
		if not c.choices().is_empty():
			lines.append("The road forks, and you choose: %s." % " or ".join(PackedStringArray(c.choices().map(func(d: Dictionary) -> String: return d.name))))
		else:
			lines.append("Next: %s. %s." % [next.name, next.job] if page.next != page.id else "You have to try again: there is no other road.")
		var can := c.roster().filter(func(s: Dictionary) -> bool: return not s.learns.is_empty()).map(func(s: Dictionary) -> String: return s.name)
		if not can.is_empty():
			lines.append("%s can choose a skill." % MissionWords.list(can))
	var items: Array = [["Go on", go_on]]
	var under: Array[MissionPage] = []  # The page itself, once it is there.
	if not page.report.is_empty():
		items.append(["Their report", func() -> void: ReportPage.open(under[0], c.node(page.id).place, page.report)])
	under.append(MissionPage.make("Won" if page.won else "Lost", lines, items, 760.0))
	return under[0]


## Who held them off, and what became of him: "missing", "lost", or "" when it doesn't count.
static func stayed(name: String, fate: String) -> String:
	return "%s stayed, so that the others got home%s" % [name, {"missing": ". They have him now, and perhaps we can free him.", "lost": ", and is lost for good."}.get(fate, ".")]


## What became of who was held there.
static func of_him(found: Dictionary) -> String:
	return {"held": "Nobody freed %s, who is lost for good.", "lost": "%s was free, but didn't make it home."}.get(found.fate, "%s is free, and back with you.") % found.name


static func _card(one: Dictionary, type: String) -> BarCard:
	var full: int = SquadType.all[type].strength
	@warning_ignore("integer_division")
	var left: int = {"home": full, "wounded": (full + 1) / 2, "missing": 0, "lost": 0}[one.fate]
	var card := BarCard.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(158, 112)
	card.face = SoldierView.new("ours", type, "night" if Paper.colours == Paper.NIGHT else "day")
	card.tree_exiting.connect(card.face.queue_free)
	card.fill({"heading": one.name, "full": full, "strength": left, "below": one.fate, "pale": one.fate in ["missing", "lost"], "warn": one.fate != "home"})
	return card
