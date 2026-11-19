class_name NegateKeyword
extends Keyword
## NEGATE (X) (ruling 25 of brief 010; a model keyword): the model ignores
## keyword X wherever it would apply to it or because of it: on its own items
## (NEGATE HEAVY, NEGATE CUMBERSOME) and on attacks against it (NEGATE FIRE).
## Generic: X is any keyword name (Keywords.active() leaves it out).


func _init() -> void:
	super(&"negate", "Negate", "Ignores the named keywords, on its own weapons and on attacks against it.", Value.KEYWORDS, Holder.MODEL)


func negated(value: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	for name: Variant in value:
		result.append(StringName(String(name)))
	return result
