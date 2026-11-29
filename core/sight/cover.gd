class_name Cover
extends RefCounted
## Cover and the defended obstacle as queries (docs/rules/attacks.md, "Cover"
## and "Defended obstacle"; ruling 6 of brief 009). Plain data in, answer
## out; asked only for the attack being made (or previewed).
##
## A piece can cover `target` against `attacker` when:
## 1. it is at least MIN_HEIGHT high and wide enough for the target's base
##    (TerrainPiece.covers_base()), and the target is within 1" of it (edge
##    to edge in 3D, its upright cylinder against the piece's box);
## 2. it is at least partly between them: seen from above, its footprint
##    overlaps the hull of the two base circles.
## The target is in cover when some piece can cover it and the attacker
## cannot see every sample point on its base (Sight.sees_whole_base()). A
## defended obstacle is a piece that can cover the target (no sight test).
## Models never give cover, and neither does a piece the target or the
## attacker stands on (its floor is not between them; a reading of the rule,
## see the brief 009 report).

## Pieces lower than this give no cover, inches.
const MIN_HEIGHT: float = 0.5
## The target must be within this of the piece, inches.
const DISTANCE: float = 1.0
## Points per base circle in the hull between two bases.
const HULL_POINTS: int = 16
const EPSILON: float = 0.0001
## A model stands on a piece whose top is this close to its underside, inches.
const STANDING_SLACK: float = 0.05


## Whether `target` is in cover from `attacker`.
static func in_cover(state: GameState, attacker: ModelState, target: ModelState) -> bool:
	if covering_pieces(state, attacker, target).is_empty():
		return false
	return not state.rules.sight.sees_whole_base(state, attacker, target)


## Whether `target` is behind a defended obstacle against `attacker`.
static func behind_obstacle(state: GameState, attacker: ModelState, target: ModelState) -> bool:
	return not covering_pieces(state, attacker, target).is_empty()


## The pieces that meet conditions 1 and 2 for `target` against `attacker`.
static func covering_pieces(state: GameState, attacker: ModelState, target: ModelState) -> Array[TerrainPiece]:
	var result: Array[TerrainPiece] = []
	if attacker == null or target == null:
		return result
	var hull: PackedVector2Array = PackedVector2Array()
	for piece: TerrainPiece in state.terrain:
		if piece.height < MIN_HEIGHT - EPSILON or not piece.covers_base(target.base_mm):
			continue
		if stands_on(piece, target) or stands_on(piece, attacker):
			continue
		if not Within.inches(piece_gap(piece, target), DISTANCE):
			continue
		if hull.is_empty():
			hull = bases_hull(attacker, target)
		if convex_overlap(hull, PlanarGeometry.rect_polygon(piece.footprint_center, piece.footprint_half_extents(), piece.rotation)):
			result.append(piece)
	return result


## Whether `model` stands on `piece`: its base overlaps the footprint and
## its underside is on the piece's top there.
static func stands_on(piece: TerrainPiece, model: ModelState) -> bool:
	var centre: Vector2 = Vector2(model.position.x, model.position.z)
	var inside: float = PlanarGeometry.point_rect_signed_distance(
		centre, piece.footprint_center, piece.footprint_half_extents(), piece.rotation
	)
	if inside >= model.base_radius_inches() - EPSILON:
		return false
	var top: float = clampf(piece.top_plane_at(centre), piece.base_height, piece.top_max())
	return absf(top - model.position.y) <= STANDING_SLACK


## The distance from `model`'s upright cylinder to `piece`'s box (edge to
## edge in 3D); 0 if they touch or overlap.
static func piece_gap(piece: TerrainPiece, model: ModelState) -> float:
	var centre: Vector2 = Vector2(model.position.x, model.position.z)
	var horizontal: float = maxf(
		PlanarGeometry.point_rect_signed_distance(centre, piece.footprint_center, piece.footprint_half_extents(), piece.rotation)
		- model.base_radius_inches(), 0.0
	)
	var bottom: float = model.position.y
	var top: float = bottom + model.height_inches()
	var vertical: float = maxf(maxf(piece.base_height - top, bottom - piece.top_max()), 0.0)
	return sqrt(horizontal * horizontal + vertical * vertical)


## The convex hull of the two base circles seen from above.
static func bases_hull(a: ModelState, b: ModelState) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for model: ModelState in [a, b]:
		var centre: Vector2 = Vector2(model.position.x, model.position.z)
		var radius: float = model.base_radius_inches()
		for k: int in HULL_POINTS:
			var angle: float = TAU * k / HULL_POINTS
			points.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	return Geometry2D.convex_hull(points)


## Whether two convex polygons overlap (more than touch): no edge normal of
## either separates them.
static func convex_overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for polygon: PackedVector2Array in [a, b]:
		var n: int = polygon.size()
		for i: int in n:
			var edge: Vector2 = polygon[(i + 1) % n] - polygon[i]
			var normal: Vector2 = Vector2(-edge.y, edge.x)
			if normal.length_squared() < 1e-18:
				continue
			var range_a: Vector2 = _project(a, normal)
			var range_b: Vector2 = _project(b, normal)
			if range_a.y <= range_b.x + EPSILON or range_b.y <= range_a.x + EPSILON:
				return false
	return true


static func _project(polygon: PackedVector2Array, axis: Vector2) -> Vector2:
	var low: float = INF
	var high: float = -INF
	var length: float = axis.length()
	for point: Vector2 in polygon:
		var value: float = point.dot(axis) / length
		low = minf(low, value)
		high = maxf(high, value)
	return Vector2(low, high)
