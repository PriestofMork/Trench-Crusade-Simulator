class_name ArmourModifier
extends RollModifierProvider
## docs/rules/attacks.md, "Injury roll" (ruling 11 of brief 009): the target's
## Armour is taken off the total of an injury roll against it, after the dice
## are added up, at most `cap` (3).

var cap: int
var label: String


func _init(p_id: StringName, p_label: String, p_cap: int) -> void:
	id = p_id
	label = p_label
	cap = p_cap


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY:
		return []
	var target: ModelState = state.get_model(request.target_id)
	if target == null or target.armour <= 0:
		return []
	var taken: int = mini(target.armour, cap)
	var text: String = "%s %d" % [label, target.armour]
	if taken < target.armour:
		text += " (at most %d)" % cap
	return [RollModifier.to_total(text, -taken, id)]
