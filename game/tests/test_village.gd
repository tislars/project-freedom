extends TestSuite
## Villages and rivers are drawn from the map, so they must work for every map.


func test_streets_and_houses_fit_the_map() -> void:
	for id: String in Battle.all():
		var d := Battle.load_data(id)
		var ground := Ground.new()
		ground.map = BattleMap.new(d.rows)
		ground.places = d.places
		ground._place_houses()
		var village := ground._village
		var grand := village.houses.filter(func(h: Dictionary) -> bool: return Village.LANDMARKS.has(h.shape))
		same(grand.size(), village.squares.size(), id + " landmarks")
		for p: Dictionary in d.places:
			yes(grand.any(func(h: Dictionary) -> bool: return h.shape == p.landmark and [float(h.hex % ground.map.width), float(h.hex / ground.map.width)] in p.hexes), "%s: %s has its landmark" % [id, p.name])
		yes(village.houses.all(func(h: Dictionary) -> bool: return ground.map.kinds[h.hex] == "v"), id + " houses stand in the village")
		for h in ground.map.count:
			if ground.map.kinds[h] == "v":
				yes(village.houses.any(func(o: Dictionary) -> bool: return Ground.hex_at(o.at, ground.map) == h), "%s: no houses on %d" % [id, h])
		# Every road into the village reaches the square.
		for r: int in village._doors:
			var on: Array[int] = [village._doors[r]]
			for a in on:
				for b in ground.map.near.slice(a * 6, a * 6 + 6):
					if b >= 0 and not b in on and ground.map.kinds[b] == "v" and village.joins(a, b):
						on.append(b)
			yes(on.any(func(a: int) -> bool: return a in village.squares), "%s: the road on %d reaches the square" % [id, r])
		var river := ground._river()
		for i in range(1, river.size()):
			yes(river[i].y > river[i - 1].y and river[i].distance_to(river[i - 1]) < 60, "%s: the river has a gap at %s" % [id, river[i]])
		ground.free()
