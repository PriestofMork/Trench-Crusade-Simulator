class_name ArtificialKeyword
extends Keyword
## ARTIFICIAL (brief 024; a model keyword): no effect of its own. Other rules
## may refer to it.


func _init() -> void:
	super(&"artificial", "Artificial", "No effect of its own; other rules may refer to it.", Value.NONE, Holder.MODEL)
