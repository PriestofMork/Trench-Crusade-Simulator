class_name Hud
extends Control
## Turn and decision status, the selected model's panel with its action
## buttons, and the start-of-turn prompt. Reads core state to display it and
## reports button presses as signals; it never changes the state.

signal action_pressed(action_id: StringName)
signal end_activation_pressed
signal stay_pressed
signal first_player_chosen(first: int)
signal roll_off_pressed
signal undo_pressed
signal redo_pressed
signal descent_pressed
## Charge mode: "allow climbs and jumps" switched (brief 008b).
signal charge_rolls_pressed
## FREE_ATTACK_ORDER: the enemy player picked the next attacker.
signal attacker_picked(attacker_id: int)
## ATTACK_CHOICE: the attacker's player picked a weapon slot and target.
signal attack_chosen(slot: int, target_id: int)
## An option of OPTION_CHOICE (Treat, God is With Us!; brief 013), by index.
signal option_chosen(index: int)
## Shoot mode: a ranged weapon was picked.
signal weapon_picked(slot: int)
## Shoot mode with a BLAST weapon: switch between a model and the ground (brief 014).
signal ground_toggled
signal sight_overview_pressed
signal sight_debug_pressed

var _turn_label: RichTextLabel
var _decision_label: RichTextLabel
var _model_panel: PanelContainer
var _model_title: RichTextLabel
var _model_details: RichTextLabel
var _actions_box: HBoxContainer
var _weapon_box: HBoxContainer
var _end_button: Button
var _stay_button: Button
var _prompt_panel: PanelContainer
var _prompt_label: RichTextLabel
var _prompt_buttons: HBoxContainer
var _message: RichTextLabel
var _help: Label
var _action_buttons: Dictionary[StringName, Button] = {}
var _undo_button: Button
var _descent_button: Button
var _charge_rolls_button: Button
var _redo_button: Button
var _sight_overview_button: Button
var _sight_debug_button: Button
## Online (brief 015): the player this screen belongs to; prompts that are
## the other player's are not shown, a waiting line is. -1: hot seat.
var local_player: int = -1


