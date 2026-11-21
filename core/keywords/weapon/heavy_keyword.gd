class_name HeavyKeyword
extends Keyword
## HEAVY (ruling 12 of brief 010): a model may carry at most one HEAVY item
## (Profile.error()). It charges with its Movement only, no D6. In one
## activation it either moves or shoots with the HEAVY weapon, not both:
## after moving, Shoot with it is unavailable; after shooting with it,
## moving is. Moving is any action whose behaviour moves the model: every
## move action and Dash (docs/rules/keywords.md, confirmed for brief 010b);
## standing up is not moving. STRONG has NEGATE HEAVY.


func _init() -> void:
	super(&"heavy", "Heavy", "One per model. Charges without the D6. Either moving (Dash included) or shooting it in an activation, not both.")


func max_per_model() -> int:
	return 1


func allows_charge_bonus() -> bool:
	return false


func shot_error(state: GameState, model: ModelState, weapon: Weapon) -> String:
	if state.turn.active_model_id != model.id:
		return ""
	for used: StringName in state.turn.actions_used:
		var action: ActionDef = state.rules.action(used)
		if action != null and (action.move_action or action.behaviour.moves_model()):
			return "%s is HEAVY: no Shoot with it after %s." % [weapon.name, action.label]
	return ""


func error_after_shot(_state: GameState, _model: ModelState, weapon: Weapon, action: ActionDef) -> String:
	if action.move_action or action.behaviour.moves_model():
		return "%s is HEAVY: no %s after shooting it." % [weapon.name, action.label]
	return ""
