class_name ActivateReserveCommand
extends Command
## Brief 026: on their go, `player` activates reinforcement `entry` (a
## warband entry off the table); its zone is rolled if the rule says so,
## then they place it (PlaceReserveCommand). See Reserves.

var player: int
var entry: int


func _init(p_player: int, p_entry: int) -> void:
	player = p_player
	entry = p_entry


func validate(state: GameState) -> String:
	return Reserves.activate_error(state, player, entry)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Reserves.activate(state, player, entry, events)
	return events


func to_data() -> Dictionary:
	return {"type": "activate_reserve", "player": player, "entry": entry}


static func from_data(r: DataReader) -> Command:
	return ActivateReserveCommand.new(r.int_of("player", 0, 1), r.int_of("entry"))