func _init() -> void:
	name = "Hud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var status_panel: PanelContainer = PanelContainer.new()
	status_panel.name = "Status"
	status_panel.add_theme_stylebox_override("panel", UiStyle.panel())
	status_panel.position = Vector2(16, 16)
	status_panel.custom_minimum_size = Vector2(380, 0)
	add_child(status_panel)
	var status_box: VBoxContainer = VBoxContainer.new()
	status_panel.add_child(status_box)
	_turn_label = UiStyle.rich(20)
	status_box.add_child(_turn_label)
	_decision_label = UiStyle.rich(16)
	status_box.add_child(_decision_label)
	var history_row: HBoxContainer = HBoxContainer.new()
	history_row.add_theme_constant_override("separation", 6)
	status_box.add_child(history_row)
	_undo_button = UiStyle.button("Undo (Ctrl+Z)", "UndoButton")
	_undo_button.pressed.connect(func() -> void: undo_pressed.emit())
	history_row.add_child(_undo_button)
	_redo_button = UiStyle.button("Redo (Ctrl+Y)", "RedoButton")
	_redo_button.pressed.connect(func() -> void: redo_pressed.emit())
	history_row.add_child(_redo_button)
	var sight_row: HBoxContainer = HBoxContainer.new()
	sight_row.add_theme_constant_override("separation", 6)
	status_box.add_child(sight_row)
	_sight_overview_button = UiStyle.button("Sight overview (V)", "SightOverviewButton")
	_sight_overview_button.toggle_mode = true
	_sight_overview_button.tooltip_text = "Mark the enemies the selected model can see; dim the ones it cannot"
	_sight_overview_button.pressed.connect(func() -> void: sight_overview_pressed.emit())
	sight_row.add_child(_sight_overview_button)
	_sight_debug_button = UiStyle.button("Rules cylinders (L)", "SightDebugButton")
	_sight_debug_button.toggle_mode = true
	_sight_debug_button.tooltip_text = "Draw every model as its rules cylinder instead of its figure, with its sight cylinder, tilted as the rules use it"
	_sight_debug_button.pressed.connect(func() -> void: sight_debug_pressed.emit())
	sight_row.add_child(_sight_debug_button)

	_model_panel = PanelContainer.new()
	_model_panel.name = "ModelPanel"
	_model_panel.add_theme_stylebox_override("panel", UiStyle.panel())
	_model_panel.custom_minimum_size = Vector2(380, 0)
	add_child(_model_panel)
	var model_box: VBoxContainer = VBoxContainer.new()
	model_box.add_theme_constant_override("separation", 6)
	_model_panel.add_child(model_box)
	_model_title = UiStyle.rich(18)
	model_box.add_child(_model_title)
	_model_details = UiStyle.rich(15)
	# Keywords show their meaning on hover ([hint]), so the label takes the mouse.
	_model_details.mouse_filter = Control.MOUSE_FILTER_PASS
	model_box.add_child(_model_details)
	_actions_box = HBoxContainer.new()
	_actions_box.name = "Actions"
	_actions_box.add_theme_constant_override("separation", 6)
	model_box.add_child(_actions_box)
	_weapon_box = HBoxContainer.new()
	_weapon_box.name = "ShootWeapons"
	_weapon_box.add_theme_constant_override("separation", 6)
	_weapon_box.visible = false
	model_box.add_child(_weapon_box)
	_descent_button = UiStyle.button("Descent: Drop (C)", "DescentButton")
	_descent_button.tooltip_text = "How drops of 3\" or more are taken: Drop (free, injury roll) or Climb down (pays the height, risky roll). C switches."
	_descent_button.pressed.connect(func() -> void: descent_pressed.emit())
	model_box.add_child(_descent_button)
	_charge_rolls_button = UiStyle.button("Climbs and jumps: off (J)", "ChargeRollsButton")
	_charge_rolls_button.toggle_mode = true
	_charge_rolls_button.tooltip_text = "Charge route: off takes the shortest route with no roll; on the shortest route of any kind (sheer climbs, jumps, drops of 3\" or more). J switches."
	_charge_rolls_button.pressed.connect(func() -> void: charge_rolls_pressed.emit())
	_charge_rolls_button.visible = false
	model_box.add_child(_charge_rolls_button)
	_stay_button = UiStyle.button("Finish move", "StayButton")
	_stay_button.tooltip_text = "End the move here; movement left over is lost"
	_stay_button.pressed.connect(func() -> void: stay_pressed.emit())
	model_box.add_child(_stay_button)
	_end_button = UiStyle.button("End activation", "EndActivationButton")
	_end_button.pressed.connect(func() -> void: end_activation_pressed.emit())
	model_box.add_child(_end_button)
	_model_panel.visible = false

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "TurnPrompt"
	_prompt_panel.add_theme_stylebox_override("panel", UiStyle.panel(UiStyle.GOLD_COLOUR.darkened(0.3)))
	_prompt_panel.custom_minimum_size = Vector2(520, 0)
	add_child(_prompt_panel)
	var prompt_box: VBoxContainer = VBoxContainer.new()
	prompt_box.add_theme_constant_override("separation", 10)
	_prompt_panel.add_child(prompt_box)
	_prompt_label = UiStyle.rich(18)
	prompt_box.add_child(_prompt_label)
	_prompt_buttons = HBoxContainer.new()
	_prompt_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt_buttons.add_theme_constant_override("separation", 12)
	prompt_box.add_child(_prompt_buttons)
	_prompt_panel.visible = false

	_message = UiStyle.rich(15)
	_message.custom_minimum_size = Vector2(700, 0)
	add_child(_message)

	_help = UiStyle.label(
		"Left click: select / move.  Right drag: orbit.  Middle drag / WASD: pan.  Wheel: zoom.  O: overrides.  Esc: deselect.",
		13, UiStyle.DIM_COLOUR
	)
	_help.custom_minimum_size = Vector2(744, 0)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_help)


