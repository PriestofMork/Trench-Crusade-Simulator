class_name HereticLegionnaireAbility
extends Ability
## Heretic Legionnaire (Heretic Trooper; warband building): +10 ducats makes
## the Trooper a Legionnaire, its player choosing Ranged or Melee to become
## +1 (two upgrade ids, one at most per model). Never more Legionnaires than
## Troopers that are not upgraded.

const RANGED: StringName = &"legionnaire_ranged"
const MELEE: StringName = &"legionnaire_melee"
const COST: int = 10


func _init() -> void:
	super(&"heretic_legionnaire", "Heretic Legionnaire", "Upgrade (+10 ducats): Ranged or Melee becomes +1. Never more Legionnaires than Troopers not upgraded.")


func upgrade_id() -> StringName:
	return RANGED


func upgrade_ids() -> Array[StringName]:
	return [RANGED, MELEE]


func upgrade_label() -> String:
	return "Legionnaire"


func upgrade_option_label(upgrade: StringName) -> String:
	return "Legionnaire (Ranged +1)" if upgrade == RANGED else "Legionnaire (Melee +1)"


func upgrade_stats(upgrade: StringName) -> Dictionary:
	return {"ranged": 1} if upgrade == RANGED else {"melee": 1}


func upgrade_cost() -> int:
	return COST


func upgrade_limit(_others_ducats: int, without_upgrade: int = 0) -> int:
	return without_upgrade


func upgrade_limit_text(_others: int, without_upgrade: int) -> String:
	return "%d Trooper%s not upgraded" % [without_upgrade, "" if without_upgrade == 1 else "s"]
