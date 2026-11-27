class_name Blast
extends RefCounted
## The geometry of BLAST (X) (brief 014, rulings 2, 4 and 8): plain data in,
## lists out, worked out only for the one attack being made or previewed.
##
## - The point is on a floor; it sees from a spot EYE_HEIGHT above it (a
##   tiny sight cylinder there), to any part of a model's sight cylinder.
##   Models whose upright cylinder holds that spot (the chosen target, whose
##   base centre the point is) do not block it and are always seen.
## - Distances are 3D, from the point to the nearest part of a model's
##   upright cylinder (edge to point), as range and the 1" zone are.
## - A model within X" that the point sees is hit, friend or foe, the
##   attacker too; and every model of the attacker's side within 1" of a hit
##   enemy model. In order of distance from the point (then by id).

## How far above its floor the point sees from, inches (ruling 4).
const EYE_HEIGHT: float = 0.1
## The size of the sight cylinder at the point, inches: small enough to be
## a point, large enough for the sight search's geometry.
const POINT_SIZE: float = 0.01
## How far the point may be from a floor's height and still be on it.
const FLOOR_TOLERANCE: float = 0.05
## Distance slack: a model exactly at the radius is within it.
const SLACK: float = 0.0001


## From the point to the nearest part of `model`'s cylinder, inches (0 inside it).
static func distance_to(model: ModelState, point: Vector3) -> float:
	return MeleeZone.cylinder_gap(model.position, model.base_radius_inches(), model.height_inches(), point, 0.0, 0.0)


## The spot the point sees from.
static func eye(point: Vector3) -> Vector3:
	return point + Vector3.UP * EYE_HEIGHT


## The ids of the models on the table whose cylinder holds the point's eye.
static func holding(state: GameState, point: Vector3) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	var spot: Vector3 = eye(point)
	for model: ModelState in state.models:
		if model.on_table() and distance_to(model, spot) <= 0.0:
			result.append(model.id)
	return result


## Whether the point sees `model` (ruling 4).
static func sees(state: GameState, point: Vector3, model: ModelState) -> bool:
	return _sees(state, point, model, holding(state, point))


## sees(), with holding() for the point worked out once.
static func _sees(state: GameState, point: Vector3, model: ModelState, held: PackedInt32Array) -> bool:
	if held.has(model.id):
		return true
	var ignored: PackedInt32Array = held.duplicate()
	ignored.append(model.id)
	var from: SightCylinder = SightCylinder.new(eye(point), Vector3.UP, POINT_SIZE, POINT_SIZE)
	return state.rules.sight.check_between(state, from, SightCylinder.for_model(state, model), ignored).visible


## The ids of the models a blast of `radius` at `point` hits, for an attack
## by `attacker_player`'s side (ruling 4), nearest first.
static func hits(state: GameState, point: Vector3, radius: float, attacker_player: int) -> Array[int]:
	var held: PackedInt32Array = holding(state, point)
	var hit: Array[ModelState] = []
	for model: ModelState in state.models:
		# Cheap first: the distance; the sight search only for those within it.
		if model.on_table() and distance_to(model, point) <= radius + SLACK and _sees(state, point, model, held):
			hit.append(model)
	var friends: Array[ModelState] = []
	for model: ModelState in state.models:
		if not model.on_table() or model.player != attacker_player or hit.has(model):
			continue
		for other: ModelState in hit:
			if other.player != attacker_player and MeleeZone.is_within(MeleeZone.gap(model, other)):
				friends.append(model)
				break
	hit.append_array(friends)
	hit.sort_custom(func(a: ModelState, b: ModelState) -> bool:
		var da: float = distance_to(a, point)
		var db: float = distance_to(b, point)
		return da < db if not is_equal_approx(da, db) else a.id < b.id
	)
	var ids: Array[int] = []
	for model: ModelState in hit:
		ids.append(model.id)
	return ids


## Why `point` is not on a floor of the table, or "".
static func floor_error(state: GameState, point: Vector3) -> String:
	if state.height_field().surfaces_matching(Vector2(point.x, point.z), point.y, FLOOR_TOLERANCE).is_empty():
		return "That point is not on a floor of the table."
	return ""


## Where a point moved to (x, z) lands (ruling 8): kept on the table (it
## stops at the edge), on the highest floor there.
static func landing(state: GameState, to: Vector3) -> Vector3:
	var p: Vector2 = Vector2(clampf(to.x, 0.0, state.table_width), clampf(to.z, 0.0, state.table_depth))
	var field: HeightField = state.height_field()
	var floors: PackedInt32Array = field.surfaces_at(p)
	var y: float = 0.0
	if not floors.is_empty():
		y = field.surface_height(floors[floors.size() - 1], p)
	return Vector3(p.x, y, p.y)
