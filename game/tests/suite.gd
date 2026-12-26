class_name TestSuite
extends RefCounted

var failures: PackedStringArray = []
var checks: int = 0


func same(got: Variant, want: Variant, what: String) -> void:
	checks += 1
	if got != want:
		failures.append("%s: got %s, want %s" % [what, got, want])


func yes(ok: bool, what: String) -> void:
	same(ok, true, what)
