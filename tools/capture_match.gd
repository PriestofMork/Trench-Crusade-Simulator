extends SceneTree
## Checks for brief 012 (a complete match), played through the game's own
## screens and saved as screenshots. Every step is a real mouse click pushed
## into the window (menu buttons, prompts, the deployment list, the table,
## models, the action buttons); only the dice are rigged.
##
## Two games, both with the public example warband Skirmish Pair (a LEADER
## and an INFILTRATOR) on each side:
## A. The dummy scenario: start screen → New game → pick it and the warbands
##    → Start → roll off → place the leaders in their zones → the
##    INFILTRATOR stage (a refused spot and an allowed one shown on hover)
##    → four turns of ended activations → the end screen (a draw) → New game.
## B. Claim No Man's Land: zone roll-off and pick, deployment, then turn 1:
##    player 1's infiltrator walks up to the barricade line, its leader
##    shoots player 2's (already activated) leader Down; player 2's morale
##    check fails and the warband becomes Shaken; the barricade line scores
##    2 VP. Turn 2: the Shaken warband checks again and passes: Hold Your
##    Ground. Turns 3 and 4, then the end screen.
##
## Run with a rendering driver (not --headless):
##   Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1600x900 -s tools/capture_match.gd -- <output folder>
## The window size is an optional second argument:  -- <output folder> 1280x720
## (1600x900 if none is given).
## Brief 026b: also the collapsed dice tray with its Log open (B06b), and
## checks that the decision text shows once and that no panels overlap.

const PAIR: String = "res://data/warbands/skirmish_pair.json"

var _main: Node3D
var _camera: TableCamera
var _out_dir: String
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	root.mode = Window.MODE_WINDOWED
	root.size = _resolution()
	var screen: Node = load(StartScreen.START_SCENE).instantiate()
	root.add_child(screen)
	current_scene = screen
	_run.call_deferred()


## The window size: the second argument after "--" ("1280x720"), else
## 1600x900. (--resolution alone does not reach the script, and the
## project opens maximized.)
func _resolution() -> Vector2i:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 1:
		var parts: PackedStringArray = args[1].split("x")
		if parts.size() == 2:
			return Vector2i(int(parts[0]), int(parts[1]))
	return Vector2i(1600, 900)


func _run() -> void:
	await _frames(5)
	# The project opens maximized: make the window the asked size.
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(_resolution())
	await _frames(5)
	print("window: ", DisplayServer.window_get_size())
	await _game_a()
	await _game_b()
	print("capture_match: %d failed" % _failures)
	quit(1 if _failures > 0 else 0)


# --- A: the dummy scenario, INFILTRATOR placement, the end screen --------------


func _game_a() -> void:
	var screen: StartScreen = current_scene as StartScreen
	_check(screen != null, "the game opens on the start screen")
	await _shot("A01_start_screen")
	await _click_named(screen, "NewGameButton")
	await _click_named(screen, "Scenario%d" % screen.scenario_paths.find("res://data/scenarios/dummy.json"))
	var pair: int = screen.warband_paths.find(PAIR)
	await _click_named(screen, "Warband0_%d" % pair)
	await _click_named(screen, "Warband1_%d" % pair)
	await _shot("A02_new_game")
	await _click_named(screen, "StartButton")
	await _frames(6)
	_attach()
	var state: GameState = _main.state
	_check(state.match_state != null and state.match_state.scenario.name == "Dummy scenario", "the dummy scenario is set up")
	_look(Vector3(24, 0, 24), 0.0, deg_to_rad(68), 62.0)
	await _roll_offs()
	_check(state.pending.kind == PendingDecision.Kind.DEPLOY, "deployment: a model to place")
	_check(_main.match_hud().text().contains("Deployment"), "the panel says Deployment")
	await _shot("A03_deployment_zone")
	# The leaders, each in its own zone (a click on the list, a click on the table).
	for i: int in 2:
		var player: int = state.pending.player
		await _place(player, Vector3(3.0, 0, 10) if player == 0 else Vector3(45.0, 0, 10))
	_check(state.match_state.late_stage, "the INFILTRATOR stage, after the other models")
	var first: int = state.pending.player
	_check(first == 1 - state.match_state.last_placer, "started by the player who did not place the last model")
	# A refused spot on hover: in sight of an enemy.
	var refused: Variant = _find_spot(first, true, Vector3(24, 0, 10))
	if refused != null:
		_hover(refused)
		await _frames(4)
		print("refused hover: ", _main.session().distance_label.text)
		_check(not _main.session().deployment_view.ghost_allowed(), "a refused spot shows red")
		_check(_main.session().distance_label.text.begins_with("Infiltrator:"), "with the reason by the cursor")
		await _shot("A04_infiltrator_refused")
	for i: int in 2:
		var player: int = state.pending.player
		var preferred: Vector3 = Vector3(15.5, 0, 33.5) if player == 0 else Vector3(27.5, 0, 14.5)
		var spot: Variant = _find_spot(player, false, preferred)
		_check(spot != null, "an allowed INFILTRATOR spot for player %d" % (player + 1))
		_hover(spot)
		await _frames(4)
		_check(_main.session().deployment_view.ghost_allowed(), "an allowed spot shows green")
		if i == 0:
			await _shot("A05_infiltrator_allowed")
		_hover(null)
		await _click_world(spot)
		await _idle()
	_check(state.turn.turn == 1 and not state.match_state.is_deploying(), "every model placed: turn 1")
	await _shot("A06_deployed")
	for turn: int in 4:
		await _end_turn_by_clicks()
	_check(state.match_state.is_finished(), "four turns: the game is over")
	_check(_main.end_screen().visible and _main.end_screen().text().contains("Draw"), "the end screen: a draw")
	await _shot("A07_end_screen_draw")
	await _click_named(_main.end_screen(), "NewGameButton")
	await _frames(8)


