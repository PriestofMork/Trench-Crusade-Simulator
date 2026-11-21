class_name DeployMode
extends InteractionMode
## Deployment (brief 012): active while core waits for a model to be placed.
## The HUD lists the placing player's models still to place; one is picked
## (the first by default, or a click on its line). Hovering the table shows
## the ghost base there, green where it may go and red where not, the reason
## by the cursor (an INFILTRATOR's sight and 8" rule too); a click places it
## (DeployModelCommand), and a refused spot says why. Only the hovered spot
## is checked, and the answer is kept until the state changes.

const CACHE: StringName = &"deploy_spot"
## Hovered spots are checked on this grid (inches).
const GRID: float = 0.25

## The warband entry picked to place next, or -1.
var entry: int = -1
## The last spot checked and its answer ("" allowed).
var hover_point: Variant = null
var hover_error: String = ""


## Whether core waits for a model to be placed.
static func is_pending(state: GameState) -> bool:
	return state.pending != null and state.pending.kind == PendingDecision.Kind.DEPLOY


func enter() -> void:
	_pick_default()


func exit() -> void:
	session.deployment_view.show_ghost(null, 0, false)
	session.distance_label.visible = false
	hover_point = null


## Picks entry `index` of the placing player's models still to place.
func pick(index: int) -> void:
	entry = index
	hover_point = null
	session.refresh_all()


func hover() -> bool:
	var state: GameState = session.state
	if not is_pending(state):
		return false
	_pick_default()
	var mouse: Vector2 = session.selection.mouse()
	var point: Variant = session.selection.hover_override
	if point == null:
		point = null if session.selection.over_ui(mouse) else session.selection.floor_point(mouse)
	if point == null or entry == -1:
		session.deployment_view.show_ghost(null, 0, false)
		session.distance_label.visible = false
		return true
	var at: Vector3 = point
	at = Vector3(snappedf(at.x, GRID), at.y, snappedf(at.z, GRID))
	var player: int = state.pending.player
	hover_point = at
	hover_error = spot_error(player, entry, at)
	var unit: Unit = _unit(player, entry)
	session.deployment_view.show_ghost(at, unit.base_mm if unit != null else 32, hover_error == "")
	var label: Label = session.distance_label
	label.text = "Place here" if hover_error == "" else hover_error
	label.add_theme_color_override("font_color", UiStyle.GOOD_COLOUR if hover_error == "" else UiStyle.BAD_COLOUR)
	label.visible = true
	label.size = Vector2.ZERO
	label.position = session.camera.unproject_position(at) + Vector2(18, -10)
	return true


## Why `player` may not place `index` at `at` (checked once per spot and state).
func spot_error(player: int, index: int, at: Vector3) -> String:
	var key: String = "%d/%d/%s" % [player, index, str(at)]
	if session.caches.has(CACHE, key):
		return session.caches.lookup(CACHE, key)
	var error: String = Deployment.deploy_error(session.state, player, index, at)
	session.caches.store(CACHE, key, error)
	return error


func click(screen_position: Vector2) -> bool:
	var state: GameState = session.state
	if not is_pending(state):
		return false
	_pick_default()
	var point: Variant = session.selection.floor_point(screen_position)
	if point == null or entry == -1:
		return true
	var at: Vector3 = point
	at = Vector3(snappedf(at.x, GRID), at.y, snappedf(at.z, GRID))
	var error: String = session.send(DeployModelCommand.new(state.pending.player, entry, at))
	if error == "":
		entry = -1
		hover_point = null
	return true


func refresh() -> void:
	_pick_default()
	if not is_pending(session.state):
		session.deployment_view.show_ghost(null, 0, false)


func shows_sight() -> bool:
	return false


func _pick_default() -> void:
	var state: GameState = session.state
	if not is_pending(state):
		entry = -1
		return
	var left: Array = state.match_state.stage_entries(state.pending.player)
	if not left.has(entry):
		entry = int(left[0]) if not left.is_empty() else -1


func _unit(player: int, index: int) -> Unit:
	var m: MatchState = session.state.match_state
	return session.state.rules.units.get_unit(m.warbands[player].entries[index].unit_id)
