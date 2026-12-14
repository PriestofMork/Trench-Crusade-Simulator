class_name ConfirmScenarioCommand
extends Command
## Brief 026: `player` confirms the random scenario's parts, which the
## command carries (so a save or a replay carries the rolled parts and is
## refused if they differ). Once both players have, the scenario is set.
## See RandomSetup.

var player: int
var parts: Dictionary


func _init(p_player: int, p_parts: Dictionary) -> void:
	player = p_player
	parts = p_parts.duplicate(true)


func validate(state: GameState) -> String:
	return RandomSetup.confirm_error(state, player, parts)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	RandomSetup.confirm(state, player, events)
	return events


func to_data() -> Dictionary:
	return {"type": "confirm_scenario", "player": player, "parts": parts.duplicate(true)}


static func from_data(r: DataReader) -> Command:
	return ConfirmScenarioCommand.new(r.int_of("player", 0, 1), r.dict_of("parts"))
