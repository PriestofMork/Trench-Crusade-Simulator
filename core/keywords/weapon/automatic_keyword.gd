class_name AutomaticKeyword
extends Keyword
## AUTOMATIC (X) (ruling 4 of brief 010, ruling 12 of brief 011): one Shoot
## action makes X ranged attacks in a row (in melee the weapon makes one), each a full attack. The first goes against the declared
## target; each later one against an enemy that is within 6" of every
## earlier target of this Shoot (ruling 6 of brief 013: all targets of one
## Shoot are within 6" of each other; an earlier target again is fine), the
## player choosing (Attacks asks; only legal targets are offered). With no
## legal target left, the remaining attacks are lost.

## How far apart the targets of one Shoot may be.
const SWITCH_DISTANCE: float = 6.0


func _init() -> void:
	super(&"automatic", "Automatic", "One Shoot makes X attacks; all their targets must be within 6\" of each other.",
		Value.NUMBER, Holder.ITEM, RANGED_KINDS)


## Ranged attacks only (ruling 12 of brief 011): used in melee (a PISTOL in
## a Fight or a free attack) it makes one attack.
func attack_count(value: Variant, attack_kind: StringName) -> int:
	return int(value) if attack_kind == Attacks.RANGED else 1


func follow_up_targets(state: GameState, attacker: ModelState, earlier: Array[int], _value: Variant) -> Array[int]:
	var result: Array[int] = []
	for other: ModelState in state.models:
		if other.player == attacker.player or not other.on_table():
			continue
		var near_all: bool = true
		for earlier_id: int in earlier:
			var target: ModelState = state.get_model(earlier_id)
			if target != null and other.id != earlier_id and MeleeZone.gap(target, other) > SWITCH_DISTANCE + MeleeZone.EPSILON:
				near_all = false
				break
		if near_all:
			result.append(other.id)
	return result
