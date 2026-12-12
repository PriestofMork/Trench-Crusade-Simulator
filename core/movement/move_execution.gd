class_name MoveExecution
extends RefCounted
## The one movement process (brief 006, brief 008b): carries out a checked
## list of path segments for any action. MoveCommand hands it every step of
## an open move (Move, Dash, Retreat); a charge hands it its route and its
## slide around the target (ChargeExecution). Nothing else walks a path or
## resolves a climb, jump or drop. An action only supplies the segments (its
## distance, how enemy 1" zones are treated and whether routes with rolls are
## allowed decide which), and, through StagedMove.on_end, what happens when
## the move is over.
##
## 1. The model moves along the path up to the next roll point and stops
##    there (MODEL_MOVED for that leg).
## 2. The roll is started through the roll pipeline: a risky success roll at
##    the wall or ledge before a sheer climb or gap jump, an injury roll after
##    landing from a drop or a jump down of 3" or more. Its pre-roll choices
##    (marker spending) are ordinary pending decisions, answered by
##    RollChoiceCommand.
## 3. When the roll is resolved, its on_resolved callback (on_roll) reads the
##    move back from GameState.resolution (a StagedMove) and goes on:
##    - success / still standing: on along the path to the next roll point,
##      or to the end;
##    - failed climb: the model stays at the foot (or top), moved to the
##      closest place it can stop if it cannot stop there, and the activation
##      ends;
##    - failed jump: the model falls into the gap from its middle (Falling),
##      takes the injury roll if it fell 3" or more, and the activation ends;
##    - Down or Out of Action from an injury roll: the move stops and the
##      activation ends.
## 4. At the end an ordinary move step stays open with what is left; a move
##    with an on_end hook calls it instead.
## Movement spent stays spent. The roll reactions that end an activation (a
## failed risky roll, going Down) only record it on the StagedMove while it
## is under way (TurnFlow.end_activation_when_done()); the move ends the
## activation itself once it has finished what it must.
##
## Everything here runs inside a command's apply(), and all its state is on
## the GameState, so undo (step by step, or as a whole with undo_to()), redo
## and replay from the seed and command list behave as for any command.
##
## The roll resolver knows nothing of this: the rolls are ordinary requests.

## The context of a move's risky roll before a climb or jump: its kind
## (&"climb" or &"jump"; MoveSegment.rolls()). Abilities read it (Agile).
const MOVE_ROLL: StringName = &"move_roll"


## Carries out `path` for the open move `decision` answered.
static func start(state: GameState, path: MovePath, decision: PendingDecision, events: Array[GameEvent]) -> void:
	var staged: StagedMove = StagedMove.new()
	staged.model_id = path.model_id
	staged.player = decision.player
	staged.action_id = decision.action_id
	staged.budget = decision.budget
	staged.segments = path.segments
	staged.surcharge = path.surcharge
	staged.zones = decision.zones
	if decision.on_end.is_valid():
		# A move inside something else (TurnFlow.offer_nested_move()).
		staged.parent = state.resolution
		staged.on_end = decision.on_end
	state.pending = null
	run(state, staged, events)


## Carries out `staged` (its segments, budget and hooks set) from the
## model's position.
static func run(state: GameState, staged: StagedMove, events: Array[GameEvent]) -> void:
	state.resolution = staged
	# Mines it touches already are not moved into (brief 023).
	var model: ModelState = state.get_model(staged.model_id)
	staged.mine_ignore = Mines.touching(state, model, model.position)
	_advance(state, events)


