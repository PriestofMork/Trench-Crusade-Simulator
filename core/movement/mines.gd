class_name Mines
extends RefCounted
## Mines (brief 023, ruling 6; docs/rules/new-antioch.md, MINED):
## - a terrain piece is MINED while GameState.mines has it (Set Mine puts it
##   there with the id of the model that set it; detonation or defusing
##   takes it out). Both players see it.
## - a model moving into contact with a MINED piece (any move of its own:
##   Move, Dash, Charge, Retreat; MoveExecution asks first_contact() along
##   every segment) stops at the point of contact. Then, in order:
##   - the model that set it defuses it, no roll;
##   - a model with Defuse Mine is asked whether to try (OPTION_CHOICE): a
##     risky success roll; a success defuses it, a failure sets it off
##     against the model even with NEGATE MINED, and its activation ends;
##   - otherwise, unless it has NEGATE MINED, it goes off: the opponent makes
##     an injury roll with SHRAPNEL against it, and the piece is no longer
##     MINED. A model still standing may go on with the movement it has left
##     (an ordinary move stays open; a charge carries on along its route).
## - contact: the model's cylinder touches the piece's box (within
##   CONTACT_SLACK); pieces it already touches when a move starts, or has
##   passed without setting off, are not "moved into" again in that move.
## FLYING models are not covered (no unit in the game has FLYING yet).

## How close a base must come to a piece to be in contact, inches.
const CONTACT_SLACK: float = 0.05
## The largest footprint side a piece may have to be mined (Set Mine), inches.
const MAX_SIDE: float = 8.0
## Sampling step along a segment when looking for contact, inches.
const STEP: float = 0.1
## The keyword a model negates to pass mines (NEGATE MINED).
const MINED: StringName = &"mined"
## Context ids on a mine's injury roll: SHRAPNEL (BallisticBoxArmourAbility
## reads it) and the piece.
const SHRAPNEL: StringName = &"shrapnel"
const PIECE: StringName = &"mine_piece"
## OPTION_CHOICE codes for the defuse question.
const LEAVE: int = 0
const DEFUSE: int = 1


static func is_mined(state: GameState, piece_id: int) -> bool:
	return state.mines.has(piece_id)


## The gap between a cylinder at `at` (base centre) and `piece`'s box, inches.
static func gap(piece: TerrainPiece, at: Vector3, radius: float, height: float) -> float:
	var horizontal: float = maxf(
		PlanarGeometry.point_rect_signed_distance(Vector2(at.x, at.z), piece.footprint_center, piece.footprint_half_extents(), piece.rotation)
		- radius, 0.0
	)
	var vertical: float = maxf(maxf(piece.base_height - (at.y + height), at.y - piece.top_max()), 0.0)
	return sqrt(horizontal * horizontal + vertical * vertical)


static func touches(piece: TerrainPiece, at: Vector3, model: ModelState) -> bool:
	return gap(piece, at, model.base_radius_inches(), model.height_inches()) <= CONTACT_SLACK


## The MINED pieces `model` touches standing at `at`, by id.
static func touching(state: GameState, model: ModelState, at: Vector3) -> Array[int]:
	var result: Array[int] = []
	for piece: TerrainPiece in state.terrain:
		if is_mined(state, piece.id) and touches(piece, at, model):
			result.append(piece.id)
	return result


## Whether `piece`'s footprint is small enough to be mined (8" by 8").
static func small_enough(piece: TerrainPiece) -> bool:
	return piece.footprint_size.x <= MAX_SIDE + 0.001 and piece.footprint_size.y <= MAX_SIDE + 0.001


## The pieces `model` could mine now: in contact, small enough, not mined.
static func mineable_pieces(state: GameState, model: ModelState) -> Array[TerrainPiece]:
	var result: Array[TerrainPiece] = []
	for piece: TerrainPiece in state.terrain:
		if not is_mined(state, piece.id) and small_enough(piece) and touches(piece, model.position, model):
			result.append(piece)
	return result


## Set Mine succeeded: `piece_id` is MINED, set by `model`.
static func set_mine(state: GameState, model: ModelState, piece_id: int, events: Array[GameEvent]) -> void:
	state.mines[piece_id] = model.id
	events.append(GameEvent.new(GameEvent.Kind.MINE_SET, model.player, model.id, {"piece_id": piece_id}))


## Whether a mine goes off when `model` touches it (not with NEGATE MINED).
static func sets_off(state: GameState, model: ModelState) -> bool:
	return not Abilities.negates(state, model, MINED)


## The first point where `model`, moving from `from` to `to`, comes into
## contact with a MINED piece not in `ignore`: {"piece_id", "t" (0..1 along
## the way), "point"}; empty if it does not.
static func first_contact(state: GameState, model: ModelState, from: Vector3, to: Vector3, ignore: Array[int]) -> Dictionary:
	if state.mines.is_empty():
		return {}
	var pieces: Array[TerrainPiece] = []
	var reach: float = from.distance_to(to) + model.base_radius_inches() + model.height_inches() + CONTACT_SLACK
	for piece: TerrainPiece in state.terrain:
		if not is_mined(state, piece.id) or ignore.has(piece.id):
			continue
		# Cheap first: is the piece anywhere near the way?
		var apart: float = PlanarGeometry.point_rect_signed_distance(
			Vector2(from.x, from.z), piece.footprint_center, piece.footprint_half_extents(), piece.rotation
		)
		if apart > reach:
			continue
		pieces.append(piece)
	if pieces.is_empty():
		return {}
	var steps: int = maxi(1, ceili(from.distance_to(to) / STEP))
	for i: int in range(1, steps + 1):
		var t: float = float(i) / steps
		var point: Vector3 = from.lerp(to, t)
		for piece: TerrainPiece in pieces:
			if touches(piece, point, model):
				return {"piece_id": piece.id, "t": t, "point": point}
	return {}


