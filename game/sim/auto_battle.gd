class_name AutoBattle
extends RefCounted
## A battle of the campaign that the computer fights for both sides, by the real rules. It has a battle of its own,
## so play() can run on another thread. The same front always gives the same battle.

var region: int
var turn: int = 1  ## The turn being played, for whoever waits.
var last_turn: int
var stop: bool = false  ## Ends play() after the plan it is working on, without a winner.
var won: int = -1
var leader: Dictionary = {}
var habits: Habits
var left: Array[Dictionary] = []  ## See Front.survivors.
var _battle: Battle
var _seed: int


func _init(f: Front, r: int) -> void:
	region = r
	_battle = Battle.create(f.scenario(r), f.battle_seed(r))
	last_turn = _battle.last_turn()
	_seed = f.seed_value


func play() -> void:
	var last := ["", ""]
	while _battle.winner < 0:
		var orders := {}
		for side in 2:
			if stop:
				return
			var ai := AI.new()
			orders.merge(ai.plan(_battle.view(side), side, _seed * 7 + side, last[side], _battle.commander if side == 1 else leader))
			last[side] = ai.name
		if habits != null:
			_battle.after_beat = func() -> void: habits.see(_battle)
		_battle.resolve(orders)
		turn = _battle.turn
	left = Front.survivors(_battle)
	won = _battle.winner