# --- B: Claim No Man's Land ----------------------------------------------------


func _game_b() -> void:
	var screen: StartScreen = current_scene as StartScreen
	_check(screen != null, "New game goes back to the start screen")
	await _click_named(screen, "NewGameButton")
	await _click_named(screen, "Scenario%d" % screen.scenario_paths.find("res://data/scenarios/claim_no_mans_land.json"))
	var pair: int = screen.warband_paths.find(PAIR)
	await _click_named(screen, "Warband0_%d" % pair)
	await _click_named(screen, "Warband1_%d" % pair)
	await _click_named(screen, "StartButton")
	await _frames(6)
	_attach()
	var state: GameState = _main.state
	_look(Vector3(24, 0, 30), 0.0, deg_to_rad(62), 50.0)
	await _roll_offs()
	_check(state.pending.kind == PendingDecision.Kind.CHOOSE_ZONE, "the roll-off winner picks a zone")
	await _shot("B01_zone_pick")
	# Player 1 takes the West zone: the winner picks it or the other.
	await _click_named(_main.match_hud(), "Zone%d" % (0 if state.pending.player == 0 else 1))
	await _roll_offs()
	_check(state.match_state.zones == [0, 1], "player 1 West, player 2 East")
	# Leaders on the z 46.5 lane, infiltrators by the barricade line and far east.
	var spots: Array = [
		[Vector3(11.3, 0, 46.5), Vector3(11.4, 0, 42)], [Vector3(36.8, 0, 46.5), Vector3(44, 0, 30)],
	]
	for i: int in 4:
		var player: int = state.pending.player
		var placed: int = MatchHelper.ids_of(state, player).size()
		await _place(player, spots[player][placed])
	_check(state.turn.turn == 1, "deployed: turn 1")
	await _shot("B02_deployed")
	var mine: Array[int] = MatchHelper.ids_of(state, 0)
	var theirs: Array[int] = MatchHelper.ids_of(state, 1)
	await _first_player(0)
	_look(Vector3(26, 0, 42), 0.0, deg_to_rad(60), 34.0)
	# Player 1's infiltrator walks to the barricade line.
	await _click_model(mine[1])
	await _reach()
	await _click_world(Vector3(12.6, 0, 42))
	await _idle()
	_check(state.get_model(mine[1]).position.x > 12.0, "the infiltrator moved up to the barricades")
	await _end_activation(mine[1])
	# Player 2's leader activates and does nothing.
	await _end_activation(theirs[0])
	# Player 1's leader steps up and shoots it Down.
	await _click_model(mine[0])
	print("selected after click: %d (leader %d), to act %d, pending %s" % [_main.selected_model_id(), mine[0], state.turn.player_to_act, str(state.pending)])
	await _reach()
	await _click_world(Vector3(14.2, 0, 46.5))
	await _idle()
	_check_free(_main.hud().find_child("Action_shoot", true, false) as Control, "the Shoot button")
	_check_free(_main.hud().find_child("Action_fight", true, false) as Control, "the Fight button")
	_check_no_overlap()
	await _shot("B03a_selected_model")
	await _click_named(_main.hud(), "Action_shoot")
	await _frames(3)
	await _click_model(theirs[0])
	await _frames(3)
	print("confirm: ", _main.confirm_text().replace("\n", " / "))
	_load_attack(mine[0], theirs[0], 7)
	await _click_named(_main, "ConfirmMoveButton")
	await _idle()
	await _answer_prompts()
	_check(state.get_model(theirs[0]).down, "player 2's leader is Down")
	await _shot("B03_shot_down")
	await _end_activation(mine[0])
	# Player 2's last activation ends the turn: its morale check fails.
	_load([1, 1, 1])
	await _end_activation(theirs[1])
	await _idle()
	_check(state.pending != null and state.pending.kind == PendingDecision.Kind.MORALE_CHOICE, "the failed check asks Shaken or flee")
	print("tray: ", _main.tray().text())
	_check(_main.tray().text().contains("Morale check"), "the morale check in the tray")
	_check(_main.tray().text().contains("1 of 2 Down or Out of Action"), "with its reason")
	_check_decision_once(state.pending.prompt)
	_check_no_overlap()
	await _shot("B04_morale_failed")
	await _click_named(_main.match_hud(), "MoraleShaken")
	await _idle()
	_check(Morale.is_shaken(state, 1), "player 2's warband is Shaken")
	print("panel: ", _main.match_hud().text().replace("\n", " / "))
	_check(_main.match_hud().text().contains("Shaken"), "the panel shows Shaken")
	_check(state.match_state.vp[0] == 2, "the barricade line scored 2 VP for player 1")
	print("tray: ", _main.tray().text())
	_check(_main.tray().text().contains("Barricade line"), "the VP as tray lines")
	_check(_main.session().objective_view.controller_of(3) == 0, "the barricade line marked as player 1's")
	_check(not _main.session().objective_view.label_text(3).contains("nobody"), "an objective label is its name only")
	await _shot("B05_shaken_and_objective_vp")
	# Turn 2: the Shaken warband checks again and passes.
	await _first_player(1)
	for guard: int in 10:
		if state.turn.turn != 2 or state.turn.player_to_act < 0:
			break
		var left: Array[int] = _unactivated(state.turn.player_to_act)
		if left.size() == 1 and _unactivated(1 - state.turn.player_to_act).is_empty():
			_load([6, 6, 6, 6, 6, 6])
		await _end_activation(left[0])
		await _idle()
	await _answer_prompts()
	_check(state.match_state.deed_done(&"hold_your_ground", 1), "Hold Your Ground: the first warband to pass")
	_check(not Morale.is_shaken(state, 1), "passing removes Shaken")
	print("panel: ", _main.match_hud().text().replace("\n", " / "))
	await _shot("B06_glorious_deed")
	# The tray shrinks to one line on a click; its Log shows the last rolls.
	var tray: DiceTray = _main.tray()
	if not tray.is_collapsed():
		await _click_control(tray)
	_check(tray.is_collapsed(), "a click shrinks the dice tray to one line")
	await _click_named(tray, "LogButton")
	_check(tray.is_log_open() and tray.log_lines().size() > 3, "the Log lists the last rolls and events")
	_check_no_overlap()
	await _shot("B06b_tray_log")
	await _click_named(tray, "LogButton")
	for turn: int in 2:
		await _end_turn_by_clicks()
	_check(state.match_state.is_finished(), "after turn 4")
	print("end: ", _main.end_screen().text().replace("\n", " / "))
	_check(_main.end_screen().visible, "the end screen")
	_check(_main.end_screen().text().contains("VP"), "with the VP of each player")
	_check(state.match_state.vp[1] >= 1, "player 2 scored its deed at the end")
	await _shot("B07_end_screen")


