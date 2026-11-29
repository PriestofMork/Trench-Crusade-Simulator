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
## SCATTER: how far a chosen spot may be off the exact distance, inches, and
## how many directions are tried to find out whether any spot is possible.
const SCATTER_TOLERANCE: float = 0.05
const SCATTER_DIRECTIONS: int = 72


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


## The melee `target` is in (ids, `target` first): it, the enemies within
## 1" of it, the enemies within 1" of those, and so on. Empty if it is not
## in melee. A blast that hits `target` hits all of them as well as its area.
static func melee_of(state: GameState, target: ModelState) -> Array[int]:
	var ids: Array[int] = []
	if target == null or not target.on_table() or not MeleeZone.in_melee(state, target):
		return ids
	ids.append(target.id)
	var k: int = 0
	while k < ids.size():
		for other: ModelState in MeleeZone.enemies_within(state, state.get_model(ids[k])):
			if not ids.has(other.id):
				ids.append(other.id)
		k += 1
	return ids


## Why `point` is not on a floor of the table, or "".
static func floor_error(state: GameState, point: Vector3) -> String:
	if state.height_field().surfaces_matching(Vector2(point.x, point.z), point.y, FLOOR_TOLERANCE).is_empty():
		return "That point is not on a floor of the table."
	return ""


## Whether a point at `a` and one at `b` see each other (each from
## EYE_HEIGHT above it; models holding either point do not block).
static func points_see(state: GameState, a: Vector3, b: Vector3) -> bool:
	var ignored: PackedInt32Array = holding(state, a)
	for id: int in holding(state, b):
		if not ignored.has(id):
			ignored.append(id)
	var from: SightCylinder = SightCylinder.new(eye(a), Vector3.UP, POINT_SIZE, POINT_SIZE)
	var to: SightCylinder = SightCylinder.new(eye(b), Vector3.UP, POINT_SIZE, POINT_SIZE)
	return state.rules.sight.check_between(state, from, to, ignored).visible


## Why a scatter of exactly `distance` inches from `from` may not end at
## `point` (ruling 8, the published rule): it must be that far across the
## table (within SCATTER_TOLERANCE), on the table, and the spot it lands on
## (landing()) must have line of sight to `from`. "" if it may.
static func scatter_error(state: GameState, from: Vector3, distance: float, point: Vector3) -> String:
	var moved: float = Vector2(point.x, point.z).distance_to(Vector2(from.x, from.z))
	if absf(moved - distance) > SCATTER_TOLERANCE:
		return "The point must move exactly %s\" (this is %.1f\")." % [str(distance), moved]
	if point.x < 0.0 or point.z < 0.0 or point.x > state.table_width or point.z > state.table_depth:
		return "That spot is off the table."
	if not points_see(state, landing(state, point), from):
		return "That spot has no line of sight to the original target point."
	return ""


## The spots exactly `distance` from `from` in SCATTER_DIRECTIONS directions
## (landed on their floors; off-table ones kept as they are, for drawing).
static func scatter_ring(state: GameState, from: Vector3, distance: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for k: int in SCATTER_DIRECTIONS:
		var angle: float = TAU * k / SCATTER_DIRECTIONS
		var p: Vector3 = from + Vector3(cos(angle), 0.0, sin(angle)) * distance
		var on_table: bool = p.x >= 0.0 and p.z >= 0.0 and p.x <= state.table_width and p.z <= state.table_depth
		result.append(landing(state, p) if on_table else p)
	return result


## Whether some spot exactly `distance` from `from` is a legal scatter
## (tried in SCATTER_DIRECTIONS directions; stops at the first one found).
static func any_scatter_spot(state: GameState, from: Vector3, distance: float) -> bool:
	for spot: Vector3 in scatter_ring(state, from, distance):
		if scatter_error(state, from, distance, spot) == "":
			return true
	return false


## Where a point moved to (x, z) lands (ruling 8): on the highest floor
## there (kept on the table).
static func landing(state: GameState, to: Vector3) -> Vector3:
	var p: Vector2 = Vector2(clampf(to.x, 0.0, state.table_width), clampf(to.z, 0.0, state.table_depth))
	var field: HeightField = state.height_field()
	var floors: PackedInt32Array = field.surfaces_at(p)
	var y: float = 0.0
	if not floors.is_empty():
		y = field.surface_height(floors[floors.size() - 1], p)
	return Vector3(p.x, y, p.y)
