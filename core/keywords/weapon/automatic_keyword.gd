class_name AutomaticKeyword
extends Keyword
## AUTOMATIC (X) (ruling 4 of brief 010, ruling 12 of brief 011): one Shoot
## action makes X ranged attacks in a row (in melee the weapon makes one), each a full attack. The first goes against the declared
## target; each later one against the same target or any enemy within 6" of
## the target of the attack just made (earlier targets included), the player
## choosing (Attacks asks; only legal targets are offered). With no legal
## target left, the remaining attacks are lost.

## How far from the last target a further attack may switch to.
const SWITCH_DISTANCE: float = 6.0


func _init() -> void:
	super(&"automatic", "Automatic", "One Shoot makes X attacks; each after the first may switch to an enemy within 6\" of the last target.",
		Value.NUMBER, Holder.ITEM, RANGED_KINDS)


## Ranged attacks only (ruling 12 of brief 011): used in melee (a PISTOL in
## a Fight or a free attack) it makes one attack.
func attack_count(value: Variant, attack_kind: StringName) -> int:
	return int(value) if attack_kind == Attacks.RANGED else 1


func follow_up_targets(state: GameState, attacker: ModelState, last_id: int, _value: Variant) -> Array[int]:
	var result: Array[int] = []
	var last: ModelState = state.get_model(last_id)
	if last == null:
		return result
	for other: ModelState in state.models:
		if other.player == attacker.player or not other.on_table():
			continue
		if other.id == last_id or MeleeZone.gap(last, other) <= SWITCH_DISTANCE + MeleeZone.EPSILON:
			result.append(other.id)
	return result