func _process(_delta: float) -> void:
	var view: Vector2 = size
	_model_panel.size.y = 0.0
	_model_panel.position = Vector2(16, view.y - _model_panel.get_combined_minimum_size().y - 16)
	_prompt_panel.position = Vector2((view.x - _prompt_panel.size.x) / 2.0, 90)
	_message.position = Vector2((view.x - _message.size.x) / 2.0, view.y - 60)
	_help.position = Vector2(view.x - _help.size.x - 16, view.y - 28)


## Redraws everything from the state. `selected_id` is the previewed model
## or -1; `attack_order` the attackers picked so far for a FREE_ATTACK_ORDER
## decision; `charge_mode` whether the selected model is picking a charge
## target, and `charge_rolls` whether its routes may climb and jump.
func refresh(
	state: GameState, selected_id: int, descent: Transitions.DescentMode = Transitions.DescentMode.DROP,
	attack_order: Array[int] = [], charge_mode: bool = false, charge_rolls: bool = false
) -> void:
	_descent_button.text = "Descent: %s (C)" % ("Climb down" if descent == Transitions.DescentMode.CLIMB_DOWN else "Drop")
	_charge_rolls_button.visible = charge_mode
	_charge_rolls_button.set_pressed_no_signal(charge_rolls)
	_charge_rolls_button.text = "Climbs and jumps: %s (J)" % ("on" if charge_rolls else "off")
	refresh_status(state)
	_refresh_prompt(state, attack_order)
	_refresh_model(state, selected_id, charge_mode)


## Shows whether the sight overview and the debug cylinders are on.
func show_sight_toggles(overview: bool, debug: bool) -> void:
	_sight_overview_button.set_pressed_no_signal(overview)
	_sight_debug_button.set_pressed_no_signal(debug)


func show_message(text: String) -> void:
	_message.text = "[center]%s[/center]" % text


## Presses a HUD button by node name (as a click would). For scripted runs.
func press(button_name: String) -> bool:
	var button: Button = find_child(button_name, true, false) as Button
	if button == null or button.disabled or not button.is_visible_in_tree():
		return false
	button.pressed.emit()
	return true


## The turn line, what core waits for now, and undo and redo.
func refresh_status(state: GameState) -> void:
	var t: TurnState = state.turn
	_undo_button.disabled = not state.can_undo()
	_redo_button.disabled = not state.can_redo()
	_undo_button.tooltip_text = "Take back the last step (back to the start of turn 1)"
	_redo_button.tooltip_text = "Do the last undone step again (same dice)"
	_turn_label.text = "[b]Turn %d[/b]" % t.turn if t.turn > 0 else "[b]Set-up[/b]"
	var m: MatchState = state.match_state
	if m != null:
		# A match (brief 012): the turn of the total, or deployment.
		_turn_label.text = "[b]Deployment[/b]" if m.is_deploying() else "[b]Turn %d of %d[/b]" % [t.turn, m.scenario.turns]
		if m.is_finished():
			_turn_label.text = "[b]Game over[/b] after turn %d" % t.turn
		elif m.phase == MatchState.Phase.SCENARIO:
			_turn_label.text = "[b]Set-up[/b]: rolling the scenario"
	var pending: PendingDecision = state.pending
	if pending != null and not mine(pending):
		_decision_label.text = "Waiting for %s:\n%s" % [UiStyle.player_bb(pending.player), pending.prompt]
	elif pending != null and local_player >= 0:
		_decision_label.text = "[b]Your decision:[/b]\n%s" % pending.prompt
	elif pending != null:
		_decision_label.text = "Decision: %s\n%s" % [UiStyle.player_bb(pending.player), pending.prompt]
	elif state.active_roll != null:
		_decision_label.text = "Rolling…"
	elif t.player_to_act >= 0:
		var text: String = "To act: %s" % UiStyle.player_bb(t.player_to_act)
		if local_player >= 0:
			text = "[b]Your activation[/b]" if t.player_to_act == local_player else "Opponent's activation (%s)" % UiStyle.player_bb(t.player_to_act)
		if t.team_ids.size() > 1:
			text += "\nFireteam activating: models %s (select either)." % " and ".join(t.team_ids.map(func(id: int) -> String: return str(id)))
		elif t.active_model_id != -1:
			text += "\nModel %d is activating." % t.active_model_id
		elif t.forced_model_id != -1:
			text += "\nHold Your Fire!: model %d must activate next." % t.forced_model_id
		else:
			text += "\nSelect a model that has not activated."
		_decision_label.text = text
	else:
		_decision_label.text = ""


