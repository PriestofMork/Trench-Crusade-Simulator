class_name SetGroupsCommand
extends Command
## Brief 026: answers SPLIT_WARBAND: `player` names the warband entries of
## their second group (reinforcements; Chance Encounter: the turn-2 group).
## Checked by the deployment's ReserveRule. See Reserves.

var player: int
var second: Array[int] = []


func _init(p_player: int, p_second: Array[int]) -> void:
	player = p_player
	second = p_second.duplicate()


func validate(state: GameState) -> String:
	return Reserves.groups_error(state, player, second)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Reserves.set_groups(state, player, second, events)
	return events


func to_data() -> Dictionary:
	return {"type": "set_groups", "player": player, "second": second.duplicate()}


static func from_data(r: DataReader) -> Command:
	return SetGroupsCommand.new(r.int_of("player", 0, 1), r.ints_of("second"))
