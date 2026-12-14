class_name MarkerMode
extends InteractionMode
## Placing a marker before deployment (brief 026): active while core waits
## for PLACE_MARKER (Take and Hold's objective markers, a tunnel marker).
## Hovering the table shows the marker's disc, green where it may go and red
## where not, the reason by the cursor; a click places it (PlaceMarkerCommand).

## Hovered spots are checked on this grid (inches).
const GRID: float = 0.25


static func is_pending(state: GameState) -> bool:
	return state.pending != null and state.pending.kind == PendingDecision.Kind.PLACE_MARKER


func exit() -> void:
	session.deployment_view.show_ghost(null, 0, false)
	session.distance_label.visible = false


func shows_sight() -> bool:
	return false


func _spot(screen_position: Vector2) -> Variant:
	var point: Variant = session.selection.hover_override
	if point == null:
		point = null if session.selection.over_ui(screen_position) else session.selection.floor_point(screen_position)
	if point == null:
		return null
	var at: Vector3 = point
	return Vector3(snappedf(at.x, GRID), at.y, snappedf(at.z, GRID))


func hover() -> bool:
	var state: GameState = session.state
	if not is_pending(state):
		return false
	var point: Variant = _spot(session.selection.mouse())
	if point == null:
		exit()
		return true
	var at: Vector3 = point
	var error: String = ObjectiveMarkers.place_error(state, state.pending.player, at.x, at.z)
	session.deployment_view.show_ghost(ObjectiveMarkers.spot(state, at.x, at.z), ObjectiveMarkers.MARKER_MM, error == "")
	var label: Label = session.distance_label
	label.text = "Place the marker here" if error == "" else error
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
		var at: Vector3 = point
		session.send(PlaceMarkerCommand.new(state.pending.player, at.x, at.z))
	return true


func refresh() -> void:
	if not is_pending(session.state):
		exit()
