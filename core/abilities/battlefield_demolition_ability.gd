class_name BattlefieldDemolitionAbility
extends Ability
## Battlefield Demolition (Combat Engineer; brief 023): HEAVY has no effect
## on one Satchel Charge it carries. Its one-HEAVY limit still counts the
## Satchel Charge (Profile.error() is not asked here). A model carries at
## most one HEAVY item, so "one" is every Satchel Charge it may carry.

const HEAVY: StringName = &"heavy"
const SATCHEL_CHARGE: StringName = &"satchel_charge"


func _init() -> void:
	super(&"battlefield_demolition", "Battlefield Demolition", "HEAVY has no effect on its Satchel Charge (it still counts as its one HEAVY item).")


func ignores_penalty(_state: GameState, _model: ModelState, item: Weapon, keyword_id: StringName) -> bool:
	return keyword_id == HEAVY and item != null and item.id == SATCHEL_CHARGE
