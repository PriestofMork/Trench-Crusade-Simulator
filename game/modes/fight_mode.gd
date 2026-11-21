class_name FightMode
extends InteractionMode
## Fight mode (F or the Fight button; brief 009), in melee: lists the
## model's melee weapons, one attack each, the first main-hand and every
## further one off-hand (-1 die), and the enemies it is in melee with, with
## what each attack needs against them (from core). Confirmed, the attacks
## start; whenever there is a choice of weapon or target for the next one,
## core asks (ATTACK_CHOICE) and the HUD shows a button per choice, which
## works in any mode (free attacks use it too). Hover and clicks are left to
## Move.


func shows_sight() -> bool:
	return false


func enter_error() -> String:
	if session.is_busy():
		return "Wait for the move to finish."
	var error: String = session.action_error(&"fight")
	if error != "":
		session.message(Session.bad("Fight: %s" % error))
	return error


func enter() -> void:
	session.prompt.ask(&"fight", "\n".join(summary()), confirm, _cancel)
	var labels: Dictionary[int, String] = {}
	var usable: Dictionary[int, bool] = {}
	var model: ModelState = session.selection.model()
	for id: int in MeleeZone.enemy_ids_within(session.state, model):
		labels[id] = "in melee"
		usable[id] = true
	session.melee_view.show_target_labels(session.state, labels, usable, -1)
	session.refresh_all()


## The confirmation text: the weapons in order, the enemies, and what each
## attack needs against each enemy.
func summary() -> PackedStringArray:
	var state: GameState = session.state
	var model: ModelState = session.selection.model()
	var slots: Array[int] = model.weapon_slots(state.rules.items, Weapon.Kind.MELEE)
	# A two-handed melee weapon is the main-hand attack and goes first (brief 010).
	for s: int in slots:
		if Keywords.two_handed_melee(model.weapon_in(state.rules.items, s), model):
			slots.erase(s)
			slots.insert(0, s)
			break
	var enemies: Array[ModelState] = MeleeZone.enemies_within(state, model)
	var lines: PackedStringArray = PackedStringArray()
	lines.append("[b]Model %d fights?[/b]" % model.id)
	for i: int in slots.size():
		var weapon: Weapon = model.weapon_in(state.rules.items, slots[i])
		var hand: String = "main hand" if i == 0 else "off hand, −1 die"
		var count: int = Keywords.attack_count(weapon, model, Attacks.MELEE)
		if count > 1:
			hand += ", %d attacks" % count
		var needs: PackedStringArray = PackedStringArray()
		for enemy: ModelState in enemies:
			var request: RollRequest = Attacks.attack_request(state, model, enemy, slots[i], Attacks.MELEE, i > 0, &"fight")
			var modifiers: Array[RollModifier] = AttackPreview.modifiers(state, request)
			needs.append("model %d: %s" % [enemy.id, AttackPreview.dice_text(request, modifiers)])
		lines.append("%d. %s (%s) — %s" % [i + 1, weapon.describe(), hand, "; ".join(needs)])
	if enemies.size() > 1 or _distinct(model, slots) > 1:
		lines.append("You pick the weapon and target of each attack in turn.")
	lines.append("Markers may be spent before each roll.")
	return lines


func _distinct(model: ModelState, slots: Array[int]) -> int:
	var seen: Array[StringName] = []
	for s: int in slots:
		if not seen.has(model.weapons[s]):
			seen.append(model.weapons[s])
	return seen.size()


func exit() -> void:
	if session.prompt.kind == &"fight":
		session.prompt.close()
	session.melee_view.clear_charge_labels()


func key(event: InputEventKey) -> bool:
	if event.physical_keycode == KEY_ESCAPE:
		session.leave_mode()
		return true
	return false


func confirm() -> String:
	session.prompt.close()
	var model: ModelState = session.selection.model()
	session.leave_mode()
	if model == null:
		return "No model selected."
	return session.send(BeginActionCommand.new(model.player, model.id, &"fight"))


func _cancel() -> void:
	session.prompt.close()
	session.message("Fight cancelled.")
	session.leave_mode()
