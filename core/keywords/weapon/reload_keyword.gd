class_name ReloadKeyword
extends Keyword
## RELOAD (ruling 14 of brief 010): the activation ends once the Shoot action
## with this weapon is resolved (after all AUTOMATIC attacks).


func _init() -> void:
	super(&"reload", "Reload", "The activation ends after the Shoot action with it.", Value.NONE, Holder.ITEM, RANGED_KINDS)


func ends_activation_after_shoot() -> bool:
	return true
