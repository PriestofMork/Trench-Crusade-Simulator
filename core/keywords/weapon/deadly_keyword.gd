class_name DeadlyKeyword
extends Keyword
## DEADLY (ruling 9 of brief 010): one extra base die on the injury roll (3d6;
## 4d6 with a Bloodbath), as a modifier that keeps one more die.


func _init() -> void:
	super(&"deadly", "Deadly", "One extra base die on the injury roll (3d6; 4d6 with a Bloodbath).")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _value: Variant) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY:
		return []
	return [RollModifier.kept_dice("%s: one more base die" % label, 1, id)]
