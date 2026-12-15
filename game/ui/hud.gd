class_name Hud
extends Control
## The battle screen's own panels (brief 026b): the turn bar (turn, who is
## to act or decide, both players' VP), the small top-left buttons and the
## game menu, the roster, the selected model's unit card, the action bar,
## the weapon row, message toasts, the handover banner, the key help, and
## the centre prompts of the turn's decisions (roll-off, first player,
## attack choices). Reads core state to display it and reports button
## presses as signals; it never changes the state. Where each panel sits is
## BattleUi's job; how it looks is BattleTheme's.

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
## Brief 026b: the menu's entries, a roster pick, and every message shown (for the log).
signal save_pressed
signal leave_pressed
signal overrides_pressed
signal model_picked(id: int, zoom: bool)
signal message_logged(text: String)

## How long a message stays, and the handover banner (seconds).
const TOAST_SECONDS: float = 4.0
const BANNER_SECONDS: float = 1.5
## A space the line does not wrap at (unit card figures).
const NBSP: String = "\u00a0"
## The keys shown on the action buttons.
const ACTION_KEYS: Dictionary = {&"charge": "G", &"retreat": "R", &"shoot": "T", &"fight": "F", &"aim": "I"}
## Decisions with their own panel (a centre prompt, the dice tray, the
## scenario panel): the turn bar does not repeat their text.
const SHOWN_ELSEWHERE: Array[PendingDecision.Kind] = [
	PendingDecision.Kind.CHOOSE_FIRST_PLAYER, PendingDecision.Kind.ROLL_OFF, PendingDecision.Kind.ROLL_CHOICE,
	PendingDecision.Kind.FREE_ATTACK_ORDER, PendingDecision.Kind.ATTACK_CHOICE, PendingDecision.Kind.CHOOSE_ZONE,
	PendingDecision.Kind.DEPLOY, PendingDecision.Kind.MORALE_CHOICE, PendingDecision.Kind.OPTION_CHOICE,
	PendingDecision.Kind.PLACE_DEPLOYABLE, PendingDecision.Kind.SPLIT_WARBAND, PendingDecision.Kind.PLACE_MARKER,
	PendingDecision.Kind.PLACE_RESERVE,
]

## The panels, for BattleUi's layout.
var top_left: HBoxContainer
var menu: PanelContainer
var turn_bar: PanelContainer
var roster: RosterPanel
var card: PanelContainer
var action_bar: PanelContainer
var weapon_bar: PanelContainer
var toast: PanelContainer
var turn_prompt: PanelContainer
var banner: PanelContainer
var key_help: KeyHelp

## Online (brief 015): the player this screen belongs to; prompts that are
## the other player's are not shown, a waiting line is. -1: hot seat.
var local_player: int = -1

var _turn_label: RichTextLabel
var _actor_label: RichTextLabel
var _decision_label: RichTextLabel
var _badge: RichTextLabel
var _scores: Array[RichTextLabel] = []
var _model_title: RichTextLabel
var _model_stats: RichTextLabel
var _model_weapons: RichTextLabel
var _model_notes: RichTextLabel
var _details_button: Button
var _details_scroll: ScrollContainer
var _model_details: RichTextLabel
var _actions_box: HBoxContainer
var _bar_hint: Label
var _weapon_box: HBoxContainer
var _end_button: Button
var _stay_button: Button
var _descent_button: Button
var _charge_rolls_button: Button
var _bar_gap: Control
var _prompt_label: RichTextLabel
var _prompt_buttons: HBoxContainer
var _message: RichTextLabel
var _banner_label: RichTextLabel
var _action_buttons: Dictionary[StringName, Button] = {}
var _undo_button: Button
var _redo_button: Button
var _save_button: Button
var _sight_overview_button: Button
var _sight_debug_button: Button
var _toast_left: float = 0.0
var _banner_left: float = 0.0
## The player to act last shown (the banner shows on a change).
var _last_actor: int = -1
var _roster_player: int = 0


func _init() -> void:
	name = "Hud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_left()
	_build_turn_bar()
	roster = RosterPanel.new()
	roster.model_picked.connect(func(id: int, zoom: bool) -> void: model_picked.emit(id, zoom))
	add_child(roster)
	_build_card()
	_build_action_bar()
	_build_prompt()
	toast = PanelContainer.new()
	toast.name = "Toast"
	toast.theme_type_variation = "ToastPanel"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.visible = false
	add_child(toast)
	_message = BattleTheme.rich(15)
	_message.autowrap_mode = TextServer.AUTOWRAP_OFF
	toast.add_child(_message)
	banner = PanelContainer.new()
	banner.name = "Handover"
	banner.theme_type_variation = "DecisionPanel"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	add_child(banner)
	_banner_label = BattleTheme.rich(28)
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	banner.add_child(_banner_label)
	key_help = KeyHelp.new()
	add_child(key_help)
	_build_menu()


