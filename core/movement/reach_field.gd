class_name ReachField
extends RefCounted
## Everywhere the centre of one model's base can legally get to with its
## remaining movement, across the floors of the table, and the path there.
##
## A grid of nodes covers the square around the model that its movement could
## reach, grown by the base radius (clipped to the table plus a small margin).
## The model's own position is exactly a node. At each node there is one
## *state* per floor (HeightField surface) the base may pass through there, so
## a spot under a bridge and the spot on it are separate states.
##
## A shortest-path search runs over the states. Its steps are exactly the
## segments MoveLegality accepts:
## - walks to a neighbouring node on the same surface (16 neighbours), made
##   any-angle with Lazy Theta*: a state takes a straight line from further back
##   as its parent when that line is a legal walk on the same surface;
## - a change to another surface at the same height (the foot of a ramp, a
##   ramp meeting a platform), at the exact point on the way where the two
##   surfaces meet;
## - wall crossings (Transitions): from a state near a wall, walk until the
##   base touches it and climb to the point on top above the touch point; or
##   from a state near the edge of its surface, step off and land touching the
##   wall below. The point arrived at is then joined to the nodes around it.
## Off-grid points the path runs through (meeting points, touch points,
## arrival points) are kept as *anchors*; a path is a chain of anchors plus a
## straight walk to its end.
##
## The search routes through passable states; a state is a destination only
## if the model may stop there (MoveLegality.point_result()) and its path cost
## plus any low obstacle surcharge fits the movement left. Every path returned
## is re-priced with MoveLegality.segment_cost() and stop_surcharge(), the
## functions MoveCommand uses, so a path this field returns is a path
## MoveCommand accepts, at the cost this field reports.
##
## Rolls (brief 006): crossings that need rolls (sheer climbs, drops of 3" or
## more, gap jumps) are searched in *tiers*, one search per number of rolls
## made so far, 0 to MAX_ROLLS. Tier 0 is the safe field: walks and roll-free
## crossings only. A crossing with k rolls found while searching tier t is not
## followed there; its arrival point becomes a seed of tier t + k, which is
## searched next from its seeds with roll-free steps again. A destination is
## then offered from the lowest tier that reaches it within the movement left,
## at the cheapest cost there (ruling 8: the safe route if there is one, even
## if it is longer; else the fewest rolls, then the cheapest). rolls_to()
## lists the rolls on the offered route in order.
##
## Goal-directed fields (brief 008c, "Compute on demand"): given a ReachGoal,
## the same search runs as A* towards it over the whole table, with no
## movement limit. States are then built only when the search first touches
## their node, every heap key is the cost so far plus the goal's estimate,
## and each tier stops once nothing left in its heap could beat the best goal
## point found. With rolls allowed the tiers are searched in rounds of a
## rising bound, so a tier never runs past what a higher tier already
## reached. Everything else (steps, crossings, legality, queries) is the
## field described above: a goal only changes the order states are taken in
## and where the search stops.

## Which route a query offers to a destination (brief 008b, ruling 2):
## SAFEST is a move's (ruling 8 of brief 006: the roll-free route if there is
## one, else the fewest rolls, then the cheapest); SAFE_ONLY only roll-free
## routes (a charge with "allow climbs and jumps" off); SHORTEST the cheapest
## route of any kind, the fewer rolls on a tie (that toggle on). One field
## answers all three: its tier 0 is the roll-free search.
enum RouteChoice { SAFEST, SAFE_ONLY, SHORTEST }

const CELL_SIZE: float = 0.25
## Nodes searched past the remaining movement so the outline can close and
## interpolate smoothly at its edge. They are never reported as reachable.
const MARGIN_CELLS: int = 3
const EPSILON: float = 0.0001
## Clearance is only needed near obstacles (for the step shortcut and the
## outline), so it is capped here to skip far obstacles. Must stay above the
## longest step.
const CLEARANCE_CAP: float = 2.0
const NO_NODE: int = -1
const NONE: int = -1
## How far beyond the edge of a wall of the shaped ground a centre on that
## edge is put.
const GROUND_STEP: float = 0.005
## Bisection steps when snapping to the closest destination (2^-11 of the step).
const SNAP_ITERATIONS: int = 11
## The most rolls a route offered by the field may make.
const MAX_ROLLS: int = 3
## A state's tier when it cannot be reached at all.
const UNREACHED: int = -1
## Goal-directed fields: how much past the best goal point found the search
## still looks (ties and rounding), and how far each round of the tiers
## raises the bound (inches of estimated route).
const GOAL_SLACK: float = 0.01
const GOAL_ROUND: float = 1.0

## Neighbour steps: 4 straight, 4 diagonal and 8 knight's moves.
const _STEPS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
	Vector2i(2, 1), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(-2, -1),
	Vector2i(1, 2), Vector2i(1, -2), Vector2i(-1, 2), Vector2i(-1, -2),
]


## What the indicator draws for one surface: contour values on a part of the
## node grid, and where the surface can be seen (to clip what is drawn).
class Layer:
	extends RefCounted
	var surface: int
	## The part of the node grid this layer covers.
	var ix0: int
	var iz0: int
	var size_x: int
	var size_z: int
	## Negative where the centre may end a move without a roll, positive
	## outside, roughly in inches from the edge.
	var values: PackedFloat32Array
	## The same for ending a move at all, with or without rolls (the orange
	## area is where this is negative and `values` is not).
	var risky_values: PackedFloat32Array
	## Whether any destination on this surface needs rolls.
	var has_risky: bool = false
	## Positive where the surface is not there or covered by terrain, in inches.
	var clip: PackedFloat32Array


var model_id: int
## The model's position when the field was computed.
var start: Vector3
var budget: float
var cell_size: float
## Table position (world x, z) of node (0, 0). Node (i, j) is at origin + (i, j) * cell_size.
var origin: Vector2
var size_x: int = 0
var size_z: int = 0
var field: HeightField
var legality: MoveLegality
var descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP
## How enemy 1" zones are treated (null: the normal rule); see EnemyZones.
var zones: EnemyZones = null
## Whether routes may make rolls (a charge may not, ruling 5 of brief 007).
var allow_rolls: bool = true
## Which route queries offer (see RouteChoice); set with set_route_choice().
var route_choice: RouteChoice = RouteChoice.SAFEST
## How long building took, for reports: "setup_ms", "search_ms" and
## "tier_<n>_ms" (wall-clock; diagnostics only, never used for rules).
var timings: Dictionary = {}

## Whether the table has shaped ground.
var _rough: bool = false
var _start_2d: Vector2
var _start_node: int = NO_NODE
var _radius: float = 0.0
var _limit: float = 0.0
var _step_lengths: PackedFloat64Array = PackedFloat64Array()

# States: (node, surface) pairs where the base may pass. The states at node n
# are _node_first[n] .. _node_end[n] - 1; _node_first[n] is NONE until the
# node's states are built (all at once, or when first touched; see
# _ensure_node()).
var _node_first: PackedInt32Array = PackedInt32Array()
var _node_end: PackedInt32Array = PackedInt32Array()
## Goal-directed fields: the goal, the estimate per state, the cheapest goal
## point found (INF if none yet), the goal points by the nodes near them, and
## per tier how many of its seeds have been joined.
var goal: ReachGoal = null
var _state_h: PackedFloat64Array = PackedFloat64Array()
var _goal_best: float = INF
## Per goal point, the cheapest way to it the search has seen so far (an
## upper bound on what the field offers there; INF if none).
var goal_costs: PackedFloat64Array = PackedFloat64Array()
var _goal_near: Dictionary[int, PackedInt32Array] = {}
var _seeds_joined: PackedInt32Array = PackedInt32Array()
## How many states the search has taken from its heaps (for reports).
var expanded: int = 0
## How many reach fields have been built, in all (diagnostics and tests:
## what must not search can be checked to build none).
static var built: int = 0
var _state_node: PackedInt32Array = PackedInt32Array()
var _state_surface: PackedInt32Array = PackedInt32Array()
var _state_pos: PackedVector3Array = PackedVector3Array()
var _state_pos_2d: PackedVector2Array = PackedVector2Array()
var _clearance: PackedFloat64Array = PackedFloat64Array()
## Whether the model may stop on a state: 0 not known yet, 1 yes, 2 no.
var _stand_ok: PackedByteArray = PackedByteArray()
## Low obstacle surcharge for stopping, per surface.
var _surface_surcharge: PackedFloat64Array = PackedFloat64Array()
var _cost: PackedFloat64Array = PackedFloat64Array()
var _parent: PackedInt32Array = PackedInt32Array()
var _parent_checked: PackedByteArray = PackedByteArray()
var _checked_cost: PackedFloat64Array = PackedFloat64Array()
var _checked_parent: PackedInt32Array = PackedInt32Array()
var _done: PackedByteArray = PackedByteArray()
var _state_anchor: PackedInt32Array = PackedInt32Array()
var _start_states: PackedInt32Array = PackedInt32Array()

# Tiers (see the class notes). The arrays above belong to the tier being
# searched or queried, `_tier`; the others are kept in `_tiers` (null for a
# tier nothing reached). Anchors are shared, each tagged with its tier.
var _tier: int = 0
var _tiers: Array = []
var _seed_anchors: Array[PackedInt32Array] = []
## Per state: the cost without rolls, and the cheapest cost in any tier.
var _safe_cost: PackedFloat64Array = PackedFloat64Array()
var _any_cost: PackedFloat64Array = PackedFloat64Array()
## Per surface, the other surfaces close enough to jump to.
var _jump_targets: Array[PackedInt32Array] = []

