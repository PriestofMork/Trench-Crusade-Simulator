class_name ShootBehaviour
extends ActionBehaviour
## Shoot (docs/rules/attacks.md, "Shoot action"; rulings 3 and 4 of brief
## 009): one ranged attack with one ranged weapon against an enemy model on
## the table, visible and within the weapon's range. Not in melee
## (ActionDef.melee) and not in the same activation as Charge or Fight
## (ActionDef.excludes). Attacks carries it out.


func unavailable_reason(state: GameState, model: ModelState, _action: ActionDef) -> String:
	if model.weapon_slots(state.rules.weapons, Weapon.Kind.RANGED).is_empty():
		return "Model %d has no ranged weapon." % model.id
	return ""


func needs_target() -> bool:
	return true


func plan_for(
	state: GameState, model: ModelState, _action: ActionDef, target_id: int, _allow_rolls: bool = false,
	_descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP,
	weapon_slot: int = -1
) -> ActionPlan:
	var plan: ActionPlan = ActionPlan.new()
	plan.target_id = target_id
	plan.weapon_slot = Attacks.shot_slot(state, model, weapon_slot)
	plan.error = Attacks.shot_error(state, model, weapon_slot, target_id)
	return plan


func begin(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent], plan: ActionPlan = null) -> void:
	Attacks.start_shoot(state, model, action, plan.weapon_slot, plan.target_id, events)
