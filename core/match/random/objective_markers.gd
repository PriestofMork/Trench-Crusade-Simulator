class_name ObjectiveMarkers
extends RefCounted
## Markers set up before deployment (brief 026; docs/rules/random-scenarios.md):
## - Take and Hold's objective markers: the players roll off, then take
##   turns placing them, the winner first. Each must be more than 6" from a
##   table edge, from either deployment zone and from the other markers; a
##   marker that can no longer be placed anywhere is dropped.
## - Tunnels' tunnel markers, after the zones are chosen: the zone roll-off
##   winner places their tunnel marker in the loser's half, more than 6" from
##   the loser's zone; then the loser does the same in the winner's half.
## A marker is a flat disc of MARKER_MM on the ground; distances are measured
## from its edge (an assumption: the rules give no marker size). Control
## (Take and Hold, ruling 5): more models within 1" of it than the enemy,
## Down models included.

const OBJECTIVE: StringName = &"objective"
const TUNNEL: StringName = &"tunnel"
const MARKER_MM: int = 40
## "More than 6"" from edges, zones, other markers.
const GAP: float = 6.0
const CONTROL: float = 1.0
## The grid on which "can it still be placed anywhere?" is checked, inches.
const SCAN_STEP: float = 0.5


static func radius() -> float:
	return BaseSizes.radius_inches(MARKER_MM)


## A marker's spot on the table: (x, z) on the ground.
static func spot(state: GameState, x: float, z: float) -> Vector3:
	var y: float = state.ground.height_at(Vector2(x, z)) if state.ground != null else 0.0
	return Vector3(x, y, z)


# --- Objective markers (Take and Hold) --------------------------------------


## Starts setting up the scenario's markers: a roll-off for who places first.
static func begin(state: GameState, events: Array[GameEvent]) -> void:
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.ROLL_OFF, PendingDecision.EITHER_PLAYER,
		"Roll off: the winner places the first objective marker."
	)
	decision.on_roll_off = _on_roll_off
	TurnFlow.ask(state, decision, events)


