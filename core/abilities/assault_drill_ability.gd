class_name AssaultDrillAbility
extends Ability
## Assault Drill (Shock Trooper; ruling 7 of brief 013): HEAVY's penalties do
## not apply to its melee weapon (no charge bonus lost). The one-HEAVY limit
## still does, so "one of its melee weapons" is every HEAVY melee weapon it
## can carry.

const HEAVY: StringName = &"heavy"


func _init() -> void:
	super(&"assault_drill", "Assault Drill", "Ignores HEAVY's penalties on its melee weapon (it may still carry only one HEAVY item).")


func ignores_penalty(state: GameState, model: ModelState, item: Weapon, keyword_id: StringName) -> bool:
	return keyword_id == HEAVY and Keywords.counts_as_melee(item, model) and not item.is_ranged()
