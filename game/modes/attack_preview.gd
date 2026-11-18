class_name AttackPreview
extends RefCounted
## What an attack roll will need, in words, for the Shoot and Fight modes
## (brief 009): the modifiers core's providers give it now
## (RollPipeline.modifiers_for()) and the dice that come of them. Worked out
## only for the target the player selected.


## The modifiers of `request` as they stand now.
static func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	return RollPipeline.modifiers_for(state, request)


## "Long range −1, Target in cover −1" (or "no modifiers").
static func modifier_text(modifiers: Array[RollModifier]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for modifier: RollModifier in modifiers:
		if modifier.dice != 0:
			parts.append("%s %s" % [modifier.label, _signed(modifier.dice)])
		elif modifier.makes_risky:
			parts.append("%s (risky)" % modifier.label)
	return ", ".join(parts) if not parts.is_empty() else "no modifiers"


## "2d6, 7+" / "3 dice, keep the lowest 2, 7+".
static func dice_text(request: RollRequest, modifiers: Array[RollModifier]) -> String:
	var net: int = 0
	for modifier: RollModifier in modifiers:
		net += modifier.dice
	var kept: int = RollResolver.dice_kept(request, modifiers)
	var target: String = ", %d+" % RollRequest.SUCCESS_TARGET if request.kind == RollRequest.Kind.SUCCESS else ""
	if net == 0:
		return "%dd6%s" % [kept, target]
	return "%d dice, keep the %s %d%s" % [kept + absi(net), "highest" if net > 0 else "lowest", kept, target]


static func _signed(value: int) -> String:
	return ("+%d" % value) if value > 0 else ("−%d" % -value)
