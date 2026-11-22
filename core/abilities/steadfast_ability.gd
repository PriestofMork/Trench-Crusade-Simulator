class_name SteadfastAbility
extends Ability
## Steadfast (Machine Armour; ruling 7 of brief 013): a Down result on an
## injury roll against the model is a minor hit instead (a 7-8 places only
## the one blood marker; docs/rules/keywords.md, "Injury result names").


func _init() -> void:
	super(&"steadfast", "Steadfast", "A Down result against it is a minor hit instead (one blood marker only).")


func convert_injury(_state: GameState, _model: ModelState, _result: RollResult, outcome: StringName) -> StringName:
	return InjuryResultReaction.BLOOD if outcome == InjuryResultReaction.DOWN else outcome
