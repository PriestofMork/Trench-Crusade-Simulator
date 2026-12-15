extends Node3D
## Main scene: builds a GameState through commands, builds the views, and
## wires the parts of game/ together: the shared Session (command sender with
## event playback, undo and redo; selection and picking; background jobs;
## state-keyed caches; the confirmation prompt; sight) and one controller
## per interaction mode (game/modes/). Input goes to the active mode; what it
## does not handle goes to Move, the default. Never changes the state
## directly. Two players share the screen and mouse (hotseat); every prompt
## names the player who answers it.
##
## Keys (the full list, shown by H, is KeyHelp.CONTROLS; keep it in step):
## G (or the Charge button) charge mode; R (or the Retreat button)
## retreat; T (or the Shoot button) shoot mode; F (or the Fight button)
## fight; I (or the Aim button, for a model with Aim) aim; C (or the HUD button) the selected model's descent mode, Drop or
## Climb down; Space ends the selected model's activation; Tab / Shift+Tab
## select the next / previous model that may activate; F2 or Home centre the
## camera on the selected model; V the sight overview; L the sight debug
## view; O the override panel; H the key help; Enter / Esc confirm or cancel
## the confirmation panel (Esc otherwise closes the menu or key help, leaves
## the mode, deselects, and last opens the menu); Ctrl+Z / Ctrl+Y undo /
## redo (also HUD buttons). While the dice tumble, a click or a key skips to
## the result.
## What hovering and clicking do in each mode is in that mode's script.
##
## A match (brief 012): the start screen sets `match_config` before the scene
## enters the tree; the state is then the scenario's table with the two
## warbands (MatchSetup), deployment runs in the deploy mode, the match panel
## shows the turn, VP, Shaken, objectives and deeds, and the end screen the
## result. Without it the scene is the test table (development).

## The table set-up loaded at start (terrain and models).
const TABLE_FILE: String = "res://data/tables/height_test_table.json"

var state: GameState
## {"scenario": path, "map": path, "warbands": [two paths], "seed": int} for a match, or
## empty for the test table. Set before the scene enters the tree.
var match_config: Dictionary = {}
## Why the match could not be set up (empty if it was).
var setup_errors: PackedStringArray = PackedStringArray()
## Whether the table's private models (real units from data/private/; brief
## 011) are placed. Set before the scene enters the tree; tests set it false
## so they see the invented public data only.
var include_private: bool = true
## Online (brief 015): the match this screen plays, set before the scene
## enters the tree; its state is the one shown. Null for hot seat.
var net: NetMatch = null
## A notice to show once the table is up (a rejoin, a resync).
var start_notice: String = ""
## Every event played, for logs and scripted checks.
var event_log: Array[GameEvent]:
	get:
		return _session.sender.event_log

## The mode controllers and the sight helper (public for scripted checks).
var move: MoveMode
var charge: ChargeMode
var contact: ContactMode
var scatter: ScatterMode
var next_target: NextTargetMode
var retreat: RetreatMode
var shoot: ShootMode
var fight: FightMode
var deploy: DeployMode
var deployable: DeployableMode
var hold_fire: HoldFireMode
## Brief 024: Puppet Master's target, and its straight line.
var puppet: PuppetMode
var line_move: LineMoveMode
## Brief 026: objective and tunnel markers, and reinforcements.
var marker: MarkerMode
var reserve: ReserveMode
var sight: SightOverlay

var _session: Session = Session.new()
## Brief 023: the marks on MINED terrain pieces.
var _mines: MineView = MineView.new()
## Brief 026: the objective and tunnel markers.
var _markers: MarkerView
var _mode: InteractionMode
var _overrides: OverridePanel
var _net_panel: NetPanel = null
## Whether this screen listens to `net` (undone before the scene goes).
var _online: OnlineLink = null
## The model under the mouse (its name shows on the table), and where the mouse was.
var _hovered_id: int = -1
var _last_mouse: Vector2 = Vector2(-1, -1)
## How close the camera comes on a double click in the roster.
const ZOOM_DISTANCE: float = 16.0

@onready var _camera: TableCamera = $TableCamera
@onready var _table_root: Node3D = $Table
@onready var _models_root: Node3D = $Models


