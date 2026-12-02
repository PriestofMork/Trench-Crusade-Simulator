class_name HeightField
extends RefCounted
## The table as layers of floors, built from the terrain data. See
## docs/rules/terrain.md, "Where a model can be".
##
## A *surface* is one floor: the tabletop, or the top of a piece that has a
## floor (not impassable, not steeper than the steep angle). Each is a plane over
## a convex footprint. Surfaces can lie over each other (a bridge over the
## table), so a position is a table point plus the surface it is on.
##
## A grid over the table (CELL_SIZE, the reach field's cell size) lists, for each
## cell, the surfaces that may be there; the floors at a point are then worked
## out exactly from those, so every test here is exact geometry, not sampled.
##
## Terrain only: other models and the 1" rule are added by MoveLegality.
##
## Two position tests:
## - passable(): the base centre is over the surface, the base is on the table,
##   and it does not overlap terrain higher than its floor. Moves pass through
##   these.
## - stoppable(): passable, at least half the base area is over the surface,
##   and there is headroom for the model's cylinder. Moves end on these (if no
##   other base is in the way).
##
## The floor is the whole level surface, not one piece (terrain.md, "Where the
## move ends"). Two surfaces *join* where their footprints meet and their
## heights there agree within TOLERANCE (a row of sandbags, a platform made of
## boxes, a ramp meeting a platform at its top, a ramp's foot and the table).
## Joined surfaces in the same plane form a *level group*: walks cross between
## them as if they were one surface, and they are one obstacle for the low
## obstacle surcharge. Support counts the area over the model's level group and
## over the floors directly joined to it near the seam; lower ground never counts.
##
## "Higher than its floor" is measured against the floor's own plane, so on a
## ramp the base may dip into the ramp uphill. A walkable top that rises from
## at or below the floor at the base centre (the foot of a ramp, the top of a
## ramp meeting a platform) is the floor continuing, not an obstacle.

const CELL_SIZE: float = 0.25
## Heights closer than this are the same level, inches.
const TOLERANCE: float = 0.01
## Slack for "the centre is over the surface", so a centre placed on an edge by
## a computation counts as on it.
const EDGE_SLACK: float = 0.001
const EPSILON: float = 0.0001
## Point queries only look at terrain within this of the query's grid cell.
## It covers the largest base radius plus NEAR_CAP, so values from
## clearance(), stand_value() and visible_value() are exact up to NEAR_CAP.
const NEAR_DISTANCE: float = 3.6
const NEAR_CAP: float = 2.0
## Support needed to stop: half the base area.
const SUPPORT_TO_STOP: float = 0.5
## Ledge queries: how far apart edge points are sampled, and how far beyond
## the edge the floor below is looked for.
const LEDGE_STEP: float = 0.05
const LEDGE_PROBE: float = 0.02
## Shaped ground and a piece's top this close in height hold a base up together.
const LEVEL_REACH: float = 0.1
## An upright piece on a slope may hang this far above the ground at its
## downhill side and still count as standing on it.
const GROUND_GAP: float = 0.5
## Index of the tabletop in `surfaces`.
const TABLE: int = 0


## One floor: a plane over a convex footprint.
class Surface:
	extends RefCounted
	var index: int
	## null for the tabletop.
	var piece: TerrainPiece
	var polygon: PackedVector2Array
	var shape: ConvexShape
	## The plane: height(q) = height_at_origin + gradient.dot(q).
	var height_at_origin: float
	var gradient: Vector2
	var slope_degrees: float
	var bounds_min: Vector2
	var bounds_max: Vector2
	## Height paid to stop on it if it is a low obstacle, else 0.
	var low_obstacle_height: float = 0.0

	func height_at(p: Vector2) -> float:
		return height_at_origin + gradient.dot(p)

	func piece_id() -> int:
		return -1 if piece == null else piece.id

	func is_table() -> bool:
		return piece == null


## The shaped ground (brief 021) as the TABLE surface: one height per point of
## the table, but not one plane, and cut by the ground's walls.
class GroundSurface:
	extends Surface
	var ground: Ground

	func height_at(p: Vector2) -> float:
		return ground.height_at(p)


## One terrain piece as a solid.
class Solid:
	extends RefCounted
	var piece: TerrainPiece
	var polygon: PackedVector2Array
	var shape: ConvexShape
	var bottom: float
	var top_at_origin: float
	var top_gradient: Vector2
	## Whether its top is a floor.
	var walkable: bool
	var bounds_min: Vector2
	var bounds_max: Vector2

	func top_at(p: Vector2) -> float:
		return top_at_origin + top_gradient.dot(p)


## Where one solid is in the way of a base on one surface: the part of its
## footprint where it fills the layer just above that surface's plane.
class Obstacle:
	extends RefCounted
	var solid: Solid
	var solid_index: int
	var polygon: PackedVector2Array
	var shape: ConvexShape
	## Bounding circle of the polygon, for quick rejects.
	var center: Vector2
	var reach: float
	var bounds_min: Vector2
	var bounds_max: Vector2
	## For a walkable top: the obstacle only counts where
	## exempt_normal.dot(p) + exempt_offset > 0 (its top is above the floor at
	## the base centre p). Elsewhere it is the floor continuing.
	var can_be_exempt: bool = false
	var exempt_normal: Vector2
	var exempt_offset: float
	## Whether counts_at() depends on the ground's height (GroundObstacle).
	var on_ground: bool = false

	func counts_at(p: Vector2) -> bool:
		return not can_be_exempt or exempt_normal.dot(p) + exempt_offset > 0.0


## A solid on ground that is not flat around it: in the way of a base at p if
## it fills some of the layer above the ground there. A walkable top that is no
## higher than the ground at p is the floor continuing.
class GroundObstacle:
	extends Obstacle
	var ground: Ground
	var layer: float
	var top_low: float
	var top_high: float

	func counts_at(p: Vector2) -> bool:
		var floor_height: float = ground.height_at(p)
		if solid.bottom >= floor_height + layer:
			return false
		var top: float = clampf(solid.top_at(p), top_low, top_high) if solid.walkable else top_high
		return top > floor_height + TOLERANCE


## A floor at a point, as listed per cell.
class Floor:
	extends RefCounted
	var surface: int
	var height: float
	var slope_degrees: float
	## -1 for the tabletop.
	var piece_id: int


var table_width: float
var table_depth: float
## The shaped ground, or null for a flat table.
var ground: Ground = null
## Per surface: the ground may rise above it or lie level with it somewhere
## a base on it could reach.
var _near_ground: PackedByteArray = PackedByteArray()
var surfaces: Array[Surface] = []
var solids: Array[Solid] = []
var cells_x: int
var cells_z: int

## For each surface, the obstacles for passing (the layer just above the
## floor), as a Dictionary[int, Obstacle] from solid index, in index order.
## Only solids within OBSTACLE_REACH of the surface are listed.
var _passing: Array = []
## Model height -> per surface obstacles for headroom. Filled on first use,
## possibly from worker threads, so only under _headroom_lock.
var _headroom_cache: Dictionary = {}
var _headroom_lock: Mutex = Mutex.new()
## Per surface, the surfaces it joins.
var _joins: Array[PackedInt32Array] = []
## Per surface, its level group (an index into _group_members).
var _level_group: PackedInt32Array = PackedInt32Array()
var _group_members: Array[PackedInt32Array] = []
## Per surface, the floor that supports a base there, as non-overlapping convex
## shapes (one array shared by the surfaces of a level group).
var _support_shapes: Array = []
## Per level group, its outline without the seams (see _build_group_outlines()).
var _group_outlines: Array[PackedVector2Array] = []
## (a * surface count + b) -> where surfaces a and b join.
var _join_regions: Dictionary[int, PackedVector2Array] = {}
## Piece id -> surface index.
var _surface_of_piece: Dictionary[int, int] = {}
## How far around a seam a joined floor of another plane counts as support:
## more than the largest base radius.
const SUPPORT_REACH: float = 1.5
## A surface only lists obstacles for solids whose bounds come within this of
## its own: no query on it can be changed by one further away. The furthest
## look is stand_value() for a base just beyond a seam's support (SUPPORT_REACH
## plus a radius off the surface), where an obstacle within a radius plus the
## value (at most another radius) still counts: SUPPORT_REACH plus three of the
## largest base radius (NEAR_DISTANCE - NEAR_CAP), with some slack.
const OBSTACLE_REACH: float = SUPPORT_REACH + 3.0 * (NEAR_DISTANCE - NEAR_CAP) + 0.1
## Size of the coarse grid over bounds used to find pieces near each other.
const BUCKET_SIZE: float = 4.0
## Bounds closer than this may touch (for the pure rejects before clipping).
const BOUNDS_SLACK: float = 0.01
## Size of the squares _add_disjoint() files pieces by.
const PIECE_BUCKET: float = 2.0

