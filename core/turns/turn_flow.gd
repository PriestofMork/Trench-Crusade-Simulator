class_name TurnFlow
extends RefCounted
## The turn sequence of docs/rules/turn-structure.md and the rulings of brief
## 005: who chooses the first player, alternating activations, standing up,
## handing over when a player runs out of models, and the end of the turn.
## Only commands (and rules they run) call these; each appends the events of
## what it did.

## Less movement than this left closes an open move.
const MOVE_EPSILON: float = 0.0001


## Starts the next turn: clears activations and asks who chooses the first
## player (the player with fewer models standing; a roll-off on a tie).
static func start_turn(state: GameState, events: Array[GameEvent]) -> void:
	var t: TurnState = state.turn
	t.turn += 1
	t.activated.clear()
	t.first_player = -1
	t.player_to_act = -1
	t.forced_model_id = -1
	_clear_activation(t)
	events.append(GameEvent.new(GameEvent.Kind.TURN_STARTED, -1, -1, {"turn": t.turn}))
	var standing: Array[int] = [count_standing(state, 0), count_standing(state, 1)]
	if standing[0] != standing[1]:
		var chooser: int = 0 if standing[0] < standing[1] else 1
		ask(state, PendingDecision.new(
			PendingDecision.Kind.CHOOSE_FIRST_PLAYER, chooser,
			"Fewer models standing (%d against %d): choose who activates first." % [standing[chooser], standing[1 - chooser]]
		), events)
	else:
		ask(state, PendingDecision.new(
			PendingDecision.Kind.ROLL_OFF, PendingDecision.EITHER_PLAYER,
			"Both sides have %d models standing: roll off. The winner chooses who activates first." % standing[0]
		), events)


## Records a decision core now waits for.
static func ask(state: GameState, decision: PendingDecision, events: Array[GameEvent]) -> void:
	state.pending = decision
	var event: GameEvent = GameEvent.new(GameEvent.Kind.DECISION_NEEDED, decision.player, decision.model_id)
	event.decision = decision
	events.append(event)


## Answers ROLL_OFF: rolls through the pipeline; the winner then chooses, a
## draw asks for another roll-off.
static func roll_off(state: GameState, events: Array[GameEvent]) -> void:
	var decision: PendingDecision = state.pending
	state.pending = null
	var request: RollRequest = RollRequest.roll_off()
	request.on_resolved = decision.on_roll_off if decision.on_roll_off.is_valid() else _on_roll_off
	RollPipeline.start(state, request, events)