# --- Steps ----------------------------------------------------------------------


## Nothing covers the middle of `control` (the top control there is it, or in it).
func _check_free(control: Control, what: String) -> void:
	if control == null or not control.is_visible_in_tree():
		_check(false, "%s is shown" % what)
		return
	var hit: Control = _top_control_at(control.get_global_rect().get_center())
	_check(hit == control or (hit != null and control.is_ancestor_of(hit)), "%s is not covered (%s on top)" % [what, hit.name if hit != null else "nothing"])


func _top_control_at(at: Vector2) -> Control:
	var found: Control = null
	for node: Node in _main.get_node("Ui/BattleUi").find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control.is_visible_in_tree() and control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(at):
			found = control
	return found


## No two of the battle screen's panels overlap.
func _check_no_overlap() -> void:
	var ui: BattleUi = _main.get_node("Ui/BattleUi")
	var hud: Hud = _main.hud()
	var panels: Array[Control] = [hud.top_left, hud.turn_bar, hud.roster, hud.card, hud.action_bar, hud.weapon_bar, hud.toast,
		hud.turn_prompt, ui.tray, ui.prompt, _main.match_hud().panel, _main.match_hud().prompt_panel]
	var bad: PackedStringArray = PackedStringArray()
	for i: int in panels.size():
		for j: int in range(i + 1, panels.size()):
			var a: Control = panels[i]
			var b: Control = panels[j]
			if a.is_visible_in_tree() and b.is_visible_in_tree() and a.get_global_rect().grow(-1.0).intersects(b.get_global_rect().grow(-1.0)):
				bad.append("%s / %s" % [a.name, b.name])
	_check(bad.is_empty(), "no panels overlap %s" % ", ".join(bad))


