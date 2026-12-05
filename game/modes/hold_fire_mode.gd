class_name HoldFireMode
extends InteractionMode
## Hold Your Fire! (brief 023): the Lieutenant picks an enemy in sight that
## has not activated. The enemies it may pick are marked; hover highlights
## one and a click asks for confirmation, then the action is taken
## (BeginActionCommand with the target): the Lieutenant's activation ends
## and the opponent must activate that model next. Escape leaves.

var _hover: int = -1


func shows_sight() -> bool:
	return false


func enter_error() -> String:
	if session.is_busy():
		return "Wait for the move to finish."
	var error: String = session.action_error(HoldYourFireAbility.ACTION)
	if error != "":
		session.message(Session.bad("Hold Your Fire!: %s" % error))
	return error


## The enemy ids the Lieutenant may pick.
func targets() -> Array[int]:
	var result: Array[int] = []
	var state: GameState = session.state
	var model: ModelState = session.selection.model()
	if model == null:
		return result
	for other: ModelState in state.models:
		if HoldYourFireAbility.target_error(state, model, other, other.id) == "":
			result.append(other.id)
	return result


func enter() -> void:
	session.message("Hold Your Fire!: click a marked enemy; it must activate next. Esc cancels.")
	session.refresh_all()


func refresh() -> void:
	var labels: Dictionary[int, String] = {}
	var usable: Dictionary[int, bool] = {}
	for id: int in targets():
		labels[id] = "hold your fire"
		usable[id] = true
	session.melee_view.show_target_labels(session.state, labels, usable, _hover)


func exit() -> void:
	_set_hover(-1)
	if session.prompt.kind == &"hold_your_fire":
		session.prompt.close()
	session.melee_view.clear_charge_labels()


func key(event: InputEventKey) -> bool:
	if event.physical_keycode == KEY_ESCAPE:
		session.leave_mode()
		return true
	return false


func click(screen_position: Vector2) -> bool:
	var picked: int = session.selection.pick_model(screen_position)
	if picked == -1 or not targets().has(picked):
		session.message("Click one of the marked enemies (Esc cancels).")
		return true
	var model: ModelState = session.selection.model()
	session.prompt.ask(&"hold_your_fire", "[b]Hold Your Fire![/b]\nModel %d's activation ends; the opponent must activate model %d next." % [model.id, picked],
		func() -> String: return choose(picked),
		func() -> void:
			session.prompt.close()
			session.message("Hold Your Fire! cancelled.")
	)
	return true


func choose(target_id: int) -> String:
	session.prompt.close()
	var model: ModelState = session.selection.model()
	session.leave_mode()
	if model == null:
		return "No model selected."
	return session.send(BeginActionCommand.new(model.player, model.id, HoldYourFireAbility.ACTION, target_id))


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