## Coarse grid over the table: per bucket, the surfaces and the solids whose
## bounds reach it (pieces off the table go in the edge buckets).
var _buckets_x: int
var _buckets_z: int
var _surface_buckets: Array[PackedInt32Array] = []
var _solid_buckets: Array[PackedInt32Array] = []

## Per cell, the surfaces and the solids whose footprint may reach it.
var _cell_surfaces: Array[PackedInt32Array] = []
var _cell_solids: Array[PackedInt32Array] = []
## Per cell, the solids within NEAR_DISTANCE of it.
var _near_solids: Array[PackedInt32Array] = []


func _init(state: GameState) -> void:
	table_width = state.table_width
	table_depth = state.table_depth
	ground = state.ground
	var table: Surface = Surface.new()
	if ground != null:
		table = GroundSurface.new()
		(table as GroundSurface).ground = ground
	table.index = TABLE
	table.polygon = PackedVector2Array([
		Vector2(0, 0), Vector2(table_width, 0), Vector2(table_width, table_depth), Vector2(0, table_depth)
	])
	table.shape = ConvexShape.from_polygon(table.polygon)
	table.height_at_origin = 0.0
	table.gradient = Vector2.ZERO
	table.bounds_min = Vector2.ZERO
	table.bounds_max = Vector2(table_width, table_depth)
	surfaces.append(table)
	for piece: TerrainPiece in state.terrain:
		var solid: Solid = Solid.new()
		solid.piece = piece
		solid.polygon = PlanarGeometry.rect_polygon(
			piece.footprint_center, piece.footprint_half_extents(), piece.rotation
		)
		solid.shape = ConvexShape.from_polygon(solid.polygon)
		solid.bottom = piece.base_height
		solid.top_gradient = piece.top_gradient()
		solid.top_at_origin = piece.top_at_center() - solid.top_gradient.dot(piece.footprint_center)
		solid.walkable = piece.has_floor()
		var bounds: PackedVector2Array = _around(solid.polygon, 0.0)
		solid.bounds_min = bounds[0]
		solid.bounds_max = bounds[1]
		solids.append(solid)
		if not solid.walkable:
			continue
		var surface: Surface = Surface.new()
		surface.index = surfaces.size()
		surface.piece = piece
		surface.polygon = solid.polygon
		surface.shape = solid.shape
		surface.height_at_origin = solid.top_at_origin
		surface.gradient = solid.top_gradient
		surface.slope_degrees = piece.slope_degrees()
		surface.bounds_min = solid.bounds_min
		surface.bounds_max = solid.bounds_max
		surfaces.append(surface)
	_build_buckets()
	if ground != null:
		_find_near_ground()
	var plane_memo: Dictionary = {}
	for surface: Surface in surfaces:
		_passing.append(_obstacles_for(surface, TOLERANCE, plane_memo))
		surface.low_obstacle_height = _low_obstacle_height(surface)
		_surface_of_piece[surface.piece_id()] = surface.index
	_build_joins()
	_build_group_outlines()
	var group_support: Dictionary[int, Array] = {}
	for surface: Surface in surfaces:
		var group: int = _level_group[surface.index]
		if not group_support.has(group):
			group_support[group] = _build_support(surface.index)
		_support_shapes.append(group_support[group])
	_build_cells()


func surface_count() -> int:
	return surfaces.size()


func surface_height(surface: int, p: Vector2) -> float:
	return surfaces[surface].height_at(p)


## The point `at` of the straight line from u to v, put on the shaped ground
## if both ends are on it and no wall is crossed (a walk along it), else as it is.
func on_way(u: Vector3, v: Vector3, at: Vector3) -> Vector3:
	if ground == null:
		return at
	var a: Vector2 = Vector2(u.x, u.z)
	var b: Vector2 = Vector2(v.x, v.z)
	if absf(ground.height_at(a) - u.y) > STANDING_TOLERANCE or absf(ground.height_at(b) - v.y) > STANDING_TOLERANCE:
		return at
	if ground.is_flat_box(a.min(b), a.max(b)) or not ground.crossings(a, b).is_empty():
		return at
	return Vector3(at.x, ground.height_at(Vector2(at.x, at.z)), at.z)


## Piece id of a surface, -1 for the tabletop.
func surface_piece_id(surface: int) -> int:
	return surfaces[surface].piece_id()


## Whether the surface is the top of a low obstacle.
func is_low_obstacle(surface: int) -> bool:
	return surfaces[surface].low_obstacle_height > 0.0


## What a move ending on `surface` pays on top of its path for stopping on a
## low obstacle: its height, unless the move started on that same piece.
## Adjoining low obstacles of the same height (a row of sandbags) are one
## obstacle: starting on any of them waives it.
func stop_surcharge(surface: int, start_piece_ids: PackedInt32Array) -> float:
	var s: Surface = surfaces[surface]
	if s.low_obstacle_height <= 0.0:
		return 0.0
	for piece_id: int in start_piece_ids:
		if _surface_of_piece.has(piece_id) and same_level(_surface_of_piece[piece_id], surface):
			return 0.0
	return s.low_obstacle_height


## Whether two surfaces are in one level group (joined, in the same plane).
func same_level(a: int, b: int) -> bool:
	return _level_group[a] == _level_group[b]


## The surfaces in a surface's level group (itself included).
func level_members(surface: int) -> PackedInt32Array:
	return _group_members[_level_group[surface]]


## The surfaces a surface joins.
func joined_surfaces(surface: int) -> PackedInt32Array:
	return _joins[surface]


## The surfaces that are a floor at p: p is over the surface's footprint and
## nothing fills the layer just above it there. Lowest first.
func surfaces_at(p: Vector2) -> PackedInt32Array:
	var cell: int = _cell_at(p)
	var candidates: PackedInt32Array = _cell_surfaces[cell]
	var result: PackedInt32Array = PackedInt32Array()
	if _cell_solids[cell].is_empty():
		# Only the tabletop near here, with nothing on it.
		if (
			p.x >= -EDGE_SLACK and p.y >= -EDGE_SLACK
			and p.x <= table_width + EDGE_SLACK and p.y <= table_depth + EDGE_SLACK
		):
			result.append(TABLE)
		return result
	for index: int in candidates:
		var surface: Surface = surfaces[index]
		if surface.shape.signed_distance(p) > EDGE_SLACK:
			continue
		if _is_covered(surface, p):
			continue
		if ground != null and index != TABLE and _ground_covers(surface, p):
			continue
		result.append(index)
	return _sorted_by_height(result, p)


## Whether `surface` is a floor at p (the same test as surfaces_at()).
func is_floor(p: Vector2, surface: int) -> bool:
	var s: Surface = surfaces[surface]
	if s.shape.signed_distance(p) > EDGE_SLACK:
		return false
	if ground != null and surface != TABLE and _ground_covers(s, p):
		return false
	return not _is_covered(s, p)


## Signed distance from p to the part of `surface` that can be seen from above
## nearby: its footprint, less where terrain fills the layer above it. Positive
## outside. For clipping what is drawn on the surface. Values below -cap may
## be returned as -cap.
func visible_value(p: Vector2, surface: int, cap: float = NEAR_CAP) -> float:
	cap = minf(cap, NEAR_CAP)
	var best: float = maxf(surfaces[surface].shape.signed_distance(p), -cap)
	return _uncovered(p, surface, best)