func _ready() -> void:
	GraphicsSettings.apply(get_viewport())
	if net != null:
		state = net.state
	elif match_config.has("record"):
		# A saved game (ruling 10 of brief 015), played here (hot seat).
		state = MatchRecord.build(match_config["record"], setup_errors)
		for error: String in setup_errors:
			push_error("Saved game: %s" % error)
	elif not match_config.is_empty():
		state = MatchSetup.from_files(
			int(match_config.get("seed", 1)), String(match_config["scenario"]), String(match_config["map"]),
			match_config["warbands"], setup_errors
		)
		for error: String in setup_errors:
			push_error("Match set-up: %s" % error)
	if state == null:
		state = GameState.new(1)
	_session.state = state
	_session.camera = _camera
	# The map drawn under the rules terrain (brief 016): the match's, or the test table's.
	var map: GameMap = state.match_state.map if state.match_state != null else null
	if match_config.is_empty() and net == null:
		var table: Dictionary = TableSetup.load_file(TABLE_FILE)
		var errors: PackedStringArray = PackedStringArray()
		map = GameMap.by_id(String(table.get("map", "")), errors)
		for command: Command in TableSetup.commands(table, true, errors, include_private):
			var error: String = state.execute(command)
			if error != "":
				push_error("Table set-up rejected: %s" % error)
		for error: String in errors:
			push_error("Test table: %s" % error)
	TableBuilder.build_table(_table_root, state, map)
	TableBuilder.build_views(_table_root, _models_root, state, _session.views, map)
	_table_root.add_child(_mines)
	var layer: BattleUi = TableBuilder.build_overlays(self, _session)
	_overrides = OverridePanel.new()
	_overrides.send = func(command: Command) -> void: _session.send(command)
	layer.add_child(_overrides)
	layer.overrides = _overrides
	_build_match_views(layer)
	_build_session()
	_build_net_panel(layer)
	_camera.set_table_bounds(state.table_width, state.table_depth)
	if state.match_state == null:
		_session.send(StartGameCommand.new())
	else:
		_session.hud.refresh_status(state)
		var what: String = state.pending.prompt if state.pending != null else ""
		if state.pending != null and not _session.decides(state.pending):
			what = Session.waiting_text(state.pending)
		# A saved or rejoined game may stop in the middle of a roll: the tray shows it.
		_session.sender.show_restored("%s. %s" % [state.match_state.scenario.name, what])


func _exit_tree() -> void:
	_detach_net()
	_session.dispose()


func _unhandled_input(event: InputEvent) -> void:
	var tray_view: DiceTray = _session.tray
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if not button.pressed:
			return
		if tray_view.is_animating():
			tray_view.skip()
			return
		if button.button_index == MOUSE_BUTTON_LEFT and not is_busy():
			if not _mode.click(button.position):
				move.click(button.position)
	elif event is InputEventKey:
		var key: InputEventKey = event
		if not key.pressed or key.echo:
			return
		if tray_view.is_animating():
			tray_view.skip()
			return
		_on_key(key)


func _on_key(key: InputEventKey) -> void:
	var code: Key = key.physical_keycode
	var prompt: ConfirmPrompt = _session.prompt
	if key.ctrl_pressed and code == KEY_Z:
		if key.shift_pressed:
			_session.sender.redo()
		else:
			_session.sender.undo()
	elif key.ctrl_pressed and code == KEY_Y:
		_session.sender.redo()
	elif (code == KEY_ENTER or code == KEY_KP_ENTER) and prompt.is_open():
		prompt.confirm()
	elif code == KEY_ESCAPE and _session.hud.close_overlays():
		pass
	elif code == KEY_ESCAPE and prompt.is_open():
		prompt.cancel()
	elif _mode.key(key):
		pass
	elif code == KEY_ESCAPE and (_session.selection.id != -1 or _mode != move):
		deselect()
	elif code == KEY_ESCAPE:
		_session.hud.toggle_menu()
	elif code == KEY_O:
		toggle_overrides()
	elif key.ctrl_pressed:
		pass
	elif code == KEY_TAB:
		select_next_ready(-1 if key.shift_pressed else 1)
	elif code == KEY_SPACE:
		end_activation()
	elif code == KEY_F2 or code == KEY_HOME:
		centre_camera()
	elif code == KEY_H:
		_session.hud.toggle_key_help()
	elif code == KEY_G:
		toggle_charge_mode()
	elif code == KEY_R:
		enter_mode(retreat)
	elif code == KEY_T:
		enter_mode(shoot)
	elif code == KEY_F:
		enter_mode(fight)
	elif code == KEY_I:
		_take_action(AimAbility.ACTION)
	elif code == KEY_C:
		toggle_descent_mode()
	elif code == KEY_V:
		sight.toggle_overview()
	elif code == KEY_L:
		sight.toggle_debug()


