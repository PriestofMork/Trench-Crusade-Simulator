class_name CoverKeyword
extends Keyword
## COVER (ruling 5 of brief 013; a model keyword, also given by an item: the
## Heavy Ballistic Shield): the model always counts as in cover against
## ranged attacks (CoverModifier). IGNORE COVER still takes the modifier away.


func _init() -> void:
	super(&"cover", "Cover", "Always counts as in cover.", Value.NONE, Holder.MODEL)


func always_in_cover() -> bool:
	return true
