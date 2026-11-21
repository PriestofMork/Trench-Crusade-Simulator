class_name ActionBehaviour
extends RefCounted
## What an action does once it is taken. Subclasses override begin() (and,
## for actions with extra conditions, unavailable_reason(); for actions taken
## against a target, needs_target() and plan_for()).


## Why `model` cannot take `action` now beyond the general rules (each action
## once, one move action, melee), or "".
func unavailable_reason(_state: GameState, _model: ModelState, _action: ActionDef) -> String:
	return ""


## Whether `model` may take `action` once more although it already took it
## this activation (a second Shoot with a weapon that gives two; brief 010).
func repeat_allowed(_state: GameState, _model: ModelState, _action: ActionDef) -> bool:
	return false


## Whether the exclusion between `action` and `other_id` (ActionDef.excludes)
## does not hold this time; `taken` says whether `action` is the one already
## taken this activation (ASSAULT, brief 010).
func lifts_exclusion(_state: GameState, _model: ModelState, _action: ActionDef, _other_id: StringName, _taken: bool) -> bool:
	return false


## Whether taking the action moves the model (Move, Charge, Retreat, and
## Dash, which is no move action but moves: HEAVY counts it as moving).
## Standing up is not an action, so never moving.
func moves_model() -> bool:
	return false


## Whether the action is taken against a target model (a charge, a shot).
func needs_target() -> bool:
	return false


## For an action with a target: checks `target_id` and works out what taking
## the action against it means, with the declared route choice (a charge:
## whether routes with climbs and jumps are allowed, and the descent mode)
## or the weapon used (a shot: an index into the model's weapons, -1 for its
## only one).
## The plan's error says why it may not be taken.
func plan_for(
	_state: GameState, _model: ModelState, _action: ActionDef, target_id: int, _allow_rolls: bool = false,
	_descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP,
	_weapon_slot: int = -1
) -> ActionPlan:
	var plan: ActionPlan = ActionPlan.new()
	plan.target_id = target_id
	plan.error = "This action takes no target."
	return plan


## Carries out the action's start: moves, rolls, or pending decisions. `plan`
## is what plan_for() worked out, for an action with a target, else null.
func begin(_state: GameState, _model: ModelState, _action: ActionDef, _events: Array[GameEvent], _plan: ActionPlan = null) -> void:
	pass


## If the action lets the model move, how far it could move if it took the
## action now (for the UI to preview), else -1.
func move_budget_preview(_state: GameState, _model: ModelState) -> float:
	return -1.0
