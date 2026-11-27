class_name ShootMode
extends InteractionMode
## Shoot mode (T or the Shoot button; brief 009). With more than one ranged
## weapon the player first picks one (the HUD's weapon buttons, or 1-9).
## Then every enemy within the weapon's range is labelled: "can shoot" if it
## is also in sight, else why not (range is checked first, sight only for
## those in range). Clicking one selects it: its label and the confirmation
## panel show what the roll needs (the modifiers from core, such as long
## range, cover and elevated, and the dice), worked out for it alone. Once
## confirmed the rolls play in the tray. Esc leaves.
##
## BLAST (brief 014): hovering a target shows the blast circle around it and
## rings on the models it would hit (the shooter's own in a warning colour).
## B (or the HUD button) switches to a point on the ground (not for a
## grenade): the circle follows the mouse, red with the reason when the point
## cannot be shot; a click asks to shoot there (ShootPointCommand).

## Moves of the hovered point smaller than this keep the blast preview.
const POINT_STEP: float = 0.05

## The weapon slot used, or -1 until one is picked.
var _slot: int = -1
## Enemy within range -> "" if it can be shot, else why not.
var _targets: Dictionary[int, String] = {}
## The selected target, or -1, and what its roll needs.
var _target: int = -1
var _modifiers: Array[RollModifier] = []
var _hover: int = -1
## How long opening the target list took, ms.
var build_ms: float = 0.0
## BLAST: whether the target is a point on the ground; the chosen point.
var _ground: bool = false
var _ground_point: Variant = null
## The blast preview shown: for the point `_preview_at` (or target
## `_preview_target`), the models hit and why the point cannot be shot.
var _preview_at: Variant = null
var _preview_target: int = -1
var _preview_hits: Array[int] = []
var _preview_error: String = ""


func slot() -> int:
	return _slot


func targets() -> Dictionary[int, String]:
	return _targets


func target() -> int:
	return _target


## The modifiers of the selected target's attack roll.
func target_modifiers() -> Array[RollModifier]:
	return _modifiers


## The text of the label over `id`, or "".
func label_text(id: int) -> String:
	return session.melee_view.charge_label_text(id)


func shows_sight() -> bool:
	return false


## The selected model's ranged weapon slots.
func ranged_slots() -> Array[int]:
	var model: ModelState = session.selection.model()
	if model == null:
		return []
	return model.weapon_slots(session.state.rules.items, Weapon.Kind.RANGED)


func enter_error() -> String:
	if session.is_busy():
		return "Wait for the move to finish."
	var error: String = session.action_error(&"shoot")
	if error != "":
		session.message(Session.bad("Shoot: %s" % error))
	return error


## The blast radius of the weapon picked, or 0.
func blast_radius() -> float:
	var weapon: Weapon = _weapon()
	return Keywords.blast_radius(weapon, session.selection.model()) if weapon != null else 0.0


## The model / ground toggle: -1 when the weapon cannot target the ground
## (no BLAST, or a grenade), 1 while the ground is targeted, else 0.
func ground_toggle() -> int:
	var weapon: Weapon = _weapon()
	if weapon == null or blast_radius() <= 0.0 or Keywords.blast_needs_model(weapon, session.selection.model()):
		return -1
	return 1 if _ground else 0


## Switches between a model target and a point on the ground (B).
func toggle_ground() -> String:
	if not active or ground_toggle() == -1:
		var why: String = "Only a BLAST weapon that is not a grenade can target the ground."
		session.message(Session.bad(why))
		return why
	_ground = not _ground
	_target = -1
	_ground_point = null
	_modifiers = []
	_clear_preview()
	if session.prompt.kind == &"shoot":
		session.prompt.close()
	session.message("Shoot at %s. B switches back." % ("a point on the ground: click where the blast lands" if _ground else "a model: click one"))
	_show_labels()
	session.refresh_all()
	return ""


func enter() -> void:
	_slot = -1
	_target = -1
	_ground = false
	_ground_point = null
	_clear_preview()
	_modifiers = []
	_targets = {}
	var slots: Array[int] = ranged_slots()
	if slots.size() == 1:
		pick_weapon(slots[0])
	else:
		session.melee_view.clear_charge_labels()
		session.message("Shoot: choose a ranged weapon (the buttons, or 1-%d)." % slots.size())
		session.refresh_all()


func exit() -> void:
	_targets = {}
	_target = -1
	_slot = -1
	_modifiers = []
	_ground = false
	_ground_point = null
	_clear_preview()
	_set_hover(-1)
	if session.prompt.kind == &"shoot":
		session.prompt.close()
	session.melee_view.clear_charge_labels()
	session.distance_label.visible = false
	session.message("")


