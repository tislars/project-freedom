extends TestSuite
## What the screen doesn't do twice, or when a finger waits for it (#227).

const WRITTEN := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 !%'()+,-./:?"


func test_the_letters_are_ready() -> void:
	for font: FontFile in [Paper.plain, Paper.bold]:
		var size := font.get_size_cache_list(0)[0]
		var ready := font.get_glyph_list(0, size)
		var missing := ""
		for i in WRITTEN.length():
			if font.get_glyph_index(size.x, WRITTEN.unicode_at(i), 0) not in ready:
				missing += WRITTEN[i]
		same(missing, "", "drawn when the game was built, not at the first tap")
		yes(font.get_texture_count(0, size) <= 2, "on no more than two pages, or texts cost more draw calls and memory")
