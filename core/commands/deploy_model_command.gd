class_name DeployModelCommand
extends Command
## Answers DEPLOY (ruling 7 of brief 012): `player` places model `entry` of
## their warband (an index into its list) at `position`, the centre of its
## base's underside. Refused unless it is that player's go, the model is one
## still to place in this stage, and the spot is allowed (Deployment).

var player: int
var entry: int
var position: Vector3
## Id of the placed model, set by apply().
var placed_model_id: int = -1


func _init(p_player: int, p_entry: int, p_position: Vector3) -> void:
	player = p_player
	entry = p_entry
	position = p_position


func validate(state: GameState) -> String:
	if state.match_state == null or not state.match_state.is_deploying():
		return "Deployment is over."
	return Deployment.deploy_error(state, player, entry, position)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	placed_model_id = Deployment.deploy(state, player, entry, position, events)
	return events


func to_data() -> Dictionary:
	return {"type": "deploy_model", "player": player, "entry": entry, "position": DataReader.vec3(position)}


static func from_data(r: DataReader) -> Command:
	return DeployModelCommand.new(r.int_of("player", 0, 1), r.int_of("entry"), r.vector3_of("position"))
