class_name PickScenarioPartCommand
extends Command
## Brief 026: `player` (player 1, the host online) sets `part` of a random
## scenario by hand ("deployment", "battlefield", "victory", "deed0".."deed3")
## to `value` (a part's id). See RandomSetup.

var player: int
var part: String
var value: String


func _init(p_player: int, p_part: String, p_value: String) -> void:
	player = p_player
	part = p_part
	value = p_value


func validate(state: GameState) -> String:
	return RandomSetup.pick_error(state, player, part, value)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	RandomSetup.pick(state, part, value, events)
	return events


func to_data() -> Dictionary:
	return {"type": "pick_scenario_part", "player": player, "part": part, "value": value}


static func from_data(r: DataReader) -> Command:
	return PickScenarioPartCommand.new(r.int_of("player", 0, 1), r.string_of("part"), r.string_of("value"))
