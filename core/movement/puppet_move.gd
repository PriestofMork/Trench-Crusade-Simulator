class_name PuppetMove
extends RetreatResolution
## Brief 024, Puppet Master: the straight-line move of a moved model, chosen
## by the Priest's player (LineMoveCommand). If it takes the model out of
## melee it is a retreat: the enemies it leaves make their free attacks
## first (RetreatBehaviour runs them; this resolution sits on the state
## while they do), and the move goes ahead only if the model still stands.
## The moved model's own activation is not used, and nothing it does ends
## the Priest's.

## The model is moved along this direction (x, z) for this much movement.
var direction: Vector2 = Vector2.ZERO
var distance: float = 0.0
## The Priest.
var by_id: int = -1
## What was under way when the answer came (put back once it is over).
var outer: Resolution = null


func copy() -> Resolution:
	var result: PuppetMove = PuppetMove.new()
	copy_into(result)
	result.player = player
	result.action_id = action_id
	result.enemies = enemies.duplicate()
	result.order = order.duplicate()
	result.next = next
	result.direction = direction
	result.distance = distance
	result.by_id = by_id
	result.outer = outer.copy() if outer != null else null
	return result


## Why `player` may not answer LINE_MOVE with a move along `p_direction` of
## `p_distance` inches (0: no move), or "".
static func error(state: GameState, p_player: int, p_direction: Vector2, p_distance: float) -> String:
	var check: String = PendingDecision.check(state, PendingDecision.Kind.LINE_MOVE, p_player)
	if check != "":
		return check
	if p_distance < 0.0 or p_distance > state.pending.budget + Within.SLACK:
		return "The move is at most %.0f\"." % state.pending.budget
	if p_distance > 0.0 and p_direction.length() < LineMove.EPSILON:
		return "Give the move a direction."
	return ""


## Answers LINE_MOVE.
static func answer(state: GameState, p_direction: Vector2, p_distance: float, events: Array[GameEvent]) -> void:
	var decision: PendingDecision = state.pending
	state.pending = null
	var model: ModelState = state.get_model(decision.model_id)
	if p_distance <= 0.0 or model == null or not model.on_table():
		events.append(GameEvent.new(GameEvent.Kind.MOVE_FINISHED, decision.player, decision.model_id, {
			"reason": "Puppet Master: not moved", "left": decision.budget, "action_id": decision.action_id,
		}))
		return
	var line: LineMove.Plan = LineMove.plan(state, model, p_direction, p_distance, LineMove.Mode.PUPPET)
	var puppet: PuppetMove = PuppetMove.new()
	# The retreat's model is the moved one (RetreatBehaviour attacks it).
	puppet.model_id = model.id
	puppet.player = decision.player
	puppet.action_id = decision.action_id
	puppet.direction = p_direction
	puppet.distance = p_distance
	puppet.by_id = decision.by_id
	puppet.enemies = LineMove.left_behind(state, model, line.end)
	puppet.outer = state.resolution
	state.resolution = puppet
	var attackers: Array[int] = []
	for id: int in puppet.enemies:
		if not state.get_model(id).is_deployable():
			attackers.append(id)
	if not attackers.is_empty():
		events.append(GameEvent.new(GameEvent.Kind.RETREAT_STARTED, model.player, model.id, {
			"enemies": puppet.enemies.duplicate(), "puppet": true,
		}))
	if attackers.size() > 1:
		var order: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.FREE_ATTACK_ORDER, 1 - model.player,
			"Model %d is moved out of melee: choose the order of the free attacks against it." % model.id
		)
		order.model_id = model.id
		order.model_ids = attackers
		TurnFlow.ask(state, order, events)
		return
	# RetreatBehaviour makes the attacks, then calls attacks_over().
	RetreatBehaviour.set_order(state, attackers, events)


## The free attacks (if any) are over: the move, if the model still stands.
func attacks_over(state: GameState, events: Array[GameEvent]) -> void:
	state.resolution = outer
	var model: ModelState = state.get_model(model_id)
	if model == null or not model.on_table() or model.down:
		return
	var line: LineMove.Plan = LineMove.plan(state, model, direction, distance, LineMove.Mode.PUPPET)
	if line.segments.is_empty():
		events.append(GameEvent.new(GameEvent.Kind.MOVE_STOPPED, player, model.id, {
			"reason": "Puppet Master: %s" % line.stop_reason, "at": model.position, "spent": 0.0,
		}))
		return
	LineMove.run(state, model, line, action_id, PuppetMove.on_end, {"puppet": true}, events)


## StagedMove.on_end: back to what was under way (nothing; the Priest's
## activation goes on).
static func on_end(state: GameState, staged: StagedMove, _stopped: bool, _events: Array[GameEvent]) -> void:
	state.resolution = staged.parent
