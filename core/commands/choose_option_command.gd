class_name ChooseOptionCommand
extends Command
## Answers OPTION_CHOICE (brief 013): `player` picks option `index` (Treat:
## which model, and whether to remove a blood marker or stand it up).

var player: int
var index: int


func _init(p_player: int, p_index: int) -> void:
	player = p_player
	index = p_index


func validate(state: GameState) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.OPTION_CHOICE, player)
	if error != "":
		return error
	if index < 0 or index >= state.pending.options.size():
		return "No option %d: there are %d." % [index + 1, state.pending.options.size()]
	return ""


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var decision: PendingDecision = state.pending
	state.pending = null
	decision.on_choice.call(state, decision.options[index], events)
	return events


func to_data() -> Dictionary:
	return {"type": "choose_option", "player": player, "index": index}


static func from_data(r: DataReader) -> Command:
	return ChooseOptionCommand.new(r.int_of("player", 0, 1), r.int_of("index"))
