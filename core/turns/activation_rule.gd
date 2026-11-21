class_name ActivationRule
extends RefCounted
## A rule that acts at the start of a model's activation (after it stands
## up), such as infection markers growing. Register it in the Ruleset. A rule
## may ask its model's player something before the activation goes on
## (REGENERATE, brief 010b): on_activation_start() asks an ACTIVATION_CHOICE
## decision (TurnFlow.ask()), and ActivationChoiceCommand's amount comes back
## to answer_error() and answer().

var id: StringName = &""


func on_activation_start(_state: GameState, _model: ModelState, _events: Array[GameEvent]) -> void:
	pass


## Why `amount` does not answer this rule's ACTIVATION_CHOICE for `model`, or "".
func answer_error(_state: GameState, _model: ModelState, _amount: int) -> String:
	return ""


## Answers this rule's ACTIVATION_CHOICE for `model` with `amount`.
func answer(_state: GameState, _model: ModelState, _amount: int, _events: Array[GameEvent]) -> void:
	pass
