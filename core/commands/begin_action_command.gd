class_name BeginActionCommand
extends Command
## `player` has `model_id` take `action_id`, against `target_id` for an action
## with a target (a charge). The first action starts the model's activation
## (ruling 2 of brief 005); a Down model stands up then. Each action at most
## once per activation, only one move action, none that melee forbids
## (ruling 9 of brief 007), and none that an action already taken excludes
## (ruling 4 of brief 009: Shoot, and Charge or Fight), unless a behaviour
## lifts it (brief 010: ASSAULT) or allows a second use (two Shoot actions),
## and none a keyword of a weapon shot this activation forbids (HEAVY).

var player: int
var model_id: int
var action_id: StringName
var target_id: int = -1
## For a charge, the route choice declared with it (ruling 2 of brief 008b):
## whether routes with climbs and jumps are allowed, and how drops of 3" or
## more are taken. Part of the command, so undo, redo and replay agree.
var allow_rolls: bool = false
var descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP
## For a shot, the weapon used: an index into the model's weapons, or -1 for
## its only ranged weapon.
var weapon_slot: int = -1

## What the action's behaviour worked out for the target, set by validate().
var _plan: ActionPlan = null


func _init(
	p_player: int, p_model_id: int, p_action_id: StringName, p_target_id: int = -1, p_allow_rolls: bool = false,
	p_descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP, p_weapon_slot: int = -1
) -> void:
	player = p_player
	model_id = p_model_id
	action_id = p_action_id
	target_id = p_target_id
	allow_rolls = p_allow_rolls
	descent_mode = p_descent_mode
	weapon_slot = p_weapon_slot


## The plan validate() worked out (a charge's path and needed roll), or null.
func plan() -> ActionPlan:
	return _plan


func validate(state: GameState) -> String:
	# Brief 023: a parked Fireteam partner is checked as the active model.
	var t: TurnState = state.turn
	if t.parked.has(model_id):
		var back: int = t.active_model_id
		t.switch_to(model_id)
		var error: String = _validate(state)
		t.switch_to(back)
		return error
	return _validate(state)


func _validate(state: GameState) -> String:
	_plan = null
	var model: ModelState = state.get_model(model_id)
	if model == null:
		return "No model with id %d." % model_id
	var error: String = TurnFlow.activation_error(state, player, model)
	if error != "":
		return error
	error = unavailable_reason(state, model, action_id)
	if error != "":
		return error
	var action: ActionDef = state.rules.action(action_id)
	if not action.behaviour.needs_target():
		return "" if target_id == -1 else "%s takes no target." % action.label
	_plan = _make_plan(state, model, action)
	return _plan.error


## What the behaviour works out for the target (a subclass may aim elsewhere:
## ShootPointCommand).
func _make_plan(state: GameState, model: ModelState, action: ActionDef) -> ActionPlan:
	return action.behaviour.plan_for(state, model, action, target_id, allow_rolls, descent_mode, weapon_slot)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var model: ModelState = state.get_model(model_id)
	var action: ActionDef = state.rules.action(action_id)
	if action.behaviour.needs_target() and _plan == null:
		validate(state)
	var plan_used: ActionPlan = _plan
	_plan = null
	# Doing anything else finishes an open move (ruling 1 of brief 005).
	TurnFlow.finish_open_move(state, events, "another action")
	if state.turn.parked.has(model_id):
		# Brief 023: the Fireteam partner acts now.
		TurnFlow.switch_fireteam(state, model, events)
	elif state.turn.active_model_id != model_id:
		# The first action starts the activation.
		TurnFlow.begin_activation(state, model, events)
	carry_out(state, player, model, action_id, target_id, allow_rolls, descent_mode, weapon_slot, plan_used, events)
	return events