func _refresh_prompt(state: GameState, attack_order: Array[int] = []) -> void:
	var pending: PendingDecision = state.pending
	var order_prompt: bool = pending != null and pending.kind == PendingDecision.Kind.FREE_ATTACK_ORDER
	var attack_prompt: bool = pending != null and pending.kind == PendingDecision.Kind.ATTACK_CHOICE
	var option_prompt: bool = pending != null and pending.kind == PendingDecision.Kind.OPTION_CHOICE
	var turn_prompt: bool = pending != null and (
		pending.kind == PendingDecision.Kind.CHOOSE_FIRST_PLAYER or pending.kind == PendingDecision.Kind.ROLL_OFF
	)
	if pending != null and not mine(pending):
		# Online: only the deciding player's screen shows the prompt (ruling 6).
		order_prompt = false
		attack_prompt = false
		option_prompt = false
		turn_prompt = false
	_prompt_panel.visible = turn_prompt or order_prompt or attack_prompt or option_prompt
	if not _prompt_panel.visible:
		return
	for child: Node in _prompt_buttons.get_children():
		_prompt_buttons.remove_child(child)
		child.queue_free()
	if option_prompt:
		_prompt_label.text = "[center][b]Choose[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
		for i: int in pending.options.size():
			var pick: Button = UiStyle.button(pending.option_labels[i], "Option%d" % i)
			pick.add_theme_color_override("font_color", UiStyle.player_colour(pending.player))
			pick.custom_minimum_size = Vector2(220, 38)
			var index: int = i
			pick.pressed.connect(func() -> void: option_chosen.emit(index))
			_prompt_buttons.add_child(pick)
		return
	if attack_prompt:
		_prompt_label.text = "[center][b]Attack[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
		var attacker: ModelState = state.get_model(pending.model_id)
		for option: Vector2i in pending.attack_options:
			var weapon: Weapon = attacker.weapon_in(state.rules.items, option.x)
			var pick: Button = UiStyle.button("%s → model %d" % [weapon.name if weapon != null else "?", option.y], "Attack%d_%d" % [option.x, option.y])
			pick.add_theme_color_override("font_color", UiStyle.player_colour(pending.player))
			pick.custom_minimum_size = Vector2(200, 38)
			var slot: int = option.x
			var target: int = option.y
			pick.pressed.connect(func() -> void: attack_chosen.emit(slot, target))
			_prompt_buttons.add_child(pick)
		if pending.can_stop:
			# Brief 024 (Assault Beast): a further attack is a choice.
			var stop: Button = UiStyle.button("Stop attacking", "StopAttacking")
			stop.custom_minimum_size = Vector2(160, 38)
			stop.pressed.connect(func() -> void: attack_chosen.emit(Attacks.STOP, -1))
			_prompt_buttons.add_child(stop)
		return
	if order_prompt:
		var picked: PackedStringArray = PackedStringArray()
		for id: int in attack_order:
			picked.append("model %d" % id)
		_prompt_label.text = "[center][b]Free attacks[/b]