## Picks the weapon to shoot with and lists the enemies it can reach.
func pick_weapon(weapon_slot: int) -> String:
	if not active:
		return "Not in shoot mode."
	if not ranged_slots().has(weapon_slot):
		return "Not a ranged weapon of this model."
	var shoot_action: ActionDef = session.state.rules.action(&"shoot")
	var slot_error: String = ShootBehaviour.slot_error(session.state, session.selection.model(), shoot_action, weapon_slot)
	if slot_error != "":
		session.message(Session.bad("Shoot: %s" % slot_error))
		return slot_error
	_slot = weapon_slot
	_target = -1
	_modifiers = []
	_ground = false
	_ground_point = null
	_clear_preview()
	if session.prompt.kind == &"shoot":
		session.prompt.close()
	var started: int = Time.get_ticks_usec()
	_targets = _list_targets()
	build_ms = (Time.get_ticks_usec() - started) / 1000.0
	var weapon: Weapon = _weapon()
	var model: ModelState = session.selection.model()
	print("Shoot mode for model %d with %s: %.1f ms (%d enemies in range)" % [model.id, weapon.name, build_ms, _targets.size()])
	var shootable: int = 0
	for id: int in _targets:
		if _targets[id] == "":
			shootable += 1
	var ground: String = " B: target the ground." if ground_toggle() != -1 else ""
	session.message("Shoot with %s: %d enemies within %s, %d in sight. Click one to see what the roll needs.%s Esc leaves." % [
		weapon.name, _targets.size(), weapon.range_text(), shootable, ground
	])
	_show_labels()
	session.refresh_all()
	return ""


func _weapon() -> Weapon:
	var model: ModelState = session.selection.model()
	return model.weapon_in(session.state.rules.items, _slot) if model != null else null


## Enemies on the table within range (cheap, first), then sight for those.
func _list_targets() -> Dictionary[int, String]:
	var result: Dictionary[int, String] = {}
	var state: GameState = session.state
	var model: ModelState = session.selection.model()
	var weapon: Weapon = _weapon()
	for other: ModelState in state.models:
		if other.player == model.player or not other.on_table():
			continue
		if not Attacks.in_range(weapon, model, other):
			continue
		result[other.id] = Attacks.shot_error(state, model, _slot, other.id)
	return result


func _show_labels() -> void:
	var labels: Dictionary[int, String] = {}
	var usable: Dictionary[int, bool] = {}
	for id: int in _targets:
		usable[id] = _targets[id] == ""
		labels[id] = "can shoot" if _targets[id] == "" else ("not visible" if _targets[id].contains("cannot see") else "cannot shoot")
		if id == _target:
			labels[id] = _target_label()
	session.melee_view.show_target_labels(session.state, labels, usable, _target)


func _target_label() -> String:
	var request: RollRequest = _request()
	var text: String = AttackPreview.dice_text(request, _modifiers)
	var situational: PackedStringArray = PackedStringArray()
	for modifier: RollModifier in _modifiers:
		if modifier.source in [&"long_range", &"cover", &"elevated"]:
			situational.append(modifier.label)
	if not situational.is_empty():
		text = "%s: %s" % [", ".join(situational), text]
	var model: ModelState = session.selection.model()
	if Keywords.no_roll_entry(_weapon(), model, session.state.get_model(_target)) != null:
		text = "hits automatically"
	if blast_radius() > 0.0:
		text += " (blast)"
	elif Attacks.shoots_into_melee(session.state, model, _weapon(), session.state.get_model(_target)):
		text += " (in melee: d6 first)"
	return text


func _request() -> RollRequest:
	var state: GameState = session.state
	if _ground and _ground_point != null:
		return Attacks.attack_request(state, session.selection.model(), null, _slot, Attacks.RANGED, false, &"shoot", false, _ground_point)
	return Attacks.attack_request(state, session.selection.model(), state.get_model(_target), _slot, Attacks.RANGED, false, &"shoot")


func key(event: InputEventKey) -> bool:
	if event.physical_keycode == KEY_ESCAPE:
		session.leave_mode()
		return true
	if event.physical_keycode == KEY_B and not event.ctrl_pressed:
		toggle_ground()
		return true
	var digit: int = event.physical_keycode - KEY_1
	var slots: Array[int] = ranged_slots()
	if digit >= 0 and digit < slots.size() and not event.ctrl_pressed:
		pick_weapon(slots[digit])
		return true
	return false


