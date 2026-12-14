class_name ReserveMode
extends InteractionMode
## Placing a reinforcement (brief 026): active while core waits for
## PLACE_RESERVE. The table shows where it may go (its zone, or the circle
## round the player's tunnel marker); hovering shows its ghost base, green
## where it may go and red where not, the reason by the cursor; a click
## places it (PlaceReserveCommand) and its activation goes on. Where the base
## must touch the table edge (Fog of War, Chance Encounter), a spot near an
## edge is moved to touch it.

const GRID: float = 0.25
## How near an edge a hovered spot is moved onto it, inches.
const SNAP: float = 2.0


static func is_pending(state: GameState) -> bool:
	return state.pending != null and state.pending.kind == PendingDecision.Kind.PLACE_RESERVE


func exit() -> void:
	session.deployment_view.show_ghost(null, 0, false)
	session.deployment_view.show_areas([] as Array[PackedVector2Array])
	session.distance_label.visible = false


func shows_sight() -> bool:
	return false


func _base() -> int:
	var pending: PendingDecision = session.state.pending
	return ReserveRule.base_of(session.state, pending.player, pending.entry)


func _spot(screen_position: Vector2) -> Variant:
	var state: GameState = session.state
	var point: Variant = session.selection.hover_override
	if point == null:
		point = null if session.selection.over_ui(screen_position) else session.selection.floor_point(screen_position)
	if point == null:
		return null
	var at: Vector3 = point
	at = Vector3(snappedf(at.x, GRID), at.y, snappedf(at.z, GRID))
	if state.match_state.scenario.reserve_rule != &"tunnels":
		var r: float = BaseSizes.radius_inches(_base())
		if at.x < SNAP:
			at.x = r
		elif at.x > state.table_width - SNAP:
			at.x = state.table_width - r
		if at.z < SNAP:
			at.z = r
		elif at.z > state.table_depth - SNAP:
			at.z = state.table_depth - r
		if state.ground != null:
			at.y = state.ground.height_at(Vector2(at.x, at.z))
	return at


func hover() -> bool:
	var state: GameState = session.state
	if not is_pending(state):
		return false
	var pending: PendingDecision = state.pending
	session.deployment_view.show_areas(Reserves.of(state).areas(state, pending.player, pending.zone))
	var point: Variant = _spot(session.selection.mouse())
	if point == null:
		session.deployment_view.show_ghost(null, 0, false)
		session.distance_label.visible = false
		return true
	var at: Vector3 = point
	var error: String = Reserves.place_error(state, pending.player, at)
	session.deployment_view.show_ghost(at, _base(), error == "")
	var label: Label = session.distance_label
	label.text = "Place it here" if error == "" else error
	label.add_theme_color_override("font_color", UiStyle.GOOD_COLOUR if error == "" else UiStyle.BAD_COLOUR)
	label.visible = true
	label.size = Vector2.ZERO
	label.position = session.camera.unproject_position(at) + Vector2(18, -10)
	return true


func click(screen_position: Vector2) -> bool:
	var state: GameState = session.state
	if not is_pending(state):
		return false
	var point: Variant = _spot(screen_position)
	if point != null:
		session.send(PlaceReserveCommand.new(state.pending.player, point))
	return true


func refresh() -> void:
	if not is_pending(session.state):
		exit()
