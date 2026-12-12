class_name LineMoveMode
extends InteractionMode
## Brief 024, Puppet Master: core waits for a LINE_MOVE decision of this
## screen's player. The mouse aims the straight line from the moved model:
## the line is drawn as far as it can go (its furthest reach is marked), and
## the point on it nearest the mouse is where the model would end. A click
## moves it there (LineMoveCommand); N does not move it. main.gd opens this
## mode while the decision is pending and leaves it once answered.

## Aim changes smaller than this (radians) keep the line.
const AIM_STEP: float = 0.01

var _line: LineMove.Plan = null
var _direction: Vector2 = Vector2.ZERO
var _index: int = 0


static func is_pending(state: GameState) -> bool:
	return state.pending != null and state.pending.kind == PendingDecision.Kind.LINE_MOVE


func shows_sight() -> bool:
	return false


func refresh() -> void:
	var decision: PendingDecision = session.state.pending
	if decision == null:
		return
	session.message("%s: Puppet Master moves model %d up to %d\" in one straight line. Aim with the mouse, click to move it there; N: do not move it." % [
		UiStyle.player_bb(decision.player), decision.model_id, int(decision.budget)
	])


func exit() -> void:
	_line = null
	_direction = Vector2.ZERO
	session.preview.hide_all()
	session.distance_label.visible = false


func key(event: InputEventKey) -> bool:
	if event.physical_keycode == KEY_N and is_pending(session.state):
		var decision: PendingDecision = session.state.pending
		session.send(LineMoveCommand.new(decision.player, Vector2.RIGHT, 0.0))
		return true
	return false


func click(_screen_position: Vector2) -> bool:
	if _line == null or not is_pending(session.state):
		session.message("Aim the line with the mouse, then click.")
		return true
	var decision: PendingDecision = session.state.pending
	var distance: float = _line.costs[_index] if _index < _line.costs.size() else 0.0
	if distance <= 0.0:
		session.message("Pick a point further along the line (N: do not move it).")
		return true
	session.send(LineMoveCommand.new(decision.player, _direction, distance))
	return true


func hover() -> bool:
	var state: GameState = session.state
	if not is_pending(state):
		return true
	var selection: Selection = session.selection
	var point: Variant = selection.hover_override
	if point == null:
		var mouse: Vector2 = selection.mouse()
		point = null if selection.over_ui(mouse) else selection.floor_point(mouse)
	if point == null:
		return true
	var decision: PendingDecision = state.pending
	var model: ModelState = state.get_model(decision.model_id)
	var aim: Vector2 = Vector2((point as Vector3).x - model.position.x, (point as Vector3).z - model.position.z)
	if aim.length() < 0.05:
		return true
	aim = aim.normalized()
	if _line == null or absf(_direction.angle_to(aim)) > AIM_STEP:
		_direction = aim
		_line = LineMove.plan(state, model, aim, decision.budget, LineMove.Mode.PUPPET)
	# The point of the line nearest the mouse.
	var mouse_2d: Vector2 = Vector2((point as Vector3).x, (point as Vector3).z)
	_index = 0
	var best: float = INF
	for i: int in _line.points.size():
		var p: Vector3 = _line.points[i]
		var d: float = Vector2(p.x, p.z).distance_to(mouse_2d)
		if d < best:
			best = d
			_index = i
	var end: Vector3 = _line.points[_index]
	var path: Array[Vector3] = []
	path.assign(_line.points.slice(1, _index + 1))
	session.preview.show_preview(model.position, path, end, model.base_radius_inches(), Vector3.UP, _index > 0 and _line.costs[_index] > 0.0)
	session.preview.show_roll_points([_line.end] as Array[Vector3])
	var label: Label = session.distance_label
	label.text = "%.1f\" of %d\" (reach %.1f\": %s)" % [_line.costs[_index], int(decision.budget), _line.cost, _line.stop_reason]
	label.position = session.camera.unproject_position(end) + Vector2(18, -34)
	label.visible = true
	return true