# Anchors: points a path runs through. The path to an anchor is the path to
# _anchor_prev, then the _anchor_via points, then the anchor.
var _anchor_pos: PackedVector3Array = PackedVector3Array()
var _anchor_surface: PackedInt32Array = PackedInt32Array()
var _anchor_cost: PackedFloat64Array = PackedFloat64Array()
var _anchor_prev: PackedInt32Array = PackedInt32Array()
var _anchor_via: Array[PackedVector3Array] = []
var _anchor_clearance: PackedFloat64Array = PackedFloat64Array()
var _anchor_tier: PackedInt32Array = PackedInt32Array()
## Off-grid anchors by their nearest node and tier (see _near_key()), for
## joining queries to them.
var _anchors_near_node: Dictionary[int, PackedInt32Array] = {}
## Per node, the surfaces whose footprint is close enough to climb onto from there.
var _wall_surfaces_near: Dictionary[int, PackedInt32Array] = {}
var _wall_rects: Array[Vector4i] = []
var _wall_rect_surfaces: PackedInt32Array = PackedInt32Array()
## Per node, whether a state on another surface is within a step of it: 0 not
## known yet, 1 no, 2 yes (see _near_other()).
var _near_other_surface: PackedByteArray = PackedByteArray()

# Last point query, so hovering and then clicking does the work once.
var _query_key: Vector4 = Vector4(INF, INF, INF, INF)
var _query_anchor: int = NONE
var _query_surface: int = NONE
var _query_tier: int = UNREACHED
var _query_cost: float = INF
var _query_target: Vector3
var _query_path: Array[Vector3] = []
var _query_path_ready: bool = false

# Last closest_destination() query.
var _snap_point: Vector3 = Vector3(INF, INF, INF)
var _snap_max: float = -1.0
var _snap_result: Variant = null

## Shared empty list of via points (packed arrays copy on write).
var _NO_POINTS: PackedVector3Array = PackedVector3Array()
var _heap_cost: PackedFloat64Array = PackedFloat64Array()
var _heap_state: PackedInt32Array = PackedInt32Array()


## `p_budget` is how far the model may move (the action's budget); negative
## means its full Movement characteristic.
## `p_descent_mode` decides how drops of 3" or more are taken (see
## Transitions.DescentMode); a move along a path from this field must be sent
## with the same mode.
## `p_zones` and `p_allow_rolls` change the enemy rule and forbid rolls, for a
## charge or a retreat (brief 007); a path from such a field is legal under
## the same settings.
## `p_goal` makes it a goal-directed field (see the class notes): the budget
## is then ignored (the whole table, no limit) and the search stops when it
## has found the cheapest way to the goal.
func _init(
	state: GameState, p_model_id: int, p_budget: float = -1.0, p_cell_size: float = CELL_SIZE,
	p_descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP, p_zones: EnemyZones = null,
	p_allow_rolls: bool = true, p_goal: ReachGoal = null
) -> void:
	descent_mode = p_descent_mode
	zones = p_zones
	allow_rolls = p_allow_rolls
	model_id = p_model_id
	cell_size = p_cell_size
	goal = p_goal
	built += 1
	var model: ModelState = state.get_model(model_id)
	if model == null:
		push_error("ReachField: no model with id %d" % model_id)
		return
	start = model.position
	budget = p_budget if p_budget >= 0.0 else model.movement
	if goal != null:
		budget = INF
	_start_2d = Vector2(start.x, start.z)
	legality = MoveLegality.new(state, model, null, zones)
	legality.descent_mode = descent_mode
	legality.allow_rolls = allow_rolls
	field = legality.field
	_radius = legality.radius
	_limit = budget + MARGIN_CELLS * cell_size
	for step: Vector2i in _STEPS:
		_step_lengths.append(Vector2(step).length() * cell_size)
	var t0: int = Time.get_ticks_usec()
	_build_grid(state)
	_rough = field.ground != null
	_build_states()
	_build_wall_lists()
	_build_jump_targets()
	var t1: int = Time.get_ticks_usec()
	if goal != null:
		_search_toward()
	else:
		_search()
	timings["setup_ms"] = (t1 - t0) / 1000.0
	timings["search_ms"] = (Time.get_ticks_usec() - t1) / 1000.0


## Makes queries offer `choice`'s route (see RouteChoice).
func set_route_choice(choice: RouteChoice) -> void:
	if choice == route_choice:
		return
	route_choice = choice
	_query_key = Vector4(INF, INF, INF, INF)
	_snap_point = Vector3(INF, INF, INF)


## A quick estimate of what a move to `point` costs on the route offered
## (path plus any stop surcharge), INF if it cannot be reached: what the
## search found, before the path is simplified and priced again (cost_to(),
## never more than this). For comparing many candidate destinations.
func estimate_cost(point: Vector3) -> float:
	_resolve(Vector2(point.x, point.z), _surfaces_for(point))
	if _query_anchor == NONE:
		return INF
	return _query_cost + field.stop_surcharge(_query_surface, legality.start_piece_ids)


## Goal-directed fields: whether the search got to a goal point (false if it
## ran out of places to go first, having then searched everywhere it can).
func goal_reached() -> bool:
	return _goal_best < INF


## Radius of the model's base, inches.
func base_radius() -> float:
	return _radius


## Whether the base centre can get to `point` and end its move there, with or
## without rolls. The point is on the floor whose height there is closest to
## point.y (within HeightField.TOLERANCE).
func is_reachable(point: Vector3) -> bool:
	_resolve(Vector2(point.x, point.z), _surfaces_for(point))
	return _query_anchor != NONE


## How many rolls the route offered to `point` makes at most (its tier): 0 for
## a safe route, UNREACHED if there is none.
func tier_at(point: Vector3) -> int:
	_resolve(Vector2(point.x, point.z), _surfaces_for(point))
	return _query_tier if _query_anchor != NONE else UNREACHED


## Whether `point` can only be reached with rolls (an orange destination).
func needs_rolls(point: Vector3) -> bool:
	return tier_at(point) > 0


