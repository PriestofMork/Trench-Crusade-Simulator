class_name IgnoreElevatedKeyword
extends Keyword
## IGNORE ELEVATED (brief 024; the Infernal Bomb's ignore_mod
## "elevated_position"): the elevated position modifier does not apply to
## attacks with this weapon. It takes the place of the elevated provider
## (core_rules.json) on the attack roll, as IGNORE COVER does for cover.

const ELEVATED: StringName = &"elevated"


func _init() -> void:
	super(&"ignore_elevated", "Ignore Elevated", "The elevated position modifier does not apply to this weapon.", Value.NONE, Holder.ITEM, RANGED_KINDS)


func suppresses(provider_id: StringName, request: RollRequest) -> bool:
	return provider_id == ELEVATED and request.kind == RollRequest.Kind.SUCCESS