## The first contact along a whole path (points, its start first), for the
## path preview: {"piece_id", "point"} or empty. Pieces touched at the start
## do not count.
static func first_contact_on_path(state: GameState, model: ModelState, path: Array[Vector3]) -> Dictionary:
	if path.size() < 2 or state.mines.is_empty():
		return {}
	var ignore: Array[int] = touching(state, model, path[0])
	for i: int in range(1, path.size()):
		var hit: Dictionary = first_contact(state, model, path[i - 1], path[i], ignore)
		if not hit.is_empty():
			return hit
	return {}


## `model`, moving (`staged`), has just come into contact with mined piece
## `piece_id`: defused, passed, or set off. Returns true if it waits for a
## roll or a decision (the move goes on from its callback), false if the
## move simply goes on.
static func on_contact(state: GameState, staged: StagedMove, piece_id: int, events: Array[GameEvent]) -> bool:
	var model: ModelState = state.get_model(staged.model_id)
	staged.mine_ignore.append(piece_id)
	if int(state.mines.get(piece_id, -1)) == model.id:
		_defused(state, model, piece_id, true, events)
		return false
	if model.has_ability(&"defuse_mine"):
		staged.mine_piece = piece_id
		staged.waiting = StagedMove.MINE_CHOICE
		var decision: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.OPTION_CHOICE, model.player,
			"Model %d touches mined piece %d: try to defuse the mine?" % [model.id, piece_id]
		)
		decision.model_id = model.id
		decision.options = [Vector2i(piece_id, DEFUSE), Vector2i(piece_id, LEAVE)] as Array[Vector2i]
		decision.option_labels = PackedStringArray(["Defuse the mine (risky roll)", "Leave it"])
		decision.on_choice = _on_choice
		TurnFlow.ask(state, decision, events)
		return true
	if not sets_off(state, model):
		return false
	detonate(state, staged, piece_id, events)
	return true


## Answers the defuse question.
static func _on_choice(state: GameState, option: Vector2i, events: Array[GameEvent]) -> void:
	var staged: StagedMove = state.resolution as StagedMove
	var model: ModelState = state.get_model(staged.model_id)
	if option.y == DEFUSE:
		staged.waiting = StagedMove.DEFUSE_ROLL
		var request: RollRequest = RollRequest.success(model.player, model.id, staged.action_id, true, "Defuse the mine")
		request.context = {PIECE: option.x}
		request.on_resolved = MoveExecution.on_roll
		RollPipeline.start(state, request, events)
		return
	staged.waiting = StagedMove.NOT_WAITING
	if sets_off(state, model):
		detonate(state, staged, option.x, events)
		return
	MoveExecution.go_on(state, events)


## The defuse roll's result: a success defuses the mine and the move goes
## on; a failure sets it off against the model (its activation ends).
static func on_defuse_roll(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var staged: StagedMove = state.resolution as StagedMove
	var model: ModelState = state.get_model(staged.model_id)
	if result.is_success():
		staged.waiting = StagedMove.NOT_WAITING
		_defused(state, model, staged.mine_piece, false, events)
		MoveExecution.go_on(state, events)
		return
	detonate(state, staged, staged.mine_piece, events)


static func _defused(state: GameState, model: ModelState, piece_id: int, automatic: bool, events: Array[GameEvent]) -> void:
	state.mines.erase(piece_id)
	events.append(GameEvent.new(GameEvent.Kind.MINE_DEFUSED, model.player, model.id, {"piece_id": piece_id, "automatic": automatic}))


## The mine of `piece_id` goes off against the moving model: it is no
## longer MINED, and the opponent makes an injury roll with SHRAPNEL.
static func detonate(state: GameState, staged: StagedMove, piece_id: int, events: Array[GameEvent]) -> void:
	var model: ModelState = state.get_model(staged.model_id)
	state.mines.erase(piece_id)
	staged.mine_piece = piece_id
	staged.waiting = StagedMove.MINE_INJURY
	events.append(GameEvent.new(GameEvent.Kind.MINE_DETONATED, model.player, model.id, {"piece_id": piece_id, "at": model.position}))
	var request: RollRequest = RollRequest.injury(1 - model.player, -1, model.id)
	request.label = "Injury roll (mine, SHRAPNEL)"
	request.context = {SHRAPNEL: true, PIECE: piece_id}
	request.on_resolved = MoveExecution.on_roll
	RollPipeline.start(state, request, events)


## After the mine's injury roll: SHRAPNEL's extra blood marker (unless the
## model negates it or is Out of Action).
static func after_injury(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var model: ModelState = state.get_model(result.request.target_id)
	if model == null or not model.on_table() or Abilities.negates(state, model, SHRAPNEL):
		return
	var shrapnel: Keyword = KeywordRegistry.standard().get_keyword(SHRAPNEL)
	shrapnel.react(state, result, null, events)