static func _on_roll_off(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	if result.winner == -1:
		ask(state, PendingDecision.new(
			PendingDecision.Kind.ROLL_OFF, PendingDecision.EITHER_PLAYER, "The roll-off is drawn: roll again."
		), events)
		return
	ask(state, PendingDecision.new(
		PendingDecision.Kind.CHOOSE_FIRST_PLAYER, result.winner, "Won the roll-off: choose who activates first."
	), events)


## Answers CHOOSE_FIRST_PLAYER.
static func choose_first(state: GameState, first: int, events: Array[GameEvent]) -> void:
	state.pending = null
	state.turn.first_player = first
	events.append(GameEvent.new(GameEvent.Kind.FIRST_PLAYER_CHOSEN, first))
	_hand_over(state, first, events)


## Starts `model`'s activation; a Down model stands up first, then the
## activation-start rules run in order (infection markers, REGENERATE; none
## of them asks anything: ruling 10 of brief 011). Brief 023: a Fireteam
## partner that can join starts its activation too (it is parked: the
## player switches to it with its first action; TurnState.switch_to()).
static func begin_activation(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	var t: TurnState = state.turn
	_clear_activation(t)
	t.forced_model_id = -1
	var partner: ModelState = Fireteams.joining_partner(state, model)
	_start_one(state, model, events)
	if partner == null:
		return
	t.team_ids = [model.id, partner.id] as Array[int]
	t.parked[model.id] = t.fields()
	t.clear_fields()
	_start_one(state, partner, events)
	t.switch_to(model.id)
	events.append(GameEvent.new(GameEvent.Kind.FIRETEAM_JOINED, model.player, partner.id, {"with_id": model.id}))


static func _start_one(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	var t: TurnState = state.turn
	t.active_model_id = model.id
	t.activated[model.id] = true
	events.append(GameEvent.new(GameEvent.Kind.ACTIVATION_STARTED, model.player, model.id, {"at": model.position}))
	if model.down:
		model.down = false
		t.stood_up = true
		events.append(GameEvent.new(GameEvent.Kind.MODEL_STOOD_UP, model.player, model.id))
	for rule: ActivationRule in state.rules.activation_rules:
		rule.on_activation_start(state, model, events)


## Fireteams: the parked partner `model` acts next (an open move of the
## other is finished first).
static func switch_fireteam(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	finish_open_move(state, events, "switched to the Fireteam partner")
	var from: int = state.turn.active_model_id
	state.turn.switch_to(model.id)
	events.append(GameEvent.new(GameEvent.Kind.FIRETEAM_SWITCHED, model.player, model.id, {"from_id": from}))


## Ends the active model's activation (an unanswered move is dropped) and
## hands over: to the other player if they have a model left to activate,
## else to the same player, else the turn ends and the next one starts.
static func end_activation(state: GameState, events: Array[GameEvent], reason: String) -> void:
	var t: TurnState = state.turn
	var model: ModelState = state.get_model(t.active_model_id)
	finish_open_move(state, events, "the activation ended")
	var ids: Array[int] = [model.id]
	for id: int in t.team_ids:
		if id != model.id:
			ids.append(id)
	_clear_activation(t)
	for id: int in ids:
		events.append(GameEvent.new(GameEvent.Kind.ACTIVATION_ENDED, model.player, id, {"reason": reason}))
	_hand_over(state, 1 - model.player, events)


## Ends the active model's activation now, or, while a resolution of that
## model is under way (a move with rolls in it), once it is done: the
## resolution then finishes what it must first, such as a fall and its injury
## roll (see Resolution). The first reason given is kept.
static func end_activation_when_done(state: GameState, events: Array[GameEvent], reason: String) -> void:
	var resolution: Resolution = state.resolution
	if resolution != null and resolution.model_id == state.turn.active_model_id:
		if resolution.end_reason == "":
			resolution.end_reason = reason
		return
	if state.turn.active_model_id != -1:
		end_activation(state, events, reason)


## The model goes Down (ruling 4 of brief 006, ruling 12 of brief 008b: during
## its own activation, that activation ends). Only for a Down result already
## through GoingDown.result(), which makes any ledge roll first.
static func knock_down(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	model.down = true
	events.append(GameEvent.new(GameEvent.Kind.MODEL_WENT_DOWN, model.player, model.id))
	if state.turn.in_activation(model.id):
		end_activation_when_done(state, events, "went Down")


## The model is taken Out of Action (ruling 3 of brief 006): removed from the
## table, its record kept. During its own activation, that activation ends.
## `cause` (Cause) goes on the event: the attack it came from, if any.
static func take_out_of_action(state: GameState, model: ModelState, events: Array[GameEvent], cause: Dictionary = {}) -> void:
	model.out_of_action = true
	model.down = false
	model.hidden = false
	events.append(GameEvent.new(GameEvent.Kind.MODEL_OUT_OF_ACTION, model.player, model.id, cause.duplicate()))
	if state.turn.in_activation(model.id):
		end_activation_when_done(state, events, "taken Out of Action")
	# Brief 024: what its abilities do then (Dark Blessing, Fiery Exodus).
	Abilities.on_out_of_action(state, model, events)


## Brief 024 (Law of Hell): the model is removed from the game. It is not
## Out of Action: it leaves the table and no longer counts for its warband
## (Morale) nor for any VP. During its own activation, that activation ends.
static func remove_from_game(state: GameState, model: ModelState, events: Array[GameEvent], reason: String) -> void:
	model.removed = true
	model.down = false
	model.hidden = false
	events.append(GameEvent.new(GameEvent.Kind.MODEL_REMOVED, model.player, model.id, {"reason": reason}))
	if state.turn.in_activation(model.id):
		end_activation_when_done(state, events, "removed from the game")


## The one place every movement budget passes through: `inches` of movement
## (by default the model's Movement characteristic) as `model` may use them
## now, halved if it stood up this activation (or will, being Down and not
## active). Move, Dash and any later source of movement (equipment,
## abilities, the D6 of a charge) must go through here.
static func movement_budget(state: GameState, model: ModelState, inches: float = -1.0) -> float:
	if inches < 0.0:
		inches = model.movement
	var t: TurnState = state.turn
	var halved: bool = t.stood_up if t.active_model_id == model.id else model.down
	if t.parked.has(model.id):
		halved = bool(t.parked[model.id].get("stood_up", false))
	return inches * (0.5 if halved else 1.0)


## Opens a move for `model`: up to its movement budget, in one or more steps.
## `zones` changes how enemy 1" zones are treated (a retreat), null for the
## normal rule.
static func offer_move(
	state: GameState, model: ModelState, action_id: StringName, events: Array[GameEvent], zones: EnemyZones = null
) -> void:
	_open_move(state, model, action_id, movement_budget(state, model), events, zones)


## Opens a move of a fixed `budget` (inches) for `model` (brief 024,
## Harrowing Assault: up to 3", whatever its Movement).
static func offer_fixed_move(
	state: GameState, model: ModelState, action_id: StringName, budget: float, events: Array[GameEvent], zones: EnemyZones = null
) -> void:
	_open_move(state, model, action_id, budget, events, zones)


## Opens a move inside something else that is under way (on
## GameState.resolution): `model` (its player answers) may move up to
## `budget`, in steps, with `zones`; each step calls `on_end` instead of
## keeping the move open, and finishing it calls `on_finish` (see
## PendingDecision). A SKIRMISHER's move before a charge (brief 010b).
static func offer_nested_move(
	state: GameState, model: ModelState, action_id: StringName, budget: float, zones: EnemyZones,
	on_end: Callable, on_finish: Callable, finish_label: String, prompt: String, events: Array[GameEvent]
) -> void:
	var decision: PendingDecision = PendingDecision.new(PendingDecision.Kind.MOVE, model.player, prompt)
	decision.model_id = model.id
	decision.budget = budget
	decision.action_id = action_id
	decision.zones = zones
	decision.on_end = on_end
	decision.on_finish = on_finish
	decision.finish_label = finish_label
	ask(state, decision, events)


## After a step of an open move: keeps it open with what is left, if anything.
static func continue_move(
	state: GameState, model: ModelState, action_id: StringName, left: float, events: Array[GameEvent],
	zones: EnemyZones = null
) -> void:
	if left > MOVE_EPSILON:
		_open_move(state, model, action_id, left, events, zones)


## Finishes an open move, if there is one; what is left of it is lost.
static func finish_open_move(state: GameState, events: Array[GameEvent], reason: String) -> void:
	var pending: PendingDecision = state.pending
	if pending == null or pending.kind != PendingDecision.Kind.MOVE:
		return
	state.pending = null
	events.append(GameEvent.new(GameEvent.Kind.MOVE_FINISHED, pending.player, pending.model_id, {
		"reason": reason, "left": pending.budget, "action_id": pending.action_id
	}))
	if pending.on_finish.is_valid():
		pending.on_finish.call(state, events)


static func _open_move(
	state: GameState, model: ModelState, action_id: StringName, budget: float, events: Array[GameEvent],
	zones: EnemyZones = null
) -> void:
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.MOVE, model.player, "Move up to %.1f\" more, or finish the move." % budget
	)
	decision.model_id = model.id
	decision.budget = budget
	decision.action_id = action_id
	decision.zones = zones
	ask(state, decision, events)


## Models of `player` on the table that are not Down (deployed pieces such
## as a Field Shrine are no models).
static func count_standing(state: GameState, player: int) -> int:
	var count: int = 0
	for model: ModelState in state.models:
		if model.player == player and model.is_fighter() and not model.down:
			count += 1
	return count


static func has_unactivated(state: GameState, player: int) -> bool:
	for model: ModelState in state.models:
		if model.player == player and model.is_fighter() and not state.turn.has_activated(model.id):
			return true
	# Brief 026: reinforcements still to come in count as activations.
	return Reserves.can_bring_in(state, player)


## Why `player` may not act with `model` now (start its activation or carry
## it on), or "".
static func activation_error(state: GameState, player: int, model: ModelState) -> String:
	var t: TurnState = state.turn
	if t.turn == 0:
		return "The game has not started."
	var pending: PendingDecision = state.pending
	var own_open_move: bool = (
		pending != null and pending.kind == PendingDecision.Kind.MOVE and pending.model_id == model.id
	)
	if pending != null and not own_open_move:
		return "Waiting for a decision first."
	if state.active_roll != null:
		return "A roll is under way."
	if not state.interrupts.is_empty():
		return "A roll is under way."
	if state.resolution != null:
		return "A move is under way."
	if not model.on_table():
		return "Model %d is Out of Action." % model.id
	if model.is_deployable():
		return "A deployed piece does not activate."
	if player != t.player_to_act:
		return "It is player %d's turn to act, not player %d's." % [t.player_to_act + 1, player + 1]
	if model.player != player:
		return "Model %d belongs to the other player." % model.id
	if t.active_model_id != -1 and not t.in_activation(model.id):
		return "Model %d is activating; end its activation first." % t.active_model_id
	if t.active_model_id == -1 and t.has_activated(model.id):
		return "Model %d has already activated this turn." % model.id
	if t.active_model_id == -1 and t.forced_model_id != -1 and t.forced_model_id != model.id:
		var forced: ModelState = state.get_model(t.forced_model_id)
		if forced != null and forced.player == player and forced.is_fighter() and not t.has_activated(forced.id):
			return "Hold Your Fire!: the next activation must be model %d." % forced.id
	return ""


## Brief 026: the next go, to `preferred` if they have an activation left.
static func hand_over(state: GameState, preferred: int, events: Array[GameEvent]) -> void:
	_hand_over(state, preferred, events)


static func _hand_over(state: GameState, preferred: int, events: Array[GameEvent]) -> void:
	for player: int in [preferred, 1 - preferred]:
		if has_unactivated(state, player):
			state.turn.player_to_act = player
			events.append(GameEvent.new(GameEvent.Kind.PLAYER_TO_ACT, player))
			return
	events.append(GameEvent.new(GameEvent.Kind.TURN_ENDED, -1, -1, {"turn": state.turn.turn}))
	if state.match_state != null:
		# A match: morale, VP, then the next turn or the end (MatchFlow).
		MatchFlow.turn_over(state, events)
		return
	start_turn(state, events)


static func _clear_activation(t: TurnState) -> void:
	t.active_model_id = -1
	t.actions_used.clear()
	t.move_action_used = false
	t.stood_up = false
	t.charged.clear()
	t.shots.clear()
	t.effects.clear()
	t.harrowing.clear()
	t.team_ids.clear()
	t.parked.clear()
	t.team_hits.clear()