func _build_top_left() -> void:
	top_left = HBoxContainer.new()
	top_left.name = "TopLeft"
	top_left.add_theme_constant_override("separation", 4)
	add_child(top_left)
	_undo_button = BattleTheme.key_button("Undo", "Ctrl+Z", "UndoButton")
	_undo_button.custom_minimum_size = Vector2(118, 34)
	_undo_button.pressed.connect(func() -> void: undo_pressed.emit())
	top_left.add_child(_undo_button)
	_redo_button = BattleTheme.key_button("Redo", "Ctrl+Y", "RedoButton")
	_redo_button.custom_minimum_size = Vector2(118, 34)
	_redo_button.pressed.connect(func() -> void: redo_pressed.emit())
	top_left.add_child(_redo_button)
	var menu_button: Button = BattleTheme.button("≡", "MenuButton")
	menu_button.custom_minimum_size = Vector2(42, 34)
	menu_button.tooltip_text = "Menu (Esc)"
	menu_button.pressed.connect(toggle_menu)
	top_left.add_child(menu_button)


func _build_menu() -> void:
	menu = PanelContainer.new()
	menu.name = "GameMenu"
	menu.visible = false
	add_child(menu)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	menu.add_child(box)
	_save_button = _menu_entry(box, "Save game", "", "SaveGameButton", func() -> void: save_pressed.emit())
	_save_button.visible = false
	_menu_entry(box, "Leave", "", "LeaveButton", func() -> void: leave_pressed.emit()).tooltip_text = "Back to the start screen"
	box.add_child(HSeparator.new())
	_menu_entry(box, "Overrides", "O", "OverridesButton", func() -> void: overrides_pressed.emit())
	_sight_overview_button = _menu_entry(box, "Sight overview", "V", "SightOverviewButton", func() -> void: sight_overview_pressed.emit())
	_sight_overview_button.toggle_mode = true
	_sight_overview_button.tooltip_text = "Mark the enemies the selected model can see; dim the ones it cannot"
	_sight_debug_button = _menu_entry(box, "Rules cylinders", "L", "SightDebugButton", func() -> void: sight_debug_pressed.emit())
	_sight_debug_button.toggle_mode = true
	_sight_debug_button.tooltip_text = "Draw every model as its rules cylinder instead of its figure, with its sight cylinder, tilted as the rules use it"
	_menu_entry(box, "Key help", "H", "KeyHelpButton", toggle_key_help)


func _menu_entry(box: VBoxContainer, text: String, key: String, node_name: String, action: Callable) -> Button:
	var button: Button = BattleTheme.key_button(text, key, node_name)
	button.custom_minimum_size = Vector2(210, 34)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(func() -> void:
		menu.visible = false
		action.call()
	)
	box.add_child(button)
	return button


func _build_turn_bar() -> void:
	turn_bar = PanelContainer.new()
	turn_bar.name = "Status"
	turn_bar.theme_type_variation = "BarPanel"
	add_child(turn_bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	turn_bar.add_child(row)
	for player: int in 2:
		var score: RichTextLabel = BattleTheme.rich(16)
		score.name = "Score%d" % player
		score.custom_minimum_size = Vector2(130, 0)
		score.autowrap_mode = TextServer.AUTOWRAP_OFF
		score.visible = false
		_scores.append(score)
	row.add_child(_scores[0])
	var centre: VBoxContainer = VBoxContainer.new()
	centre.add_theme_constant_override("separation", 0)
	centre.custom_minimum_size = Vector2(380, 0)
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(centre)
	row.add_child(_scores[1])
	_turn_label = BattleTheme.rich(15)
	centre.add_child(_turn_label)
	_actor_label = BattleTheme.rich(24)
	_actor_label.name = "Actor"
	centre.add_child(_actor_label)
	_decision_label = BattleTheme.rich(15)
	_decision_label.name = "Decision"
	centre.add_child(_decision_label)
	_badge = BattleTheme.rich(13)
	_badge.name = "Badge"
	_badge.visible = false
	centre.add_child(_badge)


func _build_card() -> void:
	card = PanelContainer.new()
	card.name = "ModelPanel"
	card.custom_minimum_size = Vector2(400, 0)
	card.visible = false
	add_child(card)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	_model_title = BattleTheme.rich(19)
	_model_title.name = "UnitTitle"
	box.add_child(_model_title)
	_model_stats = BattleTheme.rich(15)
	_model_stats.name = "UnitStats"
	_model_stats.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_model_stats)
	_model_weapons = BattleTheme.rich(15)
	_model_weapons.name = "UnitWeapons"
	# Keywords show their meaning on hover ([hint]), so the label takes the mouse.
	_model_weapons.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_model_weapons)
	_model_notes = BattleTheme.rich(14)
	_model_notes.name = "UnitNotes"
	_model_notes.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(_model_notes)
	_details_button = BattleTheme.button("Details ▸", "DetailsButton", "SmallButton")
	_details_button.toggle_mode = true
	_details_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_details_button.tooltip_text = "Keywords, abilities, kit, what is used this activation"
	_details_button.toggled.connect(func(on: bool) -> void:
		_details_scroll.visible = on
		_details_button.text = "Details ▾" if on else "Details ▸"
	)
	box.add_child(_details_button)
	_details_scroll = ScrollContainer.new()
	_details_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_details_scroll.visible = false
	box.add_child(_details_scroll)
	_model_details = BattleTheme.rich(14)
	_model_details.name = "UnitDetails"
	_model_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_details.mouse_filter = Control.MOUSE_FILTER_PASS
	_details_scroll.add_child(_model_details)