## visible_value() for a whole level surface: its pieces together, so the
## seams between them are inside, not edges.
func level_visible_value(p: Vector2, surface: int, cap: float = NEAR_CAP) -> float:
	cap = minf(cap, NEAR_CAP)
	var members: PackedInt32Array = level_members(surface)
	if members.size() == 1:
		return visible_value(p, surface, cap)
	var inside: bool = false
	var outside: float = INF
	for member: int in members:
		var d: float = surfaces[member].shape.signed_distance(p)
		if d <= 0.0:
			inside = true
		outside = minf(outside, d)
	var best: float = outside
	if inside:
		# Distance to the outline of the whole surface, seams left out.
		best = -cap
		var outline: PackedVector2Array = _group_outlines[_level_group[surface]]
		for k: int in range(0, outline.size(), 2):
			best = maxf(best, -PlanarGeometry.point_segment_distance(p, outline[k], outline[k + 1]))
	best = maxf(best, -cap)
	for member: int in members:
		best = _uncovered(p, member, best)
	return best


## Raises `best` to positive inside terrain that covers `surface` at p.
func _uncovered(p: Vector2, surface: int, best: float) -> float:
	var by_solid: Dictionary[int, Obstacle] = _passing[surface]
	for index: int in _near_solids[_cell_at(p)]:
		var obstacle: Obstacle = by_solid.get(index)
		if obstacle == null or p.distance_to(obstacle.center) - obstacle.reach >= -best:
			continue
		if obstacle.on_ground and not obstacle.counts_at(p):
			continue
		best = maxf(best, -obstacle.shape.signed_distance(p))
	if ground != null and surface != TABLE and _ground_covers(surfaces[surface], p):
		best = maxf(best, TOLERANCE)
	return best


## For each level group, the edges of its pieces that are not shared with
## another piece of the group, as pairs of points.
func _build_group_outlines() -> void:
	for members: PackedInt32Array in _group_members:
		var outline: PackedVector2Array = PackedVector2Array()
		var rank: Dictionary[int, int] = {}
		for k: int in members.size():
			rank[members[k]] = k
		for member: int in members:
			# The other pieces of the group that may touch this one, in group order.
			var ranks: PackedInt32Array = PackedInt32Array()
			for other: int in surfaces_near_box(surfaces[member].bounds_min, surfaces[member].bounds_max, BOUNDS_SLACK):
				if other != member and rank.has(other):
					ranks.append(rank[other])
			ranks.sort()
			var touching: PackedInt32Array = PackedInt32Array()
			for k: int in ranks:
				touching.append(members[k])
			var polygon: PackedVector2Array = surfaces[member].polygon
			for i: int in polygon.size():
				var a: Vector2 = polygon[i]
				var b: Vector2 = polygon[(i + 1) % polygon.size()]
				# Cut out the parts of the edge that lie on another piece.
				var keep: Array[Vector2] = [Vector2(0, 1)]
				var edge_min: Vector2 = a.min(b)
				var edge_max: Vector2 = a.max(b)
				for other: int in touching:
					# Pure reject: the edge cannot reach the other piece, grown or not.
					if _boxes_apart(edge_min, edge_max, surfaces[other].bounds_min, surfaces[other].bounds_max) > BOUNDS_SLACK:
						continue
					var grown: PackedVector2Array = _grown(surfaces[other].polygon, EDGE_SLACK * 2.0)
					var span: Vector2 = PlanarGeometry.segment_polygon_clip(a, b, grown)
					if span.x > span.y:
						continue
					var next: Array[Vector2] = []
					for piece: Vector2 in keep:
						if span.x > piece.x:
							next.append(Vector2(piece.x, minf(span.x, piece.y)))
						if span.y < piece.y:
							next.append(Vector2(maxf(span.y, piece.x), piece.y))
					keep = next
				for piece: Vector2 in keep:
					if piece.y - piece.x > 1e-6:
						outline.append(a.lerp(b, piece.x))
						outline.append(a.lerp(b, piece.y))
		_group_outlines.append(outline)


## A convex polygon pushed out by `distance` along its edge normals.
static func _grown(polygon: PackedVector2Array, distance: float) -> PackedVector2Array:
	var centre: Vector2 = Vector2.ZERO
	for corner: Vector2 in polygon:
		centre += corner
	centre /= polygon.size()
	var result: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in polygon:
		result.append(corner + (corner - centre).normalized() * distance * 1.5)
	return result


## The ledge nearest to a base of `radius` with its centre at p on `surface`
## (docs/rules/markers.md, "Going Down next to a ledge"): a point on the edge
## of the floor the base stands on (its level group; the seams between pieces
## of one level are no edge, the table's own edge is no ledge) where the floor
## beyond is more than `min_drop` lower. Only ledges within `within` of the
## edge of the base count, exactly `within` away included (docs/rules/attacks.md,
## "Clarifications"; as MeleeZone.is_within). Returns {} or {"point": Vector3
## on the edge at the floor's height, "normal": Vector2 pointing off the floor,
## "distance": from the base edge, "drop": inches}. Edges are sampled
## LEDGE_STEP apart. Plain data only, for core.
func ledge_near(p: Vector2, surface: int, radius: float, within: float, min_drop: float) -> Dictionary:
	var best: Dictionary = {}
	# Candidates must be closer than this: within, the exact distance included.
	var best_distance: float = within + EPSILON
	var members: PackedInt32Array = level_members(surface)
	if ground != null and surface == TABLE:
		return _ground_ledge_near(p, radius, best_distance, min_drop)
	for member: int in members:
		var s: Surface = surfaces[member]
		if s.is_table():
			continue
		var polygon: PackedVector2Array = s.polygon
		var orientation: float = signf(PlanarGeometry.polygon_double_area(polygon))
		for i: int in polygon.size():
			var a: Vector2 = polygon[i]
			var b: Vector2 = polygon[(i + 1) % polygon.size()]
			if PlanarGeometry.point_segment_distance(p, a, b) - radius >= best_distance:
				continue
			var edge: Vector2 = b - a
			var normal: Vector2 = Vector2(edge.y, -edge.x).normalized() * orientation
			if s.shape.signed_distance((a + b) * 0.5 + normal * LEDGE_PROBE) <= 0.0:
				normal = -normal
			var count: int = maxi(ceili(edge.length() / LEDGE_STEP), 1)
			for k: int in count + 1:
				var q: Vector2 = a.lerp(b, float(k) / count)
				var distance: float = p.distance_to(q) - radius
				if distance >= best_distance:
					continue
				var drop: float = _drop_beyond(q, normal, s.height_at(q), members)
				if drop > min_drop + Transitions.HEIGHT_SLACK:
					best_distance = distance
					best = {"point": Vector3(q.x, s.height_at(q), q.y), "normal": normal, "distance": distance, "drop": drop}
	return best


## ledge_near() on the shaped ground: its walls that drop away from p.
func _ground_ledge_near(p: Vector2, radius: float, best_distance: float, min_drop: float) -> Dictionary:
	var best: Dictionary = {}
	var reach: float = radius + best_distance
	for wall: Ground.Wall in ground.walls_near(p, p, reach):
		var t: float = wall.along(p)
		var q: Vector2 = wall.a.lerp(wall.b, t)
		var distance: float = maxf(p.distance_to(q) - radius, -radius)
		if distance >= best_distance or (p - q).dot(wall.high) <= 0.0 or wall.rise_at(t) <= min_drop:
			continue
		# On the floor p is on, not on another one beyond it.
		if absf(ground.step_between(p, q + wall.high * 0.01)) >= Ground.MIN_STEP:
			continue
		var top: float = wall.top_at(t)
		var drop: float = _drop_beyond(q, -wall.high, top, PackedInt32Array())
		if drop > min_drop + Transitions.HEIGHT_SLACK:
			best_distance = distance
			best = {"point": Vector3(q.x, top, q.y), "normal": -wall.high, "distance": distance, "drop": drop}
	return best