## The rolls on the route offered to `point`, in order (see
## MoveSegment.rolls()); empty for a safe route or an unreachable point.
func rolls_to(point: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var path: Array[Vector3] = path_to(point)
	if path.is_empty():
		return result
	for segment: MoveSegment in legality.segments_for(start, path):
		result.append_array(segment.rolls())
	return result


## What a move to `point` along path_to() deducts (its path plus any low
## obstacle surcharge), or INF if `point` cannot be reached.
func cost_to(point: Vector3) -> float:
	var path: Array[Vector3] = path_to(point)
	if path.is_empty():
		return INF
	return _path_cost(path) + legality.stop_surcharge(path[path.size() - 1])


## The low obstacle surcharge for stopping at `point` (0 if none or unreachable).
func surcharge_at(point: Vector3) -> float:
	var path: Array[Vector3] = path_to(point)
	if path.is_empty():
		return 0.0
	return legality.stop_surcharge(path[path.size() - 1])


## Waypoints from the model's position to `point` (start excluded, the
## destination last, on its floor), ready for MoveCommand. Empty if `point`
## cannot be reached.
func path_to(point: Vector3) -> Array[Vector3]:
	_resolve(Vector2(point.x, point.z), _surfaces_for(point))
	return _query_path_now()


## How the segment from u to v of a path from this field is taken (a walk or
## a kind of wall crossing), for showing it.
func segment_kind(u: Vector3, v: Vector3) -> Transitions.Kind:
	legality.segment_cost(u, v)
	return legality.last_kind


## The destination closest to `point`: `point` itself if it is reachable, else
## the closest reachable centre position no more than `max_distance` away on
## the table plane, or null if there is none. The floor is the one at or near
## `point` (within max_distance) nearest its height, then the others, nearest
## height first. With the base
## radius as `max_distance` this is the destination for a cursor anywhere in
## the area the base edge can reach.
func closest_destination(point: Vector3, max_distance: float) -> Variant:
	if point == _snap_point and max_distance == _snap_max:
		return _snap_result
	_snap_point = point
	_snap_max = max_distance
	_snap_result = null
	if _cost.is_empty():
		return null
	var target: Vector2 = Vector2(point.x, point.z)
	# The floors there, and any whose edge is within reach of the cursor.
	var candidates: PackedInt32Array = field.surfaces_at(target)
	for s: HeightField.Surface in field.surfaces:
		if candidates.has(s.index):
			continue
		if s.is_table() or s.shape.signed_distance(target) <= max_distance:
			candidates.append(s.index)
	var order: Array[Vector2] = []
	for s: int in candidates:
		order.append(Vector2(absf(field.surface_height(s, target) - point.y), s))
	order.sort()
	for entry: Vector2 in order:
		var found: Variant = _closest_on_surface(target, int(entry.y), max_distance)
		if found != null:
			_snap_result = found
			break
	return _snap_result


func node_index(ix: int, iz: int) -> int:
	return iz * size_x + ix


func node_count() -> int:
	return size_x * size_z


func node_position_2d(index: int) -> Vector2:
	return origin + Vector2(index % size_x, index / size_x) * cell_size


func state_count() -> int:
	return _state_node.size()


## A state's position: its node, on its floor.
func state_position(index: int) -> Vector3:
	return _state_pos[index]


func state_surface(index: int) -> int:
	return _state_surface[index]


func state_node(index: int) -> int:
	return _state_node[index]


## Path cost to a state without any roll, INF if the safe search did not reach it.
func state_cost(index: int) -> float:
	return _safe_cost[index]


## The cheapest path cost to a state in any tier (with or without rolls).
func state_cost_with_rolls(index: int) -> float:
	return _any_cost[index]


## Whether a move may end on this state without a roll.
func is_state_safe(index: int) -> bool:
	return _safe_cost[index] + _surface_surcharge[_state_surface[index]] <= budget + EPSILON and _can_stand(index)


## Whether a move may end on this state, with or without rolls: the model may
## stop there, and its path plus any surcharge fits the movement left.
func is_state_reachable(index: int) -> bool:
	if _any_cost[index] + _surface_surcharge[_state_surface[index]] > budget + EPSILON:
		return false
	return _can_stand(index)


func _can_stand(index: int) -> bool:
	if _stand_ok[index] == 0:
		var ok: bool = legality.stop_result_if_passing(_state_pos_2d[index], _state_surface[index]) == MoveLegality.Result.OK
		_stand_ok[index] = 1 if ok else 2
	return _stand_ok[index] == 1


## The states at a node, one per floor the base may pass through there.
func states_at_node(node: int) -> PackedInt32Array:
	var result: PackedInt32Array = PackedInt32Array()
	if _node_first[node] == NONE:
		return result
	for k: int in range(_node_first[node], _node_end[node]):
		result.append(k)
	return result


func surface_height(surface: int, p: Vector2) -> float:
	return field.surface_height(surface, p)


## One layer per surface with somewhere to stop on it, for drawing the area the
## model may end its move in (see Layer).
func contour_layers() -> Array[Layer]:
	var layers: Array[Layer] = []
	var groups: Dictionary[int, bool] = {}
	for k: int in state_count():
		if is_state_reachable(k):
			groups[field.level_members(_state_surface[k])[0]] = true
	for first: int in groups:
		layers.append(_layer_for(first))
	return layers


## One layer for a whole level surface (all its pieces, so no outline at the
## seams between them). `surface` is the group's first member; they share a plane.
func _layer_for(surface: int) -> Layer:
	var members: PackedInt32Array = field.level_members(surface)
	var layer: Layer = Layer.new()
	layer.surface = surface
	var bounds_min: Vector2 = Vector2(INF, INF)
	var bounds_max: Vector2 = Vector2(-INF, -INF)
	for member: int in members:
		bounds_min = bounds_min.min(field.surfaces[member].bounds_min)
		bounds_max = bounds_max.max(field.surfaces[member].bounds_max)
	var low: Vector2 = (bounds_min - origin) / cell_size
	var high: Vector2 = (bounds_max - origin) / cell_size
	layer.ix0 = clampi(floori(low.x) - 1, 0, size_x - 1)
	layer.iz0 = clampi(floori(low.y) - 1, 0, size_z - 1)
	var ix1: int = clampi(ceili(high.x) + 1, 0, size_x - 1)
	var iz1: int = clampi(ceili(high.y) + 1, 0, size_z - 1)
	layer.size_x = ix1 - layer.ix0 + 1
	layer.size_z = iz1 - layer.iz0 + 1
	layer.values.resize(layer.size_x * layer.size_z)
	layer.risky_values.resize(layer.size_x * layer.size_z)
	layer.clip.resize(layer.size_x * layer.size_z)
	for j: int in layer.size_z:
		for i: int in layer.size_x:
			var node: int = node_index(layer.ix0 + i, layer.iz0 + j)
			var p: Vector2 = node_position_2d(node)
			var k: int = j * layer.size_x + i
			# Over the pieces the point is on (or the nearest one if none): the
			# lowest value, so the pieces read as one area.
			var on: PackedInt32Array = PackedInt32Array()
			var nearest: int = members[0]
			var nearest_distance: float = INF
			for member: int in members:
				var d: float = field.surfaces[member].shape.signed_distance(p)
				if d <= HeightField.EDGE_SLACK:
					on.append(member)
				if d < nearest_distance:
					nearest_distance = d
					nearest = member
			layer.clip[k] = field.level_visible_value(p, surface)
			if p.distance_to(_start_2d) > _limit:
				layer.values[k] = cell_size
				layer.risky_values[k] = cell_size
				continue
			if on.is_empty():
				on.append(nearest)
			var value: float = INF
			var risky: float = INF
			for member: int in on:
				var blocked: float = -legality.stand_value(p, member, CLEARANCE_CAP)
				value = minf(value, _node_value(node, member, blocked, _safe_cost))
				risky = minf(risky, _node_value(node, member, blocked, _any_cost))
			layer.values[k] = value
			layer.risky_values[k] = risky
			if risky < 0.0 and value >= 0.0:
				layer.has_risky = true
	return layer


## A node's contour value on `surface` from per-state `costs` (see Layer):
## `blocked` is minus the stand value there.
func _node_value(node: int, surface: int, blocked: float, costs: PackedFloat64Array) -> float:
	if blocked > EPSILON:
		return blocked
	var state: int = _state_at(node, surface)
	if state != NONE and costs[state] < INF:
		return maxf(costs[state] + _surface_surcharge[surface] - budget, blocked)
	return cell_size


func _build_grid(state: GameState) -> void:
	# Past the table edge by the margin too, so an area that runs to the edge
	# still closes on the grid. Nodes off the table are simply never legal.
	var margin: float = MARGIN_CELLS * cell_size
	var reach: float = budget + _radius + margin
	var left: int = maxi(floori(minf(reach, start.x + margin) / cell_size + EPSILON), 0)
	var right: int = maxi(floori(minf(reach, state.table_width - start.x + margin) / cell_size + EPSILON), 0)
	var near: int = maxi(floori(minf(reach, start.z + margin) / cell_size + EPSILON), 0)
	var far: int = maxi(floori(minf(reach, state.table_depth - start.z + margin) / cell_size + EPSILON), 0)
	size_x = left + right + 1
	size_z = near + far + 1
	origin = _start_2d - Vector2(left, near) * cell_size
	_start_node = node_index(left, near)


func _build_states() -> void:
	for s: int in field.surface_count():
		_surface_surcharge.append(field.stop_surcharge(s, legality.start_piece_ids))
	var count: int = node_count()
	_node_first.resize(count)
	_node_first.fill(NONE)
	_node_end.resize(count)
	_node_end.fill(NONE)
	_near_other_surface.resize(count)
	_new_tier_arrays()
	if goal != null:
		# Built when the search first touches them; the start first.
		_ensure_node(_start_node)
		return
	for node: int in count:
		_ensure_node(node)


## Builds the states at `node` if they are not built yet: one per floor the
## base may pass through there. Every per-state array grows with them (the
## current tier's too; the others catch up in _use_tier()).
func _ensure_node(node: int) -> void:
	if _node_first[node] != NONE:
		return
	_node_first[node] = _state_node.size()
	var p: Vector2 = node_position_2d(node)
	if node == _start_node:
		p = _start_2d
	# Every way there costs at least the distance on the table plane.
	if p.distance_to(_start_2d) <= _limit:
		for surface: int in field.surfaces_at(p):
			if not legality.passes(p, surface):
				continue
			var k: int = _state_node.size()
			_state_node.append(node)
			_state_surface.append(surface)
			_state_pos.append(legality.on_surface(p, surface))
			_state_pos_2d.append(p)
			_clearance.append(legality.clearance(p, surface, CLEARANCE_CAP))
			_state_h.append(goal.estimate(p) if goal != null else 0.0)
			if node == _start_node and legality.start_surfaces.has(surface):
				_start_states.append(k)
	_node_end[node] = _state_node.size()
	_grow_state_arrays()


## Grows the per-state arrays of the current tier (and those of every tier)
## to the number of states, new entries unreached.
## (Packed arrays are values in GDScript, so each is grown in place here.)
func _grow_state_arrays() -> void:
	var states: int = _state_node.size()
	if _stand_ok.size() < states:
		_stand_ok.resize(states)
	var old: int = _safe_cost.size()
	if old < states:
		_safe_cost.resize(states)
		_any_cost.resize(states)
		for i: int in range(old, states):
			_safe_cost[i] = INF
			_any_cost[i] = INF
	old = _cost.size()
	if old >= states:
		return
	_cost.resize(states)
	_parent.resize(states)
	_parent_checked.resize(states)
	_checked_cost.resize(states)
	_checked_parent.resize(states)
	_done.resize(states)
	_state_anchor.resize(states)
	for i: int in range(old, states):
		_cost[i] = INF
		_parent[i] = NONE
		_checked_cost[i] = INF
		_checked_parent[i] = NONE
		_state_anchor[i] = NONE


## Fresh search arrays for the tier about to be searched (new arrays, so a
## finished tier's arrays kept in _tiers are never touched).
func _new_tier_arrays() -> void:
	var states: int = _state_node.size()
	_cost = PackedFloat64Array()
	_cost.resize(states)
	_cost.fill(INF)
	_parent = PackedInt32Array()
	_parent.resize(states)
	_parent.fill(NONE)
	_parent_checked = PackedByteArray()
	_parent_checked.resize(states)
	_checked_cost = PackedFloat64Array()
	_checked_cost.resize(states)
	_checked_cost.fill(INF)
	_checked_parent = PackedInt32Array()
	_checked_parent.resize(states)
	_checked_parent.fill(NONE)
	_done = PackedByteArray()
	_done.resize(states)
	_state_anchor = PackedInt32Array()
	_state_anchor.resize(states)
	_state_anchor.fill(NONE)
	_heap_cost = PackedFloat64Array()
	_heap_state = PackedInt32Array()


func _tier_arrays() -> Dictionary:
	return {
		"cost": _cost, "parent": _parent, "parent_checked": _parent_checked, "checked_cost": _checked_cost,
		"checked_parent": _checked_parent, "done": _done, "state_anchor": _state_anchor,
		"heap_cost": _heap_cost, "heap_state": _heap_state,
	}


## Makes `tier` the one the search arrays belong to, keeping the current one's
## (queries add anchors to them). False if nothing reached that tier.
func _use_tier(tier: int) -> bool:
	if tier == _tier:
		return _tiers[tier] != null
	if _tiers[_tier] != null:
		_tiers[_tier] = _tier_arrays()
	if _tiers[tier] == null:
		return false
	_tier = tier
	var arrays: Dictionary = _tiers[tier]
	_cost = arrays["cost"]
	_parent = arrays["parent"]
	_parent_checked = arrays["parent_checked"]
	_checked_cost = arrays["checked_cost"]
	_checked_parent = arrays["checked_parent"]
	_done = arrays["done"]
	_state_anchor = arrays["state_anchor"]
	_heap_cost = arrays["heap_cost"]
	_heap_state = arrays["heap_state"]
	# States built while another tier was searched.
	_grow_state_arrays()
	return true


## Whether the search may change surface at `node`: a state on another
## surface within a step (worked out when first asked).
func _near_other(node: int) -> bool:
	if _near_other_surface[node] == 0:
		_near_other_surface[node] = 2 if _has_other_surface_near(node) else 1
	return _near_other_surface[node] == 2


func _has_other_surface_near(node: int) -> bool:
	var first: int = _node_first[node]
	var last: int = _node_end[node]
	if last - first > 1:
		return true
	if last == first:
		return false
	var own: int = _state_surface[first]
	var ix: int = node % size_x
	var iz: int = node / size_x
	for step: Vector2i in _STEPS:
		var nx: int = ix + step.x
		var nz: int = iz + step.y
		if nx < 0 or nz < 0 or nx >= size_x or nz >= size_z:
			continue
		var other_node: int = nz * size_x + nx
		_ensure_node(other_node)
		for k: int in range(_node_first[other_node], _node_end[other_node]):
			if _state_surface[k] != own:
				return true
	return false


## For climbing: which surfaces' footprints come within reach of a node. Each
## surface's footprint, grown by the reach, as a rectangle of nodes; the list
## for a node is made when first asked (_walls_near()).
func _build_wall_lists() -> void:
	var reach: float = _radius + _wall_reach()
	for s: HeightField.Surface in field.surfaces:
		if s.is_table():
			continue
		var low: Vector2 = (s.bounds_min - Vector2(reach, reach) - origin) / cell_size
		var high: Vector2 = (s.bounds_max + Vector2(reach, reach) - origin) / cell_size
		var rect: Vector4i = Vector4i(
			maxi(floori(low.x), 0), maxi(floori(low.y), 0), mini(ceili(high.x), size_x - 1), mini(ceili(high.y), size_z - 1)
		)
		if rect.x <= rect.z and rect.y <= rect.w:
			_wall_rects.append(rect)
			_wall_rect_surfaces.append(s.index)


## The surfaces whose footprints come within reach of `node` (see _build_wall_lists()).
func _walls_near(node: int) -> PackedInt32Array:
	if _wall_surfaces_near.has(node):
		return _wall_surfaces_near[node]
	var ix: int = node % size_x
	var iz: int = node / size_x
	var result: PackedInt32Array = PackedInt32Array()
	for i: int in _wall_rects.size():
		var rect: Vector4i = _wall_rects[i]
		if ix >= rect.x and iz >= rect.y and ix <= rect.z and iz <= rect.w:
			result.append(_wall_rect_surfaces[i])
	_wall_surfaces_near[node] = result
	return result


## For jumping: per surface, the others whose footprints come within the jump
## limit (not the table, not the same level).
func _build_jump_targets() -> void:
	_jump_targets.resize(field.surface_count())
	var limit: float = legality.jump_limit
	if limit < MoveLegality.MIN_GAP:
		return
	for a: HeightField.Surface in field.surfaces:
		if a.is_table():
			continue
		# Only surfaces whose bounds come within the jump limit (the height
		# field's grid; lowest index first, as a full scan would give).
		for index: int in field.surfaces_near_box(a.bounds_min, a.bounds_max, limit):
			var b: HeightField.Surface = field.surfaces[index]
			if b.is_table() or b.index == a.index or field.same_level(a.index, b.index):
				continue
			_jump_targets[a.index].append(b.index)


## How far from a wall a node may be and still walk to it and cross it.
func _wall_reach() -> float:
	return cell_size * 1.5


## One search per tier (see the class notes), then the per-state costs over all tiers.
func _search() -> void:
	_seed_anchors.resize(MAX_ROLLS + 1)
	_tiers.resize(MAX_ROLLS + 1)
	_tiers.fill(null)
	for tier: int in MAX_ROLLS + 1:
		_tier = tier
		if tier == 0:
			for k: int in _start_states:
				var anchor: int = _add_anchor(_state_pos[k], _state_surface[k], 0.0, NONE, PackedVector3Array(), _clearance[k])
				_state_anchor[k] = anchor
				_cost[k] = 0.0
				_parent[k] = anchor
				_parent_checked[k] = 1
				_heap_push(0.0, k)
		else:
			if _seed_anchors[tier].is_empty():
				continue
			_new_tier_arrays()
			for anchor: int in _seed_anchors[tier]:
				_join_anchor(anchor)
		var tier_started: int = Time.get_ticks_usec()
		_run_search()
		_heap_cost.clear()
		_heap_state.clear()
		timings["tier_%d_ms" % tier] = (Time.get_ticks_usec() - tier_started) / 1000.0
		_tiers[tier] = _tier_arrays()
		if tier == 0:
			_safe_cost = _cost
			_any_cost = _cost.duplicate()
		else:
			for k: int in _cost.size():
				if _cost[k] < _any_cost[k]:
					_any_cost[k] = _cost[k]
	_use_tier(0)


## The goal-directed search (see the class notes): A* towards the goal, tier
## by tier. Roll-free only: one pass with no bound. With rolls: rounds of a
## rising bound on cost plus estimate, each tier resumed from its own heap
## up to the bound (its new seeds joined first), until the best goal point
## found is within the bound or every heap is empty.
func _search_toward() -> void:
	_seed_anchors.resize(MAX_ROLLS + 1)
	_seeds_joined.resize(MAX_ROLLS + 1)
	_tiers.resize(MAX_ROLLS + 1)
	_tiers.fill(null)
	_index_goal_points()
	_tier = 0
	for k: int in _start_states:
		var anchor: int = _add_anchor(_state_pos[k], _state_surface[k], 0.0, NONE, PackedVector3Array(), _clearance[k])
		_state_anchor[k] = anchor
		_cost[k] = 0.0
		_parent[k] = anchor
		_parent_checked[k] = 1
		_heap_push(_state_h[k], k)
	_tiers[0] = _tier_arrays()
	var tier_count: int = MAX_ROLLS + 1 if allow_rolls else 1
	var bound: float = INF
	if tier_count > 1:
		bound = goal.estimate(_start_2d) + GOAL_ROUND
	var started: int = Time.get_ticks_usec()
	while true:
		var open: bool = false
		for tier: int in tier_count:
			if _tiers[tier] == null:
				if _seed_anchors[tier].size() == _seeds_joined[tier]:
					continue
				_tiers[_tier] = _tier_arrays()
				_tier = tier
				_new_tier_arrays()
				_tiers[tier] = _tier_arrays()
			_use_tier(tier)
			for i: int in range(_seeds_joined[tier], _seed_anchors[tier].size()):
				_join_anchor(_seed_anchors[tier][i])
			_seeds_joined[tier] = _seed_anchors[tier].size()
			_run_search(bound)
			_tiers[tier] = _tier_arrays()
			open = open or not _heap_cost.is_empty()
		if _goal_best <= bound or not open:
			break
		bound += GOAL_ROUND
	timings["goal_ms"] = (Time.get_ticks_usec() - started) / 1000.0
	_use_tier(0)


## Goal points by the nodes within two cells of them (as _best_source() looks).
func _index_goal_points() -> void:
	goal_costs.resize(goal.points.size())
	goal_costs.fill(INF)
	for i: int in goal.points.size():
		var p: Vector3 = goal.points[i]
		var local: Vector2 = (Vector2(p.x, p.z) - origin) / cell_size
		for dz: int in range(-2, 3):
			for dx: int in range(-2, 3):
				var nx: int = roundi(local.x) + dx
				var nz: int = roundi(local.y) + dz
				if nx < 0 or nz < 0 or nx >= size_x or nz >= size_z:
					continue
				var node: int = nz * size_x + nx
				if not _goal_near.has(node):
					_goal_near[node] = PackedInt32Array()
				_goal_near[node].append(i)


## A goal-directed field: a state just taken has `cost`; the goal points it
## can walk straight to give an upper bound on the best goal cost.
func _check_goal(state: int) -> void:
	var node: int = _state_node[state]
	if not _goal_near.has(node):
		return
	var surface: int = _state_surface[state]
	var here: Vector2 = _state_pos_2d[state]
	for i: int in _goal_near[node]:
		if goal.surfaces[i] != surface:
			continue
		var p: Vector3 = goal.points[i]
		var there: Vector2 = Vector2(p.x, p.z)
		var cost: float = _cost[state] + legality.walk_length(here, there, surface) + _surface_surcharge[surface]
		if cost >= goal_costs[i]:
			continue
		if here.distance_to(there) > EPSILON and not legality.walk_ok(here, there, surface):
			continue
		goal_costs[i] = cost
		_goal_best = minf(_goal_best, cost)


## Takes states from the current tier's heap, cheapest first, until it is
## empty or (goal-directed) the next would cost more than `stop_at` with the
## goal's estimate added.
func _run_search(stop_at: float = INF) -> void:
	while not _heap_cost.is_empty():
		var key: float = _heap_cost[0]
		if key > stop_at or key > _goal_best + GOAL_SLACK:
			break
		var state: int = _heap_pop()
		if _done[state] == 1 or key > _cost[state] + _state_h[state]:
			continue
		if not _confirm_parent(state):
			_done[state] = 1
			continue
		_done[state] = 1
		expanded += 1
		if _cost[state] > _limit:
			break
		if goal != null:
			# A* takes states in order of cost plus estimate, so the costs
			# over the tiers are kept as states are taken.
			if _tier == 0:
				_safe_cost[state] = _cost[state]
			_check_goal(state)
		# A lower tier got here as cheaply, with fewer rolls: whatever follows
		# from here is no better in this tier.
		if _tier > 0 and _any_cost[state] <= _cost[state] + EPSILON:
			continue
		if goal != null and _cost[state] < _any_cost[state]:
			_any_cost[state] = _cost[state]
		_expand_walks(state)
		_expand_switches(state)
		_expand_walls(state)


## Walks to neighbouring nodes on the same surface.
func _expand_walks(state: int) -> void:
	var node: int = _state_node[state]
	var ix: int = node % size_x
	var iz: int = node / size_x
	var surface: int = _state_surface[state]
	var here: Vector2 = _state_pos_2d[state]
	var here_3d: Vector3 = _state_pos[state]
	var own: int = _anchor_of(state)
	var via: int = _parent[state]
	var via_3d: Vector3 = _anchor_pos[via]
	var via_cost: float = _anchor_cost[via]
	var cost_here: float = _cost[state]
	var here_clearance: float = _clearance[state]
	# On shaped ground a straight walk is longer than its ends are apart: the
	# step's length is worked out, the line from further back is when it is
	# confirmed (_confirm_parent()).
	var rough: bool = _rough and surface == HeightField.TABLE
	for s: int in _STEPS.size():
		var nx: int = ix + _STEPS[s].x
		var nz: int = iz + _STEPS[s].y
		if nx < 0 or nz < 0 or nx >= size_x or nz >= size_z:
			continue
		var next_node: int = nz * size_x + nx
		_ensure_node(next_node)
		var next: int = _node_first[next_node]
		var next_end: int = _node_end[next_node]
		while next < next_end and _state_surface[next] != surface:
			next += 1
		if next == next_end or _done[next] == 1:
			continue
		var there_3d: Vector3 = _state_pos[next]
		var lazy_cost: float = via_cost + via_3d.distance_to(there_3d)
		var step_cost: float = cost_here + here_3d.distance_to(there_3d)
		if minf(lazy_cost, step_cost) >= _cost[next] and step_cost >= _checked_cost[next]:
			continue
		if rough:
			step_cost = cost_here + field.ground.step_length(here, _state_pos_2d[next], here_3d.y, there_3d.y)
			if minf(lazy_cost, step_cost) >= _cost[next] and step_cost >= _checked_cost[next]:
				continue
		# The grid step itself must be legal, so the fallback always has one.
		if (
			minf(here_clearance, _clearance[next]) < _step_lengths[s] * 0.5
			and not legality.walk_ok(here, _state_pos_2d[next], surface)
		):
			continue
		if step_cost < _checked_cost[next]:
			_checked_cost[next] = step_cost
			_checked_parent[next] = own
		if lazy_cost < _cost[next]:
			_cost[next] = lazy_cost
			_parent[next] = via
			_parent_checked[next] = 1 if via == own and not rough else 0
			_heap_push(lazy_cost + _state_h[next], next)
		elif step_cost < _cost[next]:
			_cost[next] = step_cost
			_parent[next] = own
			_parent_checked[next] = 1
			_heap_push(step_cost + _state_h[next], next)


## Changes to another surface at the same height, on the way to a neighbouring
## node (or at this node).
func _expand_switches(state: int) -> void:
	var node: int = _state_node[state]
	if not _near_other(node):
		return
	var ix: int = node % size_x
	var iz: int = node / size_x
	var surface: int = _state_surface[state]
	var here: Vector2 = _state_pos_2d[state]
	for s: int in _STEPS.size() + 1:
		var nx: int = ix
		var nz: int = iz
		if s < _STEPS.size():
			nx += _STEPS[s].x
			nz += _STEPS[s].y
		if nx < 0 or nz < 0 or nx >= size_x or nz >= size_z:
			continue
		var next_node: int = nz * size_x + nx
		_ensure_node(next_node)
		for next: int in range(_node_first[next_node], _node_end[next_node]):
			var other: int = _state_surface[next]
			if other == surface or _done[next] == 1:
				continue
			var there: Vector2 = _state_pos_2d[next]
			# The two surfaces must come within the tolerance of each other between
			# the two points: they are planes, so the ends decide it.
			var gap_here: float = _state_pos[state].y - field.surface_height(other, here)
			var gap_there: float = field.surface_height(surface, there) - _state_pos[next].y
			var slack: float = HeightField.TOLERANCE * 0.5
			if _rough:
				if minf(absf(gap_here), absf(gap_there)) > 2.0:
					continue
			elif (gap_here > slack and gap_there > slack) or (gap_here < -slack and gap_there < -slack):
				continue
			var meet: Variant = _meeting_point(here, there, surface, other)
			if meet == null:
				continue
			var q: Vector2 = meet
			var to_meet: float = legality.walk_length(here, q, surface)
			var cost: float = _cost[state] + to_meet + legality.walk_length(q, there, other)
			if cost >= _cost[next] and cost >= _checked_cost[next]:
				continue
			if not legality.walk_ok(here, q, surface):
				continue
			if not legality.walk_ok(q, there, other):
				continue
			var anchor: int = _add_anchor(
				legality.on_surface(q, other), other, _cost[state] + to_meet, _anchor_of(state),
				PackedVector3Array(), legality.clearance(q, other, CLEARANCE_CAP)
			)
			_offer_checked(next, cost, anchor)


## Where two surfaces meet at the same height on the way from a to b, or null.
func _meeting_point(a: Vector2, b: Vector2, from: int, to: int) -> Variant:
	var range_from: Vector2 = PlanarGeometry.segment_polygon_clip(a, b, field.surfaces[from].polygon)
	var range_to: Vector2 = PlanarGeometry.segment_polygon_clip(a, b, field.surfaces[to].polygon)
	var t0: float = maxf(range_from.x, range_to.x)
	var t1: float = minf(range_from.y, range_to.y)
	if t0 > t1:
		return null
	if _rough and (from == HeightField.TABLE or to == HeightField.TABLE):
		return _ground_meeting(a.lerp(b, t0), a.lerp(b, t1), from, to)
	var f0: float = field.surface_height(from, a) - field.surface_height(to, a)
	var f1: float = field.surface_height(from, b) - field.surface_height(to, b)
	var t: float = t0
	if absf(f1 - f0) > 1e-9:
		t = clampf(f0 / (f0 - f1), t0, t1)
	var q: Vector2 = a.lerp(b, t)
	var gap: float = absf(field.surface_height(from, q) - field.surface_height(to, q))
	if gap > HeightField.TOLERANCE * 0.5:
		return null
	if not field.is_floor(q, from) or not field.is_floor(q, to):
		return null
	return q


## _meeting_point() where one of the two floors is the shaped ground.
func _ground_meeting(a: Vector2, b: Vector2, from: int, to: int) -> Variant:
	var count: int = 6
	var last_t: float = 0.0
	var last_gap: float = 0.0
	for k: int in count + 1:
		var t: float = float(k) / count
		var gap: float = field.surface_height(from, a.lerp(b, t)) - field.surface_height(to, a.lerp(b, t))
		if k > 0 and gap * last_gap < 0.0:
			var low: float = last_t
			var high: float = t
			for _i: int in 12:
				var middle: float = (low + high) * 0.5
				var q: Vector2 = a.lerp(b, middle)
				if (field.surface_height(from, q) - field.surface_height(to, q)) * last_gap > 0.0:
					low = middle
				else:
					high = middle
			t = (low + high) * 0.5
			gap = field.surface_height(from, a.lerp(b, t)) - field.surface_height(to, a.lerp(b, t))
		if absf(gap) <= HeightField.TOLERANCE * 0.5:
			var meet: Vector2 = a.lerp(b, t)
			return meet if field.is_floor(meet, from) and field.is_floor(meet, to) else null
		last_t = t
		last_gap = gap
	return null


## Wall crossings from a state near a wall (up) or near the edge of its surface (down).
func _expand_walls(state: int) -> void:
	var surface: int = _state_surface[state]
	var here: Vector2 = _state_pos_2d[state]
	var node: int = _state_node[state]
	var reach: float = _wall_reach()
	# Up: walk straight to the closest point of the wall until the base touches it.
	for high: int in _walls_near(node):
		if high == surface:
			continue
		var polygon: PackedVector2Array = field.surfaces[high].polygon
		var d: float = field.surfaces[high].shape.signed_distance(here)
		if d < _radius - MoveLegality.TOUCH_SLACK or d > _radius + reach:
			continue
		var top: Vector2 = PlanarGeometry.closest_point_on_polygon(here, polygon)
		var touch: Vector2 = top + (here - top) / d * _radius
		if field.surface_height(high, top) <= field.surface_height(surface, touch) + HeightField.TOLERANCE:
			continue
		_try_wall(state, touch, surface, top, high)
	if _rough:
		_expand_ground_walls(state)
	# Down: walk to the edge of this surface and step off it.
	if surface == HeightField.TABLE:
		return
	var own: PackedVector2Array = field.surfaces[surface].polygon
	if -field.surfaces[surface].shape.signed_distance(here) > reach:
		return
	var n: int = own.size()
	var orientation: float = signf(PlanarGeometry.polygon_double_area(own))
	for i: int in n:
		var a: Vector2 = own[i]
		var b: Vector2 = own[(i + 1) % n]
		var normal: Vector2 = _outward_normal(own, i, orientation)
		var at: Vector2 = PlanarGeometry.closest_point_on_segment(here, a, b)
		if here.distance_to(at) > reach + EPSILON:
			continue
		var directions: Array[Vector2] = [normal]
		if at.distance_to(a) < EPSILON:
			directions.append((normal + _outward_normal(own, (i + n - 1) % n, orientation)).normalized())
		elif at.distance_to(b) < EPSILON:
			directions.append((normal + _outward_normal(own, (i + 1) % n, orientation)).normalized())
		var edge_height: float = field.surface_height(surface, at)
		for direction: Vector2 in directions:
			_try_jumps(state, at, surface, direction)
			var land: Vector2 = at + direction * _radius
			var below: int = NONE
			for s: int in field.surfaces_at(land):
				if field.surface_height(s, land) < edge_height - HeightField.TOLERANCE:
					below = s
			if below != NONE:
				_try_wall(state, at, surface, land, below)


## Crossings of the shaped ground's walls from a state near one: up from its
## low side, down (and jumps) from its high side. The nearest wall each way,
## and the nearest one facing another way.
func _expand_ground_walls(state: int) -> void:
	var surface: int = _state_surface[state]
	var here: Vector2 = _state_pos_2d[state]
	var ground: Ground = field.ground
	var reach: float = cell_size
	if ground.wall_distance(here) > _radius + reach or _clearance[state] > reach:
		return
	var y: float = _state_pos[state].y
	var up: Array[Dictionary] = []
	var down: Array[Dictionary] = []
	for wall: Ground.Wall in ground.walls_near(here, here, _radius + reach):
		var t: float = wall.along(here)
		var q: Vector2 = wall.a.lerp(wall.b, t)
		var d: float = here.distance_to(q)
		if wall.rise_at(t) < Ground.MIN_STEP or d < EPSILON:
			continue
		if (here - q).dot(wall.high) < 0.0:
			if d <= _radius + reach and wall.top_at(t) > y + HeightField.TOLERANCE:
				_keep_nearest(up, d, q, wall.high)
		elif surface == HeightField.TABLE and d <= reach:
			_keep_nearest(down, d, q, wall.high)
	for found: Dictionary in up:
		var q: Vector2 = found["q"]
		if _arrival_near_is_as_cheap(q, HeightField.TABLE, _cost[state] + here.distance_to(q), 0, _tier):
			continue
		var low: Vector2 = _clear_of_walls(q + (here - q).normalized() * _radius, surface)
		var high: Vector2 = q + (q - low).normalized() * GROUND_STEP
		_try_wall(state, low, surface, high, HeightField.TABLE)
	for found: Dictionary in down:
		var q: Vector2 = found["q"]
		var normal: Vector2 = found["high"]
		var at: Vector2 = q + normal * GROUND_STEP
		_try_ground_jump(state, at, -normal)
		if _arrival_near_is_as_cheap(q - normal * _radius, HeightField.TABLE, _cost[state] + here.distance_to(q) + _radius, 0, _tier):
			continue
		var land: Vector2 = _clear_of_walls(q - normal * _radius, HeightField.TABLE)
		var edge_height: float = ground.height_at(at)
		var below: int = NONE
		for s: int in field.surfaces_at(land):
			if field.surface_height(s, land) < edge_height - HeightField.TOLERANCE:
				below = s
		if below != NONE:
			_try_wall(state, at, HeightField.TABLE, land, below)


## Keeps the nearest wall found, and the nearest facing well away from it.
static func _keep_nearest(list: Array[Dictionary], d: float, q: Vector2, high: Vector2) -> void:
	var entry: Dictionary = {"d": d, "q": q, "high": high}
	if list.is_empty():
		list.append(entry)
	elif d < float(list[0]["d"]):
		if high.dot(list[0]["high"]) < 0.5:
			if list.size() > 1:
				list[1] = list[0]
			else:
				list.append(list[0])
		elif list.size() > 1 and high.dot(list[1]["high"]) >= 0.5:
			list.remove_at(1)
		list[0] = entry
	elif high.dot(list[0]["high"]) < 0.5 and (list.size() < 2 or d < float(list[1]["d"])):
		if list.size() > 1:
			list[1] = entry
		else:
			list.append(entry)


## p moved off the walls of the shaped ground a base there would stick into.
func _clear_of_walls(p: Vector2, surface: int) -> Vector2:
	var target: float = _radius - Ground.WALL_SLACK * 0.3
	for _i: int in 4:
		var y: float = field.surface_height(surface, p)
		var moved: bool = false
		for wall: Ground.Wall in field.ground.walls_near(p, p, _radius):
			var t: float = wall.along(p)
			var q: Vector2 = wall.a.lerp(wall.b, t)
			var d: float = p.distance_to(q)
			if d >= target or d < EPSILON or (p - q).dot(wall.high) > 0.0 or wall.top_at(t) - y <= Ground.MIN_STEP:
				continue
			p += (p - q) / d * (target - d + 0.0005)
			moved = true
		if not moved:
			break
	return p


## Jumps off the edge of the shaped ground at `at` along `direction`: to the
## first ground wall facing back, or the first piece's edge.
func _try_ground_jump(state: int, at: Vector2, direction: Vector2) -> void:
	if legality.jump_limit < MoveLegality.MIN_GAP:
		return
	var from: Vector2 = at + direction * GROUND_STEP * 2.0
	var far: Vector2 = at + direction * legality.jump_limit
	_try_jump_to_ground(state, at, from, far, HeightField.TABLE)
	for target: int in field.surfaces_near_box(at.min(far), at.max(far), 0.0):
		if target == HeightField.TABLE:
			continue
		var span: Vector2 = PlanarGeometry.segment_polygon_clip(at, far, field.surfaces[target].polygon)
		if span.x <= span.y and span.x * at.distance_to(far) >= MoveLegality.MIN_GAP:
			_try_wall(state, at, HeightField.TABLE, at.lerp(far, span.x), target, true)


func _try_jump_to_ground(state: int, at: Vector2, from: Vector2, far: Vector2, surface: int) -> void:
	var length: float = from.distance_to(far)
	if length < MoveLegality.MIN_GAP:
		return
	for crossing: Vector2 in field.ground.crossings(from, far):
		if crossing.y > 0.0:
			var to: Vector2 = from.lerp(far, minf(crossing.x + GROUND_STEP / length, 1.0))
			_try_wall(state, at, surface, to, HeightField.TABLE, true)
			return


## Outward unit normal of edge i of a convex polygon (`orientation` is the sign
## of its area).
static func _outward_normal(polygon: PackedVector2Array, i: int, orientation: float) -> Vector2:
	var edge: Vector2 = polygon[(i + 1) % polygon.size()] - polygon[i]
	return Vector2(edge.y, -edge.x).normalized() * orientation


## Gap jumps off the edge of `surface` from a state near it: straight out
## along the edge's outward normal (and the corner's bisector), to the first
## surface within the jump limit that way.
func _try_jumps(state: int, at: Vector2, surface: int, direction: Vector2) -> void:
	if _rough and legality.jump_limit >= MoveLegality.MIN_GAP:
		_try_jump_to_ground(state, at, at, at + direction * legality.jump_limit, surface)
	var targets: PackedInt32Array = _jump_targets[surface]
	if targets.is_empty():
		return
	var far: Vector2 = at + direction * (legality.jump_limit + EPSILON)
	var length: float = at.distance_to(far)
	for target: int in targets:
		var span: Vector2 = PlanarGeometry.segment_polygon_clip(at, far, field.surfaces[target].polygon)
		if span.x > span.y or span.x * length < MoveLegality.MIN_GAP:
			continue
		_try_wall(state, at, surface, at.lerp(far, span.x), target, true)



## Walks from the state to `from` on `from_surface`, crosses to `to` on
## `to_surface` (over a wall, or jumping a gap if `jump`), and joins the
## arrival point to the nodes around it. A crossing that makes k rolls
## arrives in tier _tier + k instead: its arrival point becomes a seed there.
func _try_wall(state: int, from: Vector2, from_surface: int, to: Vector2, to_surface: int, jump: bool = false) -> void:
	var here: Vector2 = _state_pos_2d[state]
	# States expand cheapest first, so a crossing already made close by is
	# usually at least as good: skip this one if an arrival point near `to`
	# plus the way from it is no dearer than the least this one could cost,
	# with no more rolls.
	var least: float = _cost[state] + here.distance_to(from) + from.distance_to(to)
	if _arrival_near_is_as_cheap(to, to_surface, least, 0, _tier):
		return
	if not field.is_floor(from, from_surface) or not field.is_floor(to, to_surface):
		return
	var walk: float = 0.0
	if here.distance_to(from) > EPSILON:
		if not legality.walk_ok(here, from, from_surface):
			return
		walk = legality.walk_length(here, from, from_surface)
	var crossing: float = (
		legality.jump_cost(from, from_surface, to, to_surface) if jump
		else legality.wall_cost(from, from_surface, to, to_surface)
	)
	if crossing == INF:
		return
	var tier: int = _tier + legality.last_rolls
	if tier > MAX_ROLLS:
		return
	var arrival_cost: float = _cost[state] + walk + crossing
	if arrival_cost > _limit:
		return
	if tier > _tier and _arrival_near_is_as_cheap(to, to_surface, arrival_cost, _tier + 1, tier):
		return
	var via: PackedVector3Array = PackedVector3Array()
	if here.distance_to(from) > EPSILON:
		via.append(legality.on_surface(from, from_surface))
	else:
		via.append(_state_pos[state])
	# Even with nothing to join, the arrival point may be a destination (a
	# centre on a straight ledge) or lead to one.
	var anchor: int = _add_anchor(
		legality.on_surface(to, to_surface), to_surface, arrival_cost, _anchor_of(state), via,
		legality.clearance(to, to_surface, CLEARANCE_CAP), tier
	)
	_register_anchor(anchor, to)
	if tier == _tier:
		_join_anchor(anchor)
	else:
		_seed_anchors[tier].append(anchor)


## Offers an arrival anchor of the current tier to the states around it.
func _join_anchor(anchor: int) -> void:
	var at: Vector3 = _anchor_pos[anchor]
	var to: Vector2 = Vector2(at.x, at.z)
	var to_surface: int = _anchor_surface[anchor]
	var arrival_cost: float = _anchor_cost[anchor]
	var local: Vector2 = (to - origin) / cell_size
	var span: int = 2
	var reach: float = cell_size * 1.5 + EPSILON
	for dz: int in range(-span, span + 1):
		for dx: int in range(-span, span + 1):
			var nx: int = roundi(local.x) + dx
			var nz: int = roundi(local.y) + dz
			if nx < 0 or nz < 0 or nx >= size_x or nz >= size_z:
				continue
			_ensure_node(nz * size_x + nx)
			var next: int = _state_at(nz * size_x + nx, to_surface)
			if next == NONE or _done[next] == 1:
				continue
			var there: Vector2 = _state_pos_2d[next]
			if there.distance_to(to) > reach:
				continue
			var cost: float = arrival_cost + legality.walk_length(to, there, to_surface)
			if cost >= _cost[next] and cost >= _checked_cost[next]:
				continue
			if not legality.walk_ok(to, there, to_surface):
				continue
			_offer_checked(next, cost, anchor)


## Whether an arrival anchor of a tier from `tier_from` to `tier_to` on
## `surface` within a cell of p costs no more than `cost` once the way from it
## to p is added.
func _arrival_near_is_as_cheap(p: Vector2, surface: int, cost: float, tier_from: int, tier_to: int) -> bool:
	var local: Vector2 = (p - origin) / cell_size
	var cx: int = roundi(local.x)
	var cz: int = roundi(local.y)
	for tier: int in range(tier_from, tier_to + 1):
		for dz: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var nx: int = cx + dx
				var nz: int = cz + dz
				if nx < 0 or nz < 0 or nx >= size_x or nz >= size_z:
					continue
				var key: int = _near_key(nz * size_x + nx, tier)
				if not _anchors_near_node.has(key):
					continue
				for anchor: int in _anchors_near_node[key]:
					if _anchor_surface[anchor] != surface:
						continue
					var at: Vector3 = _anchor_pos[anchor]
					if _rough and absf(at.y - field.surface_height(surface, p)) > Ground.MIN_STEP:
						continue
					if _anchor_cost[anchor] + Vector2(at.x, at.z).distance_to(p) <= cost:
						return true
	return false


## Key of _anchors_near_node for a node and a tier.
func _near_key(node: int, tier: int) -> int:
	return tier * node_count() + node


## Offers a parent whose line has been checked.
func _offer_checked(state: int, cost: float, anchor: int) -> void:
	if cost < _checked_cost[state]:
		_checked_cost[state] = cost
		_checked_parent[state] = anchor
	if cost < _cost[state]:
		_cost[state] = cost
		_parent[state] = anchor
		_parent_checked[state] = 1
		_heap_push(cost + _state_h[state], state)


## Checks the straight line from a state's parent. If it is not legal, falls
## back to the cheapest checked parent offered to it. Returns false if there is
## none (cannot happen in practice: it was reached by one).
func _confirm_parent(state: int) -> bool:
	if _parent_checked[state] == 1:
		return true
	var parent: int = _parent[state]
	var surface: int = _state_surface[state]
	var from: Vector2 = Vector2(_anchor_pos[parent].x, _anchor_pos[parent].z)
	var here: Vector2 = _state_pos_2d[state]
	var length: float = from.distance_to(here)
	if (
		_anchor_surface[parent] == surface
		and (
			minf(_anchor_clearance[parent], _clearance[state]) >= length * 0.5
			or legality.walk_ok(from, here, surface)
		)
	):
		if not (_rough and surface == HeightField.TABLE):
			_parent_checked[state] = 1
			return true
		var walked: float = _anchor_cost[parent] + field.ground.walk_length(from, here)
		if walked <= _checked_cost[state]:
			_cost[state] = walked
			_parent_checked[state] = 1
			return true
	_cost[state] = _checked_cost[state]
	_parent[state] = _checked_parent[state]
	_parent_checked[state] = 1
	return _parent[state] != NONE


## The state at `node` on `surface`, or NONE (also if the node is not built:
## nothing has reached it).
func _state_at(node: int, surface: int) -> int:
	if _node_first[node] == NONE:
		return NONE
	for k: int in range(_node_first[node], _node_end[node]):
		if _state_surface[k] == surface:
			return k
	return NONE


func _anchor_of(state: int) -> int:
	if _state_anchor[state] == NONE:
		_state_anchor[state] = _add_anchor(
			_state_pos[state], _state_surface[state], _cost[state], _parent[state],
			_NO_POINTS, _clearance[state]
		)
	return _state_anchor[state]


func _add_anchor(
	pos: Vector3, surface: int, cost: float, prev: int, via: PackedVector3Array, clearance: float, tier: int = -1
) -> int:
	_anchor_tier.append(_tier if tier < 0 else tier)
	_anchor_pos.append(pos)
	_anchor_surface.append(surface)
	_anchor_cost.append(cost)
	_anchor_prev.append(prev)
	_anchor_via.append(via)
	_anchor_clearance.append(clearance)
	return _anchor_pos.size() - 1


func _register_anchor(anchor: int, p: Vector2) -> void:
	var local: Vector2 = (p - origin) / cell_size
	var nx: int = clampi(roundi(local.x), 0, size_x - 1)
	var nz: int = clampi(roundi(local.y), 0, size_z - 1)
	var key: int = _near_key(node_index(nx, nz), _anchor_tier[anchor])
	if not _anchors_near_node.has(key):
		_anchors_near_node[key] = PackedInt32Array()
	_anchors_near_node[key].append(anchor)


## The surfaces a query point may be on, nearest its height first.
func _surfaces_for(point: Vector3) -> PackedInt32Array:
	return legality.surfaces_at(point)


func _resolve(target: Vector2, surfaces: PackedInt32Array) -> void:
	var key: Vector4 = Vector4(target.x, target.y, surfaces[0] if not surfaces.is_empty() else -1, surfaces.size())
	if key == _query_key:
		return
	_query_key = key
	_query_anchor = NONE
	_query_surface = NONE
	_query_tier = UNREACHED
	_query_cost = INF
	_query_path_ready = false
	if _cost.is_empty() or _start_states.is_empty():
		return
	var stoppable: PackedInt32Array = PackedInt32Array()
	for surface: int in surfaces:
		if legality.point_result(target, surface) == MoveLegality.Result.OK:
			stoppable.append(surface)
	if stoppable.is_empty():
		return
	# SAFEST: the lowest tier that reaches it (ruling 8), the cheapest there.
	# SAFE_ONLY: tier 0 only. SHORTEST: the cheapest over every tier, the
	# lower tier on a tie.
	var last_tier: int = 0 if route_choice == RouteChoice.SAFE_ONLY else MAX_ROLLS
	var best_total: float = INF
	for tier: int in last_tier + 1:
		if not _use_tier(tier):
			continue
		var found_here: bool = false
		for surface: int in stoppable:
			var stop_budget: float = budget - field.stop_surcharge(surface, legality.start_piece_ids) + EPSILON
			var found: Vector2 = _best_source(target, surface, minf(stop_budget, best_total - EPSILON))
			if found.y != NONE and found.x < best_total - EPSILON:
				best_total = found.x
				found_here = true
				_query_anchor = int(found.y)
				_query_surface = surface
				_query_target = legality.on_surface(target, surface)
				_query_tier = tier
				_query_cost = found.x
		if found_here and route_choice == RouteChoice.SAFEST:
			break
	if _query_anchor != NONE:
		_use_tier(_query_tier)


## The cheapest anchor (or state, made an anchor) on `surface` that can walk
## straight to `target` within `limit`: (total cost, anchor), anchor NONE if none.
func _best_source(target: Vector2, surface: int, limit: float) -> Vector2:
	# Candidates as (total cost, anchor or -2 - state).
	var candidates: Array[Vector2] = []
	if _tier == 0:
		for k: int in _start_states:
			if _state_surface[k] == surface:
				candidates.append(Vector2(legality.walk_length(_start_2d, target, surface), _state_anchor[k]))
	var local: Vector2 = (target - origin) / cell_size
	var cx: int = roundi(local.x)
	var cz: int = roundi(local.y)
	var seen: Dictionary[int, bool] = {}
	for dz: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var nx: int = cx + dx
			var nz: int = cz + dz
			if nx < 0 or nz < 0 or nx >= size_x or nz >= size_z:
				continue
			var node: int = nz * size_x + nx
			var state: int = _state_at(node, surface)
			if state != NONE and _done[state] == 1 and _cost[state] < INF:
				candidates.append(Vector2(_cost[state] + legality.walk_length(_state_pos_2d[state], target, surface), -2 - state))
				var parent: int = _parent[state]
				if parent != NONE and _anchor_surface[parent] == surface and not seen.has(parent):
					seen[parent] = true
					var from: Vector2 = Vector2(_anchor_pos[parent].x, _anchor_pos[parent].z)
					candidates.append(Vector2(_anchor_cost[parent] + legality.walk_length(from, target, surface), parent))
			var near: int = _near_key(node, _tier)
			if _anchors_near_node.has(near):
				for anchor: int in _anchors_near_node[near]:
					if _anchor_surface[anchor] != surface or seen.has(anchor):
						continue
					seen[anchor] = true
					var from: Vector2 = Vector2(_anchor_pos[anchor].x, _anchor_pos[anchor].z)
					candidates.append(Vector2(_anchor_cost[anchor] + legality.walk_length(from, target, surface), anchor))
	candidates.sort()
	for candidate: Vector2 in candidates:
		if candidate.x > limit:
			break
		var source: int = int(candidate.y)
		var from: Vector2
		if source <= -2:
			from = _state_pos_2d[-2 - source]
		else:
			from = Vector2(_anchor_pos[source].x, _anchor_pos[source].z)
		if from.distance_to(target) > EPSILON and not legality.walk_ok(from, target, surface):
			continue
		if source <= -2:
			source = _anchor_of(-2 - source)
		return Vector2(candidate.x, source)
	return Vector2(INF, NONE)


func _query_path_now() -> Array[Vector3]:
	if _query_path_ready:
		return _query_path.duplicate()
	var result: Array[Vector3] = []
	if _query_anchor == NONE:
		return result
	var points: Array[Vector3] = [_query_target]
	var anchor: int = _query_anchor
	while anchor != NONE:
		points.push_front(_anchor_pos[anchor])
		var via: PackedVector3Array = _anchor_via[anchor]
		for k: int in range(via.size() - 1, -1, -1):
			points.push_front(via[k])
		anchor = _anchor_prev[anchor]
	points = _without_repeats(points)
	points = _simplify(points)
	for i: int in range(1, points.size()):
		result.append(points[i])
	if result.is_empty():
		result.append(_query_target)
	_query_path = result
	_query_path_ready = true
	return result.duplicate()


static func _without_repeats(points: Array[Vector3]) -> Array[Vector3]:
	var result: Array[Vector3] = [points[0]]
	for i: int in range(1, points.size()):
		if points[i].distance_to(result[result.size() - 1]) > 1e-5:
			result.append(points[i])
	return result


## Drops every waypoint whose neighbours can be joined by a legal straight walk
## on one surface that costs no more. Each drop keeps the path legal and never
## makes it dearer.
func _simplify(points: Array[Vector3]) -> Array[Vector3]:
	var current: Array[Vector3] = points
	for _pass: int in 3:
		if current.size() <= 2:
			return current
		var kept: Array[Vector3] = [current[0]]
		for i: int in range(1, current.size() - 1):
			var anchor: Vector3 = kept[kept.size() - 1]
			var shortcut: float = legality.walk_cost(anchor, current[i + 1])
			if shortcut == INF:
				kept.append(current[i])
				continue
			var through: float = legality.segment_cost(anchor, current[i]) + legality.segment_cost(current[i], current[i + 1])
			if shortcut > through + EPSILON:
				kept.append(current[i])
		kept.append(current[current.size() - 1])
		if kept.size() == current.size():
			return kept
		current = kept
	return current


func _path_cost(path: Array[Vector3]) -> float:
	var total: float = 0.0
	var previous: Vector3 = start
	for point: Vector3 in path:
		total += legality.segment_cost(previous, point)
		previous = point
	return total


func _reachable_on(p: Vector2, surface: int) -> bool:
	_resolve(p, PackedInt32Array([surface]))
	return _query_anchor != NONE


func _closest_on_surface(target: Vector2, surface: int, max_distance: float) -> Variant:
	if _reachable_on(target, surface):
		return legality.on_surface(target, surface)
	# The closest destination state, then the last reachable point on the line
	# from it towards the target. The edge of the area lies within a cell of
	# that state, so this lands on the edge close to the closest point.
	var span: float = max_distance + cell_size * 1.5
	var local: Vector2 = (target - origin) / cell_size
	var reach_cells: int = ceili(span / cell_size)
	var best_state: int = NONE
	var best_distance: float = INF
	for nz: int in range(maxi(floori(local.y) - reach_cells, 0), mini(ceili(local.y) + reach_cells, size_z - 1) + 1):
		for nx: int in range(maxi(floori(local.x) - reach_cells, 0), mini(ceili(local.x) + reach_cells, size_x - 1) + 1):
			var state: int = _state_at(nz * size_x + nx, surface)
			if state == NONE:
				continue
			var d: float = _state_pos_2d[state].distance_to(target)
			if d < best_distance and d <= span and is_state_reachable(state):
				best_distance = d
				best_state = state
	var best: Vector2 = Vector2(INF, INF)
	if best_state != NONE:
		best = _bisect_edge(_state_pos_2d[best_state], target, surface)
	# Off-grid destinations (a centre on a ledge reached by a climb).
	var anchors: Array[int] = []
	for nz: int in range(maxi(floori(local.y) - reach_cells, 0), mini(ceili(local.y) + reach_cells, size_z - 1) + 1):
		for nx: int in range(maxi(floori(local.x) - reach_cells, 0), mini(ceili(local.x) + reach_cells, size_x - 1) + 1):
			for tier: int in MAX_ROLLS + 1:
				var key: int = _near_key(nz * size_x + nx, tier)
				if _anchors_near_node.has(key):
					for anchor: int in _anchors_near_node[key]:
						if _anchor_surface[anchor] == surface:
							anchors.append(anchor)
	for anchor: int in anchors:
		var p: Vector2 = Vector2(_anchor_pos[anchor].x, _anchor_pos[anchor].z)
		if p.distance_to(target) < best.distance_to(target) and _reachable_on(p, surface):
			best = _closer(best, _bisect_edge(p, target, surface), target)
	if best.x == INF:
		return null
	# That line is not quite the shortest way to the edge. Two better guesses,
	# one per kind of edge, are kept if they are reachable and closer:
	# - The movement limit near `best` is a circle round the last turn of the
	#   path there, so the closest point lies on the line from that turn.
	_resolve(best, PackedInt32Array([surface]))
	var path: Array[Vector3] = _query_path_now()
	if not path.is_empty():
		var turn: Vector3 = start if path.size() < 2 else path[path.size() - 2]
		var pivot: Vector2 = Vector2(turn.x, turn.z)
		if legality.surfaces_at(turn).has(surface) and _reachable_on(pivot, surface):
			best = _closer(best, _bisect_edge(pivot, target, surface), target)
	# - Where a base, terrain, a ledge or the table edge stops the model, step
	#   out of it along the gradient of the stand value (exact for straight
	#   edges and circles).
	var stand: float = legality.stand_value(target, surface)
	if stand < 0.0:
		var h: float = 0.001
		var gradient: Vector2 = Vector2(
			legality.stand_value(target + Vector2(h, 0), surface) - legality.stand_value(target - Vector2(h, 0), surface),
			legality.stand_value(target + Vector2(0, h), surface) - legality.stand_value(target - Vector2(0, h), surface)
		)
		if gradient.length_squared() > 0.0:
			var out: Vector2 = target + gradient.normalized() * (-stand + EPSILON)
			if _reachable_on(out, surface):
				best = _closer(best, out, target)
	if best.distance_to(target) > max_distance + EPSILON:
		return null
	return legality.on_surface(best, surface)


## The last reachable point on the line from `inside` (reachable) towards `outside`.
func _bisect_edge(inside: Vector2, outside: Vector2, surface: int) -> Vector2:
	for _i: int in SNAP_ITERATIONS:
		var middle: Vector2 = (inside + outside) * 0.5
		if _reachable_on(middle, surface):
			inside = middle
		else:
			outside = middle
	return inside


static func _closer(a: Vector2, b: Vector2, target: Vector2) -> Vector2:
	return b if b.distance_to(target) < a.distance_to(target) else a


func _heap_push(cost: float, state: int) -> void:
	_heap_cost.append(cost)
	_heap_state.append(state)
	var i: int = _heap_cost.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if _heap_cost[parent] <= cost:
			break
		_heap_cost[i] = _heap_cost[parent]
		_heap_state[i] = _heap_state[parent]
		i = parent
	_heap_cost[i] = cost
	_heap_state[i] = state


func _heap_pop() -> int:
	var top: int = _heap_state[0]
	var last: int = _heap_cost.size() - 1
	var cost: float = _heap_cost[last]
	var state: int = _heap_state[last]
	_heap_cost.resize(last)
	_heap_state.resize(last)
	if last == 0:
		return top
	var i: int = 0
	while true:
		var child: int = 2 * i + 1
		if child >= last:
			break
		if child + 1 < last and _heap_cost[child + 1] < _heap_cost[child]:
			child += 1
		if _heap_cost[child] >= cost:
			break
		_heap_cost[i] = _heap_cost[child]
		_heap_state[i] = _heap_state[child]
		i = child
	_heap_cost[i] = cost
	_heap_state[i] = state
	return top
