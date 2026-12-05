class_name PlaceDeployableCommand
extends Command
## Answers PLACE_DEPLOYABLE (brief 023): `player` sets up the deployable
## piece (the Field Shrine) at `position`, wholly within their deployment
## zone, or skips it (`skip`). See Deployables.

var player: int
var position: Vector3
var skip: bool


func _init(p_player: int, p_position: Vector3 = Vector3.ZERO, p_skip: bool = false) -> void:
	player = p_player
	position = p_position
	skip = p_skip


func validate(state: GameState) -> String:
	return Deployables.place_error(state, player, position, skip)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Deployables.place(state, player, position, skip, events)
	return events


func to_data() -> Dictionary:
	return {"type": "place_deployable", "player": player, "position": DataReader.vec3(position), "skip": skip}


static func from_data(r: DataReader) -> Command:
	return PlaceDeployableCommand.new(r.int_of("player", 0, 1), r.vector3_of("position"), r.bool_of("skip"))
