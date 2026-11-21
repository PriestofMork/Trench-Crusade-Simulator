class_name ToughKeyword
extends Keyword
## TOUGH (ruling 7 of brief 010b; a model keyword): the model's first Out of
## Action result of the game, of any kind (a Bloodbath included), counts as
## a Down result instead, applied in full (ruling 8, InjuryResultReaction).
## That it was used is recorded on the model (ModelState.spent_keywords), so
## undo restores it with the snapshot.


func _init() -> void:
	super(&"tough", "Tough", "Its first Out of Action result of the game counts as Down instead.", Value.NONE, Holder.MODEL)


func convert_injury(_state: GameState, model: ModelState, _result: RollResult, outcome: StringName, _value: Variant) -> StringName:
	if outcome != InjuryResultReaction.OUT_OF_ACTION or model.spent_keywords.has(id):
		return outcome
	model.spent_keywords.append(id)
	return InjuryResultReaction.DOWN
