class_name Barrier
extends RefCounted
## One thing in a level that can stop walking, sight or a shot: a line from a to b, or something that stands on a. In centimetres.

var kind: String
var a: Vector2i
var b: Vector2i
var post: bool  ## It stands on one point, and isn't a line.
var walk: bool  ## You can walk through it.
var sight: bool  ## You can see and shoot through it.
var cover: String  ## "light", "heavy" or "".
var words: String  ## What the target is, as in "behind a low wall".


static func make(of_kind: String, values: Dictionary, from: Vector2i, to: Vector2i) -> Barrier:
	var it := Barrier.new()
	it.kind = of_kind
	it.a = from
	it.b = to
	it.walk = values.get("walk", true)
	it.sight = values.get("sight", true)
	it.cover = values.get("cover", "")
	it.words = values.get("words", "")
	return it