func _build_action_bar() -> void:
	action_bar = PanelContainer.new()
	action_bar.name = "ActionBar"
	action_bar.theme_type_variation = "BarPanel"
	add_child(action_bar)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	action_bar.add_child(row)
	_bar_hint = BattleTheme.label("Select a model: click it, or Tab", 15, UiStyle.DIM_COLOUR)
	_bar_hint.name = "BarHint"
	row.add_child(_bar_hint)
	_actions_box = HBoxContainer.new()
	_actions_box.name = "Actions"
	_actions_box.add_theme_constant_override("separation", 5)
	row.add_child(_actions_box)
	_descent_button = BattleTheme.key_button("Drop", "C", "DescentButton")
	_descent_button.toggle_mode = true
	_descent_button.tooltip_text = "Descent: how drops of 3\" or more are taken. Off: Drop (free, injury roll). On: Climb down (pays the height, risky roll). C switches."
	_descent_button.pressed.connect(func() -> void: descent_pressed.emit())
	row.add_child(_descent_button)
	_charge_rolls_button = BattleTheme.key_button("Climb/jump", "J", "ChargeRollsButton")
	_charge_rolls_button.toggle_mode = true
	_charge_rolls_button.tooltip_text = "Charge route: off takes the shortest route with no roll; on the shortest route of any kind (sheer climbs, jumps, drops of 3\" or more). J switches."
	_charge_rolls_button.pressed.connect(func() -> void: charge_rolls_pressed.emit())
	_charge_rolls_button.visible = false
	row.add_child(_charge_rolls_button)
	_stay_button = BattleTheme.key_button("Finish move", "", "StayButton")
	_stay_button.tooltip_text = "End the move here; movement left over is lost"
	_stay_button.pressed.connect(func() -> void: stay_pressed.emit())
	row.add_child(_stay_button)
	_bar_gap = Control.new()
	_bar_gap.custom_minimum_size = Vector2(14, 0)
	row.add_child(_bar_gap)
	_end_button = BattleTheme.key_button("End activation", "Space", "EndActivationButton")
	_end_button.theme_type_variation = "EndButton"
	_end_button.custom_minimum_size = Vector2(170, 38)
	_end_button.pressed.connect(func() -> void: end_activation_pressed.emit())
	row.add_child(_end_button)
	weapon_bar = PanelContainer.new()
	weapon_bar.name = "WeaponBar"
	weapon_bar.theme_type_variation = "BarPanel"
	weapon_bar.visible = false
	add_child(weapon_bar)
	_weapon_box = HBoxContainer.new()
	_weapon_box.name = "ShootWeapons"
	_weapon_box.add_theme_constant_override("separation", 5)
	weapon_bar.add_child(_weapon_box)


func _build_prompt() -> void:
	turn_prompt = PanelContainer.new()
	turn_prompt.name = "TurnPrompt"
	turn_prompt.theme_type_variation = "DecisionPanel"
	turn_prompt.custom_minimum_size = Vector2(520, 0)
	turn_prompt.visible = false
	add_child(turn_prompt)
	var prompt_box: VBoxContainer = VBoxContainer.new()
	prompt_box.add_theme_constant_override("separation", 10)
	turn_prompt.add_child(prompt_box)
	_prompt_label = BattleTheme.rich(18)
	prompt_box.add_child(_prompt_label)
	_prompt_buttons = HBoxContainer.new()
	_prompt_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt_buttons.add_theme_constant_override("separation", 12)
	prompt_box.add_child(_prompt_buttons)


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		toast.modulate.a = clampf(_toast_left / 0.5, 0.0, 1.0)
		toast.visible = _toast_left > 0.0
	if _banner_left > 0.0:
		_banner_left -= delta
		banner.modulate.a = clampf(_banner_left / 0.4, 0.0, 1.0)
		banner.visible = _banner_left > 0.0


## Sizes the action buttons alike to fit `width` (between the unit card and
## the right edge).
func fit_action_bar(width: float) -> void:
	var shown: Array[Button] = []
	for child: Node in _actions_box.get_children():
		if (child as Button).visible:
			shown.append(child)
	var extras: float = 0.0
	for extra: Button in [_descent_button, _charge_rolls_button, _stay_button]:
		if extra.visible:
			# The switches keep their own width: their text changes.
			extra.custom_minimum_size = Vector2(maxf(96.0, extra.get_theme_font("font").get_string_size(extra.text, HORIZONTAL_ALIGNMENT_LEFT, -1, extra.get_theme_font_size("font_size")).x + 36.0), 38)
			extras += extra.custom_minimum_size.x + 5.0
	if shown.is_empty():
		return
	var room: float = width - 24.0 - extras - _end_button.custom_minimum_size.x - _bar_gap.custom_minimum_size.x - 5.0 * (shown.size() + 1)
	var each: float = clampf(room / shown.size(), 72.0, 112.0)
	for button: Button in shown:
		button.custom_minimum_size = Vector2(each, 38)
		button.clip_text = true
	action_bar.size = Vector2.ZERO


