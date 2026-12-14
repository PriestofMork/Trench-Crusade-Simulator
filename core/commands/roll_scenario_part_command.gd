class_name RollScenarioPartCommand
extends Command
## Brief 026: `player` (player 1, the host online) rolls `part` of a random
## scenario ("deployment", "battlefield", "victory", "deeds", or "all").
## See RandomSetup.

var player: int
var part: String


func _init(p_player: int, p_part: String) -> void:
	player = p_player
	part = p_part


func validate(state: GameState) -> String:
	return RandomSetup.roll_error(state, player, part)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	RandomSetup.roll(state, part, events)
	return events


func to_data() -> Dictionary:
	return {"type": "roll_scenario_part", "player": player, "part": part}


static func from_data(r: DataReader) -> Command:
	return RollScenarioPartCommand.new(r.int_of("player", 0, 1), r.string_of("part"))