## Moves on from where the staged move is to its next roll point or its end.
static func _advance(state: GameState, events: Array[GameEvent]) -> void:
	var staged: StagedMove = state.resolution as StagedMove
	var model: ModelState = state.get_model(staged.model_id)
	var leg: Array[Vector3] = [model.position]
	var kinds: Array[Transitions.Kind] = []
	var leg_cost: float = 0.0
	while staged.next < staged.segments.size():
		var segment: MoveSegment = staged.segments[staged.next]
		# Brief 024 (Levitate): a model that floats makes no climb or jump roll.
		if segment.roll_before() and staged.waiting != StagedMove.CLEARED and staged.partial == 0.0 and not Abilities.floats(model):
			_move_leg(state, staged, leg, kinds, leg_cost, events)
			staged.waiting = StagedMove.BEFORE
			_start_risky_roll(state, staged, segment, events)
			return
		staged.waiting = StagedMove.NOT_WAITING
		# Mines (brief 023): the move stops where it first touches one.
		var from: Vector3 = segment.from.lerp(segment.to, staged.partial)
		var hit: Dictionary = Mines.first_contact(state, model, from, segment.to, staged.mine_ignore)
		if not hit.is_empty():
			var done: float = staged.partial + (1.0 - staged.partial) * float(hit["t"])
			var cost: float = segment.cost * (done - staged.partial)
			leg.append(hit["point"])
			kinds.append(segment.kind)
			leg_cost += cost
			staged.spent += cost
			staged.partial = done
			_move_leg(state, staged, leg, kinds, leg_cost, events)
			leg = [model.position] as Array[Vector3]
			kinds.clear()
			leg_cost = 0.0
			if Mines.on_contact(state, staged, int(hit["piece_id"]), events):
				return
			continue
		var rest: float = segment.cost * (1.0 - staged.partial)
		staged.partial = 0.0
		leg.append(segment.to)
		kinds.append(segment.kind)
		leg_cost += rest
		staged.spent += rest
		staged.next += 1
		var fall: float = segment.injury_drop()
		if fall > 0.0 and not Abilities.floats(model):
			_move_leg(state, staged, leg, kinds, leg_cost, events)
			staged.waiting = StagedMove.LANDING_INJURY
			_start_injury_roll(state, staged, fall, "landing from a %s of %.1f\"" % [
				"jump down" if segment.kind == Transitions.Kind.GAP_JUMP else "drop", fall
			], events)
			return
	staged.spent += staged.surcharge
	leg_cost += staged.surcharge
	_move_leg(state, staged, leg, kinds, leg_cost, events)
	_finish(state, staged, events)