%s: %s
%s[/center]" % [
			UiStyle.player_bb(pending.player), pending.prompt,
			"Order so far: %s. Who attacks next?" % ", ".join(picked) if not picked.is_empty() else "Who attacks first?"
		]
		for id: int in pending.model_ids:
			if attack_order.has(id):
				continue
			var pick: Button = UiStyle.button("Model %d" % id, "Attacker%d" % id)
			pick.add_theme_color_override("font_color", UiStyle.player_colour(pending.player))
			pick.custom_minimum_size = Vector2(150, 38)
			pick.pressed.connect(func() -> void: attacker_picked.emit(id))
			_prompt_buttons.add_child(pick)
		return
	var heading: String = "Turn %d" % state.turn.turn if state.turn.turn > 0 else "Deployment"
	_prompt_label.text = "[center][b]%s[/b]\n%s: %s[/center]" % [
		heading, UiStyle.player_bb(pending.player) if pending.player >= 0 else "Both players", pending.prompt
	]
	if pending.kind == PendingDecision.Kind.ROLL_OFF:
		var roll: Button = UiStyle.button("Roll off", "RollOffButton")
		roll.custom_minimum_size = Vector2(160, 38)
		roll.pressed.connect(func() -> void: roll_off_pressed.emit())
		_prompt_buttons.add_child(roll)
	else:
		for player: int in 2:
			var choose: Button = UiStyle.button("%s first" % UiStyle.player_name(player), "First%d" % player)
			choose.add_theme_color_override("font_color", UiStyle.player_colour(player))
			choose.custom_minimum_size = Vector2(200, 38)
			choose.pressed.connect(func() -> void: first_player_chosen.emit(player))
			_prompt_buttons.add_child(choose)


