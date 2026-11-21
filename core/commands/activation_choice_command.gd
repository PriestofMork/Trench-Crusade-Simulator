class_name ActivationChoiceCommand
extends Command
## Answers an ACTIVATION_CHOICE decision (REGENERATE: how many blood markers
## to remove), then the activation goes on as it was started (TurnFlow).

var player: int
var amount: int


func _init(p_player: int, p_amount: int) -> void:
	player = p_player
	amount = p_amount


func validate(state: GameState) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.ACTIVATION_CHOICE, player)
	if error != "":
		return error
	var held: ActivationStart = state.resolution as ActivationStart
	if held == null:
		return "No activation is waiting to start."
	var rule: ActivationRule = state.rules.activation_rules[held.rule_index]
	return rule.answer_error(state, state.get_model(held.model_id), amount)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	TurnFlow.answer_activation_choice(state, amount, events)
	return events