func _process(delta: float) -> void:
	if net != null:
		net.poll(delta)
	_session.jobs.poll()
	if _mode == deploy and not is_busy():
		deploy.hover()
	elif _mode == deployable and not is_busy():
		deployable.hover()
	elif _mode == scatter and not is_busy():
		scatter.hover()
	elif _mode == line_move and not is_busy():
		line_move.hover()
	elif (_mode == marker or _mode == reserve) and not is_busy():
		_mode.hover()
	elif _session.selection.id != -1 and not is_busy():
		if not _mode.hover():
			move.hover()
	_hover_name()


## The model under the mouse shows its name on the table (brief 026b, ruling 8).
func _hover_name() -> void:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	if mouse == _last_mouse or is_busy():
		return
	_last_mouse = mouse
	var selection: Selection = _session.selection
	var id: int = -1 if selection.over_ui(mouse) else selection.pick_model(mouse)
	if id == _hovered_id:
		return
	if _session.views.has(_hovered_id):
		_session.views[_hovered_id].set_hovered(false)
	_hovered_id = id
	if _session.views.has(id):
		_session.views[id].set_hovered(true)


## Tab / Shift+Tab: the next (`step` 1) or previous (-1) model of the player
## to act that may activate now; the camera glides to it.
func select_next_ready(step: int = 1) -> int:
	if is_busy() or state.turn.player_to_act < 0:
		return -1
	var player: int = state.turn.player_to_act
	if _session.local_player >= 0 and _session.local_player != player:
		return -1
	var id: int = RosterPanel.next_ready(state, player, _session.selection.id, step)
	if id != -1:
		select_model(id)
		centre_camera()
	return id


## Space: ends the selected model's activation (as the End activation button).
func end_activation() -> void:
	var model: ModelState = _session.selection.model()
	if model != null and not is_busy():
		_session.send(EndActivationCommand.new(model.player, model.id))


## F2 / Home: the camera glides to the selected model (`distance` > 0 also zooms).
func centre_camera(distance: float = -1.0) -> void:
	var model: ModelState = _session.selection.model()
	if model != null and model.on_table():
		_camera.glide_to(model.position, distance)


## Opens `mode`, leaving the active one. Returns "" or why it cannot open.
func enter_mode(mode: InteractionMode) -> String:
	var error: String = mode.enter_error()
	if error == "":
		_switch_to(mode)
	return error


func toggle_charge_mode() -> String:
	if _mode == charge:
		_leave_mode()
		_refresh_all()
		return ""
	return enter_mode(charge)


func _switch_to(mode: InteractionMode) -> void:
	_mode.exit()
	_mode.active = false
	_mode = mode
	_mode.active = true
	_mode.enter()


## Back to the default mode (Move), which starts afresh.
func _leave_mode() -> void:
	_switch_to(move)


## Selects a model to preview it: its panel, and where Move would take it.
func select_model(id: int) -> void:
	if id != _session.selection.id:
		_leave_mode()
	_session.selection.set_id(id)
	_refresh_all()


func deselect() -> void:
	_leave_mode()
	_session.selection.set_id(-1)
	sight.clear_hover()
	_refresh_all()


func selected_model_id() -> int:
	return _session.selection.id


## Whether events are still being played back (input to the table waits).
func is_busy() -> bool:
	return _session.is_busy()


## Switches the selected model between Drop and Climb down and redraws its area.
func toggle_descent_mode() -> void:
	var selection: Selection = _session.selection
	if selection.id == -1 or is_busy():
		return
	var mode: Transitions.DescentMode = Transitions.DescentMode.CLIMB_DOWN
	if selection.descent_mode() == Transitions.DescentMode.CLIMB_DOWN:
		mode = Transitions.DescentMode.DROP
	selection.set_descent_mode(mode)
	_session.message("Descent: %s" % Selection.descent_name(mode))
	_mode.descent_changed()
	_refresh_all()


## Takes an action with the selected model (the HUD's action buttons).
## Charge opens charge mode and Retreat asks for confirmation first.
func _take_action(action_id: StringName) -> String:
	var model: ModelState = _session.selection.model()
	if model == null or is_busy():
		return "No model selected."
	if action_id == &"charge":
		return toggle_charge_mode()
	if action_id == &"retreat":
		return enter_mode(retreat)
	if action_id == &"shoot":
		return enter_mode(shoot)
	if action_id == &"fight":
		return enter_mode(fight)
	if action_id == HoldYourFireAbility.ACTION:
		return enter_mode(hold_fire)
	if action_id == PuppetMasterAbility.ACTION:
		return enter_mode(puppet)
	return _session.send(BeginActionCommand.new(model.player, model.id, action_id))


