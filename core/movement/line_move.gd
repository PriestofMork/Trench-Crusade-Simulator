class_name LineMove
extends RefCounted
## Brief 024: a move in one straight line seen from above, through the one
## movement process (MoveExecution): Puppet Master's D6" (docs/rules/
## heretic-legion.md, Heretic Priest) and Mighty Explosion's blow-back
## (Infernal Bomb). plan() walks the line in small steps from the model and
## builds the MoveSegments MoveExecution carries out:
## - PUPPET: walks; climbs up or goes down a wall where the line meets one
##   (with the risky roll or injury roll the wall asks for, as any move);
##   enemy 1" zones are open (it may end within 1" of an enemy);
## - BLOWN: walks only; anything it could only cross by climbing stops it;
##   past a ledge it falls (Falling) and the line ends there.
## Both stop where the base would enter impassable terrain, another model's
## base or leave the table. The line's length is movement (a climb costs
## what it costs any move). The end is the furthest point on the way where
## the model may stop. Jumps across a gap are not made on a line: going off
## a ledge, the PUPPET goes down to the floor below.

enum Mode { PUPPET, BLOWN }

## The line is walked in steps this long (inches).
const STEP: float = 0.1
## How far past a wall the far floor is looked for (on top of the base's width).
const WALL_REACH: float = 0.6
const EPSILON: float = 0.0001


## Where a line goes: its segments up to the furthest stop, what they cost,
## why it ends there, and (BLOWN) the point in the air it falls from, if it
## does.
class Plan:
	extends RefCounted
	var segments: Array[MoveSegment] = []
	## The movement the segments cost (the reach, for the UI).
	var cost: float = 0.0
	var end: Vector3 = Vector3.ZERO
	var stop_reason: String = ""
	var falls: bool = false
	var fall_over: Vector3 = Vector3.ZERO
	## The points of the line as walked (for drawing), up to where it stops.
	var points: Array[Vector3] = []
	## The movement spent to reach each of `points`.
	var costs: Array[float] = []

	func is_empty() -> bool:
		return segments.is_empty() and not falls


## The line `model` goes along `direction` (table x, z; any length) for at
## most `budget` inches of movement.
static func plan(state: GameState, model: ModelState, direction: Vector2, budget: float, mode: Mode) -> Plan:
	var result: Plan = Plan.new()
	result.end = model.position
	result.points.append(model.position)
	result.costs.append(0.0)
	if direction.length() < EPSILON or budget <= EPSILON:
		result.stop_reason = "no distance"
		return result
	var d: Vector2 = direction.normalized()
	var legality: MoveLegality = MoveLegality.new(state, model, null, EnemyZones.charge())
	legality.allow_rolls = mode == Mode.PUPPET
	var surfaces: PackedInt32Array = legality.surfaces_at(model.position)
	if surfaces.is_empty():
		result.stop_reason = "it stands on no floor"
		return result
	var cur: Vector3 = model.position
	var surface: int = surfaces[0]
	var spent: float = 0.0
	var walked: Array[MoveSegment] = []
	# The last place it may stop: segments so far and their cost.
	var stop_count: int = 0
	var stop_cost: float = 0.0
	var stop_at: Vector3 = cur
	var stop_points: int = 1
	result.stop_reason = "it went the whole distance"
	while true:
		var left: float = budget - spent
		if left <= EPSILON:
			break
		var cur2: Vector2 = Vector2(cur.x, cur.z)
		var step: float = minf(STEP, left)
		var q: Vector2 = cur2 + d * step
		var blocker: String = _model_in_way(state, model, q, cur.y)
		if blocker != "":
			result.stop_reason = blocker
			break
		var walk: MoveLegality.Result = legality.level_walk_result(cur2, q, surface)
		if walk == MoveLegality.Result.OK:
			var next_surface: int = _surface_at(legality, q, surface)
			var v: Vector3 = legality.on_surface(q, next_surface)
			var cost: float = legality.walk_length(cur2, q, surface)
			walked.append(_segment(cur, v, Transitions.Kind.WALK, cost, 0.0, 0.0))
			spent += cost
			cur = v
			surface = next_surface
		elif walk == MoveLegality.Result.OFF_TABLE:
			result.stop_reason = "the table edge"
			break
		else:
			# A wall up or down, or a ledge.
			var change: Dictionary = _level_change(state, model, legality, cur, surface, d, step, mode)
			if change.has("stop"):
				result.stop_reason = change["stop"]
				break
			if change.has("fall"):
				result.falls = true
				result.fall_over = change["fall"]
				result.stop_reason = "it went over a ledge"
				break
			var segment: MoveSegment = change["segment"]
			if spent + segment.cost > budget + EPSILON:
				result.stop_reason = "not enough distance left to %s" % ("climb" if segment.rise > 0.0 else "go down")
				break
			walked.append(segment)
			spent += segment.cost
			cur = segment.to
			surface = change["surface"]
		result.points.append(cur)
		result.costs.append(spent)
		if _may_stop(state, model, legality, cur, surface):
			stop_count = walked.size()
			stop_cost = spent
			stop_at = cur
			stop_points = result.points.size()
	if result.falls:
		# Blown off a ledge: it goes as far as the ledge, then falls.
		stop_count = walked.size()
		stop_cost = spent
		stop_at = cur
		stop_points = result.points.size()
	result.segments = _merged(walked.slice(0, stop_count))
	result.cost = stop_cost
	result.end = stop_at
	result.points = result.points.slice(0, stop_points)
	result.costs = result.costs.slice(0, stop_points)
	return result


