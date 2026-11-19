class_name HeavyKeyword
extends Keyword
## HEAVY (ruling 12 of brief 010): a model may carry at most one HEAVY item
## (Profile.error()). It charges with its Movement only, no D6. In one
## activation it either takes move actions or shoots with the HEAVY weapon,
## not both: after a move action, Shoot with it is unavailable; after
## shooting with it, move actions are. Standing up is not a move action, and
## Dash is not one either (turn-structure.md). STRONG has NEGATE HEAVY.


func _init() -> void:
	super(&"heavy", "Heavy", "One per model. Charges without the D6. Either move actions or shooting it in an activation, not both.")


func max_per_model() -> int:
	return 1


func allows_charge_bonus() -> bool:
	return false


func shot_error(state: GameState, model: ModelState, weapon: Weapon) -> String:
	if state.turn.active_model_id == model.id and state.turn.move_action_used:
		return "%s is HEAVY: no Shoot with it after a move action." % weapon.name
	return ""


func error_after_shot(_state: GameState, _model: ModelState, weapon: Weapon, action: ActionDef) -> String:
	if action.move_action:
		return "%s is HEAVY: no %s after shooting it." % [weapon.name, action.label]
	return ""