## Takes the action with an activation under way (`plan` null: worked out
## again here).
static func carry_out(
	state: GameState, p_player: int, model: ModelState, p_action_id: StringName, p_target_id: int, p_allow_rolls: bool,
	p_descent_mode: Transitions.DescentMode, p_weapon_slot: int, plan: ActionPlan, events: Array[GameEvent]
) -> void:
	var action: ActionDef = state.rules.action(p_action_id)
	if action.behaviour.needs_target() and plan == null:
		plan = action.behaviour.plan_for(state, model, action, p_target_id, p_allow_rolls, p_descent_mode, p_weapon_slot)
	var t: TurnState = state.turn
	t.actions_used.append(p_action_id)
	if action.move_action:
		t.move_action_used = true
	var data: Dictionary = {"action_id": p_action_id}
	if p_target_id != -1:
		data["target_id"] = p_target_id
		data["allow_rolls"] = p_allow_rolls
	if plan != null and plan.has_point:
		data["point"] = plan.point
	events.append(GameEvent.new(GameEvent.Kind.ACTION_STARTED, p_player, model.id, data))
	action.behaviour.begin(state, model, action, events, plan)


## Why `model` cannot take `p_action_id` in its current or next activation
## (the action rules only, not whose turn it is), or "".
static func unavailable_reason(state: GameState, model: ModelState, p_action_id: StringName) -> String:
	var t: TurnState = state.turn
	if t.parked.has(model.id):
		var back: int = t.active_model_id
		t.switch_to(model.id)
		var reason: String = _unavailable_reason(state, model, p_action_id)
		t.switch_to(back)
		return reason
	return _unavailable_reason(state, model, p_action_id)


static func _unavailable_reason(state: GameState, model: ModelState, p_action_id: StringName) -> String:
	var action: ActionDef = state.rules.action(p_action_id)
	if action == null:
		return "No action '%s'." % p_action_id
	if action.ability != &"" and not model.has_ability(action.ability):
		return "Model %d does not have %s." % [model.id, action.label]
	var t: TurnState = state.turn
	# Brief 026 (Tunnels): no Dash in the activation a reinforcement comes in.
	var reserve_error: String = Reserves.action_error(state, model, p_action_id)
	if reserve_error != "":
		return reserve_error
	if t.active_model_id == model.id:
		if t.action_used(p_action_id) and not action.behaviour.repeat_allowed(state, model, action):
			return "%s has already been used this activation." % action.label
		if action.move_action and t.move_action_used:
			return "Only one move action per activation."
		for used: StringName in t.actions_used:
			var other: ActionDef = state.rules.action(used)
			if not (action.excludes.has(used) or (other != null and other.excludes.has(p_action_id))):
				continue
			if action.behaviour.lifts_exclusion(state, model, action, used, false):
				continue
			if other != null and other.behaviour.lifts_exclusion(state, model, other, p_action_id, true):
				continue
			return "%s is not allowed after %s in the same activation." % [action.label, other.label if other != null else String(used)]
		var after_shot: String = Keywords.error_after_shots(state, model, action)
		if after_shot != "":
			return after_shot
	elif t.has_activated(model.id):
		return "Model %d has already activated this turn." % model.id
	match action.melee:
		ActionDef.Melee.FORBIDDEN:
			if MeleeZone.in_melee(state, model):
				return "In melee: the model can only leave by Retreating."
		ActionDef.Melee.REQUIRED:
			if not MeleeZone.in_melee(state, model):
				return "%s is only for a model in melee." % action.label
	return action.behaviour.unavailable_reason(state, model, action)


func to_data() -> Dictionary:
	return {
		"type": "begin_action", "player": player, "model_id": model_id, "action_id": String(action_id),
		"target_id": target_id, "allow_rolls": allow_rolls, "descent_mode": int(descent_mode), "weapon_slot": weapon_slot,
	}


static func from_data(r: DataReader) -> Command:
	return BeginActionCommand.new(
		r.int_of("player", 0, 1), r.int_of("model_id"), StringName(r.string_of("action_id")), r.int_of("target_id"),
		r.bool_of("allow_rolls"), r.int_of("descent_mode", 0, Transitions.DescentMode.size() - 1) as Transitions.DescentMode,
		r.int_of("weapon_slot")
	)