## Keeps the open Details fold within `max_height` (it scrolls past that).
func fit_card(max_height: float) -> void:
	_details_scroll.custom_minimum_size.y = clampf(_model_details.get_content_height() + 4.0, 20.0, maxf(max_height, 20.0))


## Redraws everything from the state. `selected_id` is the previewed model
## or -1; `attack_order` the attackers picked so far for a FREE_ATTACK_ORDER
## decision; `charge_mode` whether the selected model is picking a charge
## target, and `charge_rolls` whether its routes may climb and jump.
func refresh(
	state: GameState, selected_id: int, descent: Transitions.DescentMode = Transitions.DescentMode.DROP,
	attack_order: Array[int] = [], charge_mode: bool = false, charge_rolls: bool = false
) -> void:
	var climb: bool = descent == Transitions.DescentMode.CLIMB_DOWN
	_descent_button.text = "Climb down" if climb else "Drop"
	_descent_button.set_pressed_no_signal(climb)
	_charge_rolls_button.visible = charge_mode
	_charge_rolls_button.set_pressed_no_signal(charge_rolls)
	refresh_status(state)
	_refresh_prompt(state, attack_order)
	_refresh_model(state, selected_id, charge_mode)
	roster.refresh(state, roster_player(state), selected_id)


## Whose warband the roster shows: this screen's online; in hot seat the
## player to act (or deciding), else the one shown last.
func roster_player(state: GameState) -> int:
	if local_player >= 0:
		return local_player
	if state.turn.player_to_act >= 0:
		_roster_player = state.turn.player_to_act
	elif state.pending != null and state.pending.player >= 0:
		_roster_player = state.pending.player
	return _roster_player


## Shows whether the sight overview and the debug cylinders are on.
func show_sight_toggles(overview: bool, debug: bool) -> void:
	_sight_overview_button.set_pressed_no_signal(overview)
	_sight_debug_button.set_pressed_no_signal(debug)


## A message as a toast that fades after TOAST_SECONDS; it also goes into the log.
func show_message(text: String) -> void:
	if text == "":
		_toast_left = minf(_toast_left, 0.0)
		toast.visible = false
		return
	_message.text = text
	toast.size = Vector2.ZERO
	toast.modulate.a = 1.0
	toast.visible = true
	_toast_left = TOAST_SECONDS
	message_logged.emit(text)


## The message shown now ("" when none), for scripted checks.
func message_text() -> String:
	return _message.get_parsed_text() if toast.visible else ""


## Online: the badge under the turn bar ("Online: you are Player 2").
func set_badge(text: String) -> void:
	_badge.text = "[center]%s[/center]" % text
	_badge.visible = text != ""


## Whether the menu offers Save game (hot seat, or the host online).
func set_can_save(can_save: bool) -> void:
	_save_button.visible = can_save


func toggle_menu() -> void:
	menu.visible = not menu.visible
	if menu.visible:
		key_help.visible = false


func toggle_key_help() -> void:
	key_help.visible = not key_help.visible
	if key_help.visible:
		menu.visible = false


## Closes the menu or the key help, if one is open (Esc). False if none was.
func close_overlays() -> bool:
	var open: bool = menu.visible or key_help.visible
	menu.visible = false
	key_help.visible = false
	return open


## Presses a HUD button by node name (as a click would). For scripted runs.
func press(button_name: String) -> bool:
	var button: Button = find_child(button_name, true, false) as Button
	if button == null or button.disabled or not button.is_visible_in_tree():
		return false
	button.pressed.emit()
	return true


