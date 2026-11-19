class_name NextTargetMode
extends InteractionMode
## The next of a Shoot's attacks (AUTOMATIC, brief 010; core waits for an
## ATTACK_CHOICE inside a ranged attack): the legal targets core offers are
## marked on the table ("same target" for the one just attacked, "next
## target" for the others); hover highlights one, a click picks it. The HUD's
## buttons answer it too. main.gd opens this mode while the decision is
## pending and leaves it once it is answered.

var _hover: int = -1


## Whether core waits for the target of a Shoot's next attack.
static func is_pending(state: GameState) -> bool:
	var pending: PendingDecision = state.pending
	if pending == null or pending.kind != PendingDecision.Kind.ATTACK_CHOICE:
		return false
	var attack: AttackResolution = state.resolution as AttackResolution
	return attack != null and attack.attack_kind == Attacks.RANGED and not attack.free


## The target ids on offer, in core's order.
func targets() -> Array[int]:
	var result: Array[int] = []
	if not is_pending(session.state):
		return result
	for option: Vector2i in session.state.pending.attack_options:
		result.append(option.y)
	return result


func shows_sight() -> bool:
	return false


func refresh() -> void:
	if not is_pending(session.state):
		return
	var state: GameState = session.state
	var attack: AttackResolution = state.resolution as AttackResolution
	var labels: Dictionary[int, String] = {}
	var usable: Dictionary[int, bool] = {}
	for id: int in targets():
		labels[id] = "same target" if id == attack.declared_target_id else "next target"
		usable[id] = true
	session.melee_view.show_target_labels(state, labels, usable, _hover)
	var weapon: Weapon = state.get_model(attack.attacker_id).weapon_in(state.rules.weapons, attack.slot)
	session.message("%s: %d more attack%s. Click a marked enemy for the next one." % [
		weapon.name if weapon != null else "Shoot", attack.slots_left.size(), "" if attack.slots_left.size() == 1 else "s"
	])


func exit() -> void:
	_set_hover(-1)
	session.melee_view.clear_charge_labels()


## Answers the choice: the next attack goes against `target_id`.
func choose(target_id: int) -> String:
	if not is_pending(session.state):
		return "No next target to choose."
	var pending: PendingDecision = session.state.pending
	for option: Vector2i in pending.attack_options:
		if option.y == target_id:
			return session.send(ChooseAttackCommand.new(pending.player, option.x, option.y))
	var why: String = "Model %d is not a legal target for the next attack." % target_id
	session.message(Session.bad(why))
	return why


func click(screen_position: Vector2) -> bool:
	var picked: int = session.selection.pick_model(screen_position)
	if picked != -1 and targets().has(picked):
		choose(picked)
	else:
		session.message("Click one of the marked enemies for the next attack.")
	return true


func hover() -> bool:
	var selection: Selection = session.selection
	var hovered_id: int = -1
	if selection.hover_override != null:
		hovered_id = selection.model_near(selection.hover_override)
	else:
		var mouse: Vector2 = selection.mouse()
		if not selection.over_ui(mouse):
			hovered_id = selection.pick_model(mouse)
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
