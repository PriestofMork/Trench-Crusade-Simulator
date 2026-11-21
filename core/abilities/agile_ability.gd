class_name AgileAbility
extends Ability
## Agile (ruling 8 of brief 011): +1 die on the model's climb rolls, jump
## rolls (the risky rolls of a move, a Dash or a charge that climbs or jumps)
## and Dash rolls. Not on any other roll (a ledge roll, an attack).

## The kinds of a move's risky roll (MoveExecution.MOVE_ROLL) that count.
const MOVE_ROLL_KINDS: Array[StringName] = [&"climb", &"jump"]
## The action whose own roll counts (data/rules/core_rules.json).
const DASH: StringName = &"dash"
const DICE: int = 1


func _init() -> void:
	super(&"agile", "Agile", "+1 die on its climb rolls, jump rolls and Dash rolls.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS:
		return []
	var move_roll: bool = MOVE_ROLL_KINDS.has(StringName(request.context.get(MoveExecution.MOVE_ROLL, &"")))
	# The Dash's own roll has no context (its climbs and jumps have MOVE_ROLL).
	var dash_roll: bool = request.action_id == DASH and request.context.is_empty()
	if move_roll or dash_roll:
		return [RollModifier.new(label, DICE, false, id)]
	return []