## How far the floor drops just beyond the edge point q (off its floor along
## `normal`), from height y: 0 where another piece of the same level, or
## terrain reaching up to near y, is there.
func _drop_beyond(q: Vector2, normal: Vector2, y: float, members: PackedInt32Array) -> float:
	var o: Vector2 = q + normal * LEDGE_PROBE
	for member: int in members:
		if surfaces[member].shape.signed_distance(o) <= EDGE_SLACK:
			return 0.0
	var fill: float = minf(ground.height_at(o), y) if ground != null else 0.0
	for index: int in _cell_solids[_cell_at(o)]:
		var solid: Solid = solids[index]
		if solid.bottom > y - TOLERANCE or solid.shape.signed_distance(o) > EDGE_SLACK:
			continue
		fill = maxf(fill, minf(solid.top_at(o), y))
	return y - fill


## The surfaces at p whose height there is within `tolerance` of y.
func surfaces_matching(p: Vector2, y: float, tolerance: float = TOLERANCE) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for index: int in surfaces_at(p):
		if absf(surfaces[index].height_at(p) - y) <= tolerance:
			result.append(index)
	return result


## How far a model's base may be from a floor's plane and still count as
## standing on it, for the floor normal.
const STANDING_TOLERANCE: float = 0.02


## The up direction of the floor a model's base underside at `base` stands
## on: the normal of that floor's plane (straight up on level ground and in
## the air). Where two floors meet at `base` (the foot of a ramp), the one
## the base centre is deeper inside wins. The one source of a model's tilt,
## for the sight cylinder and for drawing it (ruling 2 of brief 008).
## `radius` is the base's: shaped ground is fitted under the whole base.
func floor_up_at(base: Vector3, radius: float = 0.5) -> Vector3:
	var p: Vector2 = Vector2(base.x, base.z)
	var best: int = -1
	var best_depth: float = INF
	for s: int in surfaces_matching(p, base.y, STANDING_TOLERANCE):
		var depth: float = surfaces[s].shape.signed_distance(p)
		if depth < best_depth:
			best_depth = depth
			best = s
	if best == -1:
		return Vector3.UP
	if best == TABLE and ground != null:
		return ground.up_at(p, radius)
	var gradient: Vector2 = surfaces[best].gradient
	return Vector3(-gradient.x, 1.0, -gradient.y).normalized()


## The floors at the centre of grid cell (ix, iz), lowest first.
func cell_floors(ix: int, iz: int) -> Array[Floor]:
	var p: Vector2 = Vector2((ix + 0.5) * CELL_SIZE, (iz + 0.5) * CELL_SIZE)
	var result: Array[Floor] = []
	for index: int in surfaces_at(p):
		var f: Floor = Floor.new()
		f.surface = index
		f.height = surfaces[index].height_at(p)
		f.slope_degrees = surfaces[index].slope_degrees
		f.piece_id = surfaces[index].piece_id()
		result.append(f)
	return result


## Whether a base of `radius` centred at p on `surface` may be there while moving.
func passable(p: Vector2, surface: int, radius: float) -> bool:
	if not base_on_table(p, radius):
		return false
	if (
		surface != TABLE
		and surfaces[surface].shape.signed_distance(p) > EDGE_SLACK
	):
		return false
	if ground != null and _ground_blocks(p, surface, radius):
		return false
	return not _overlaps_any(p, radius, _passing[surface])


## Whether the ground rises into a base at p on `surface`.
func _ground_blocks(p: Vector2, surface: int, radius: float) -> bool:
	if surface != TABLE:
		if _near_ground[surface] == 0:
			return false
		if _ground_covers(surfaces[surface], p):
			return true
	var reach: float = radius - Ground.WALL_SLACK
	return ground.blocking_distance(p, surfaces[surface].height_at(p), reach) < reach


## Whether the ground lies above a piece's floor at p.
func _ground_covers(s: Surface, p: Vector2) -> bool:
	return _near_ground[s.index] == 1 and ground.height_at(p) > s.height_at(p) + TOLERANCE


func _find_near_ground() -> void:
	_near_ground.resize(surfaces.size())
	var grow: Vector2 = Vector2(SUPPORT_REACH, SUPPORT_REACH)
	for s: Surface in surfaces:
		if s.is_table():
			continue
		var lowest: float = INF
		for corner: Vector2 in s.polygon:
			lowest = minf(lowest, s.height_at(corner))
		if ground.max_in(s.bounds_min - grow, s.bounds_max + grow) > lowest - LEVEL_REACH:
			_near_ground[s.index] = 1


## Whether a model may end a move there, as far as terrain goes.
func stoppable(p: Vector2, surface: int, radius: float, model_height: float) -> bool:
	return passable(p, surface, radius) and supported_with_headroom(p, surface, radius, model_height)


## The part of stoppable() that passable() does not cover: half the base area
## supported, and headroom.
func supported_with_headroom(p: Vector2, surface: int, radius: float, model_height: float) -> bool:
	if support_fraction(p, surface, radius) < SUPPORT_TO_STOP - 1e-6:
		return false
	return headroom_clear(p, surface, radius, headroom_obstacles(model_height))


## Whether the base at p on `surface` is clear of `per_surface` obstacles (from
## headroom_obstacles()).
func headroom_clear(p: Vector2, surface: int, radius: float, per_surface: Array) -> bool:
	return not _overlaps_any(p, radius, per_surface[surface])


## Share of the base's area over the surface's footprint, 0 to 1.
func support_fraction(p: Vector2, surface: int, radius: float) -> float:
	var s: Surface = surfaces[surface]
	if s.is_table():
		return 1.0 if ground == null else _ground_support(p, radius)
	if s.shape.signed_distance(p) <= -radius:
		return 1.0
	var total: float = 0.0
	for shape: ConvexShape in _support_shapes[surface]:
		if p.distance_to(shape.bound_center) >= shape.bound_radius + radius:
			continue
		total += PlanarGeometry.circle_polygon_area(p, radius, shape.polygon)
	var share: float = minf(total / (PI * radius * radius), 1.0)
	if ground != null and _near_ground[surface] == 1 and share < 1.0:
		share = maxf(share, _support_with_ground(p, surface, radius))
	return share


## The share of a base on the ground at p that is held up: by the ground of
## its floor, or by pieces level with it.
func _ground_support(p: Vector2, radius: float) -> float:
	if ground.edges_near(p, radius).is_empty():
		return 1.0
	var near: Array[Ground.Wall] = ground.walls_near(p, p, radius)
	var height: float = ground.height_at(p)
	var points: PackedVector2Array = Ground.disc_points()
	var held: int = 0
	for offset: Vector2 in points:
		var q: Vector2 = p + offset * radius
		if ground.step_between(p, q, near) > -Ground.MIN_STEP or _piece_level_at(q, height):
			held += 1
	return held / float(points.size())


func _piece_level_at(q: Vector2, height: float) -> bool:
	for index: int in _cell_surfaces[_cell_at(q)]:
		if index == TABLE or absf(surfaces[index].height_at(q) - height) > LEVEL_REACH:
			continue
		if surfaces[index].shape.signed_distance(q) <= 0.0:
			return true
	return false


## The share of a base on a piece that is held up by the floors it joins or by
## ground level with it.
func _support_with_ground(p: Vector2, surface: int, radius: float) -> float:
	var points: PackedVector2Array = Ground.disc_points()
	var s: Surface = surfaces[surface]
	var held: int = 0
	for offset: Vector2 in points:
		var q: Vector2 = p + offset * radius
		var on: bool = absf(ground.height_at(q) - s.height_at(q)) <= LEVEL_REACH
		if not on:
			for shape: ConvexShape in _support_shapes[surface]:
				if shape.signed_distance(q) <= 0.0:
					on = true
					break
		if on:
			held += 1
	return held / float(points.size())