func _refresh_model(state: GameState, selected_id: int, charge_mode: bool = false) -> void:
	var model: ModelState = state.get_model(selected_id)
	_model_panel.visible = model != null
	if model == null:
		return
	var t: TurnState = state.turn
	var status: String = "not activated"
	if t.in_activation(model.id):
		status = "[color=#%s]activating[/color]" % UiStyle.GOLD_COLOUR.to_html(false)
	elif t.has_activated(model.id):
		status = "[color=#%s]activated[/color]" % UiStyle.DIM_COLOUR.to_html(false)
	var unit_name: String = model.unit_name()
	_model_title.text = "[b]Model %d%s[/b]  %s  —  %s" % [
		model.id, "  %s" % unit_name if unit_name != "" else "", UiStyle.player_bb(model.player), status
	]
	var lines: PackedStringArray = PackedStringArray()
	var movement_type: String = " (%s)" % model.unit.movement_type if model.unit != null else ""
	lines.append("Movement %s\"%s   Ranged %s   Melee %s   Armour %s   %d mm base" % [
		_inches(model.movement), movement_type, _signed(model.ranged), _signed(model.melee),
		armour_text(model, state.rules.items), model.base_mm
	])
	if model.melee_hands != Profile.HANDS or model.ranged_hands != Profile.HANDS:
		lines.append("Hands: %d melee, %d ranged" % [model.melee_hands, model.ranged_hands])
	var tags: PackedStringArray = PackedStringArray()
	if model.unit != null:
		tags.append_array(model.unit.factions)
		if model.unit.rank != "":
			tags.append(model.unit.rank)
	if not model.keywords.is_empty() or not tags.is_empty():
		var active: Array[KeywordEntry] = model.active_keywords()
		var shown: Array = Array(tags)
		shown.append_array(model.keywords.map(func(entry: KeywordEntry) -> String:
			# One that yields to another it has (GOLEM with TOUGH) is struck through.
			return keyword_bb(entry) if active.has(entry) else "[s]%s[/s] (does not apply)" % keyword_bb(entry)
		))
		lines.append("Keywords: %s" % ", ".join(shown))
		if model.spent_keywords.size() > 0:
			lines.append("Used: %s" % ", ".join(model.spent_keywords.map(func(id: StringName) -> String: return KeywordRegistry.label_of(id))))
	if not model.abilities.is_empty():
		lines.append("Abilities: %s" % ", ".join(model.abilities.map(func(ability: Ability) -> String: return ability_bb(ability))))
	# What its unit and items have that the game does not implement yet (brief 013): greyed, not applied.
	var missing: PackedStringArray = PackedStringArray()
	if model.unit != null:
		for entry: Dictionary in model.unit.not_implemented:
			missing.append(not_implemented_bb(entry))
	if not missing.is_empty():
		lines.append("[color=#%s]Not implemented yet: %s[/color]" % [UiStyle.DIM_COLOUR.to_html(false), ", ".join(missing)])
	if state.turn.active_model_id == model.id and not state.turn.effects.is_empty():
		var effects: PackedStringArray = PackedStringArray()
		for effect: StringName in state.turn.effects:
			var ability: Ability = AbilityRegistry.standard().get_ability(effect)
			effects.append(ability_bb(ability) if ability != null else String(effect))
		lines.append("[color=#%s]In effect this activation:[/color] %s" % [UiStyle.GOLD_COLOUR.to_html(false), ", ".join(effects)])
	for slot: int in model.weapons.size():
		var weapon: Weapon = model.weapon_in(state.rules.items, slot)
		var spent: String = ""
		if weapon != null and weapon.uses_per_game > 0:
			# Brief 014: USES PER GAME, and spent once used up.
			spent = " [color=#%s](spent)[/color]" % UiStyle.DIM_COLOUR.to_html(false) if model.spent(state.rules.items, slot) else " (%d of %d uses left)" % [
				weapon.uses_per_game - model.uses_of(slot), weapon.uses_per_game
			]
		var line: String = item_bb(weapon) if weapon != null else "unknown weapon '%s'" % model.weapons[slot]
		lines.append("  • %s%s" % [line, spent])
	for id: StringName in model.equipment:
		var item: Weapon = state.rules.items.get_item(id)
		lines.append("  • %s" % (item_bb(item) if item != null else "unknown item '%s'" % id))
	if model.unit != null:
		for id: StringName in model.unit.pre_equipped:
			var item: Weapon = state.rules.items.get_item(id)
			if item != null:
				lines.append("  [color=#%s](fixed kit: %s)[/color]" % [UiStyle.DIM_COLOUR.to_html(false), item.name])
	var markers: PackedStringArray = PackedStringArray()
	for kind: StringName in Markers.KINDS:
		markers.append("%s %d" % [Markers.label(kind), model.marker_count(kind)])
	lines.append("  ·  ".join(markers))
	if model.removed:
		lines.append("[color=#%s]Removed from the game[/color] (not Out of Action; no longer counts for morale)" % UiStyle.BAD_COLOUR.to_html(false))
	elif not model.on_table():
		lines.append("[color=#%s]Out of Action[/color] (removed from the table)" % UiStyle.BAD_COLOUR.to_html(false))
	elif model.down:
		lines.append("[color=#%s]Down[/color] (stands up when it activates, then moves half)" % UiStyle.BAD_COLOUR.to_html(false))
	elif t.active_model_id == model.id and t.stood_up:
		lines.append("Stood up this activation: half movement")
	# Brief 024: hidden (Hide).
	if model.hidden:
		lines.append("[color=#%s]Hidden[/color]: enemies cannot target it with ranged attacks or charges. Ends when it moves or attacks at range, or an enemy comes within 1.5\"." % UiStyle.GOLD_COLOUR.to_html(false))
	# Brief 023: New Antioch's states.
	if model.is_deployable():
		lines.append("A piece set up on the table: enemies may shoot, charge and fight it; any hit removes it.")
	var partner: int = Fireteams.partner_of(state, model.id)
	if partner != -1:
		var parked: String = " (switch to it after any action)" if t.parked.has(partner) else ""
		lines.append("Fireteam with model %d: they activate together%s." % [partner, parked])
	if model.cover_until_moved != &"":
		var cover_ability: Ability = AbilityRegistry.standard().get_ability(model.cover_until_moved)
		lines.append("[color=#%s]In cover[/color] until it moves (%s)." % [
			UiStyle.GOOD_COLOUR.to_html(false), cover_ability.label if cover_ability != null else String(model.cover_until_moved)
		])
	if t.forced_model_id == model.id:
		lines.append("[color=#%s]Hold Your Fire![/color] It must be the next model its player activates." % UiStyle.BAD_COLOUR.to_html(false))
	var melee: Array[int] = MeleeZone.enemy_ids_within(state, model)
	var own_move: bool = (
		state.pending != null and state.pending.kind == PendingDecision.Kind.MOVE and state.pending.model_id == model.id
	)
	# A move inside something else (a SKIRMISHER's move before a charge) says what it is.
	var nested: bool = own_move and state.pending.on_end.is_valid()
	var retreating: bool = own_move and not nested and state.pending.zones != null
	if nested:
		lines.append("[color=#%s]%s[/color]" % [UiStyle.GOLD_COLOUR.to_html(false), state.pending.prompt])
	elif retreating:
		lines.append("[color=#%s]Retreating[/color]: the move must end more than 1\" from every enemy." % UiStyle.GOLD_COLOUR.to_html(false))
	elif not melee.is_empty():
		lines.append("[color=#%s]In melee[/color] with %s: it cannot Move, Dash or Charge; it can only leave by Retreating." % [
			UiStyle.GOLD_COLOUR.to_html(false), ", ".join(melee.map(func(id: int) -> String: return "model %d" % id))
		])
	if charge_mode:
		lines.append("[color=#%s]Charge mode[/color]: click an enemy to charge it (G or Esc to leave; J: climbs and jumps)." % UiStyle.GOLD_COLOUR.to_html(false))
	if not t.actions_used.is_empty() and t.active_model_id == model.id:
		lines.append("Used: %s" % ", ".join(t.actions_used.map(func(id: StringName) -> String: return state.rules.action(id).label)))
	_model_details.text = "\n".join(lines)

	for action: ActionDef in state.rules.actions:
		var button: Button = _action_buttons.get(action.id)
		if button == null:
			button = UiStyle.button(action.label, "Action_%s" % action.id)
			button.custom_minimum_size = Vector2(110, 34)
			var id: StringName = action.id
			button.pressed.connect(func() -> void: action_pressed.emit(id))
			_actions_box.add_child(button)
			_action_buttons[action.id] = button
		var reason: String = TurnFlow.activation_error(state, model.player, model)
		if reason == "":
			reason = BeginActionCommand.unavailable_reason(state, model, action.id)
		# An action of an ability (Aim) only for a model that has it.
		button.visible = action.ability == &"" or model.has_ability(action.ability)
		button.disabled = reason != ""
		button.tooltip_text = reason if reason != "" else "%s%s" % [action.label, " (risky)" if action.risky else ""]
		var hotkey: String = {&"charge": " (G)", &"retreat": " (R)", &"shoot": " (T)", &"fight": " (F)", AimAbility.ACTION: " (I)"}.get(action.id, "")
		button.text = action.label + hotkey
		if action.id == &"charge":
			button.toggle_mode = true
			button.set_pressed_no_signal(charge_mode)

	var pending: PendingDecision = state.pending
	var moving: bool = pending != null and pending.kind == PendingDecision.Kind.MOVE and pending.model_id == model.id
	_stay_button.visible = moving and mine(pending)
	_stay_button.text = pending.finish_label if moving and pending.finish_label != "" else "Finish move"
	_stay_button.tooltip_text = (
		"Do not move: the charge goes on" if moving and pending.finish_label == "Don't move"
		else "End the move here; movement left over is lost"
	)
	var end_error: String = EndActivationCommand.new(model.player, model.id).validate(state)
	_end_button.disabled = end_error != ""
	_end_button.tooltip_text = end_error if end_error != "" else "End this model's activation"