## The surface of `surface`'s level the point p is on (it may pass onto the
## next piece of one floor).
static func _surface_at(legality: MoveLegality, p: Vector2, surface: int) -> int:
	for member: int in legality.field.level_members(surface):
		if legality.field.surfaces[member].shape.signed_distance(p) <= HeightField.EDGE_SLACK:
			return member
	return surface


## Where the line meets a wall or ledge at `cur` on `surface`: {"segment",
## "surface"} for the crossing, {"fall": point} (BLOWN off a ledge), or
## {"stop": why}.
static func _level_change(
	state: GameState, model: ModelState, legality: MoveLegality, cur: Vector3, surface: int, d: Vector2, step: float, mode: Mode
) -> Dictionary:
	var cur2: Vector2 = Vector2(cur.x, cur.z)
	var ledge: bool = legality.field.surfaces[surface].shape.signed_distance(cur2 + d * step) > HeightField.EDGE_SLACK
	if mode == Mode.BLOWN and ledge and legality.surface_below(cur2 + d * step, cur.y) != -1:
		var over: Vector2 = cur2 + d * step
		return {"fall": Vector3(over.x, cur.y, over.y)}
	var reach: float = step + legality.radius * 2.0 + WALL_REACH
	var t: float = step
	var blocked: String = "impassable terrain"
	while t <= reach + EPSILON:
		var q: Vector2 = cur2 + d * t
		if _model_in_way(state, model, q, cur.y) != "":
			return {"stop": "another model's base"}
		var best: Dictionary = {}
		var best_key: Vector2 = Vector2(INF, INF)
		for other: int in legality.field.surfaces_at(q):
			if legality.field.same_level(other, surface):
				continue
			var v: Vector3 = legality.on_surface(q, other)
			if legality.passing_result(q, other) != MoveLegality.Result.OK:
				continue
			var up: bool = v.y > cur.y
			if mode == Mode.BLOWN:
				if up:
					blocked = "it could only go on by climbing"
				continue
			var cost: float = legality.level_change_cost(cur, v, t + EPSILON, true)
			if cost == INF:
				if legality.last_result == MoveLegality.Result.NEEDS_ROLL or legality.last_result == MoveLegality.Result.NO_WAY:
					blocked = "a wall it cannot cross"
				continue
			var key: Vector2 = Vector2(legality.last_rolls, cost)
			if key < best_key:
				best_key = key
				best = {
					"segment": _segment(cur, v, legality.last_kind, cost, legality.last_drop, legality.last_rise),
					"surface": other,
				}
		if not best.is_empty():
			return best
		t += 0.05
	return {"stop": blocked}


static func _segment(from: Vector3, to: Vector3, kind: Transitions.Kind, cost: float, drop: float, rise: float) -> MoveSegment:
	var segment: MoveSegment = MoveSegment.new()
	segment.from = from
	segment.to = to
	segment.kind = kind
	segment.cost = cost
	segment.drop = drop
	segment.rise = rise
	return segment


## One walk segment for each run of walking steps.
static func _merged(segments: Array) -> Array[MoveSegment]:
	var result: Array[MoveSegment] = []
	for segment: MoveSegment in segments:
		if not result.is_empty():
			var last: MoveSegment = result[result.size() - 1]
			if last.kind == Transitions.Kind.WALK and segment.kind == Transitions.Kind.WALK and absf(last.to.y - segment.from.y) < EPSILON and absf(last.from.y - segment.to.y) < EPSILON:
				var joined: MoveSegment = _segment(last.from, segment.to, Transitions.Kind.WALK, last.cost + segment.cost, 0.0, 0.0)
				result[result.size() - 1] = joined
				continue
		result.append(segment)
	return result


## Why the base at q (at height y) would enter another model's base, or "".
static func _model_in_way(state: GameState, model: ModelState, q: Vector2, y: float) -> String:
	for other: ModelState in state.models:
		if other.id == model.id or not other.on_table():
			continue
		var gap: float = MeleeZone.cylinder_gap(
			Vector3(q.x, y, q.y), model.base_radius_inches(), model.height_inches(),
			other.position, other.base_radius_inches(), other.height_inches()
		)
		if gap < -EPSILON * 10.0:
			return "another model's base"
	return ""


## Whether the model may stop at `at` on `surface`.
static func _may_stop(state: GameState, model: ModelState, legality: MoveLegality, at: Vector3, surface: int) -> bool:
	if legality.point_result(Vector2(at.x, at.z), surface) != MoveLegality.Result.OK:
		return false
	return _model_in_way(state, model, Vector2(at.x, at.z), at.y) == ""


## The enemies `model` is in melee with now and would not be at `end`
## (leaving them is a retreat).
static func left_behind(state: GameState, model: ModelState, end: Vector3) -> Array[int]:
	var result: Array[int] = []
	var after: Array[int] = MeleeZone.enemy_ids_within(state, model, end)
	for id: int in MeleeZone.enemy_ids_within(state, model):
		if not after.has(id):
			result.append(id)
	return result


## Carries out `line` for `model` through MoveExecution; `on_end` (static,
## as StagedMove.on_end) is called when it is over. `parent` is put back on
## the state then by on_end.
static func run(
	state: GameState, model: ModelState, line: Plan, action_id: StringName, on_end: Callable, event_data: Dictionary,
	events: Array[GameEvent]
) -> void:
	var staged: StagedMove = StagedMove.new()
	staged.model_id = model.id
	staged.player = model.player
	staged.action_id = action_id
	staged.budget = line.cost
	staged.segments = line.segments
	staged.zones = EnemyZones.charge()
	staged.parent = state.resolution
	staged.on_end = on_end
	staged.event_data = event_data
	MoveExecution.run(state, staged, events)
