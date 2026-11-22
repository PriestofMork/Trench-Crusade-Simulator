class_name OnwardChristianSoldiersAbility
extends Ability
## Onward, Christian Soldiers! (Trench Cleric; ruling 7 of brief 013): friendly
## NEW ANTIOCH models within 8" of it have NEGATE FEAR (an aura, while it is
## on the table; Abilities.negates()).

const RANGE: float = 8.0
const FACTION: String = "NEW ANTIOCH"
const NEGATED: StringName = &"fear"


func _init() -> void:
	super(&"onward_christian_soldiers", "Onward, Christian Soldiers!", "Friendly NEW ANTIOCH models within 8\" have NEGATE FEAR.")


func aura_negates(_state: GameState, holder: ModelState, model: ModelState) -> Array[StringName]:
	if model.player != holder.player or model.unit == null or not model.unit.factions.has(FACTION):
		return []
	if model.id != holder.id and MeleeZone.gap(holder, model) > RANGE + MeleeZone.EPSILON:
		return []
	return [NEGATED]