## Shoot mode with several ranged weapons: a button per weapon (`slots`,
## `names`), the picked one pressed. Empty `slots` hides the row.
## `ground`: -1 for no model / ground toggle, else whether the ground is targeted (1).
func show_weapon_choice(slots: Array[int], names: PackedStringArray, picked: int, ground: int = -1) -> void:
	for child: Node in _weapon_box.get_children():
		_weapon_box.remove_child(child)
		child.queue_free()
	_weapon_box.visible = not slots.is_empty() or ground != -1
	if ground != -1:
		var toggle: Button = UiStyle.button("B: target %s" % ("the ground" if ground == 1 else "a model"), "BlastGround")
		toggle.toggle_mode = true
		toggle.set_pressed_no_signal(ground == 1)
		toggle.pressed.connect(func() -> void: ground_toggled.emit())
		_weapon_box.add_child(toggle)
	for i: int in slots.size():
		var slot: int = slots[i]
		var button: Button = UiStyle.button("%d: %s" % [i + 1, names[i]], "ShootWeapon%d" % slot)
		button.toggle_mode = true
		button.set_pressed_no_signal(slot == picked)
		button.pressed.connect(func() -> void: weapon_picked.emit(slot))
		_weapon_box.add_child(button)


## An item's line (ruling 9 of brief 013b): its name, then its tags in order
## (type, hands, range and numbers, then keywords), each keyword with its
## meaning on hover ("Rivet Gun: RANGED(18), 2-HANDED, AUTOMATIC(3), ...").
static func item_bb(item: Weapon) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for text: String in item.property_tag_texts():
		var found: RefCounted = TagRegistry.standard().lookup(DataTag.parse(text, "", PackedStringArray()).key)
		var meaning: String = ""
		if found is PropertyTag:
			meaning = (found as PropertyTag).meaning
		elif found is Keyword:
			meaning = (found as Keyword).meaning
		parts.append(_hint_bb(text, meaning))
	for entry: KeywordEntry in item.other_keywords():
		parts.append(keyword_bb(entry))
	var text: String = "%s: %s" % [item.name, ", ".join(parts)]
	if not item.restrictions.is_empty():
		text += " (%s)" % LoadoutRule.texts(item.restrictions, null)
	# Brief 013: what it gives its model, and what is not implemented (greyed; a
	# weapon with a keyword not implemented cannot be used).
	if not item.model_keywords.is_empty():
		text += "; gives " + ", ".join(item.model_keywords.map(func(entry: KeywordEntry) -> String: return keyword_bb(entry)))
	if not item.abilities.is_empty():
		text += "; " + ", ".join(item.abilities.map(func(ability: Ability) -> String: return ability_bb(ability)))
	if not item.not_implemented.is_empty():
		var dim: String = UiStyle.DIM_COLOUR.to_html(false)
		text += " [color=#%s](not implemented: %s)[/color]" % [dim, ", ".join(item.not_implemented.map(func(entry: Dictionary) -> String: return not_implemented_bb(entry)))]
		if item.unusable_reason() != "":
			text += " [color=#%s]— cannot be used yet[/color]" % dim
	return text