static func _on_roll_off(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	if result.winner == -1:
		begin(state, events)
		return
	state.match_state.marker_first = result.winner
	_ask_next(state, events)


## Whether every objective marker is placed or dropped.
static func done(state: GameState) -> bool:
	var m: MatchState = state.match_state
	return m.markers.size() + m.markers_dropped >= m.scenario.markers


static func _ask_next(state: GameState, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	while not done(state):
		var count: int = m.markers.size() + m.markers_dropped
		var player: int = (m.marker_first + count) % 2
		if any_spot(state, player, OBJECTIVE):
			var decision: PendingDecision = PendingDecision.new(
				PendingDecision.Kind.PLACE_MARKER, player,
				"Place objective marker %d of %d: more than 6\" from the table edges, both deployment zones and the other markers." % [count + 1, m.scenario.markers]
			)
			decision.action_id = OBJECTIVE
			TurnFlow.ask(state, decision, events)
			return
		m.markers_dropped += 1
		events.append(GameEvent.new(GameEvent.Kind.MARKER_DROPPED, player, -1, {
			"text": "Objective marker %d cannot be placed anywhere: it is dropped." % (count + 1),
		}))
	Deployment.begin(state, events)


# --- Tunnel markers -----------------------------------------------------------


## After the zones are chosen (Tunnels): the next tunnel marker to place, the
## zone roll-off winner's first. Returns whether it asked.
static func ask_tunnel(state: GameState, events: Array[GameEvent]) -> bool:
	var m: MatchState = state.match_state
	for player: int in [m.zone_winner, 1 - m.zone_winner]:
		if not m.tunnel_placed[player]:
			var decision: PendingDecision = PendingDecision.new(
				PendingDecision.Kind.PLACE_MARKER, player,
				"Place your tunnel marker in the enemy's half of the table, more than 6\" from their zone (%s)." % m.scenario.zones[m.zones[1 - player]].name
			)
			decision.action_id = TUNNEL
			TurnFlow.ask(state, decision, events)
			return true
	return false


# --- Placing ------------------------------------------------------------------


## Why `player` may not place the pending marker at (x, z), or "".
static func place_error(state: GameState, player: int, x: float, z: float) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.PLACE_MARKER, player)
	if error != "":
		return error
	return spot_error(state, player, state.pending.action_id, Vector2(x, z))


## Why a marker of `kind` placed by `player` may not go at `p` (rules only).
static func spot_error(state: GameState, player: int, kind: StringName, p: Vector2) -> String:
	var m: MatchState = state.match_state
	var r: float = radius()
	if p.x - r < 0.0 or p.y - r < 0.0 or p.x + r > state.table_width or p.y + r > state.table_depth:
		return "The marker must be on the table."
	if kind == TUNNEL:
		var enemy_zone: DeploymentZone = m.scenario.zones[m.zones[1 - player]]
		if not _in_half_of(state, enemy_zone, p):
			return "The tunnel marker must be in the enemy's half of the table (the %s half)." % enemy_zone.name
		if not _beyond(zone_distance(enemy_zone, p) - r, GAP):
			return "The tunnel marker must be more than 6\" from the enemy's zone (%s)." % enemy_zone.name
		return ""
	var edge: float = minf(minf(p.x, state.table_width - p.x), minf(p.y, state.table_depth - p.y)) - r
	if not _beyond(edge, GAP):
		return "The marker must be more than 6\" from every table edge."
	for i: int in m.scenario.zone_picks:
		if not _beyond(zone_distance(m.scenario.zones[i], p) - r, GAP):
			return "The marker must be more than 6\" from the deployment zones (%s)." % m.scenario.zones[i].name
	for other: Vector3 in m.markers:
		if not _beyond(Vector2(other.x, other.z).distance_to(p) - 2.0 * r, GAP):
			return "The marker must be more than 6\" from the other markers."
	return ""


## Whether `player` can still place a marker of `kind` anywhere (a scan on a
## SCAN_STEP grid: only distances, so it is quick).
static func any_spot(state: GameState, player: int, kind: StringName) -> bool:
	var x: float = SCAN_STEP / 2.0
	while x < state.table_width:
		var z: float = SCAN_STEP / 2.0
		while z < state.table_depth:
			if spot_error(state, player, kind, Vector2(x, z)) == "":
				return true
			z += SCAN_STEP
		x += SCAN_STEP
	return false


## Places the pending marker (already checked) and asks for the next step.
static func place(state: GameState, player: int, x: float, z: float, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var kind: StringName = state.pending.action_id
	state.pending = null
	var at: Vector3 = spot(state, x, z)
	if kind == TUNNEL:
		m.tunnels[player] = at
		m.tunnel_placed[player] = true
		events.append(GameEvent.new(GameEvent.Kind.MARKER_PLACED, player, -1, {"kind": kind, "at": at}))
		Deployment.continue_setup(state, events)
		return
	m.markers.append(at)
	events.append(GameEvent.new(GameEvent.Kind.MARKER_PLACED, player, -1, {"kind": kind, "at": at, "index": m.markers.size() - 1}))
	_ask_next(state, events)


# --- Control --------------------------------------------------------------------


## The player who controls objective marker `index`, or -1: more models
## within 1" of it than the enemy (Down models count; deployed pieces do not).
static func controller(state: GameState, index: int) -> int:
	var at: Vector3 = state.match_state.markers[index]
	var counts: Array[int] = [0, 0]
	for model: ModelState in state.models_on_table():
		if model.is_deployable():
			continue
		var gap: float = MeleeZone.cylinder_gap(model.position, model.base_radius_inches(), model.height_inches(), at, radius(), 0.0)
		if Within.inches(gap, CONTROL):
			counts[model.player] += 1
	if counts[0] == counts[1]:
		return -1
	return 0 if counts[0] > counts[1] else 1


## How many markers `player` controls.
static func controlled(state: GameState, player: int) -> int:
	var count: int = 0
	for i: int in state.match_state.markers.size():
		if controller(state, i) == player:
			count += 1
	return count


# --- Geometry ----------------------------------------------------------------


## From `p` to the nearest point of the zone (0 inside it).
static func zone_distance(zone: DeploymentZone, p: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(p, zone.polygon):
		return 0.0
	var best: float = INF
	for i: int in zone.polygon.size():
		var a: Vector2 = zone.polygon[i]
		var b: Vector2 = zone.polygon[(i + 1) % zone.polygon.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


## Whether `p` is in the half of the table (split across the middle between
## the zones' centres) that holds `zone`.
static func _in_half_of(state: GameState, zone: DeploymentZone, p: Vector2) -> bool:
	var middle: Vector2 = Vector2(state.table_width, state.table_depth) / 2.0
	var towards: Vector2 = _centre(zone.polygon) - middle
	return (p - middle).dot(towards) > 0.0


static func _centre(polygon: PackedVector2Array) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for point: Vector2 in polygon:
		sum += point
	return sum / maxf(polygon.size(), 1)


## "More than `limit`": strictly beyond it (exactly `limit` is within).
static func _beyond(distance: float, limit: float) -> bool:
	return not Within.inches(distance, limit)
