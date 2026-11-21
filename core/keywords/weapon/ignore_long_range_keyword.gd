class_name IgnoreLongRangeKeyword
extends Keyword
## IGNORE LONG RANGE (ruling 11 of brief 011): the long range penalty does not
## apply to attacks with this weapon. It takes the place of the long range
## provider (core_rules.json) on the attack roll, as SHOTGUN does, and adds
## nothing of its own.

## The provider it switches off.
const LONG_RANGE: StringName = &"long_range"


func _init() -> void:
	super(&"ignore_long_range", "Ignore Long Range", "The long range penalty does not apply to this weapon.",
		Value.NONE, Holder.ITEM, RANGED_KINDS)


func suppresses(provider_id: StringName, request: RollRequest) -> bool:
	return provider_id == LONG_RANGE and request.kind == RollRequest.Kind.SUCCESS
