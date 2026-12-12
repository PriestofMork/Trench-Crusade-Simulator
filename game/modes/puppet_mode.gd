class_name PuppetMode
extends InteractionMode
## Brief 024, Puppet Master: the Priest picks another model, friend or foe,
## within 12" and in sight. Those it may pick are marked; hover highlights
## one and a click takes the action against it (BeginActionCommand with the
## target): the risky roll, then on a success the D6 and the line
## (LineMoveMode). Escape leaves.

var _hover: int = -1


func shows_sight() -> bool:
	return false


func enter_error() -> String:
	if session.is_busy():
		return "Wait for the move to finish."
	var error: String = session.action_error(PuppetMasterAbility.ACTION)
	if error != "":
		session.message(Session.bad("Puppet Master: %s" % error))
	return error


## The models the Priest may pick.
func targets() -> Array[int]:
	var result: Array[int] = []
	var state: GameState = session.state
	var model: ModelState = session.selection.model()
	if model == null:
		return result
	for other: ModelState in state.models:
		if PuppetMasterAbility.target_error(state, model, other, other.id) == "":
			result.append(other.id)
	return result


func enter() -> void:
	session.message("Puppet Master: click a marked model (within 12\" and in sight). Esc cancels.")
	session.refresh_all()


func refresh() -> void:
	var labels: Dictionary[int, String] = {}
	var usable: Dictionary[int, bool] = {}
	for id: int in targets():
		labels[id] = "puppet"
		usable[id] = true
	session.melee_view.show_target_labels(session.state, labels, usable, _hover)


func exit() -> void:
	_set_hover(-1)
	session.melee_view.clear_charge_labels()


func key(event: InputEventKey) -> bool:
	if event.physical_keycode == KEY_ESCAPE:
		session.leave_mode()
		return true
	return false


func click(screen_position: Vector2) -> bool:
	var picked: int = session.selection.pick_model(screen_position)
	if picked == -1 or not targets().has(picked):
		session.message("Click one of the marked models (Esc cancels).")
		return true
	var model: ModelState = session.selection.model()
	session.leave_mode()
	if model != null:
		session.send(BeginActionCommand.new(model.player, model.id, PuppetMasterAbility.ACTION, picked))
	return true


func hover() -> bool:
	var selection: Selection = session.selection
	var mouse: Vector2 = selection.mouse()
	var hovered_id: int = -1 if selection.over_ui(mouse) else selection.pick_model(mouse)
	if not targets().has(hovered_id):
		hovered_id = -1
	_set_hover(hovered_id)
	session.preview.hide_all()
	return true


func _set_hover(id: int) -> void:
	if id == _hover:
		return
	var views: Dictionary[int, ModelView] = session.views
	if _hover != -1 and views.has(_hover):
		views[_hover].set_highlighted(false)
	_hover = id
	if id != -1 and views.has(id):
		views[id].set_highlighted(true)