## The decision's text is on the screen once.
func _check_decision_once(prompt: String) -> void:
	var count: int = 0
	for node: Node in _main.get_node("Ui/BattleUi").find_children("*", "RichTextLabel", true, false):
		var label: RichTextLabel = node as RichTextLabel
		if label.is_visible_in_tree() and label.get_parsed_text().contains(prompt):
			count += 1
	_check(count == 1, "the decision text is shown once (%d)" % count)


func _attach() -> void:
	_main = current_scene as Node3D
	_camera = _main.get_node("TableCamera")


## Clicks Roll off until nothing waits on a roll-off.
func _roll_offs() -> void:
	for i: int in 6:
		await _idle()
		var pending: PendingDecision = _main.state.pending
		if pending == null or pending.kind != PendingDecision.Kind.ROLL_OFF:
			return
		await _click_named(_main.hud(), "RollOffButton")


## Picks the next model of `player` in the panel's list and clicks `at`.
func _place(player: int, at: Vector3) -> void:
	var state: GameState = _main.state
	_check(state.pending.player == player, "player %d to place" % (player + 1))
	var entry: int = int(state.match_state.stage_entries(player)[0])
	await _click_named(_main.match_hud(), "Deploy_%d" % entry)
	_hover(at)
	await _frames(3)
	_hover(null)
	await _click_world(at)
	await _idle()
	_check(MatchHelper.ids_of(state, player).size() > 0, "player %d placed a model" % (player + 1))


## The answer to the first-player prompt (a roll-off first if it asks).
func _first_player(first: int) -> void:
	await _roll_offs()
	var pending: PendingDecision = _main.state.pending
	if pending != null and pending.kind == PendingDecision.Kind.CHOOSE_FIRST_PLAYER:
		await _click_named(_main.hud(), "First%d" % first)
		await _idle()


## A whole turn by clicks: the first-player prompt, then each model in
## turn ends its activation; morale prompts take Shaken.
func _end_turn_by_clicks() -> void:
	var state: GameState = _main.state
	var turn: int = state.turn.turn
	await _first_player(0)
	for guard: int in 20:
		if state.match_state.is_finished() or state.turn.turn != turn:
			break
		await _answer_prompts()
		var pending: PendingDecision = state.pending
		if pending != null and pending.kind == PendingDecision.Kind.MORALE_CHOICE:
			await _click_named(_main.match_hud(), "MoraleShaken")
			await _idle()
			continue
		if state.turn.player_to_act < 0:
			await _idle()
			continue
		var left: Array[int] = _unactivated(state.turn.player_to_act)
		if left.is_empty():
			break
		await _end_activation(left[0])
		await _idle()
	await _answer_prompts()


func _unactivated(player: int) -> Array[int]:
	var result: Array[int] = []
	for model: ModelState in _main.state.models_on_table():
		if model.player == player and not _main.state.turn.has_activated(model.id):
			result.append(model.id)
	return result


