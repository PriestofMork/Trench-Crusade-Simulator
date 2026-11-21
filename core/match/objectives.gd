class_name Objectives
extends RefCounted
## Objective control (ruling 4 of brief 012; docs/rules/scenarios.md, Claim
## No Man's Land): a player controls an objective (its terrain pieces) with
## more models on, in or within 1" of it than the opponent; if only one
## player has models on the piece itself, that player controls it. Down
## models count; Out of Action models do not; a tie controls nothing.
## - "On the piece": the model stands on its top, or on a floor that is one
##   of its pieces (a ruin's floor), seen by the height field.
## - "Within 1"": edge to edge from the model's cylinder to the piece's
##   shape, in 3D. A ramp is measured as its bounding box (good enough for
##   play: its top is at most its height above the box's lower edge).

const DISTANCE: float = 1.0
const EPSILON: float = 0.0001


## The player who controls the objective made of `piece_ids`, or -1.
static func controller(state: GameState, piece_ids: PackedInt32Array) -> int:
	var counts: Dictionary = count(state, piece_ids)
	var on: Array = counts["on"]
	var near: Array = counts["near"]
	if int(on[0]) > 0 and int(on[1]) == 0:
		return 0
	if int(on[1]) > 0 and int(on[0]) == 0:
		return 1
	if int(near[0]) > int(near[1]):
		return 0
	if int(near[1]) > int(near[0]):
		return 1
	return -1


## Per player, how many models are on the objective ("on") and on, in or
## within 1" of it ("near", which includes "on").
static func count(state: GameState, piece_ids: PackedInt32Array) -> Dictionary:
	var on: Array[int] = [0, 0]
	var near: Array[int] = [0, 0]
	var pieces: Array[TerrainPiece] = []
	for piece: TerrainPiece in state.terrain:
		if piece_ids.has(piece.id):
			pieces.append(piece)
	for model: ModelState in state.models_on_table():
		if is_on(state, model, piece_ids):
			on[model.player] += 1
			near[model.player] += 1
			continue
		for piece: TerrainPiece in pieces:
			if gap(model, piece) <= DISTANCE + EPSILON:
				near[model.player] += 1
				break
	return {"on": on, "near": near}


## Whether `model` stands on one of the pieces (its top, or a floor that is one of them).
static func is_on(state: GameState, model: ModelState, piece_ids: PackedInt32Array) -> bool:
	var field: HeightField = state.height_field()
	for surface: int in field.surfaces_matching(Vector2(model.position.x, model.position.z), model.position.y):
		if piece_ids.has(field.surface_piece_id(surface)):
			return true
	return false


## The shortest distance from `model`'s cylinder to the piece's shape, in 3D;
## 0 when they touch or overlap.
static func gap(model: ModelState, piece: TerrainPiece) -> float:
	var d: Vector2 = Vector2(model.position.x, model.position.z) - piece.footprint_center
	var x_axis: Vector2 = piece.local_x_axis()
	var z_axis: Vector2 = Vector2(-x_axis.y, x_axis.x)
	var local: Vector2 = Vector2(absf(d.dot(x_axis)), absf(d.dot(z_axis)))
	var outside: Vector2 = (local - piece.footprint_half_extents()).max(Vector2.ZERO)
	var horizontal: float = maxf(outside.length() - model.base_radius_inches(), 0.0)
	var bottom: float = model.position.y
	var top: float = bottom + model.height_inches()
	var vertical: float = maxf(maxf(piece.base_height - top, bottom - piece.top_max()), 0.0)
	return sqrt(horizontal * horizontal + vertical * vertical)