## The roll's result: on along the path, or stop as the rules say.
static func on_roll(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var staged: StagedMove = state.resolution as StagedMove
	if staged == null:
		return
	var model: ModelState = state.get_model(staged.model_id)
	match staged.waiting:
		StagedMove.BEFORE:
			if result.is_success() and staged.end_reason == "":
				staged.waiting = StagedMove.CLEARED
				_advance(state, events)
			else:
				_fail(state, staged, events)
		StagedMove.LANDING_INJURY:
			staged.waiting = StagedMove.NOT_WAITING
			if staged.end_reason != "" or not model.on_table() or model.down:
				_stop(state, staged, events, "the model did not land standing")
			else:
				_advance(state, events)
		StagedMove.FALL_INJURY:
			_stop(state, staged, events, "the model fell")
		StagedMove.DEFUSE_ROLL:
			Mines.on_defuse_roll(state, result, events)
		StagedMove.MINE_INJURY:
			staged.waiting = StagedMove.NOT_WAITING
			Mines.after_injury(state, result, events)
			if staged.end_reason != "" or not model.on_table() or model.down:
				_stop(state, staged, events, "a mine went off")
			elif staged.on_end.is_valid():
				# A charge (or a move inside something else) goes on along its route.
				_advance(state, events)
			else:
				# An ordinary move stops; it stays open with what is left.
				_finish_here(state, staged, events)


## A mine was passed or defused: the move goes on along its path.
static func go_on(state: GameState, events: Array[GameEvent]) -> void:
	var staged: StagedMove = state.resolution as StagedMove
	if staged == null:
		return
	if staged.end_reason != "":
		_stop(state, staged, events, staged.end_reason)
		return
	_advance(state, events)


## An ordinary move step ends where the model is (a mine stopped it): the
## move stays open with the movement left.
static func _finish_here(state: GameState, staged: StagedMove, events: Array[GameEvent]) -> void:
	state.resolution = null
	TurnFlow.continue_move(state, state.get_model(staged.model_id), staged.action_id, staged.left(), events, staged.zones)


## A failed climb or jump.
static func _fail(state: GameState, staged: StagedMove, events: Array[GameEvent]) -> void:
	var segment: MoveSegment = staged.segments[staged.next]
	var model: ModelState = state.get_model(staged.model_id)
	var legality: MoveLegality = MoveLegality.new(state, model)
	if segment.kind != Transitions.Kind.GAP_JUMP:
		# It stays where it attempted the climb, if it can stop there.
		var here: Vector2 = Vector2(model.position.x, model.position.z)
		var surfaces: PackedInt32Array = legality.surfaces_at(model.position)
		if not surfaces.is_empty() and legality.stop_surcharge(model.position) == INF:
			var spot: Variant = legality.closest_stop(here, surfaces[0])
			if spot != null:
				_move_leg(state, staged, [model.position, spot] as Array[Vector3], [Transitions.Kind.WALK] as Array[Transitions.Kind], 0.0, events)
		_stop(state, staged, events, "the climb failed")
		return
	# It falls into the gap from over its middle.
	var height: float = Falling.fall(state, model, segment.fall_point, events, "the jump failed")
	if Falling.hurts(height) and not Abilities.floats(model):
		staged.waiting = StagedMove.FALL_INJURY
		_start_injury_roll(state, staged, height, "falling %.1f\"" % height, events)
		return
	_stop(state, staged, events, "the jump failed")


## The move ends short of its path, and with it the activation.
static func _stop(state: GameState, staged: StagedMove, events: Array[GameEvent], why: String) -> void:
	state.resolution = null
	var model: ModelState = state.get_model(staged.model_id)
	events.append(GameEvent.new(GameEvent.Kind.MOVE_STOPPED, staged.player, staged.model_id, {
		"reason": why, "at": model.position, "spent": staged.spent,
	}))
	if staged.on_end.is_valid():
		staged.on_end.call(state, staged, true, events)
	var reason: String = staged.end_reason if staged.end_reason != "" else why
	# Brief 024 (Talisman): a failed risky roll whose activation was kept
	# going leaves no end_reason; the move stops, the activation goes on.
	var standing: bool = model.on_table() and not model.down
	if state.turn.active_model_id == staged.model_id and (staged.end_reason != "" or not standing):
		TurnFlow.end_activation(state, events, reason)


## The whole path is carried out: the move stays open with what is left, or
## its on_end hook takes over (it then sees to any end_reason itself).
static func _finish(state: GameState, staged: StagedMove, events: Array[GameEvent]) -> void:
	state.resolution = null
	if staged.on_end.is_valid():
		staged.on_end.call(state, staged, false, events)
		return
	if staged.end_reason != "":
		if state.turn.active_model_id == staged.model_id:
			TurnFlow.end_activation(state, events, staged.end_reason)
		return
	TurnFlow.continue_move(state, state.get_model(staged.model_id), staged.action_id, staged.left(), events, staged.zones)


## Moves the model along `leg` (its position first) and reports it, if it goes anywhere.
static func _move_leg(
	state: GameState, staged: StagedMove, leg: Array[Vector3], kinds: Array[Transitions.Kind], cost: float,
	events: Array[GameEvent]
) -> void:
	if leg.size() < 2:
		return
	var model: ModelState = state.get_model(staged.model_id)
	var end: Vector3 = leg[leg.size() - 1]
	var legality: MoveLegality = MoveLegality.new(state, model)
	var surfaces: PackedInt32Array = legality.surfaces_at(end)
	if not surfaces.is_empty():
		# Exactly on the floor, so small errors never build up.
		end.y = legality.field.surface_height(surfaces[0], Vector2(end.x, end.z))
		leg[leg.size() - 1] = end
	model.position = end
	# COVER until it moves (Fortify, Dug In; brief 023) ends.
	CoverUntilMoved.clear(model, events)
	# Brief 024: hiding ends, its own or a hidden enemy's it comes near.
	Hiding.after_move(state, model, events)
	var data: Dictionary = {"path": leg.duplicate(), "kinds": kinds.duplicate(), "cost": cost, "left": staged.left()}
	data.merge(staged.event_data)
	events.append(GameEvent.new(GameEvent.Kind.MODEL_MOVED, staged.player, staged.model_id, data))


static func _start_risky_roll(state: GameState, staged: StagedMove, segment: MoveSegment, events: Array[GameEvent]) -> void:
	var roll: Dictionary = segment.rolls()[0]
	var label: String = String(roll["label"]).replace(" (risky)", "")
	events.append(GameEvent.new(GameEvent.Kind.MOVE_ROLL_POINT, staged.player, staged.model_id, {
		"roll": roll["label"], "at": segment.from,
	}))
	var request: RollRequest = RollRequest.success(staged.player, staged.model_id, staged.action_id, true, label)
	request.context = {MOVE_ROLL: roll["kind"]}
	request.on_resolved = on_roll
	RollPipeline.start(state, request, events)


static func _start_injury_roll(
	state: GameState, staged: StagedMove, fall: float, what: String, events: Array[GameEvent]
) -> void:
	var model: ModelState = state.get_model(staged.model_id)
	events.append(GameEvent.new(GameEvent.Kind.MOVE_ROLL_POINT, staged.player, staged.model_id, {
		"roll": "Injury roll: %s" % what, "at": model.position,
	}))
	var request: RollRequest = Falling.injury_request(model, fall, what)
	request.on_resolved = on_roll
	RollPipeline.start(state, request, events)