func _end_activation(id: int) -> void:
	await _click_model(id)
	await _frames(2)
	await _click_named(_main.hud(), "EndActivationButton")
	await _idle()


## Answers marker prompts in the tray by clicking "0" (or Spend these).
func _answer_prompts() -> void:
	for i: int in 8:
		var state: GameState = _main.state
		if state.pending == null or state.pending.kind != PendingDecision.Kind.ROLL_CHOICE:
			return
		var button: Button = _main.tray().prompt_button("Spend0")
		if button == null:
			button = _main.tray().prompt_button("SpendPicked")
		await _click_control(button)
		await _idle()


## A spot for `player`'s next late-stage model near `near` that is allowed
## (or refused for sight, when `refused`), read from the deploy mode's own check.
func _find_spot(player: int, refused: bool, near: Vector3) -> Variant:
	var entry: int = int(_main.state.match_state.stage_entries(player)[0])
	for ring: int in 12:
		for dx: int in range(-ring, ring + 1):
			for dz: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var at: Vector3 = near + Vector3(dx * 0.5, 0, dz * 0.5)
				var error: String = _main.deploy.spot_error(player, entry, at)
				if (refused and error.contains("can see")) or (not refused and error == ""):
					return at
	return null


## Loads dice for an attack by `attacker` on `target`: a hit (11, no
## critical) whatever the dice, then an injury roll totalling `injury`.
func _load_attack(attacker: int, target: int, injury: int) -> void:
	var state: GameState = _main.state
	var request: RollRequest = Attacks.attack_request(state, state.get_model(attacker), state.get_model(target), 0, Attacks.RANGED)
	var net: int = 0
	for modifier: RollModifier in RollPipeline.modifiers_for(state, request):
		net += modifier.dice
	# Keeping the highest two of [6, 5, 1, ...] or the lowest two of [5, 6, 6, ...]: 11.
	var faces: Array[int] = [6, 5]
	if net < 0:
		faces = [5, 6]
	for i: int in absi(net):
		faces.append(1 if net >= 0 else 6)
	faces.append_array([injury - 3, 3])
	print("attack dice net %+d: %s" % [net, str(faces)])
	_load(faces)


func _load(faces: Array[int]) -> void:
	_main.state.dice = AttackHelper.LoadedDice.new(faces)


func _reach() -> void:
	await _idle()
	for i: int in 900:
		if not _main.move.has_move_preview() or _main.move.is_reach_ready():
			return
		await process_frame


func _idle() -> void:
	await _frames(2)
	while _main != null and is_instance_valid(_main) and _main.is_busy():
		await process_frame
	await _frames(2)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok: ", what)
	else:
		_failures += 1
		print("FAILED: ", what)


## Hover follows `point` (the scripted hover of the views), null: the mouse.
func _hover(point: Variant) -> void:
	_main.set_hover_override(point)


## A real click on the middle of the model's cylinder.
func _click_model(id: int) -> void:
	var view: ModelView = _main.get_node("Models/Model%d" % id)
	await _click_world(view.base_position + Vector3(0, view.height * 0.5, 0))
	await _frames(3)


func _click_named(parent: Node, control_name: String) -> void:
	await _click_control(parent.find_child(control_name, true, false) as Control)


## A real left click on the middle of a control, through the window's input.
func _click_control(control: Control) -> void:
	if control == null:
		_check(false, "a control to click")
		return
	await _frames(2)
	var control_name: String = control.name
	var at: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	await _press(at)
	print("clicked ", control_name)


func _click_world(point: Vector3) -> void:
	await _press(root.get_final_transform() * _camera.unproject_position(point))


func _press(at: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	await _frames(1)
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = true
	root.push_input(event)
	await _frames(1)
	var release: InputEventMouseButton = event.duplicate()
	release.pressed = false
	root.push_input(release)
	await _frames(2)


func _look(focus: Vector3, yaw: float, pitch: float, distance: float) -> void:
	_camera.focus = focus
	_camera.yaw = yaw
	_camera.pitch = pitch
	_camera.distance = distance
	_camera._update_transform()


func _shot(file_name: String) -> void:
	await _frames(4)
	var image: Image = root.get_texture().get_image()
	var path: String = _out_dir.path_join(file_name + ".png")
	image.save_png(path)
	print("saved ", path)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