## A not-implemented ability or keyword, with its rule text on hover.
static func not_implemented_bb(entry: Dictionary) -> String:
	var meaning: String = String(entry.get("text", "")).replace("\"", "″").replace("]", ")").replace("[", "(")
	if meaning == "":
		meaning = "Not implemented yet."
	return "[hint=\"%s\"][u]%s[/u][/hint]" % [meaning, String(entry.get("name", "?"))]


## The model's Armour with its items folded in (ruling 14 of brief 011):
## "0", "1 (Standard Armour)", "3 (own 1, Padded Coat, Plank Shield)".
static func armour_text(model: ModelState, catalog: ItemCatalog) -> String:
	var items: Array[Weapon] = model.armour_items(catalog)
	if items.is_empty():
		return str(model.armour)
	var parts: PackedStringArray = PackedStringArray()
	if model.armour != 0:
		parts.append("own %d" % model.armour)
	for item: Weapon in items:
		parts.append(item.name)
	return "%d (%s)" % [model.total_armour(catalog), ", ".join(parts)]


## An ability, underlined, with its rule text as the hover text.
static func ability_bb(ability: Ability) -> String:
	var meaning: String = ability.meaning.replace("\"", "″").replace("]", ")").replace("[", "(")
	return "[hint=\"%s\"][u]%s[/u][/hint]" % [meaning, ability.label]


## A keyword, underlined, with its one-line meaning as the hover text,
## spelled as its tag ("AUTOMATIC(3)").
static func keyword_bb(entry: KeywordEntry) -> String:
	return _hint_bb("[u]%s[/u]" % entry.tag_text(), entry.keyword.meaning)


## `text` with `meaning` as its hover text (none if empty).
static func _hint_bb(text: String, meaning: String) -> String:
	if meaning == "":
		return text
	return "[hint=\"%s\"]%s[/hint]" % [meaning.replace("\"", "″").replace("]", ")").replace("[", "("), text]


static func _signed(value: int) -> String:
	return "%+d" % value if value != 0 else "0"


static func _inches(value: float) -> String:
	return str(snappedf(value, 0.1))


## Whether `pending` is this screen's to answer (always, in hot seat).
func mine(pending: PendingDecision) -> bool:
	return local_player < 0 or pending == null or pending.is_for(local_player)
