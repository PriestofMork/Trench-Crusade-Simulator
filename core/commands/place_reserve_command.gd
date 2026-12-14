class_name PlaceReserveCommand
extends Command
## Brief 026: answers PLACE_RESERVE: `player` places the reinforcement they
## activated at `position` (the centre of its base's underside); its
## activation then goes on as normal. See Reserves.

var player: int
var position: Vector3
## Id of the placed model, set by apply().
var placed_model_id: int = -1


func _init(p_player: int, p_position: Vector3) -> void:
	player = p_player
	position = p_position


func validate(state: GameState) -> String:
	return Reserves.place_error(state, player, position)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	placed_model_id = Reserves.place(state, player, position, events)
	return events


func to_data() -> Dictionary:
	return {"type": "place_reserve", "player": player, "position": DataReader.vec3(position)}


static func from_data(r: DataReader) -> Command:
	return PlaceReserveCommand.new(r.int_of("player", 0, 1), r.vector3_of("position"))