## The turn bar: the turn, who is to act or must decide (in their colour),
## what core waits for when no other panel shows it, the VP; undo and redo;
## the handover banner when the player to act changes.
func refresh_status(state: GameState) -> void:
	var t: TurnState = state.turn
	_undo_button.disabled = not state.can_undo()
	_redo_button.disabled = not state.can_redo()
	_undo_button.tooltip_text = "Take back the last step (back to the start of turn 1)"
	_redo_button.tooltip_text = "Do the last undone step again (same dice)"
	var turn_text: String = "Turn %d" % t.turn if t.turn > 0 else "Set-up"
	var m: MatchState = state.match_state
	if m != null:
		# A match (brief 012): the turn of the total, or deployment.
		turn_text = "Deployment" if m.is_deploying() else "Turn %d of %d" % [t.turn, m.scenario.turns]
		if m.is_finished():
			turn_text = "Game over after turn %d" % t.turn
		elif m.phase == MatchState.Phase.SCENARIO:
			turn_text = "Set-up: rolling the scenario"
	_turn_label.text = "[center][b]%s[/b][/center]" % turn_text
	var actor: String = ""
	var detail: String = ""
	var pending: PendingDecision = state.pending
	var own_move: bool = pending != null and pending.kind == PendingDecision.Kind.MOVE and pending.model_id == t.active_model_id
	if pending != null and not own_move:
		var who: String = "Both players" if pending.player < 0 else _player_bb(pending.player)
		if local_player >= 0:
			actor = "Your decision" if mine(pending) else "Waiting for %s" % who
		else:
			actor = "%s decide%s" % [who, "" if pending.player < 0 else "s"]
		if not mine(pending) or not SHOWN_ELSEWHERE.has(pending.kind):
			detail = pending.prompt
	elif state.active_roll != null:
		actor = "Rolling…"
	elif t.player_to_act >= 0:
		# An open move is part of the activation: the prompt says what is left.
		actor = "%s to act" % _player_bb(t.player_to_act)
		if local_player >= 0:
			actor = "Your activation" if t.player_to_act == local_player else "Opponent's activation"
		if t.team_ids.size() > 1:
			detail = "Fireteam activating: %s (select either)." % " and ".join(t.team_ids.map(func(id: int) -> String: return ModelNames.of_id(state, id)))
		elif own_move:
			detail = "%s: %s" % [ModelNames.of_id(state, t.active_model_id), pending.prompt]
		elif t.active_model_id != -1:
			detail = "%s is activating." % ModelNames.of_id(state, t.active_model_id)
		elif t.forced_model_id != -1:
			detail = "Hold Your Fire!: %s must activate next." % ModelNames.of_id(state, t.forced_model_id)
	var colour: Color = UiStyle.player_colour(_actor_player(state))
	_actor_label.text = "[center][b][color=#%s]%s[/color][/b][/center]" % [colour.to_html(false), actor] if actor != "" else ""
	_actor_label.visible = actor != ""
	_decision_label.text = "[center]%s[/center]" % detail
	_decision_label.visible = detail != ""
	for player: int in 2:
		_scores[player].visible = m != null
		if m == null:
			continue
		var align: String = "left" if player == 0 else "right"
		var text: String = "[%s][color=#%s]%s[/color]\n[font_size=26][b]%d VP[/b][/font_size]" % [
			align, UiStyle.player_colour(player).to_html(false), UiStyle.player_name(player), m.vp[player]
		]
		if Morale.is_shaken(state, player):
			text += "\n" + BattleTheme.chip_bb("Shaken", UiStyle.BAD_COLOUR)
		_scores[player].text = text + "[/%s]" % align
	_note_actor(t.player_to_act)


## The scoreboard's text (for scripted checks: "Player 1 (red): 2 VP; ... Shaken").
func score_text(state: GameState) -> String:
	var m: MatchState = state.match_state
	if m == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for player: int in 2:
		parts.append("%s: %d VP (%s)%s" % [UiStyle.player_name(player), m.vp[player], m.warbands[player].name, "  Shaken" if Morale.is_shaken(state, player) else ""])
	return "\n".join(parts)


## The player the turn bar is coloured for: who decides, else who acts.
func _actor_player(state: GameState) -> int:
	if state.pending != null:
		return state.pending.player
	return state.turn.player_to_act


func _player_bb(player: int) -> String:
	return UiStyle.player_name(player)


## The handover banner (ruling 7): the player to act changed. Online only
## when it becomes this screen's turn.
func _note_actor(actor: int) -> void:
	if actor < 0 or actor == _last_actor:
		return
	var first: bool = _last_actor == -1
	_last_actor = actor
	if first and local_player < 0:
		return
	if local_player >= 0 and actor != local_player:
		return
	var colour: String = UiStyle.player_colour(actor).to_html(false)
	_banner_label.text = "[center][color=#%s][b]%s[/b] — your activation[/color][/center]" % [colour, "You" if local_player >= 0 else UiStyle.player_name(actor)]
	banner.size = Vector2.ZERO
	banner.modulate.a = 1.0
	banner.visible = true
	_banner_left = BANNER_SECONDS


## The banner's text while it shows ("" otherwise), for scripted checks.
func banner_text() -> String:
	return _banner_label.get_parsed_text() if banner.visible else ""


