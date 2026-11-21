class_name DemonicKeyword
extends Keyword
## DEMONIC (ruling 3 of brief 010b; a model keyword): the model has NEGATE
## FIRE (NegateKeyword's generic rule, Keywords.active()).


func _init() -> void:
	super(&"demonic", "Demonic", "Has NEGATE FIRE.", Value.NONE, Holder.MODEL)


func negated(_value: Variant) -> Array[StringName]:
	return [&"fire"]