## Whether the base may walk straight from a to b on `surface`: every point of
## the way passable. The footprint and the table are convex, so the ends decide
## those; obstacles are checked against the swept base.
func walk_clear(a: Vector2, b: Vector2, surface: int, radius: float) -> bool:
	if not base_on_table(a, radius) or not base_on_table(b, radius):
		return false
	if surface != TABLE:
		var shape: ConvexShape = surfaces[surface].shape
		if shape.signed_distance(a) > EDGE_SLACK or shape.signed_distance(b) > EDGE_SLACK:
			return false
	var ab: Vector2 = b - a
	var ab_length_sq: float = ab.length_squared()
	var by_solid: Dictionary[int, Obstacle] = _passing[surface]
	# Only solids that can come within the radius of the segment: for a short
	# walk those near the cell of its middle (_near_solids), else from the buckets.
	var candidates: PackedInt32Array
	if sqrt(ab_length_sq) * 0.5 + radius + EDGE_SLACK < NEAR_DISTANCE:
		candidates = _near_solids[_cell_at((a + b) * 0.5)]
	else:
		candidates = solids_near_box(a.min(b), a.max(b), radius + BOUNDS_SLACK)
	for index: int in candidates:
		var obstacle: Obstacle = by_solid.get(index)
		if obstacle == null:
			continue
		# Quick reject: the obstacle's bounding circle is out of reach of the segment.
		var t: float = 0.0
		if ab_length_sq > 0.0:
			t = clampf((obstacle.center - a).dot(ab) / ab_length_sq, 0.0, 1.0)
		var limit: float = obstacle.reach + radius
		if obstacle.center.distance_squared_to(a + ab * t) >= limit * limit:
			continue
		var from: Vector2 = a
		var to: Vector2 = b
		if obstacle.can_be_exempt:
			# Only the part of the segment where the obstacle counts.
			var fa: float = obstacle.exempt_normal.dot(a) + obstacle.exempt_offset
			var fb: float = obstacle.exempt_normal.dot(b) + obstacle.exempt_offset
			if fa <= 0.0 and fb <= 0.0:
				continue
			if fa <= 0.0:
				from = a.lerp(b, fa / (fa - fb))
			elif fb <= 0.0:
				to = a.lerp(b, fa / (fa - fb))
		if obstacle.shape.segment_distance(from, to) < radius - EPSILON:
			if obstacle.on_ground and not _counts_along(obstacle, a, b, radius):
				continue
			return false
	if ground != null:
		if surface == TABLE:
			return ground.walk_clear(a, b, radius)
		if _near_ground[surface] == 1:
			var count: int = maxi(ceili(a.distance_to(b) / CELL_SIZE), 1)
			for k: int in count + 1:
				if _ground_blocks(a.lerp(b, float(k) / count), surface, radius):
					return false
	return true


## Whether an obstacle on ground that is not flat is in the way of a base
## somewhere on the straight way from a to b.
func _counts_along(obstacle: Obstacle, a: Vector2, b: Vector2, radius: float) -> bool:
	var count: int = maxi(ceili(a.distance_to(b) / (CELL_SIZE * 0.5)), 1)
	for k: int in count + 1:
		var p: Vector2 = a.lerp(b, float(k) / count)
		if obstacle.counts_at(p) and obstacle.shape.signed_distance(p) < radius - EPSILON:
			return true
	return false


func base_on_table(p: Vector2, radius: float) -> bool:
	return (
		p.x >= radius - EPSILON
		and p.y >= radius - EPSILON
		and p.x <= table_width - radius + EPSILON
		and p.y <= table_depth - radius + EPSILON
	)


## A lower bound on how far the base centre at p can move on `surface` and stay
## passable: it changes by at most the distance moved, so a walk whose ends both
## have clearance of at least half its length is clear. Ignores the exemption
## of walkable tops (so it may be negative where passable() is true), and is
## capped at `cap`.
func clearance(p: Vector2, surface: int, radius: float, cap: float = NEAR_CAP) -> float:
	var best: float = minf(minf(cap, NEAR_CAP), _table_clearance(p, radius))
	var s: Surface = surfaces[surface]
	if not s.is_table():
		best = minf(best, -s.shape.signed_distance(p))
	if ground != null:
		if surface == TABLE:
			best = minf(best, ground.freedom(p, radius, 1.0))
		elif _near_ground[surface] == 1:
			return -1.0
	var by_solid: Dictionary[int, Obstacle] = _passing[surface]
	for index: int in _near_solids[_cell_at(p)]:
		var obstacle: Obstacle = by_solid.get(index)
		if obstacle == null or p.distance_to(obstacle.center) - obstacle.reach - radius >= best:
			continue
		best = minf(best, obstacle.shape.signed_distance(p) - radius)
	return best


## Roughly the signed distance, in inches, from p to the edge of where a model
## may stop on `surface` (terrain only): positive where stoppable() holds. Exact
## at straight edges, including the half-area edge of a ledge; smooth enough
## elsewhere to draw an outline from.
func stand_value(p: Vector2, surface: int, radius: float, model_height: float, cap: float = NEAR_CAP) -> float:
	var best: float = minf(minf(cap, NEAR_CAP), _table_clearance(p, radius))
	var s: Surface = surfaces[surface]
	if not s.is_table():
		best = minf(best, _support_value(p, s, radius))
	if ground != null:
		if surface == TABLE:
			var support: float = _ground_support_value(p, radius)
			if support < radius:
				best = minf(best, support)
		if surface == TABLE or _near_ground[surface] == 1:
			# Only near the edge of where it may stand does the value matter.
			var reach: float = minf(best, 0.5) + radius
			var blocked: float = ground.blocking_distance(p, s.height_at(p), reach)
			if blocked < reach:
				best = minf(best, blocked - radius + Ground.WALL_SLACK)
			if surface != TABLE and _ground_covers(s, p):
				best = minf(best, -TOLERANCE)
	best = minf(best, _obstacle_value(p, radius, _passing[surface], best))
	best = minf(best, _obstacle_value(p, radius, headroom_obstacles(model_height)[surface], best))
	return best


func _ground_support_value(p: Vector2, radius: float) -> float:
	var value: float = ground.support_value(p, radius)
	if value < 0.0 and _ground_support(p, radius) >= SUPPORT_TO_STOP:
		return EPSILON
	return value


## Per surface, the obstacles for a model of this height standing there:
## anything that fills any of the space up to model_height above the floor.
## Safe to call from several threads at once (MoveLegality does, on workers).
func headroom_obstacles(model_height: float) -> Array:
	var key: int = roundi(model_height * 10000.0)
	_headroom_lock.lock()
	if not _headroom_cache.has(key):
		var per_surface: Array = []
		var plane_memo: Dictionary = {}
		for surface: Surface in surfaces:
			per_surface.append(_obstacles_for(surface, model_height, plane_memo))
		_headroom_cache[key] = per_surface
	var result: Array = _headroom_cache[key]
	_headroom_lock.unlock()
	return result


## Obstacles on one surface for the layer from its plane up to `layer` above it,
## by solid index (see _passing). They depend only on the plane, so surfaces in
## exactly the same plane share them through `plane_memo` (one per layer):
## plane -> solid index -> Obstacle, or null where the solid is not in the way.
func _obstacles_for(surface: Surface, layer: float, plane_memo: Dictionary) -> Dictionary[int, Obstacle]:
	var result: Dictionary[int, Obstacle] = {}
	var plane: Array = [surface.height_at_origin, surface.gradient.x, surface.gradient.y]
	if not plane_memo.has(plane):
		plane_memo[plane] = {}
	var memo: Dictionary = plane_memo[plane]
	var candidates: PackedInt32Array
	if surface.is_table():
		candidates.resize(solids.size())
		for k: int in solids.size():
			candidates[k] = k
	else:
		candidates = solids_near_box(surface.bounds_min, surface.bounds_max, OBSTACLE_REACH)
	for solid_index: int in candidates:
		var solid: Solid = solids[solid_index]
		if surface.piece == solid.piece:
			continue
		if ground != null and surface.is_table():
			var on_ground: Obstacle = _ground_obstacle(solid, solid_index, layer)
			if on_ground != null:
				result[solid_index] = on_ground
			continue
		if memo.has(solid_index):
			var known: Obstacle = memo[solid_index]
			if known != null:
				result[solid_index] = known
			continue
		memo[solid_index] = null
		# Where the solid's top is more than TOLERANCE above the floor plane ...
		var top_normal: Vector2 = solid.top_gradient - surface.gradient
		var top_offset: float = solid.top_at_origin - surface.height_at_origin - TOLERANCE
		# ... and its underside is less than `layer` above it.
		var bottom_normal: Vector2 = surface.gradient
		var bottom_offset: float = surface.height_at_origin + layer - solid.bottom
		var polygon: PackedVector2Array = _clip(solid.polygon, top_normal, top_offset)
		polygon = _clip(polygon, bottom_normal, bottom_offset)
		if polygon.is_empty():
			continue
		var obstacle: Obstacle = Obstacle.new()
		obstacle.solid = solid
		obstacle.solid_index = solid_index
		obstacle.polygon = polygon
		obstacle.shape = ConvexShape.from_polygon(polygon)
		var centre: Vector2 = Vector2.ZERO
		for corner: Vector2 in polygon:
			centre += corner
		centre /= polygon.size()
		obstacle.center = centre
		obstacle.reach = 0.0
		for corner: Vector2 in polygon:
			obstacle.reach = maxf(obstacle.reach, centre.distance_to(corner))
		var bounds: PackedVector2Array = _around(polygon, 0.0)
		obstacle.bounds_min = bounds[0]
		obstacle.bounds_max = bounds[1]
		if solid.walkable and top_normal.length_squared() > 1e-12:
			obstacle.can_be_exempt = true
			obstacle.exempt_normal = top_normal
			obstacle.exempt_offset = top_offset
		memo[solid_index] = obstacle
		result[solid_index] = obstacle
	return result