func _refresh_prompt(state: GameState, attack_order: Array[int] = []) -> void:
	var pending: PendingDecision = state.pending
	var order_prompt: bool = pending != null and pending.kind == PendingDecision.Kind.FREE_ATTACK_ORDER
	var attack_prompt: bool = pending != null and pending.kind == PendingDecision.Kind.ATTACK_CHOICE
	var option_prompt: bool = pending != null and pending.kind == PendingDecision.Kind.OPTION_CHOICE
	var turn_prompt_shown: bool = pending != null and (
		pending.kind == PendingDecision.Kind.CHOOSE_FIRST_PLAYER or pending.kind == PendingDecision.Kind.ROLL_OFF
	)
	if pending != null and not mine(pending):
		# Online: only the deciding player's screen shows the prompt (ruling 6).
		order_prompt = false
		attack_prompt = false
		option_prompt = false
		turn_prompt_shown = false
	turn_prompt.visible = turn_prompt_shown or order_prompt or attack_prompt or option_prompt
	if not turn_prompt.visible:
		return
	turn_prompt.size = Vector2.ZERO
	for child: Node in _prompt_buttons.get_children():
		_prompt_buttons.remove_child(child)
		child.queue_free()
	if option_prompt:
		_prompt_label.text = "[center][b]Choose[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
		for i: int in pending.options.size():
			var pick: Button = _prompt_button(pending.option_labels[i], "Option%d" % i, pending.player, 220)
			var index: int = i
			pick.pressed.connect(func() -> void: option_chosen.emit(index))
		return
	if attack_prompt:
		_prompt_label.text = "[center][b]Attack[/b]\n%s: %s[/center]" % [UiStyle.player_bb(pending.player), pending.prompt]
		var attacker: ModelState = state.get_model(pending.model_id)
		for option: Vector2i in pending.attack_options:
			var weapon: Weapon = attacker.weapon_in(state.rules.items, option.x)
			var pick: Button = _prompt_button("%s → %s" % [weapon.name if weapon != null else "?", ModelNames.of_id(state, option.y)], "Attack%d_%d" % [option.x, option.y], pending.player, 200)
			var slot: int = option.x
			var target: int = option.y
			pick.pressed.connect(func() -> void: attack_chosen.emit(slot, target))
		if pending.can_stop:
			# Brief 024 (Assault Beast): a further attack is a choice.
			var stop: Button = _prompt_button("Stop attacking", "StopAttacking", -2, 160)
			stop.pressed.connect(func() -> void: attack_chosen.emit(Attacks.STOP, -1))
		return
	if order_prompt:
		var picked: PackedStringArray = PackedStringArray()
		for id: int in attack_order:
			picked.append(ModelNames.of_id(state, id))
		_prompt_label.text = "[center][b]Free attacks[/b]\n%s: %s\n%s[/center]" % [
			UiStyle.player_bb(pending.player), pending.prompt,
			"Order so far: %s. Who attacks next?" % ", ".join(picked) if not picked.is_empty() else "Who attacks first?"
		]
		for id: int in pending.model_ids:
			if attack_order.has(id):
				continue
			var pick: Button = _prompt_button(ModelNames.of_id(state, id), "Attacker%d" % id, pending.player, 150)
			pick.pressed.connect(func() -> void: attacker_picked.emit(id))
		return
	var heading: String = "Turn %d" % state.turn.turn if state.turn.turn > 0 else "Deployment"
	_prompt_label.text = "[center][b]%s[/b]\n%s: %s[/center]" % [
		heading, UiStyle.player_bb(pending.player) if pending.player >= 0 else "Both players", pending.prompt
	]
	if pending.kind == PendingDecision.Kind.ROLL_OFF:
		var roll: Button = _prompt_button("Roll off", "RollOffButton", -2, 160)
		roll.pressed.connect(func() -> void: roll_off_pressed.emit())
	else:
		for player: int in 2:
			var choose: Button = _prompt_button("%s first" % UiStyle.player_name(player), "First%d" % player, player, 200)
			choose.pressed.connect(func() -> void: first_player_chosen.emit(player))


## A button of the centre prompt, in `player`'s colour (-2: the theme's).
func _prompt_button(text: String, node_name: String, player: int, width: float) -> Button:
	var button: Button = BattleTheme.button(text, node_name)
	button.custom_minimum_size = Vector2(width, 38)
	if player != -2:
		button.add_theme_color_override("font_color", UiStyle.player_colour(player))
	_prompt_buttons.add_child(button)
	return button


## The unit card (ruling 3) and the action bar (ruling 4).
func _refresh_model(state: GameState, selected_id: int, charge_mode: bool = false) -> void:
	var model: ModelState = state.get_model(selected_id)
	card.visible = model != null
	_bar_hint.visible = model == null
	_actions_box.visible = model != null
	_descent_button.visible = model != null
	_end_button.visible = model != null
	_bar_gap.visible = model != null
	if model == null:
		_stay_button.visible = false
		_charge_rolls_button.visible = false
		action_bar.size = Vector2.ZERO
		return
	var t: TurnState = state.turn
	var chips: PackedStringArray = PackedStringArray()
	if t.in_activation(model.id):
		chips.append(BattleTheme.chip_bb("Activating", UiStyle.GOLD_COLOUR))
	elif t.has_activated(model.id):
		chips.append(BattleTheme.chip_bb("Activated", UiStyle.DIM_COLOUR))
	if not model.on_table():
		chips.append(BattleTheme.chip_bb("Out of Action", UiStyle.BAD_COLOUR))
	elif model.down:
		chips.append(BattleTheme.chip_bb("Down", UiStyle.BAD_COLOUR))
	if state.match_state != null and Morale.is_shaken(state, model.player):
		chips.append(BattleTheme.chip_bb("Shaken", UiStyle.BAD_COLOUR))
	_model_title.text = "[b][color=#%s]%s[/color][/b]  %s" % [
		UiStyle.player_colour(model.player).to_html(false), ModelNames.name_of(state, model), " ".join(chips)
	]
	_model_title.tooltip_text = "%s, model %d" % [UiStyle.player_name(model.player), model.id]
	var movement_type: String = " (%s)" % model.unit.movement_type if model.unit != null else ""
	# Each figure stays with its name when the line wraps.
	var stats: PackedStringArray = PackedStringArray([
		"Move %s\"%s" % [_inches(model.movement), movement_type], "Ranged %s" % _signed(model.ranged),
		"Melee %s" % _signed(model.melee), "Armour %s" % armour_text(model, state.rules.items), "%d mm" % model.base_mm,
	])
	var kept: PackedStringArray = PackedStringArray()
	for stat: String in stats:
		kept.append(stat.replace(" ", NBSP))
	_model_stats.text = "   ".join(kept)
	var weapons: PackedStringArray = PackedStringArray()
	for slot: int in model.weapons.size():
		var weapon: Weapon = model.weapon_in(state.rules.items, slot)
		var spent: String = ""
		if weapon != null and weapon.uses_per_game > 0:
			# Brief 014: USES PER GAME, and spent once used up.
			spent = " [color=#%s](spent)[/color]" % UiStyle.DIM_COLOUR.to_html(false) if model.spent(state.rules.items, slot) else " (%d of %d uses left)" % [
				weapon.uses_per_game - model.uses_of(slot), weapon.uses_per_game
			]
		weapons.append("• %s%s" % [item_bb(weapon) if weapon != null else "unknown weapon '%s'" % model.weapons[slot], spent])
	_model_weapons.text = "\n".join(weapons)
	_model_weapons.visible = not weapons.is_empty()
	_model_notes.text = _notes_text(state, model, charge_mode)
	_model_notes.visible = _model_notes.text != ""
	_model_details.text = _details_text(state, model)
	card.size = Vector2.ZERO
	_refresh_actions(state, model, charge_mode)


