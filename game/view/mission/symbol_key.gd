class_name SymbolKey
extends Control
## The page in the menu with every symbol and what it means, in a few words.

const HIGH := 50.0
const MEANS: Array[Array] = [
	["hidden", "Hidden: nobody sees him", "ours"], ["seen", "They see him on this step", "theirs"],
	["silent", "Silent: nobody hears it", "ink"], ["noticed", "They notice something here", "theirs"],
	["walk", "He can still move", "ink"], ["ear", "This enemy hears it", "theirs"],
	["shoot", "He can still act", "ink"], ["back", "Their chance to hit you", "theirs"],
	["pin", "Pinned: crawls, hardly hits", "ink"], ["wonder", "Suspicious: comes to look", "theirs"],
	["out", "A hit puts him out for good", "ink"], ["alert", "Alarmed: knows where you are", "theirs"],
	["knock_out", "Out cold: he will wake up", "ink"], ["hatched", "Red lines: they see you here", "theirs"],
	["men", "Reinforcements", "ink"], ["dotted", "Red dots: they notice you here", "theirs"],
	["phone", "Telephone: calls them in the alarm", "theirs"], ["phone_cut", "It is cut: no reinforcements", "ink"]]


func _init() -> void:
	custom_minimum_size = Vector2(860, HIGH * Comfort.size() * ceili(MEANS.size() / 2.0))


func _draw() -> void:
	var pen := Ink.on(self)
	var high := HIGH * Comfort.size()
	for i in MEANS.size():
		var at := Vector2(24 + (i % 2) * size.x / 2, high * (floori(i / 2.0) + 0.5))
		var colour := Paper.of(MEANS[i][2])
		if MEANS[i][0] == "hatched":
			for k in 4:
				pen.draw_line(at + Vector2(-17, -12 + k * 8), at + Vector2(17, -12 + k * 8), colour, 3.5)
		elif MEANS[i][0] == "dotted":
			for k in 9:
				pen.draw_circle(at + Vector2(-12 + (k % 3) * 12, -11 + floori(k / 3.0) * 11), 3.4, colour)
		else:
			Symbols.draw(pen, MEANS[i][0], at, 32, colour)
		Paper.write(pen, at + Vector2(34, 10), MEANS[i][1], Comfort.letters(28), Paper.of("ink"), Paper.plain)
	pen.done()
