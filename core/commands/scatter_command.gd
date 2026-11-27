class_name ScatterCommand
extends Command
## Answers SCATTER (ruling 8 of brief 014): `player`, the attacker's
## opponent, moves the missed blast's point to `point`: exactly the scatter
## distance across the table, on the table, landing on the highest floor
## there, with line of sight to the original point (Blast.scatter_error()).
## The blast then hits around it.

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


func to_data() -> Dictionary:
	return {"type": "scatter", "player": player, "point": DataReader.vec3(point)}


static func from_data(r: DataReader) -> Command:
	return ScatterCommand.new(r.int_of("player", 0, 1), r.vector3_of("point"))
