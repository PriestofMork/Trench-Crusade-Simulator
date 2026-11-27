class_name MoraleChoiceCommand
extends Command
## Answers MORALE_CHOICE (ruling 9 of brief 012): after its first failed
## morale check, `player`'s warband becomes Shaken, or flees (and loses).

var player: int
var flee: bool


func _init(p_player: int, p_flee: bool) -> void:
	player = p_player
	flee = p_flee


func validate(state: GameState) -> String:
	return PendingDecision.check(state, PendingDecision.Kind.MORALE_CHOICE, player)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Morale.choose(state, player, flee, events)
	return events


func to_data() -> Dictionary:
	return {"type": "morale_choice", "player": player, "flee": flee}


static func from_data(r: DataReader) -> Command:
	return MoraleChoiceCommand.new(r.int_of("player", 0, 1), r.bool_of("flee"))