## What matters now about the model: coloured counters and its situation.
func _notes_text(state: GameState, model: ModelState, charge_mode: bool) -> String:
	var t: TurnState = state.turn
	var lines: PackedStringArray = PackedStringArray()
	var counters: PackedStringArray = PackedStringArray()
	var colours: Dictionary[StringName, Color] = {
		Markers.BLOOD: Color(0.95, 0.3, 0.25), Markers.BLESSING: UiStyle.GOLD_COLOUR, Markers.INFECTION: Color(0.55, 0.85, 0.35)
	}
	for kind: StringName in Markers.KINDS:
		if model.marker_count(kind) > 0:
			counters.append(BattleTheme.chip_bb("%s %d" % [Markers.label(kind), model.marker_count(kind)], colours.get(kind, UiStyle.TEXT_COLOUR)))
	if not counters.is_empty():
		lines.append(" ".join(counters))
	var gold: String = UiStyle.GOLD_COLOUR.to_html(false)
	var bad: String = UiStyle.BAD_COLOUR.to_html(false)
	if model.removed:
		lines.append("[color=#%s]Removed from the game[/color] (not Out of Action; no longer counts for morale)" % bad)
	elif model.down:
		lines.append("[color=#%s]Down[/color]: stands up when it activates, then moves half." % bad)
	elif t.active_model_id == model.id and t.stood_up:
		lines.append("Stood up this activation: half movement.")
	# Brief 024: hidden (Hide).
	if model.hidden:
		lines.append("[color=#%s]Hidden[/color]: no ranged attacks or charges at it, until it moves or shoots, or an enemy comes within 1.5\"." % gold)
	# Brief 023: New Antioch's states.
	if model.is_deployable():
		lines.append("A piece set up on the table: enemies may shoot, charge and fight it; any hit removes it.")
	var partner: int = Fireteams.partner_of(state, model.id)
	if partner != -1:
		var parked: String = " (switch to it after any action)" if t.parked.has(partner) else ""
		lines.append("Fireteam with %s: they activate together%s." % [ModelNames.of_id(state, partner), parked])
	if model.cover_until_moved != &"":
		var cover_ability: Ability = AbilityRegistry.standard().get_ability(model.cover_until_moved)
		lines.append("[color=#%s]In cover[/color] until it moves (%s)." % [
			UiStyle.GOOD_COLOUR.to_html(false), cover_ability.label if cover_ability != null else String(model.cover_until_moved)
		])
	if t.forced_model_id == model.id:
		lines.append("[color=#%s]Hold Your Fire![/color] It must be the next model its player activates." % bad)
	if state.turn.active_model_id == model.id and not state.turn.effects.is_empty():
		var effects: PackedStringArray = PackedStringArray()
		for effect: StringName in state.turn.effects:
			var ability: Ability = AbilityRegistry.standard().get_ability(effect)
			effects.append(ability_bb(ability) if ability != null else String(effect))
		lines.append("[color=#%s]In effect:[/color] %s" % [gold, ", ".join(effects)])
	var melee: Array[int] = MeleeZone.enemy_ids_within(state, model)
	var own_move: bool = (
		state.pending != null and state.pending.kind == PendingDecision.Kind.MOVE and state.pending.model_id == model.id
	)
	# A move inside something else (a SKIRMISHER's move before a charge) says what it is.
	var nested: bool = own_move and state.pending.on_end.is_valid()
	var retreating: bool = own_move and not nested and state.pending.zones != null
	if nested:
		lines.append("[color=#%s]%s[/color]" % [gold, state.pending.prompt])
	elif retreating:
		lines.append("[color=#%s]Retreating[/color]: the move must end more than 1\" from every enemy." % gold)
	elif not melee.is_empty():
		lines.append("[color=#%s]In melee[/color] with %s: only Retreat leaves it." % [
			gold, ", ".join(melee.map(func(id: int) -> String: return ModelNames.of_id(state, id)))
		])
	if charge_mode:
		lines.append("[color=#%s]Charge[/color]: click an enemy (G or Esc to leave)." % gold)
	return "\n".join(lines)


