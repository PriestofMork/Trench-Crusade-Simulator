class_name ReserveRule
extends RefCounted
## How a deployment splits warbands into groups and brings reinforcements
## in (brief 026, ruling 4; docs/rules/random-scenarios.md). A small rule
## registered by name (ReserveRules), named by a deployment in
## data/scenarios/random/parts.json. Every hook has a plain default; Reserves
## runs them. Each warband splits into a first and a second group
## (SetGroupsCommand names the second group's entries).

## How close to a table edge a base must be to touch it, inches.
const TOUCH: float = 0.05
## "More than 1" from enemies" when a reinforcement is placed.
const ENEMY_GAP: float = 1.0

var id: StringName = &""
var label: String = ""


## Why `second` (warband entries) is not a legal second group for `player`, or "".
func group_error(_state: GameState, _player: int, _second: Array[int]) -> String:
	return ""


## What the groups must be, for the set-up step.
func group_hint() -> String:
	return ""


## The names of the two groups.
func group_names() -> PackedStringArray:
	return PackedStringArray(["First group", "Second group"])


## Whether no model deploys before the game (both groups come in during play).
func all_reserves() -> bool:
	return false


## The reinforcements of `player` that may come in now.
func available(state: GameState, player: int) -> Array[int]:
	var result: Array[int] = []
	if state.turn.turn < 1:
		return result
	for each: Variant in state.match_state.reserves[player]:
		result.append(int(each))
	return result


## Whether the reinforcements available now must all come in this turn.
func compulsory(_state: GameState, _player: int) -> bool:
	return false


## Whether a D6 decides the zone when one comes in (Fog of War).
func rolls_zone() -> bool:
	return false


## Why `player` may not place reinforcement `entry` (base radius `radius`)
## at `position` (`zone`: the rolled zone, or -1), rules of this deployment
## only, or "".
func place_error(_state: GameState, _player: int, _entry: int, _zone: int, _position: Vector3, _radius: float) -> String:
	return ""


## Whether a reinforcement cannot Dash in the activation it comes in.
func no_dash() -> bool:
	return false


## The turn at the end of which reinforcements not placed are Out of Action (0: never).
func collapse_turn() -> int:
	return 0


## Extra rule for `player`'s INFILTRATOR models deploying late at `position`, or "".
func late_placement_error(_state: GameState, _player: int, _position: Vector3, _radius: float) -> String:
	return ""


## Where a reinforcement of `player` may go, as polygons on the table (for
## the UI: the zone, or the circle round a tunnel marker).
func areas(_state: GameState, _player: int, _zone: int) -> Array[PackedVector2Array]:
	return []


## Whether a base of `radius` at `position` touches a table edge (and stays on the table).
static func touches_edge(state: GameState, position: Vector3, radius: float) -> bool:
	var gaps: Array[float] = [position.x - radius, state.table_width - position.x - radius, position.z - radius, state.table_depth - position.z - radius]
	var touching: bool = false
	for gap: float in gaps:
		if gap < -TOUCH:
			return false
		if gap <= TOUCH:
			touching = true
	return touching


## Why a base at `position` is too close to an enemy of `player`, or "".
static func enemy_gap_error(state: GameState, player: int, position: Vector3, radius: float, height: float) -> String:
	for model: ModelState in state.models_on_table():
		if model.player == player:
			continue
		var gap: float = MeleeZone.cylinder_gap(position, radius, height, model.position, model.base_radius_inches(), model.height_inches())
		if Within.inches(gap, ENEMY_GAP):
			return "A reinforcement must be placed more than 1\" from enemy models (model %d is within 1\")." % model.id
	return ""


## A circle as a polygon (for areas()).
static func circle(centre: Vector2, radius: float, points: int = 40) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for i: int in points:
		var angle: float = TAU * i / points
		result.append(centre + Vector2(cos(angle), sin(angle)) * radius)
	return result


## The base size of `player`'s warband entry `entry`, in mm.
static func base_of(state: GameState, player: int, entry: int) -> int:
	var model: Warband.Entry = state.match_state.warbands[player].entries[entry]
	var unit: Unit = state.rules.units.get_unit(model.unit_id)
	return unit.base_for(model.items, state.rules.items) if unit != null else 32