## The obstacle a solid is on the shaped ground, or null.
func _ground_obstacle(solid: Solid, solid_index: int, layer: float) -> Obstacle:
	var grow: Vector2 = Vector2(OBSTACLE_REACH, OBSTACLE_REACH)
	var flat: bool = ground.is_flat_box(solid.bounds_min - grow, solid.bounds_max + grow)
	var level: float = ground.height_at(solid.piece.footprint_center)
	var obstacle: Obstacle
	var polygon: PackedVector2Array = solid.polygon
	if flat:
		# As on a flat table, at the ground's height.
		var offset: float = solid.top_at_origin - level - TOLERANCE
		if solid.bottom >= level + layer:
			return null
		polygon = _clip(polygon, solid.top_gradient, offset)
		if polygon.is_empty():
			return null
		obstacle = Obstacle.new()
		if solid.walkable and solid.top_gradient.length_squared() > 1e-12:
			obstacle.can_be_exempt = true
			obstacle.exempt_normal = solid.top_gradient
			obstacle.exempt_offset = offset
	else:
		var made: GroundObstacle = GroundObstacle.new()
		made.ground = ground
		made.layer = layer
		made.on_ground = true
		made.top_low = INF
		made.top_high = -INF
		for corner: Vector2 in polygon:
			made.top_low = minf(made.top_low, solid.top_at(corner))
			made.top_high = maxf(made.top_high, solid.top_at(corner))
		if solid.bottom >= ground.max_in(solid.bounds_min - grow, solid.bounds_max + grow) + layer:
			return null
		obstacle = made
	obstacle.solid = solid
	obstacle.solid_index = solid_index
	obstacle.polygon = polygon
	obstacle.shape = ConvexShape.from_polygon(polygon)
	var centre: Vector2 = Vector2.ZERO
	for corner: Vector2 in polygon:
		centre += corner
	obstacle.center = centre / polygon.size()
	for corner: Vector2 in polygon:
		obstacle.reach = maxf(obstacle.reach, obstacle.center.distance_to(corner))
	var bounds: PackedVector2Array = _around(polygon, 0.0)
	obstacle.bounds_min = bounds[0]
	obstacle.bounds_max = bounds[1]
	return obstacle


## A low obstacle is a box no higher than the low obstacle height standing on
## a floor (the table or the top of another piece), so a thin floating deck is
## not one. Returns its height, or 0.
func _low_obstacle_height(surface: Surface) -> float:
	var piece: TerrainPiece = surface.piece
	if piece == null or piece.shape != TerrainPiece.Shape.BOX:
		return 0.0
	if ground != null:
		# On the ground what counts is how far it stands out of it.
		var level: float = ground.height_at(piece.footprint_center)
		if piece.base_height <= level + GROUND_GAP and piece.top_max() > level + TOLERANCE:
			var out: float = piece.top_max() - level
			return out if out <= TerrainRules.LOW_OBSTACLE_HEIGHT + Transitions.HEIGHT_SLACK else 0.0
	if piece.height > TerrainRules.LOW_OBSTACLE_HEIGHT + Transitions.HEIGHT_SLACK:
		return 0.0
	if piece.base_height <= TOLERANCE and ground == null:
		return piece.height
	for index: int in solids_near_box(piece.footprint_center, piece.footprint_center, BOUNDS_SLACK):
		var solid: Solid = solids[index]
		if solid.piece == piece:
			continue
		if (
			absf(solid.top_at(piece.footprint_center) - piece.base_height) <= TOLERANCE
			and solid.shape.signed_distance(piece.footprint_center) <= 0.0
		):
			return piece.height
	return 0.0


## clip_polygon(), with a constant half-plane handled exactly.
static func _clip(polygon: PackedVector2Array, normal: Vector2, offset: float) -> PackedVector2Array:
	if normal.length_squared() <= 1e-12:
		return polygon if offset > 0.0 else PackedVector2Array()
	return PlanarGeometry.clip_polygon(polygon, normal, offset)


func _overlaps_any(p: Vector2, radius: float, by_solid: Dictionary[int, Obstacle]) -> bool:
	for index: int in _near_solids[_cell_at(p)]:
		var obstacle: Obstacle = by_solid.get(index)
		if obstacle == null or p.distance_to(obstacle.center) >= obstacle.reach + radius:
			continue
		if not obstacle.counts_at(p):
			continue
		if obstacle.shape.signed_distance(p) < radius - EPSILON:
			return true
	return false


func _obstacle_value(p: Vector2, radius: float, by_solid: Dictionary[int, Obstacle], cap: float) -> float:
	var best: float = cap
	for index: int in _near_solids[_cell_at(p)]:
		var obstacle: Obstacle = by_solid.get(index)
		if obstacle == null or p.distance_to(obstacle.center) - obstacle.reach - radius >= best:
			continue
		if not obstacle.counts_at(p):
			continue
		best = minf(best, obstacle.shape.signed_distance(p) - radius)
	return best


func _table_clearance(p: Vector2, radius: float) -> float:
	return minf(
		minf(p.x - radius, table_width - radius - p.x), minf(p.y - radius, table_depth - radius - p.y)
	)


## The support test as a distance: how far a straight edge would be inside the
## base for the same supported share (0 at exactly half), so it matches the
## distance to the edge where the edge is straight.
func _support_value(p: Vector2, s: Surface, radius: float) -> float:
	var d: float = -s.shape.signed_distance(p)
	if d >= radius:
		return d
	var fraction: float = support_fraction(p, s.index, radius)
	if fraction >= 1.0 - 1e-9:
		return radius
	if fraction <= 0.0:
		return minf(d, -radius)
	return _straight_edge_offset(fraction, radius)


func _build_joins() -> void:
	var n: int = surfaces.size()
	_joins.resize(n)
	var join_regions: Dictionary[int, PackedVector2Array] = {}
	for a: int in n:
		# Only pairs whose bounds may touch can join (lowest index first, as
		# with every pair).
		for b: int in surfaces_near_box(surfaces[a].bounds_min, surfaces[a].bounds_max, BOUNDS_SLACK):
			if b <= a or (a == TABLE and ground != null):
				continue
			var region: PackedVector2Array = _join_region(surfaces[a], surfaces[b])
			if region.is_empty():
				continue
			_joins[a].append(b)
			_joins[b].append(a)
			join_regions[a * n + b] = region
			join_regions[b * n + a] = region
	# Level groups: joins between surfaces in the same plane, closed over.
	_level_group.resize(n)
	_level_group.fill(-1)
	for start: int in n:
		if _level_group[start] != -1:
			continue
		var group: int = _group_members.size()
		var members: PackedInt32Array = PackedInt32Array([start])
		_level_group[start] = group
		var k: int = 0
		while k < members.size():
			for other: int in _joins[members[k]]:
				if _level_group[other] == -1 and _coplanar(surfaces[members[k]], surfaces[other]):
					_level_group[other] = group
					members.append(other)
			k += 1
		_group_members.append(members)
	_join_regions = join_regions