## Behind the Details fold: keywords, abilities, kit, what is used.
func _details_text(state: GameState, model: ModelState) -> String:
	var t: TurnState = state.turn
	var lines: PackedStringArray = PackedStringArray()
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
			lines.append("Used keywords: %s" % ", ".join(model.spent_keywords.map(func(id: StringName) -> String: return KeywordRegistry.label_of(id))))
	if not model.abilities.is_empty():
		lines.append("Abilities: %s" % ", ".join(model.abilities.map(func(ability: Ability) -> String: return ability_bb(ability))))
	if model.melee_hands != Profile.HANDS or model.ranged_hands != Profile.HANDS:
		lines.append("Hands: %d melee, %d ranged" % [model.melee_hands, model.ranged_hands])
	for id: StringName in model.equipment:
		var item: Weapon = state.rules.items.get_item(id)
		lines.append("• %s" % (item_bb(item) if item != null else "unknown item '%s'" % id))
	if model.unit != null:
		for id: StringName in model.unit.pre_equipped:
			var item: Weapon = state.rules.items.get_item(id)
			if item != null:
				lines.append("[color=#%s](fixed kit: %s)[/color]" % [UiStyle.DIM_COLOUR.to_html(false), item.name])
	# What its unit and items have that the game does not implement yet (brief 013): greyed, not applied.
	var missing: PackedStringArray = PackedStringArray()
	if model.unit != null:
		for entry: Dictionary in model.unit.not_implemented:
			missing.append(not_implemented_bb(entry))
	if not missing.is_empty():
		lines.append("[color=#%s]Not implemented yet: %s[/color]" % [UiStyle.DIM_COLOUR.to_html(false), ", ".join(missing)])
	if not t.actions_used.is_empty() and t.active_model_id == model.id:
		lines.append("Used: %s" % ", ".join(t.actions_used.map(func(id: StringName) -> String: return state.rules.action(id).label)))
	if lines.is_empty():
		lines.append("[color=#%s]Nothing more.[/color]" % UiStyle.DIM_COLOUR.to_html(false))
	return "\n".join(lines)


## The action bar for `model`: only the actions it could ever take; the
## ones it cannot take now faded, with the reason as the tooltip.
func _refresh_actions(state: GameState, model: ModelState, charge_mode: bool) -> void:
	var has_ranged: bool = false
	for slot: int in model.weapons.size():
		var weapon: Weapon = model.weapon_in(state.rules.items, slot)
		has_ranged = has_ranged or (weapon != null and weapon.is_ranged())
	for action: ActionDef in state.rules.actions:
		var button: Button = _action_buttons.get(action.id)
		if button == null:
			button = BattleTheme.key_button(action.label, String(ACTION_KEYS.get(action.id, "")), "Action_%s" % action.id)
			var id: StringName = action.id
			button.pressed.connect(func() -> void: action_pressed.emit(id))
			_actions_box.add_child(button)
			_action_buttons[action.id] = button
		var reason: String = TurnFlow.activation_error(state, model.player, model)
		if reason == "":
			reason = BeginActionCommand.unavailable_reason(state, model, action.id)
		# An action of an ability (Aim) only for a model that has it; Shoot only with a ranged weapon.
		button.visible = (action.ability == &"" or model.has_ability(action.ability)) and (action.id != &"shoot" or has_ranged)
		button.disabled = reason != ""
		button.tooltip_text = reason if reason != "" else "%s%s" % [action.label, " (risky)" if action.risky else ""]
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
	_end_button.tooltip_text = end_error if end_error != "" else "End this model's activation (Space)"


## The unit card's text, every part including the Details fold (for tests
## and scripted checks); `bbcode` gives the markup instead.
func model_text(bbcode: bool = false) -> String:
	if not card.visible:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for label: RichTextLabel in [_model_title, _model_stats, _model_weapons, _model_notes, _model_details]:
		parts.append(label.text if bbcode else label.get_parsed_text())
	return "\n".join(parts).replace(NBSP, " ")


## Shoot mode with several ranged weapons: a button per weapon (`slots`,
## `names`), the picked one pressed. Empty `slots` hides the row.
## `ground`: -1 for no model / ground toggle, else whether the ground is targeted (1).
func show_weapon_choice(slots: Array[int], names: PackedStringArray, picked: int, ground: int = -1) -> void:
	for child: Node in _weapon_box.get_children():
		_weapon_box.remove_child(child)
		child.queue_free()
	weapon_bar.visible = not slots.is_empty() or ground != -1
	weapon_bar.size = Vector2.ZERO
	if ground != -1:
		var toggle: Button = BattleTheme.key_button("Target %s" % ("the ground" if ground == 1 else "a model"), "B", "BlastGround")
		toggle.custom_minimum_size = Vector2(170, 34)
		toggle.toggle_mode = true
		toggle.set_pressed_no_signal(ground == 1)
		toggle.pressed.connect(func() -> void: ground_toggled.emit())
		_weapon_box.add_child(toggle)
	for i: int in slots.size():
		var slot: int = slots[i]
		var button: Button = BattleTheme.key_button(names[i], str(i + 1), "ShootWeapon%d" % slot)
		button.custom_minimum_size = Vector2(150, 34)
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
