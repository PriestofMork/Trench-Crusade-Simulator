class_name IgnoreCoverKeyword
extends Keyword
## IGNORE COVER (ruling 5 of brief 013): the cover modifier does not apply to
## attacks with this weapon (a target with COVER included). It takes the place
## of the cover provider (core_rules.json) on the attack roll.

const COVER: StringName = &"cover"


func _init() -> void:
	super(&"ignore_cover", "Ignore Cover", "The cover penalty does not apply to this weapon.", Value.NONE, Holder.ITEM, RANGED_KINDS)


func suppresses(provider_id: StringName, request: RollRequest) -> bool:
	return provider_id == COVER and request.kind == RollRequest.Kind.SUCCESS