func toggle_overrides() -> void:
	_overrides.visible = not _overrides.visible
	_refresh_all()


## The UI pieces, for scripted runs that press their buttons.
func hud() -> Hud:
	return _session.hud


func tray() -> DiceTray:
	return _session.tray


func override_panel() -> OverridePanel:
	return _overrides


## The shared parts (for tests).
func session() -> Session:
	return _session


## The confirmation panel's question, or "" when it is closed (for scripted checks).
func confirm_text() -> String:
	return _session.prompt.text()


## Closes the confirmation panel without doing it (Cancel or Escape).
func cancel_confirm() -> void:
	_session.prompt.cancel()


## Scripted hover for screenshots: a 3D point on a floor, or null to follow the mouse again.
func set_hover_override(point: Variant) -> void:
	_session.selection.hover_override = point


## Brings every view in line with the state once the events are played.
## Skipped while events are still playing, so nothing shows ahead of them.
## A pending contact choice opens its mode, and leaving it is answered.
func _refresh_all() -> void:
	if _mode == null or is_busy():
		return
	_sync_views()
	# The modes that answer a pending decision of this screen's player
	# (deployment, a contact choice, a scatter, the next target): open while
	# it is pending, left when it is not.
	var mine: bool = _session.decides(state.pending)
	for entry: Array in [
		[deploy, DeployMode.is_pending], [contact, ContactMode.is_pending],
		[scatter, ScatterMode.is_pending], [next_target, NextTargetMode.is_pending],
		[deployable, DeployableMode.is_pending], [line_move, LineMoveMode.is_pending],
		[marker, MarkerMode.is_pending], [reserve, ReserveMode.is_pending],
	]:
		var decision_mode: InteractionMode = entry[0]
		var wanted: bool = mine and (entry[1] as Callable).call(state)
		if wanted and _mode != decision_mode:
			if decision_mode == deploy or decision_mode == deployable or decision_mode == marker or decision_mode == reserve:
				_session.selection.set_id(-1)
			_switch_to(decision_mode)
		elif not wanted and _mode == decision_mode:
			_leave_mode()
	var selection: Selection = _session.selection
	for model: ModelState in state.models:
		var view: ModelView = _session.views[model.id]
		view.sync(model)
		# A Fireteam's two models are both lit while they activate (brief 023).
		view.show_status(model, state.turn.has_activated(model.id), state.turn.in_activation(model.id), MeleeZone.in_melee(state, model), ModelNames.name_of(state, model))
	_session.hud.refresh(state, selection.id, selection.descent_mode(), retreat.attack_order(), charge.active, charge.is_rolls())
	_session.hud.show_sight_toggles(sight.is_overview(), sight.is_debug())
	_show_weapon_choice()
	_overrides.refresh(state, selection.id)
	_mode.refresh()
	# Melee links, and the enemy zones while a model is selected to move or charge.
	_session.melee_view.show_links(state)
	_mines.refresh(state)
	var selected: ModelState = selection.model()
	_session.melee_view.show_zones(state, selected if selected != null and _mode.shows_zones() else null)
	sight.refresh(_mode.shows_sight())
	_refresh_match()


## The match's own views: zones, objectives, the panel, the end screen.
func _refresh_match() -> void:
	if state.match_state == null:
		return
	var placing: int = state.pending.player if DeployMode.is_pending(state) and _session.decides(state.pending) else -1
	_session.deployment_view.show_zones(state, placing)
	_session.objective_view.refresh(state)
	_markers.refresh(state)
	_session.match_hud.refresh(state, deploy.entry)
	_session.end_screen.refresh(state)


## A view for every model there is now (deployment places them, undo takes
## them back), and none for a model that is gone.
func _sync_views() -> void:
	var views: Dictionary[int, ModelView] = _session.views
	var ids: Dictionary[int, bool] = {}
	for model: ModelState in state.models:
		ids[model.id] = true
		if not views.has(model.id):
			var view: ModelView = ModelView.new()
			view.state = state
			view.setup(model)
			_models_root.add_child(view)
			views[model.id] = view
	for id: int in views.keys():
		if not ids.has(id):
			if _session.selection.id == id:
				_session.selection.set_id(-1)
			var gone: ModelView = views[id]
			views.erase(id)
			_models_root.remove_child(gone)
			gone.queue_free()


