class_name GolemKeyword
extends Keyword
## GOLEM (ruling 5 of brief 010b; a model keyword):
## - an Out of Action result counts as a Down result instead, unless the
##   injury roll was a Bloodbath (6 markers against a standing GOLEM, 3
##   against a Down one: the roll carries the Bloodbath's modifier) with a
##   total of 9 or more (an Out of Action band); the Down result is applied
##   in full (ruling 8, InjuryResultReaction);
## - its own player can never remove its blood markers (REGENERATE or
##   anything later: Keywords.owner_may_remove_blood());
## - it has NEGATE FEAR and NEGATE GAS;
## - on a model with TOUGH too it does not apply at all (yields_to(); data
##   giving both is warned about, not refused).

## A total of at least this on a Bloodbath takes it Out of Action.
const BLOODBATH_TOTAL: int = 9


func _init() -> void:
	super(&"golem", "Golem", "Out of Action counts as Down, unless a Bloodbath totals 9+. Its own player never removes its blood markers. Has NEGATE FEAR and NEGATE GAS.",
		Value.NONE, Holder.MODEL)


func negated(_value: Variant) -> Array[StringName]:
	return [&"fear", &"gas"]


func yields_to() -> Array[StringName]:
	return [&"tough"]


func locks_own_blood_removal() -> bool:
	return true


func convert_injury(_state: GameState, _model: ModelState, result: RollResult, outcome: StringName, _value: Variant) -> StringName:
	if outcome != InjuryResultReaction.OUT_OF_ACTION:
		return outcome
	if result.total >= BLOODBATH_TOTAL and _bloodbath(result):
		return outcome
	return InjuryResultReaction.DOWN


func converted_text(from: StringName, to: StringName) -> String:
	return "%s: %s becomes %s (no Bloodbath of 9+)" % [label, InjuryResultReaction.outcome_label(from), InjuryResultReaction.outcome_label(to)]


static func _bloodbath(result: RollResult) -> bool:
	for modifier: RollModifier in result.modifiers:
		if modifier.source == MarkerSpendChoice.BLOODBATH:
			return true
	return false
