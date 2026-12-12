class_name LopingDashAbility
extends Ability
## Loping Dash (War Wolf): +1 die on its Dash roll (the Dash's own risky
## roll, not the climbs and jumps of its move).

const DASH: StringName = &"dash"


func _init() -> void:
	super(&"loping_dash", "Loping Dash", "+1 die on its Dash roll.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind == RollRequest.Kind.SUCCESS and request.action_id == DASH and request.context.is_empty():
		return [RollModifier.new(label, 1, false, id)]
	return []
