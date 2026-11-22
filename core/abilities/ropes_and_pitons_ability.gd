class_name RopesAndPitonsAbility
extends Ability
## Ropes and Pitons (the Mountaineer Kit; ruling 7 of brief 013): +1 die on
## the risky climb rolls of its moves (the climbs of a wall tagged sheer or
## too high for an open climb: MoveExecution.MOVE_ROLL "climb").

const CLIMB: StringName = &"climb"


func _init() -> void:
	super(&"ropes_and_pitons", "Ropes and Pitons", "+1 die on its risky climb rolls.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind == RollRequest.Kind.SUCCESS and StringName(request.context.get(MoveExecution.MOVE_ROLL, &"")) == CLIMB:
		return [RollModifier.new(label, 1, false, id)]
	return []
