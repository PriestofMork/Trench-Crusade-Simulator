class_name LevitateAbility
extends Ability
## Levitate (Artillery Witch): no risky roll to climb or jump, and no injury
## roll when it falls or drops (MoveExecution, LedgeRoll).


func _init() -> void:
	super(&"levitate", "Levitate", "No risky roll to climb or jump, and no injury roll when it falls.")


func floats() -> bool:
	return true
