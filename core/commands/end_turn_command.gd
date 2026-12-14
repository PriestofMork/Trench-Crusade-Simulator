class_name EndTurnCommand
extends Command
## Brief 026: `player`, with only reinforcements left to activate, ends their
## turn and keeps them back. Refused while the rule makes them compulsory
## this turn (Fog of War turn 1, Chance Encounter turns 1 and 2). See Reserves.

var player: int


func _init(p_player: int) -> void:
	player = p_player


func validate(state: GameState) -> String:
	return Reserves.end_turn_error(state, player)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Reserves.end_turn(state, player, events)
	return events


func to_data() -> Dictionary:
	return {"type": "end_turn", "player": player}


static func from_data(r: DataReader) -> Command:
	return EndTurnCommand.new(r.int_of("player", 0, 1))
