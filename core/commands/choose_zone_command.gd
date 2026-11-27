class_name ChooseZoneCommand
extends Command
## Answers CHOOSE_ZONE: `player` (who won the roll-off) deploys in zone
## `zone` (an index into the scenario's zones); the opponent gets the other.

var player: int
var zone: int


func _init(p_player: int, p_zone: int) -> void:
	player = p_player
	zone = p_zone


func validate(state: GameState) -> String:
	return Deployment.zone_error(state, player, zone)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Deployment.choose_zone(state, player, zone, events)
	return events


func to_data() -> Dictionary:
	return {"type": "choose_zone", "player": player, "zone": zone}


static func from_data(r: DataReader) -> Command:
	return ChooseZoneCommand.new(r.int_of("player", 0, 1), r.int_of("zone"))
