class_name ScatterCommand
extends Command
## Answers SCATTER (ruling 8 of brief 014): `player`, the attacker's
## opponent, moves the missed blast's point to `point` (at most the allowed
## distance across the table; it stops at the table edge and lands on the
## highest floor there). The blast then hits around it.

var player: int
var point: Vector3


func _init(p_player: int, p_point: Vector3) -> void:
	player = p_player
	point = p_point


func validate(state: GameState) -> String:
	return Attacks.scatter_error(state, player, point)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Attacks.scatter(state, point, events)
	return events