## Clicking an enemy selects it; another friendly model or the table leaves.
func click(screen_position: Vector2) -> bool:
	var state: GameState = session.state
	if _ground and _slot != -1:
		var point: Variant = session.selection.floor_point(screen_position)
		if point != null:
			request_point(point)
		return true
	var picked: int = session.selection.pick_model(screen_position)
	var selected: int = session.selection.id
	if picked != -1 and state.get_model(picked).player != state.get_model(selected).player:
		request(picked)
	elif picked == selected:
		pass
	else:
		session.leave_mode()
		if picked != -1:
			session.select_model(picked)
	return true


## Selects `target_id`: what the roll needs is worked out for it, and the
## confirmation panel asks.
func request(target_id: int) -> String:
	if not active or _slot == -1:
		return "Choose a weapon first."
	if not _targets.has(target_id):
		var why: String = Attacks.shot_error(session.state, session.selection.model(), _slot, target_id)
		session.message(Session.bad(why if why != "" else "Model %d cannot be shot." % target_id))
		return why
	if _targets[target_id] != "":
		session.message(Session.bad(_targets[target_id]))
		return _targets[target_id]
	_target = target_id
	_modifiers = AttackPreview.modifiers(session.state, _request())
	_show_labels()
	var weapon: Weapon = _weapon()
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b]Shoot model %d with the %s?[/b]" % [target_id, weapon.name])
	var hits_anyway: bool = Keywords.no_roll_entry(weapon, session.selection.model(), session.state.get_model(target_id)) != null
	lines.append("%.1f\" away (range %s). Modifiers: %s." % [
		Attacks.distance(session.selection.model(), session.state.get_model(target_id)), weapon.range_text(),
		"none apply (no attack roll)" if hits_anyway else AttackPreview.modifier_text(_modifiers)
	])
	var shooter: ModelState = session.selection.model()
	var no_roll: KeywordEntry = Keywords.no_roll_entry(weapon, shooter, session.state.get_model(target_id))
	if no_roll != null:
		lines.append("%s: no attack roll, it hits automatically (never a critical). Then an injury roll." % no_roll.keyword.label)
	else:
		lines.append("Attack roll: %s. A hit makes an injury roll." % AttackPreview.dice_text(_request(), _modifiers))
	if blast_radius() > 0.0:
		lines.append(_blast_line(session.state.get_model(target_id).position, target_id))
	var count: int = Keywords.attack_count(weapon, shooter, Attacks.RANGED)
	if count > 1:
		lines.append("%d attacks in a row; after each you pick the next target among those marked." % count)
	if blast_radius() <= 0.0 and Attacks.shoots_into_melee(session.state, shooter, weapon, session.state.get_model(target_id)):
		lines.append("[color=#%s]Model %d is in melee: a d6 first; on 1-3 the shot goes against one of your own models there.[/color]" % [
			UiStyle.GOLD_COLOUR.to_html(false), target_id
		])
	lines.append("Markers may be spent before each roll.")
	session.prompt.ask(&"shoot", "\n".join(lines), confirm, _cancel)
	session.refresh_all()
	return ""


## Asks to shoot the BLAST weapon at `point` on the ground (rulings 1 to 3
## of brief 014), or says why it cannot.
func request_point(point: Vector3) -> String:
	if not active or _slot == -1 or not _ground:
		return "Not targeting the ground."
	var model: ModelState = session.selection.model()
	var why: String = Attacks.point_shot_error(session.state, model, _slot, point)
	if why != "":
		session.message(Session.bad(why))
		return why
	_ground_point = point
	_modifiers = AttackPreview.modifiers(session.state, _request())
	var weapon: Weapon = _weapon()
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b]Shoot the %s at this point on the ground?[/b]" % weapon.name)
	lines.append("%.1f\" away (range %s). Modifiers: %s (no cover on the ground)." % [
		Attacks.point_distance(model, point), weapon.range_text(), AttackPreview.modifier_text(_modifiers)
	])
	lines.append("Attack roll: %s. No critical die for anyone." % AttackPreview.dice_text(_request(), _modifiers))
	lines.append(_blast_line(point, -1))
	if Keywords.scatters(weapon, model):
		lines.append("SCATTER: a miss below 7 lets your opponent move the point by 7 minus the roll.")
	lines.append("Markers may be spent before each roll.")
	session.prompt.ask(&"shoot", "\n".join(lines), confirm, _cancel)
	session.refresh_all()
	return ""


