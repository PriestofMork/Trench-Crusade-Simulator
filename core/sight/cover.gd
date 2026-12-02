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
## The shaped ground (brief 021) covers like a piece where it rises MIN_HEIGHT
## above the ground the target stands on (ground_covers()).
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
	if not behind_obstacle(state, attacker, target):
		return false
	return not state.rules.sight.sees_whole_base(state, attacker, target)


## Whether `target` is behind a defended obstacle against `attacker`.
static func behind_obstacle(state: GameState, attacker: ModelState, target: ModelState) -> bool:
	return not covering_pieces(state, attacker, target).is_empty() or ground_covers(state, attacker, target)


## Whether the ground meets conditions 1 and 2 for `target` against
## `attacker`: within 1" of it and between the two bases it rises at least
## MIN_HEIGHT above the plane of the ground under the target. So the slope it
## stands on does not count; a trench wall or a bank beside it does.
static func ground_covers(state: GameState, attacker: ModelState, target: ModelState) -> bool:
	var ground: Ground = state.ground
	if ground == null or attacker == null or target == null:
		return false
	var p: Vector2 = Vector2(target.position.x, target.position.z)
	var radius: float = target.base_radius_inches()
	var reach: float = radius + DISTANCE
	var grow: Vector2 = Vector2(reach, reach)
	if ground.is_flat_box(p - grow, p + grow):
		return false
	var up: Vector3 = state.height_field().floor_up_at(target.position, radius)
	var gradient: Vector2 = Vector2(-up.x, -up.z) / up.y
	var y: float = target.position.y
	var hull: PackedVector2Array = bases_hull(attacker, target)
	for wall: Ground.Wall in ground.walls_near(p, p, reach):
		var t: float = wall.along(p)
		for k: float in [t, 0.0, 0.5, 1.0]:
			var q: Vector2 = wall.a.lerp(wall.b, k)
			if not Within.inches(p.distance_to(q) - radius, DISTANCE) or (p - q).dot(wall.high) > 0.0:
				continue
			if wall.top_at(k) - y - gradient.dot(q - p) >= MIN_HEIGHT - EPSILON and Geometry2D.is_point_in_polygon(q, hull):
				return true
	for iz: int in range(maxi(ceili((p.y - reach) / Ground.CELL), 0), mini(floori((p.y + reach) / Ground.CELL), ground.cells_z) + 1):
		for ix: int in range(maxi(ceili((p.x - reach) / Ground.CELL), 0), mini(floori((p.x + reach) / Ground.CELL), ground.cells_x) + 1):
			var q: Vector2 = Vector2(ix, iz) * Ground.CELL
			if ground.corner_height(ix, iz) - y - gradient.dot(q - p) < MIN_HEIGHT - EPSILON:
				continue
			if Within.inches(p.distance_to(q) - radius, DISTANCE) and Geometry2D.is_point_in_polygon(q, hull):
				return true
	return false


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
