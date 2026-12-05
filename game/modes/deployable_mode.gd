class_name DeployableMode
extends InteractionMode
## Setting up a deployable piece (the Field Shrine; brief 023): active while
## core waits for PLACE_DEPLOYABLE. Hovering the table shows the piece's
## 40 mm ghost base, green where it may go and red where not (the reason by
## the cursor); a click sets it up (PlaceDeployableCommand). The match
## panel's Skip button leaves it off the table.

## Hovered spots are checked on this grid (inches).
const GRID: float = 0.25


static func is_pending(state: GameState) -> bool:
	return state.pending != null and state.pending.kind == PendingDecision.Kind.PLACE_DEPLOYABLE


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
	var error: String = Deployables.place_error(state, state.pending.player, at, false)
	session.deployment_view.show_ghost(at, Deployables.BASE_MM, error == "")
	var label: Label = session.distance_label
	label.text = "Set up here" if error == "" else error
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
		session.send(PlaceDeployableCommand.new(state.pending.player, point))
	return true


## Leaves the piece off the table.
func skip() -> String:
	if not is_pending(session.state):
		return "Nothing to set up."
	return session.send(PlaceDeployableCommand.new(session.state.pending.player, Vector3.ZERO, true))


func refresh() -> void:
	if not is_pending(session.state):
		exit()
