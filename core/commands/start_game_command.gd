class_name StartGameCommand
extends Command
## Ends set-up and starts turn 1 (which begins with the first-player choice).
## Model keywords with a game-start rule apply first (BLESSED; brief 010b).


func validate(state: GameState) -> String:
	if state.turn.turn != 0:
		return "The game has already started."
	if state.match_state != null:
		return "A match starts when deployment is over."
	if state.models.is_empty():
		return "There are no models on the table."
	return ""


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Keywords.on_game_start(state, events)
	TurnFlow.start_turn(state, events)
	return events


func to_data() -> Dictionary:
	return {"type": "start_game"}


static func from_data(_r: DataReader) -> Command:
	return StartGameCommand.new()
