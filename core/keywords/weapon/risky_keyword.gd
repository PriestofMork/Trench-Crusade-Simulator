class_name RiskyKeyword
extends Keyword
## RISKY (ruling 15 of brief 010): the attack roll is risky; if it fails, the
## activation ends after this attack (RiskyFailureReaction, as for any risky
## roll; the attack resolution then makes no further attack).


func _init() -> void:
	super(&"risky", "Risky", "The attack roll is risky: a failure ends the activation.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _value: Variant) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS:
		return []
	return [RollModifier.new(label, 0, true, id)]
