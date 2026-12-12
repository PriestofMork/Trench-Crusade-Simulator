class_name LineMoveCommand
extends Command
## Answers LINE_MOVE (brief 024, Puppet Master): `player` moves the model
## along `direction` (table x, z) for up to `distance` inches of movement,
## stopping at the furthest point on that line where it may stop (LineMove),
## or does not move it (distance 0).

var player: int
var direction: Vector2
var distance: float


func _init(p_player: int, p_direction: Vector2, p_distance: float) -> void:
	player = p_player
	direction = p_direction
	distance = p_distance


func validate(state: GameState) -> String:
	return PuppetMove.error(state, player, direction, distance)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	PuppetMove.answer(state, direction, distance, events)
	return events


func to_data() -> Dictionary:
	return {"type": "line_move", "player": player, "direction": [direction.x, direction.y], "distance": distance}


static func from_data(r: DataReader) -> Command:
	return LineMoveCommand.new(r.int_of("player", 0, 1), r.vector2_of("direction"), r.float_of("distance"))