## The match's views and panels (nothing on the test table).
func _build_match_views(layer: BattleUi) -> void:
	if state.match_state == null:
		return
	_session.deployment_view = DeploymentView.new()
	_session.deployment_view.setup(state.match_state.scenario, state.ground)
	add_child(_session.deployment_view)
	_session.objective_view = ObjectiveView.new()
	_session.objective_view.setup(state)
	add_child(_session.objective_view)
	_markers = MarkerView.new()
	add_child(_markers)
	_session.match_hud = MatchHud.new()
	_session.match_hud.tray = _session.tray
	_session.match_hud.hud = _session.hud
	layer.add_child(_session.match_hud)
	layer.match_hud = _session.match_hud
	_session.end_screen = EndScreen.new()
	layer.add_child(_session.end_screen)


## The match panel and the end screen (for scripted runs that press their buttons).
func match_hud() -> MatchHud:
	return _session.match_hud


func end_screen() -> EndScreen:
	return _session.end_screen


## Shoot mode with several ranged weapons: the HUD's weapon buttons; with a
## BLAST weapon that may target the ground, the model / ground toggle.
func _show_weapon_choice() -> void:
	var slots: Array[int] = shoot.ranged_slots() if _mode == shoot else ([] as Array[int])
	if slots.size() < 2:
		slots = []
	var names: PackedStringArray = PackedStringArray()
	var model: ModelState = _session.selection.model()
	for slot: int in slots:
		names.append(model.weapon_in(state.rules.items, slot).name)
	_session.hud.show_weapon_choice(slots, names, shoot.slot(), shoot.ground_toggle() if _mode == shoot else -1)


