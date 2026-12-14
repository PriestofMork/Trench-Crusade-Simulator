class_name PlaceMarkerCommand
extends Command
## Brief 026: answers PLACE_MARKER: `player` places the objective or tunnel
## marker asked for at (x, z) on the table. See ObjectiveMarkers.

var player: int
var x: float
var z: float


func _init(p_player: int, p_x: float, p_z: float) -> void:
	player = p_player
	x = p_x
	z = p_z


func validate(state: GameState) -> String:
	return ObjectiveMarkers.place_error(state, player, x, z)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	ObjectiveMarkers.place(state, player, x, z, events)
	return events


func to_data() -> Dictionary:
	return {"type": "place_marker", "player": player, "x": x, "z": z}


static func from_data(r: DataReader) -> Command:
	return PlaceMarkerCommand.new(r.int_of("player", 0, 1), r.float_of("x"), r.float_of("z"))
