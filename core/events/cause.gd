class_name Cause
extends RefCounted
## Who or what caused an injury result, a fall or markers (brief 012, for the
## glorious deeds): a small dictionary merged into the data of the events it
## leads to (INJURY_APPLIED, MARKERS_GAINED, MODEL_WENT_DOWN,
## MODEL_OUT_OF_ACTION, MODEL_FELL).
## - "cause_id": the model whose attack it came from;
## - "attack_kind": Attacks.RANGED or MELEE;
## - "attack_modifiers": the sources of the attack roll's modifiers
##   (&"long_range", &"cover", ...), empty for an attack with no roll;
## - "via_fall": true when it came through a fall the attack caused (the
##   Down result next to a ledge, the ledge roll, the fall and its injury).
## Empty when nothing caused it but the model itself (a failed jump).

const CAUSE_ID: String = "cause_id"
const ATTACK_KIND: String = "attack_kind"
const ATTACK_MODIFIERS: String = "attack_modifiers"
const VIA_FALL: String = "via_fall"
## Brief 026: true when the attack was a BLAST attack (Sharpshooter does not count it).
const BLAST: String = "blast"
## Context id on a roll request: the cause it carries on (the injury roll of
## a fall an attack caused).
const CONTEXT: StringName = &"cause"


## The cause of `request`'s result: the attack it is the injury roll of, or
## the cause it carries on (CONTEXT), or {}.
static func of_request(request: RollRequest) -> Dictionary:
	if request.context.has(CONTEXT):
		return (request.context[CONTEXT] as Dictionary).duplicate()
	if request.actor_id != -1 and request.context.has(Attacks.ATTACK_KIND):
		var modifiers: Array = request.context.get(Attacks.ATTACK_MODIFIERS, [])
		var cause: Dictionary = {
			CAUSE_ID: request.actor_id, ATTACK_KIND: request.context[Attacks.ATTACK_KIND],
			ATTACK_MODIFIERS: modifiers.duplicate(),
		}
		if request.context.has(Attacks.BLAST_POINT):
			cause[BLAST] = true
		return cause
	return {}


## The same cause, carried on through a fall.
static func via_fall(cause: Dictionary) -> Dictionary:
	if cause.is_empty():
		return {}
	var result: Dictionary = cause.duplicate()
	result[VIA_FALL] = true
	return result