## The shared parts, the modes, and the HUD's and tray's buttons wired to them.
func _build_session() -> void:
	var session: Session = _session
	session.selection = Selection.new(state, _camera, session.views)
	session.sender = CommandSender.new(session)
	session.sight = SightOverlay.new(session)
	session.set_host(_refresh_all, select_model, deselect, func() -> void:
		_leave_mode()
		_refresh_all()
	)
	sight = session.sight
	move = MoveMode.new(session)
	charge = ChargeMode.new(session)
	contact = ContactMode.new(session)
	scatter = ScatterMode.new(session)
	next_target = NextTargetMode.new(session)
	retreat = RetreatMode.new(session)
	shoot = ShootMode.new(session)
	fight = FightMode.new(session)
	deploy = DeployMode.new(session)
	deployable = DeployableMode.new(session)
	hold_fire = HoldFireMode.new(session)
	puppet = PuppetMode.new(session)
	line_move = LineMoveMode.new(session)
	marker = MarkerMode.new(session)
	reserve = ReserveMode.new(session)
	session.set_view_sync(_sync_views)
	_mode = move
	move.active = true

	var sender: CommandSender = session.sender
	sender.restored.connect(_leave_mode)
	var hud_view: Hud = session.hud
	hud_view.action_pressed.connect(func(id: StringName) -> void: _take_action(id))
	hud_view.end_activation_pressed.connect(end_activation)
	hud_view.save_pressed.connect(save_game)
	hud_view.leave_pressed.connect(new_game)
	hud_view.overrides_pressed.connect(toggle_overrides)
	hud_view.model_picked.connect(func(id: int, zoom: bool) -> void:
		if is_busy():
			return
		if id != session.selection.id:
			select_model(id)
		centre_camera(ZOOM_DISTANCE if zoom else -1.0)
	)
	hud_view.stay_pressed.connect(func() -> void:
		if state.pending != null:
			session.send(DeclineMoveCommand.new(state.pending.player))
	)
	hud_view.first_player_chosen.connect(func(first: int) -> void:
		if state.pending != null:
			session.send(ChooseFirstPlayerCommand.new(state.pending.player, first))
	)
	hud_view.roll_off_pressed.connect(func() -> void: session.send(RollOffCommand.new(maxi(session.local_player, 0))))
	hud_view.undo_pressed.connect(func() -> void: sender.undo())
	hud_view.redo_pressed.connect(func() -> void: sender.redo())
	hud_view.descent_pressed.connect(toggle_descent_mode)
	hud_view.charge_rolls_pressed.connect(func() -> void: charge.toggle_rolls())
	hud_view.attacker_picked.connect(func(id: int) -> void: retreat.pick_attacker(id))
	hud_view.attack_chosen.connect(func(slot: int, target_id: int) -> void:
		var pending: PendingDecision = state.pending
		if pending != null and pending.kind == PendingDecision.Kind.ATTACK_CHOICE and not is_busy():
			session.send(ChooseAttackCommand.new(pending.player, slot, target_id))
	)
	hud_view.option_chosen.connect(func(index: int) -> void:
		var pending: PendingDecision = state.pending
		if pending != null and pending.kind == PendingDecision.Kind.OPTION_CHOICE and not is_busy():
			session.send(ChooseOptionCommand.new(pending.player, index))
	)
	hud_view.weapon_picked.connect(func(slot: int) -> void: shoot.pick_weapon(slot))
	hud_view.ground_toggled.connect(func() -> void: shoot.toggle_ground())
	hud_view.sight_overview_pressed.connect(sight.toggle_overview)
	hud_view.sight_debug_pressed.connect(sight.toggle_debug)
	session.tray.choice_answered.connect(func(amounts: Array[int]) -> void:
		if state.pending != null:
			session.send(RollChoiceCommand.new(state.pending.player, 0, amounts))
	)
	if state.match_state == null:
		return
	var match_view: MatchHud = session.match_hud
	match_view.entry_picked.connect(func(entry: int) -> void: deploy.pick(entry))
	match_view.deployable_skipped.connect(func() -> void:
		if not is_busy():
			deployable.skip()
	)
	match_view.zone_chosen.connect(func(zone: int) -> void:
		if state.pending != null and state.pending.kind == PendingDecision.Kind.CHOOSE_ZONE and not is_busy():
			session.send(ChooseZoneCommand.new(state.pending.player, zone))
	)
	match_view.morale_chosen.connect(func(flee: bool) -> void:
		if state.pending != null and state.pending.kind == PendingDecision.Kind.MORALE_CHOICE and not is_busy():
			session.send(MoraleChoiceCommand.new(state.pending.player, flee))
	)
	# Brief 026: the random scenario. Rolls are the host's (player 0) when
	# online; in hot seat either seat's button sends player 0's roll.
	match_view.part_rolled.connect(func(part: String) -> void:
		if not is_busy():
			session.send(RollScenarioPartCommand.new(maxi(session.local_player, 0), part))
	)
	match_view.part_picked.connect(func(part: String, value: String) -> void:
		if not is_busy():
			session.send(PickScenarioPartCommand.new(maxi(session.local_player, 0), part, value))
	)
	match_view.scenario_confirmed.connect(func(player: int) -> void:
		if not is_busy():
			session.send(ConfirmScenarioCommand.new(player, state.match_state.parts.duplicate()))
	)
	match_view.groups_confirmed.connect(func(player: int, second: Array[int]) -> void:
		if not is_busy():
			session.send(SetGroupsCommand.new(player, second))
	)
	match_view.reserve_activated.connect(func(entry: int) -> void:
		if not is_busy() and state.turn.player_to_act >= 0:
			session.selection.set_id(-1)
			session.send(ActivateReserveCommand.new(state.turn.player_to_act, entry))
	)
	match_view.end_turn_pressed.connect(func() -> void:
		if not is_busy() and state.turn.player_to_act >= 0:
			session.send(EndTurnCommand.new(state.turn.player_to_act))
	)
	var end: EndScreen = session.end_screen
	end.new_game_pressed.connect(new_game)
	end.undo_pressed.connect(func() -> void: sender.undo())
	end.quit_pressed.connect(func() -> void: get_tree().quit())


## Back to the start screen for another game.
func new_game() -> void:
	if net != null:
		_detach_net()
		net.close()
		net = null
	get_tree().change_scene_to_file(StartScreen.START_SCENE)


## A match's panel (brief 015): Save game in hot seat; online also who this
## screen is, notices, the opponent's asks, and the link to the net.
func _build_net_panel(layer: BattleUi) -> void:
	if state.match_state == null:
		return
	_net_panel = NetPanel.new()
	_net_panel.hud = _session.hud
	layer.add_child(_net_panel)
	layer.net_panel = _net_panel
	if net == null:
		_session.hud.set_can_save(true)
		return
	_online = OnlineLink.new(net, _session, _net_panel, self, _refresh_all)
	_online.attach(start_notice)


func _detach_net() -> void:
	if _online != null:
		_online.detach()


## Saves the match to user://saves/ (ruling 10 of brief 015).
func save_game() -> String:
	var path: String = SaveGames.save(state)
	_session.message("Saved as %s." % path.get_file() if path != "" else Session.bad("The game could not be saved."))
	return path