## What a blast at `point` would hit now, for the confirmation panel.
func _blast_line(point: Vector3, target_id: int) -> String:
	var model: ModelState = session.selection.model()
	var hits: Array[int] = Blast.hits(session.state, point, blast_radius(), model.player)
	var names: PackedStringArray = PackedStringArray()
	var own: int = 0
	for id: int in hits:
		var mine: bool = session.state.get_model(id).player == model.player
		own += 1 if mine else 0
		names.append("model %d%s" % [id, " (yours)" if mine else ""])
	var text: String = "Blast (%s\"): a hit hits %s." % [str(blast_radius()), ", ".join(names) if not names.is_empty() else "nobody now"]
	if target_id != -1:
		text += " Only model %d gets the critical die." % target_id
	if own > 0:
		text = "[color=#%s]%s[/color]" % [UiStyle.GOLD_COLOUR.to_html(false), text]
	return text


func confirm() -> String:
	var model: ModelState = session.selection.model()
	if _ground and _ground_point != null:
		var point: Vector3 = _ground_point
		var used: int = _slot
		session.prompt.close()
		session.leave_mode()
		return session.send(ShootPointCommand.new(model.player, model.id, point, used))
	if _target == -1:
		return "No target to shoot."
	var target_id: int = _target
	var weapon_slot: int = _slot
	session.prompt.close()
	session.leave_mode()
	return session.send(BeginActionCommand.new(
		model.player, model.id, &"shoot", target_id, false, Transitions.DescentMode.DROP, weapon_slot
	))


func _cancel() -> void:
	session.prompt.close()
	_target = -1
	_ground_point = null
	_modifiers = []
	_show_labels()
	session.message("Not shot. Pick another target, or Esc to leave shoot mode.")


func hover() -> bool:
	var selection: Selection = session.selection
	var hovered_id: int = -1
	if selection.hover_override != null:
		hovered_id = selection.model_near(selection.hover_override)
	else:
		var mouse: Vector2 = selection.mouse()
		if not selection.over_ui(mouse):
			hovered_id = selection.pick_model(mouse)
	if hovered_id != -1 and not _targets.has(hovered_id):
		hovered_id = -1
	session.preview.hide_all()
	session.distance_label.visible = false
	if blast_radius() > 0.0:
		_set_hover(-1 if _ground else hovered_id)
		_hover_blast(hovered_id)
		return true
	_set_hover(hovered_id)
	return true


## BLAST: the circle and the models it would hit, around the hovered (or
## chosen) target, or the point on the ground under the mouse (or chosen).
func _hover_blast(hovered_id: int) -> void:
	var state: GameState = session.state
	var model: ModelState = session.selection.model()
	if not _ground:
		var id: int = _target if _target != -1 else hovered_id
		if id == -1 or (_targets.get(id, "x") != ""):
			_clear_preview()
			return
		if id != _preview_target:
			_preview_target = id
			_preview_at = null
			_preview_hits = Blast.hits(state, state.get_model(id).position, blast_radius(), model.player)
		session.blast_view.show_blast(state, state.get_model(id).position, blast_radius(), _preview_hits, model.player)
		return
	var point: Variant = _ground_point
	if point == null:
		var selection: Selection = session.selection
		if selection.hover_override != null:
			point = selection.hover_override
		elif not selection.over_ui(selection.mouse()):
			point = selection.floor_point(selection.mouse())
	if point == null:
		_clear_preview()
		return
	var at: Vector3 = point
	if _preview_at == null or (_preview_at as Vector3).distance_to(at) > POINT_STEP:
		_preview_at = at
		_preview_target = -1
		# Compute on demand: the cheap checks (range, floor) come first in
		# point_shot_error(); the blast's sight checks only for a legal point.
		_preview_error = Attacks.point_shot_error(state, model, _slot, at)
		_preview_hits = Blast.hits(state, at, blast_radius(), model.player) if _preview_error == "" else ([] as Array[int])
	session.blast_view.show_blast(state, at, blast_radius(), _preview_hits, model.player, _preview_error == "")
	var label: Label = session.distance_label
	label.text = _preview_error if _preview_error != "" else "%.1f\": blast hits %d" % [Attacks.point_distance(model, at), _preview_hits.size()]
	label.position = session.camera.unproject_position(at) + Vector2(18, -34)
	label.visible = true


func _clear_preview() -> void:
	_preview_at = null
	_preview_target = -1
	_preview_hits = []
	_preview_error = ""
	if session.blast_view != null:
		session.blast_view.clear_blast()


func _set_hover(id: int) -> void:
	if id == _hover:
		return
	var views: Dictionary[int, ModelView] = session.views
	if _hover != -1 and views.has(_hover):
		views[_hover].set_highlighted(false)
	_hover = id
	if id != -1 and views.has(id):
		views[id].set_highlighted(true)
