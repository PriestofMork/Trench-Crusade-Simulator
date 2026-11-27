class_name ShootBehaviour
extends ActionBehaviour
## Shoot (docs/rules/attacks.md, "Shoot action"; rulings 3 and 4 of brief
## 009, brief 010): one Shoot action with one ranged weapon or grenade
## against an enemy model on the table, visible and within the weapon's
## range. Which weapons may be shot now is worked out per weapon
## (slot_error()): not in the same activation as Charge or Fight
## (ActionDef.excludes) unless the weapon lifts that (ASSAULT); not in melee
## unless the weapon may be shot there (PISTOL); a second Shoot only with a
## weapon that gives two (Weapon.shoot_actions), and only with that weapon;
## and whatever the weapon's keywords forbid (HEAVY after a move action).
## Attacks carries it out.


func unavailable_reason(state: GameState, model: ModelState, action: ActionDef) -> String:
	var slots: Array[int] = model.weapon_slots(state.rules.items, Weapon.Kind.RANGED)
	if slots.is_empty():
		return "Model %d has no ranged weapon." % model.id
	var first: String = ""
	for slot: int in slots:
		var error: String = slot_error(state, model, action, slot)
		if error == "":
			return ""
		if first == "":
			first = error
	return first


func repeat_allowed(state: GameState, model: ModelState, _action: ActionDef) -> bool:
	var shots: Array[int] = state.turn.shots
	if state.turn.active_model_id != model.id or shots.is_empty():
		return false
	var weapon: Weapon = model.weapon_in(state.rules.items, shots[0])
	return weapon != null and shots.size() < weapon.shoot_actions


func lifts_exclusion(state: GameState, model: ModelState, _action: ActionDef, _other_id: StringName, taken: bool) -> bool:
	if taken:
		# Shot already: every weapon shot this activation must lift it.
		for slot: int in state.turn.shots:
			if not Keywords.lifts_shoot_exclusion(model.weapon_in(state.rules.items, slot), model):
				return false
		return true
	# About to shoot: if some weapon lifts it; the chosen one is checked by slot_error().
	for slot: int in model.weapon_slots(state.rules.items, Weapon.Kind.RANGED):
		if Keywords.lifts_shoot_exclusion(model.weapon_in(state.rules.items, slot), model):
			return true
	return false


## Why `model` may not Shoot with the weapon in `slot` now (the weapon's own
## conditions; not the target), or "".
static func slot_error(state: GameState, model: ModelState, action: ActionDef, slot: int) -> String:
	var weapon: Weapon = model.weapon_in(state.rules.items, slot)
	if weapon == null:
		return "Model %d has no weapon %d." % [model.id, slot]
	if not weapon.is_ranged():
		return "%s is not a ranged weapon." % weapon.name
	var t: TurnState = state.turn
	if t.active_model_id == model.id:
		if not t.shots.is_empty() and slot != t.shots[0]:
			var first: Weapon = model.weapon_in(state.rules.items, t.shots[0])
			return "The second Shoot must be with the %s." % (first.name if first != null else "same weapon")
		for used: StringName in t.actions_used:
			var other: ActionDef = state.rules.action(used)
			if other == null or not (action.excludes.has(used) or other.excludes.has(action.id)):
				continue
			if not Keywords.lifts_shoot_exclusion(weapon, model):
				return "%s cannot be shot after %s in the same activation." % [weapon.name, other.label]
	if model.spent(state.rules.items, slot):
		return "%s has been used up (USES PER GAME(%d))." % [weapon.name, weapon.uses_per_game]
	if MeleeZone.in_melee(state, model) and not Keywords.shoots_in_melee(weapon, model):
		return "In melee: %s cannot be shot here (the model can only leave by Retreating)." % weapon.name
	return Keywords.shot_error(state, model, weapon)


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
	Attacks.start_shoot(state, model, action, plan.weapon_slot, plan.target_id, events, plan.has_point, plan.point)


## The plan of a shot at `point` on the ground (ShootPointCommand; brief 014).
static func point_plan(state: GameState, model: ModelState, weapon_slot: int, point: Vector3) -> ActionPlan:
	var plan: ActionPlan = ActionPlan.new()
	plan.has_point = true
	plan.point = point
	plan.weapon_slot = Attacks.shot_slot(state, model, weapon_slot)
	plan.error = Attacks.point_shot_error(state, model, weapon_slot, point)
	return plan
