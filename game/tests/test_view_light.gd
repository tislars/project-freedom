extends TestSuite
## What the screen doesn't do twice, or when a finger waits for it (#227).


func test_the_letters_are_ready() -> void:
	for font: FontFile in [Paper.plain, Paper.bold]:
		var ready := 0
		for size in font.get_size_cache_list(0):
			ready = maxi(ready, font.get_glyph_list(0, size).size())
		yes(ready >= 90, "drawn when the game was built, not at the first tap: %d" % ready)
