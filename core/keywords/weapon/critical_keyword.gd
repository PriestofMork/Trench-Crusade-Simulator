class_name CriticalKeyword
extends Keyword
## CRITICAL (ruling 7 of brief 010): a critical with this weapon gives +2
## injury dice instead of +1: one more die on the injury roll of a critical
## hit, beside the usual one ("critical" in core_rules.json).


func _init() -> void:
	super(&"critical", "Critical", "A critical gives +2 injury dice instead of +1.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _value: Variant) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY or not request.context.get(Attacks.CRITICAL, false):
		return []
	return [RollModifier.new("%s: +2 injury dice on a critical, not +1" % label, 1, false, id)]