## Where two surfaces' footprints meet (within the edge slack) at heights
## within TOLERANCE of each other; empty if they do not join.
func _join_region(a: Surface, b: Surface) -> PackedVector2Array:
	var region: PackedVector2Array = a.polygon
	var orientation: float = signf(PlanarGeometry.polygon_double_area(b.polygon))
	var count: int = b.polygon.size()
	for i: int in count:
		var p0: Vector2 = b.polygon[i]
		var edge: Vector2 = b.polygon[(i + 1) % count] - p0
		var inward: Vector2 = Vector2(-edge.y, edge.x).normalized() * orientation
		region = PlanarGeometry.clip_polygon(region, inward, -inward.dot(p0) + EDGE_SLACK * 2.0)
		if region.is_empty():
			return region
	# |height_a - height_b| <= TOLERANCE, as two half-planes.
	var dg: Vector2 = a.gradient - b.gradient
	var dh: float = a.height_at_origin - b.height_at_origin
	region = _clip(region, -dg, TOLERANCE - dh)
	region = _clip(region, dg, TOLERANCE + dh)
	return region


static func _coplanar(a: Surface, b: Surface) -> bool:
	return a.gradient.is_equal_approx(b.gradient) and absf(a.height_at_origin - b.height_at_origin) <= TOLERANCE


## The floor under a base on `surface`, as non-overlapping convex pieces: the
## surface, the rest of its level group, and, near each seam, the floors of
## another plane joined to them (less where terrain covers those). The same
## for every surface of a level group, so it is built once per group.
func _build_support(surface: int) -> Array:
	var pieces: Array[PackedVector2Array] = []
	var piece_bounds: PackedVector2Array = PackedVector2Array()
	var piece_grid: Dictionary[Vector2i, PackedInt32Array] = {}
	var members: PackedInt32Array = level_members(surface)
	for member: int in members:
		_add_disjoint(pieces, piece_bounds, piece_grid, surfaces[member].polygon)
	var n: int = surfaces.size()
	for member: int in members:
		for other: int in _joins[member]:
			if members.has(other):
				continue
			var near: PackedVector2Array = _around(_join_regions[member * n + other], SUPPORT_REACH)
			var part: PackedVector2Array = _clip_by_box(surfaces[other].polygon, near)
			if part.size() < 3:
				continue
			var parts: Array[PackedVector2Array] = [part]
			var part_bounds: PackedVector2Array = _around(part, 0.0)
			var by_solid: Dictionary[int, Obstacle] = _passing[other]
			for index: int in by_solid:
				var obstacle: Obstacle = by_solid[index]
				# Pure reject: subtracting what misses the part leaves it whole.
				if _boxes_apart(obstacle.bounds_min, obstacle.bounds_max, part_bounds[0], part_bounds[1]) > BOUNDS_SLACK:
					continue
				var next: Array[PackedVector2Array] = []
				for piece: PackedVector2Array in parts:
					next.append_array(_subtract(piece, obstacle.polygon))
				parts = next
			for piece: PackedVector2Array in parts:
				_add_disjoint(pieces, piece_bounds, piece_grid, piece)
	var shapes: Array = []
	for piece: PackedVector2Array in pieces:
		shapes.append(ConvexShape.from_polygon(piece))
	return shapes


## Adds the part of `polygon` not already in `pieces`, as convex pieces.
## Slivers too small to keep are dropped as soon as they appear (brief 016:
## a ring of turned ramps made them multiply against every later piece; they
## and everything cut from them were left out at the end anyway).
## `bounds` holds each piece's bounding box (two entries per piece) and `grid`
## the pieces by PIECE_BUCKET square their box reaches; both are kept in step
## with `pieces`. Pieces whose box misses the polygon's are left out: they
## would leave every part of it whole.
static func _add_disjoint(
	pieces: Array[PackedVector2Array], bounds: PackedVector2Array,
	grid: Dictionary[Vector2i, PackedInt32Array], polygon: PackedVector2Array
) -> void:
	var rest: Array[PackedVector2Array] = [polygon]
	var rest_bounds: PackedVector2Array = _around(polygon, 0.0)
	var candidates: PackedInt32Array = PackedInt32Array()
	for key: Vector2i in _piece_keys(rest_bounds[0], rest_bounds[1]):
		if grid.has(key):
			candidates.append_array(grid[key])
	candidates.sort()
	var last: int = -1
	for k: int in candidates:
		if k == last:
			continue
		last = k
		var existing: PackedVector2Array = pieces[k]
		var existing_min: Vector2 = bounds[2 * k]
		var existing_max: Vector2 = bounds[2 * k + 1]
		var next: Array[PackedVector2Array] = []
		var next_bounds: PackedVector2Array = PackedVector2Array()
		for j: int in rest.size():
			var piece: PackedVector2Array = rest[j]
			# Pure reject: far apart, the piece stays whole (as _subtract() would leave it).
			if _boxes_apart(rest_bounds[2 * j], rest_bounds[2 * j + 1], existing_min, existing_max) > BOUNDS_SLACK:
				next.append(piece)
				next_bounds.append(rest_bounds[2 * j])
				next_bounds.append(rest_bounds[2 * j + 1])
				continue
			for part: PackedVector2Array in _subtract(piece, existing):
				if absf(PlanarGeometry.polygon_double_area(part)) > 1e-9:
					next.append(part)
					next_bounds.append_array(_around(part, 0.0))
		rest = next
		rest_bounds = next_bounds
		if rest.is_empty():
			return
	for j: int in rest.size():
		if absf(PlanarGeometry.polygon_double_area(rest[j])) > 1e-9:
			for key: Vector2i in _piece_keys(rest_bounds[2 * j], rest_bounds[2 * j + 1]):
				var filed: PackedInt32Array = grid.get(key, PackedInt32Array())
				filed.append(pieces.size())
				grid[key] = filed
			pieces.append(rest[j])
			bounds.append(rest_bounds[2 * j])
			bounds.append(rest_bounds[2 * j + 1])


## The PIECE_BUCKET squares a box (grown by BOUNDS_SLACK) reaches.
static func _piece_keys(low: Vector2, high: Vector2) -> Array[Vector2i]:
	var keys: Array[Vector2i] = []
	for iz: int in range(floori((low.y - BOUNDS_SLACK) / PIECE_BUCKET), floori((high.y + BOUNDS_SLACK) / PIECE_BUCKET) + 1):
		for ix: int in range(floori((low.x - BOUNDS_SLACK) / PIECE_BUCKET), floori((high.x + BOUNDS_SLACK) / PIECE_BUCKET) + 1):
			keys.append(Vector2i(ix, iz))
	return keys


## Convex p minus convex q, as convex pieces.
static func _subtract(p: PackedVector2Array, q: PackedVector2Array) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if q.size() < 3 or absf(PlanarGeometry.polygon_double_area(q)) <= 1e-12:
		result.append(p)
		return result
	# Pure reject: far apart, p stays whole (as the clipping below would leave it).
	var p_bounds: PackedVector2Array = _around(p, 0.0)
	var q_bounds: PackedVector2Array = _around(q, 0.0)
	if _boxes_apart(p_bounds[0], p_bounds[1], q_bounds[0], q_bounds[1]) > BOUNDS_SLACK:
		result.append(p)
		return result
	var orientation: float = signf(PlanarGeometry.polygon_double_area(q))
	var count: int = q.size()
	# Brief 016: when they barely overlap, p stays whole (cutting it along q's
	# edge lines anyway made the pieces double with every later subtraction).
	var common: PackedVector2Array = p
	for i: int in count:
		var edge: Vector2 = q[(i + 1) % count] - q[i]
		var inward: Vector2 = Vector2(-edge.y, edge.x).normalized() * orientation
		common = PlanarGeometry.clip_polygon(common, inward, -inward.dot(q[i]))
		if common.size() < 3:
			break
	if common.size() < 3 or absf(PlanarGeometry.polygon_double_area(common)) <= 1e-9:
		result.append(p)
		return result
	var rest: PackedVector2Array = p
	for i: int in count:
		var p0: Vector2 = q[i]
		var edge: Vector2 = q[(i + 1) % count] - p0
		var outward: Vector2 = Vector2(edge.y, -edge.x).normalized() * orientation
		var outside: PackedVector2Array = PlanarGeometry.clip_polygon(rest, outward, -outward.dot(p0))
		if outside.size() >= 3 and absf(PlanarGeometry.polygon_double_area(outside)) > 1e-12:
			result.append(outside)
		rest = PlanarGeometry.clip_polygon(rest, -outward, outward.dot(p0))
		if rest.size() < 3:
			break
	return result


