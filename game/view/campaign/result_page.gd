class_name ResultPage
extends RefCounted
## What a mission of the campaign did: who comes home, who is hurt or lost, who joins, and which road you take. No statistics.


## Closes the mission that is over, saves that, and only then makes the page. `go_on` is what its button does.
static func close(c: Campaign, go_on: Callable) -> MissionPage:
	var words := Setup.read(c.mission.id)
	var types := {}
	for s in c.mission.soldiers:
		types[s.name] = s.type.id
	var gone: Array = []  # Who was met on the way and didn't make it.
	for one in c.mission.fates().slice(c.came.size()):
		if one.fate == "lost":
			gone.append(c.mission.soldiers[one.id].name)
	var page := c.close()
	CampaignSave.write(c)
	var lines: Array = [words.get("won" if page.won else "lost", "")]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for one: Dictionary in page.soldiers:
		row.add_child(_card(one, types[one.name]))
	lines.append(row)
	if page.joined != "":
		var hurt := c.roster().any(func(s: Dictionary) -> bool: return s.name == page.joined and s.wounded)
		lines.append("%s joins you%s." % [page.joined, ", wounded" if hurt else ""])
	if not gone.is_empty():
		lines.append("You met %s, who didn't make it home." % MissionWords.list(gone))
	if page.again:
		lines.append("You played it another way, so nothing changes on the road.")
	elif page.over == "":
		var next := c.node(page.next)
		lines.append("Next: %s. %s." % [next.name, next.job] if page.next != page.id else "You have to try again: there is no other road.")
		var can := c.roster().filter(func(s: Dictionary) -> bool: return not s.learns.is_empty()).map(func(s: Dictionary) -> String: return s.name)
		if not can.is_empty():
			lines.append("%s can choose a skill." % MissionWords.list(can))
	return MissionPage.make("Won" if page.won else "Lost", lines, [["Go on", go_on]], 760.0)


static func _card(one: Dictionary, type: String) -> BarCard:
	var full: int = SquadType.all[type].strength
	@warning_ignore("integer_division")
	var left: int = {"home": full, "wounded": (full + 1) / 2, "lost": 0}[one.fate]
	var card := BarCard.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(158, 112)
	card.face = SoldierView.new("ours", type, "night" if Paper.colours == Paper.NIGHT else "day")
	card.tree_exiting.connect(card.face.queue_free)
	card.fill({"heading": one.name, "full": full, "strength": left, "below": one.fate, "pale": one.fate == "lost", "warn": one.fate != "home"})
	return card
