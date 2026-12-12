class_name TrenchMoleAbility
extends Ability
## Trench Mole (Yeoman; brief 023, ruling 5): an upgrade in the warband
## builder, +10 ducats, giving INFILTRATOR. Up to 2 per warband, 3 if the
## warband's other models (with their kit) cost 1,000 ducats or more.

const UPGRADE: StringName = &"trench_mole"
const COST: int = 10
const LIMIT: int = 2
const RAISED_LIMIT: int = 3
const RAISED_AT: int = 1000


func _init() -> void:
	super(&"trench_mole", "Trench Mole", "Upgrade (+10 ducats): INFILTRATOR. At most 2 per warband, 3 if everything else costs 1,000 ducats or more.")


func upgrade_id() -> StringName:
	return UPGRADE


func upgrade_cost() -> int:
	return COST


func upgrade_keywords() -> Array[KeywordEntry]:
	return [KeywordEntry.new(KeywordRegistry.standard().get_keyword(&"infiltrator"))]


func upgrade_limit(others_ducats: int, _without_upgrade: int = 0) -> int:
	return RAISED_LIMIT if others_ducats >= RAISED_AT else LIMIT