## Bounding box of a polygon grown by `grow`, as [min, max].
static func _around(polygon: PackedVector2Array, grow: float) -> PackedVector2Array:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for corner: Vector2 in polygon:
		low = low.min(corner)
		high = high.max(corner)
	return PackedVector2Array([low - Vector2(grow, grow), high + Vector2(grow, grow)])


static func _clip_by_box(polygon: PackedVector2Array, box: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = PlanarGeometry.clip_polygon(polygon, Vector2(1, 0), -box[0].x)
	result = PlanarGeometry.clip_polygon(result, Vector2(-1, 0), box[1].x)
	result = PlanarGeometry.clip_polygon(result, Vector2(0, 1), -box[0].y)
	return PlanarGeometry.clip_polygon(result, Vector2(0, -1), box[1].y)


## Inverse of the share of a circle on the inner side of a straight line at
## signed distance d from its centre.
static func _straight_edge_offset(fraction: float, radius: float) -> float:
	var low: float = -radius
	var high: float = radius
	for _i: int in 30:
		var middle: float = (low + high) * 0.5
		var t: float = middle / radius
		var share: float = 0.5 + (t * sqrt(maxf(1.0 - t * t, 0.0)) + asin(t)) / PI
		if share < fraction:
			low = middle
		else:
			high = middle
	return (low + high) * 0.5


func _is_covered(surface: Surface, p: Vector2) -> bool:
	var h: float = surface.height_at(p)
	for index: int in _cell_solids[_cell_at(p)]:
		var solid: Solid = solids[index]
		if solid.piece == surface.piece:
			continue
		if solid.bottom > h + TOLERANCE or solid.top_at(p) <= h + TOLERANCE:
			continue
		if solid.shape.signed_distance(p) < -EPSILON:
			return true
	return false


func _build_cells() -> void:
	cells_x = maxi(ceili(table_width / CELL_SIZE), 1)
	cells_z = maxi(ceili(table_depth / CELL_SIZE), 1)
	_cell_surfaces.resize(cells_x * cells_z)
	_cell_solids.resize(cells_x * cells_z)
	_near_solids.resize(cells_x * cells_z)
	var everywhere: PackedInt32Array = PackedInt32Array([TABLE])
	for k: int in _cell_surfaces.size():
		_cell_surfaces[k] = everywhere.duplicate()
	for surface: Surface in surfaces:
		if surface.is_table():
			continue
		for cell: int in _cells_over(surface.polygon):
			_cell_surfaces[cell].append(surface.index)
	for index: int in solids.size():
		for cell: int in _cells_over(solids[index].polygon):
			_cell_solids[cell].append(index)
		for cell: int in _cells_over(solids[index].polygon, NEAR_DISTANCE):
			_near_solids[cell].append(index)


## The cells a polygon's bounding box (plus the edge slack) touches.
func _cells_over(polygon: PackedVector2Array, grow: float = 0.0) -> PackedInt32Array:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for corner: Vector2 in polygon:
		low = low.min(corner)
		high = high.max(corner)
	var slack: float = EDGE_SLACK + EPSILON + grow
	var x_from: int = clampi(floori((low.x - slack) / CELL_SIZE), 0, cells_x - 1)
	var x_to: int = clampi(floori((high.x + slack) / CELL_SIZE), 0, cells_x - 1)
	var z_from: int = clampi(floori((low.y - slack) / CELL_SIZE), 0, cells_z - 1)
	var z_to: int = clampi(floori((high.y + slack) / CELL_SIZE), 0, cells_z - 1)
	var result: PackedInt32Array = PackedInt32Array()
	for iz: int in range(z_from, z_to + 1):
		for ix: int in range(x_from, x_to + 1):
			result.append(iz * cells_x + ix)
	return result


## The surfaces whose bounds come within `grow` of the box from `low` to `high`
## on both axes, lowest index first.
func surfaces_near_box(low: Vector2, high: Vector2, grow: float) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for index: int in _from_buckets(_surface_buckets, low, high, grow):
		var s: Surface = surfaces[index]
		if _boxes_apart(s.bounds_min, s.bounds_max, low, high) <= grow:
			result.append(index)
	return result


## The solids whose bounds come within `grow` of the box from `low` to `high`
## on both axes, lowest index first.
func solids_near_box(low: Vector2, high: Vector2, grow: float) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	for index: int in _from_buckets(_solid_buckets, low, high, grow):
		var solid: Solid = solids[index]
		if _boxes_apart(solid.bounds_min, solid.bounds_max, low, high) <= grow:
			result.append(index)
	return result


## How far apart two boxes are along the axis where they are furthest apart
## (negative where they overlap on both).
static func _boxes_apart(a_min: Vector2, a_max: Vector2, b_min: Vector2, b_max: Vector2) -> float:
	var apart: Vector2 = (b_min - a_max).max(a_min - b_max)
	return maxf(apart.x, apart.y)


func _build_buckets() -> void:
	_buckets_x = maxi(ceili(table_width / BUCKET_SIZE), 1)
	_buckets_z = maxi(ceili(table_depth / BUCKET_SIZE), 1)
	_surface_buckets.resize(_buckets_x * _buckets_z)
	_solid_buckets.resize(_buckets_x * _buckets_z)
	for surface: Surface in surfaces:
		for bucket: int in _buckets_over(surface.bounds_min, surface.bounds_max, BOUNDS_SLACK):
			_surface_buckets[bucket].append(surface.index)
	for index: int in solids.size():
		for bucket: int in _buckets_over(solids[index].bounds_min, solids[index].bounds_max, BOUNDS_SLACK):
			_solid_buckets[bucket].append(index)


## The buckets the box from low to high, grown by `grow`, touches.
func _buckets_over(low: Vector2, high: Vector2, grow: float) -> PackedInt32Array:
	var x_from: int = clampi(floori((low.x - grow) / BUCKET_SIZE), 0, _buckets_x - 1)
	var x_to: int = clampi(floori((high.x + grow) / BUCKET_SIZE), 0, _buckets_x - 1)
	var z_from: int = clampi(floori((low.y - grow) / BUCKET_SIZE), 0, _buckets_z - 1)
	var z_to: int = clampi(floori((high.y + grow) / BUCKET_SIZE), 0, _buckets_z - 1)
	var result: PackedInt32Array = PackedInt32Array()
	for iz: int in range(z_from, z_to + 1):
		for ix: int in range(x_from, x_to + 1):
			result.append(iz * _buckets_x + ix)
	return result


## The indices listed in the buckets the box (grown by `grow`) touches, each
## once, lowest first. A superset: callers test each.
func _from_buckets(buckets: Array[PackedInt32Array], low: Vector2, high: Vector2, grow: float) -> PackedInt32Array:
	var over: PackedInt32Array = _buckets_over(low, high, grow + BOUNDS_SLACK)
	if over.size() == 1:
		return buckets[over[0]]
	var all: PackedInt32Array = PackedInt32Array()
	for bucket: int in over:
		all.append_array(buckets[bucket])
	all.sort()
	var result: PackedInt32Array = PackedInt32Array()
	var last: int = -1
	for index: int in all:
		if index != last:
			result.append(index)
			last = index
	return result


func _cell_at(p: Vector2) -> int:
	var ix: int = clampi(floori(p.x / CELL_SIZE), 0, cells_x - 1)
	var iz: int = clampi(floori(p.y / CELL_SIZE), 0, cells_z - 1)
	return iz * cells_x + ix


func _sorted_by_height(indices: PackedInt32Array, p: Vector2) -> PackedInt32Array:
	if indices.size() < 2:
		return indices
	var pairs: Array[Vector2] = []
	for index: int in indices:
		pairs.append(Vector2(surfaces[index].height_at(p), index))
	pairs.sort()
	var result: PackedInt32Array = PackedInt32Array()
	for pair: Vector2 in pairs:
		result.append(int(pair.y))
	return result
