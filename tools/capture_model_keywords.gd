extends SceneTree
## Checks for brief 010b (model keywords), played through the game's own
## input and saved as screenshots: selection, the action buttons, clicking
## targets, the confirmation panel, the REGENERATE prompt, the charge mode
## and the SKIRMISHER's move are real mouse clicks (and keys) pushed into the
## window; only the dice are rigged so each case comes out the way it is
## meant to show.
##
## Run with a rendering driver (not --headless):
##   Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1600x900 -s tools/capture_model_keywords.gd -- <output folder>
##
## Model ids as in data/tables/height_test_table.json: 71 fights the FEAR
## model 70; 74 shoots the TOUGH model 73; 76 (REGENERATE 2, 3 blood
## markers) starts its activation; 77 is BLESSED 2; 78 charges the
## SKIRMISHER 79, which steps back first; 80 charges the SKIRMISHER 81, in
## melee with 82, which cannot.

const MISS_WITH_FEAR: Array = [3, 2, false, 2, 6]
const HIT_CARBINE: Array = [3, 2, true, 7, 11]
const INJURY_OUT: Array = [2, 2, true, 9, 12]
const D3_THREE: Array = [1, 1, true, 5, 6]
const D6_SIX: Array = [1, 1, true, 6, 6]

var _main: Node3D
var _camera: TableCamera
var _out_dir: String
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	var scene: PackedScene = load("res://game/main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)
	_run.call_deferred()


func _run() -> void:
	await _frames(5)
	_camera = _main.get_node("TableCamera")
	var state: GameState = _main.state
	await _click_control(_main.hud().find_child("First0", true, false))
	await _idle()

	# 0. BLESSED 2 started the game with two blessing markers.
	_look(Vector3(20, 0, 1.5), PI, deg_to_rad(58), 18.0)
	await _click_model(77)
	await _idle()
	print("panel: ", _panel_text().replace("\n", " / "))
	_check(state.get_model(77).marker_count(Markers.BLESSING) == 2, "77 starts with 2 blessing markers")
	_check(_panel_text().contains("Blessed (2)") and _panel_bbcode().contains("[hint="), "the panel lists Blessed (2) with its meaning on hover")
	await _shot("01_blessed_panel")

	# 1. 71 fights the FEAR model 70: -1 die, "Fear" in the tray.
	_look(Vector3(2, 0, 1.5), PI, deg_to_rad(58), 9.0)
	await _click_model(71)
	await _idle()
	await _click_control(_main.hud().find_child("Action_fight", true, false))
	await _frames(3)
	print("fight: ", _main.confirm_text().replace("\n", " / "))
	_rig([MISS_WITH_FEAR])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var attack: RollResult = _last_result(RollRequest.Kind.SUCCESS)
	var tray_text: String = _main.tray().text()
	print("tray: ", tray_text)
	_check(attack != null and attack.request.target_id == 70 and _sources(attack).has(&"fear"), "the attack on 70 had Fear")
	_check(attack != null and attack.dice.size() == 3, "2d6 at -1: three dice")
	_check(tray_text.contains("Fear"), "the tray shows Fear")
	await _shot("02_fear_in_the_tray")
	await _end_activation(71)
	await _pass_with(16)

	# 2. 74 shoots the TOUGH model 73: Out of Action becomes Down.
	_look(Vector3(13, 0, 1.5), PI, deg_to_rad(58), 12.0)
	await _click_model(74)
	await _idle()
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	await _click_model(73)
	await _frames(3)
	_rig([HIT_CARBINE, INJURY_OUT])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	tray_text = _main.tray().text()
	print("tray: ", tray_text)
	var tough: ModelState = state.get_model(73)
	_check(_last_result(RollRequest.Kind.INJURY) != null and _last_result(RollRequest.Kind.INJURY).total >= 9, "the injury roll was 9+")
	_check(tough.on_table() and tough.down, "73 survives, Down")
	_check(tough.marker_count(Markers.BLOOD) == 1, "with one blood marker")
	_check(tray_text.contains("Tough: Out of Action becomes Down"), "the tray says Tough: Out of Action becomes Down")
	await _shot("03_tough_survives")
	await _click_model(73)
	await _frames(3)
	_check(_panel_text().contains("Used: Tough"), "the panel shows Tough used: %s" % _panel_text().replace("\n", " / "))
	await _shot("04_tough_used_in_the_panel")
	await _end_activation(74)
	await _pass_with(17)

	# 3. 76 (REGENERATE 2, 3 blood markers) takes the Move action: the
	#    prompt first, then the move is open.
	_look(Vector3(26, 0, 1.5), PI, deg_to_rad(58), 10.0)
	await _click_model(76)
	await _idle()
	_check(state.get_model(76).marker_count(Markers.BLOOD) == 3, "76 has 3 blood markers")
	await _click_control(_main.hud().find_child("Action_move", true, false))
	await _idle()
	_check(state.pending != null and state.pending.kind == PendingDecision.Kind.ACTIVATION_CHOICE, "the Regenerate prompt")
	_check(_main.hud().find_child("ActivationChoice2", true, false) != null and _main.hud().find_child("ActivationChoice3", true, false) == null, "0 to 2 offered")
	await _shot("05_regenerate_prompt")
	await _click_control(_main.hud().find_child("ActivationChoice2", true, false))
	await _idle()
	_check(state.get_model(76).marker_count(Markers.BLOOD) == 1, "two removed")
	_check(state.pending != null and state.pending.kind == PendingDecision.Kind.MOVE and state.pending.model_id == 76, "then the Move is open")
	await _reach()
	await _shot("06_regenerate_then_move")
	await _end_activation(76)
	await _pass_with(18)

	# 4. 78 charges the SKIRMISHER 79: a D3 (a 3), 79 steps back 3" into the
	#    gap between the platforms, then 78 rolls its D6 and follows it.
	_look(Vector3(34, 0, 3), PI, deg_to_rad(58), 12.0)
	await _click_model(78)
	await _reach()
	_key(KEY_G)
	await _charges()
	await _click_model(79)
	await _charges()
	print("confirm: ", _main.confirm_text().replace("\n", " / "))
	_rig([D3_THREE, D6_SIX])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	var d3: RollResult = _last_result(RollRequest.Kind.D3)
	_check(_last_event(GameEvent.Kind.CHARGE_REACTION) != null, "79 reacts to the charge")
	_check(d3 != null and d3.total == 3 and d3.request.roller == 1, "player 2 rolled a D3: 3")
	_check(_last_result(RollRequest.Kind.D6) == null or _last_result(RollRequest.Kind.D6).request.actor_id != 78, "no charge D6 yet")
	_check(state.pending != null and state.pending.kind == PendingDecision.Kind.MOVE and state.pending.model_id == 79, "79's move is offered")
	_check(_main.selected_model_id() == 79, "79 is selected")
	await _reach()
	_check(_main.hud().find_child("StayButton", true, false).text == "Don't move", "the Don't move button")
	print("tray: ", _main.tray().text())
	await _shot("07_skirmisher_d3_and_its_move_area")
	var from: Vector3 = state.get_model(79).position
	var charger_from: Vector3 = state.get_model(78).position
	await _click_world(Vector3(36, 0, 4.2))
	await _idle()
	await _frames(10)
	var moved: Vector3 = state.get_model(79).position
	print("79 moved from ", from, " to ", moved)
	_check(moved.distance_to(from) > 2.5, "79 moved back")
	# The charge follows in the same command, so measure from where the charger started.
	_check(MeleeZone.gap(state.get_model(78), state.get_model(79), charger_from) > 1.0, "79 ended more than 1\" from the charger")
	_check(_last_event(GameEvent.Kind.CHARGE_REROUTED) != null, "the charge was worked out again")
	var d6: RollResult = _last_result(RollRequest.Kind.D6)
	_check(d6 != null and d6.request.actor_id == 78, "then 78 rolled its D6")
	await _shot("08_skirmisher_moved_charge_rolled")
	if state.pending != null and state.pending.kind == PendingDecision.Kind.CHARGE_CONTACT:
		_key(KEY_ENTER)
		await _idle()
	_check(MeleeZone.enemy_ids_within(state, state.get_model(78)).has(79), "78 followed it into melee")
	_check(state.turn.charged.has(79), "79 counts as charged")
	await _shot("09_charger_followed_the_skirmisher")
	await _end_activation(78)
	await _pass_with(19)

	# 5. 80 charges the SKIRMISHER 81, in melee with 82: no reaction.
	_look(Vector3(42.5, 0, 2), PI, deg_to_rad(58), 10.0)
	await _click_model(80)
	await _reach()
	_key(KEY_G)
	await _charges()
	await _click_model(81)
	await _charges()
	var before: int = _main.event_log.size()
	_rig([D6_SIX])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	var reacted: bool = false
	for i: int in range(before, _main.event_log.size()):
		if _main.event_log[i].kind == GameEvent.Kind.CHARGE_REACTION:
			reacted = true
	_check(not reacted, "81 in melee does not react")
	_check(_last_result(RollRequest.Kind.D6) != null and _last_result(RollRequest.Kind.D6).request.actor_id == 80, "80 rolled its D6 straight away")
	if state.pending != null and state.pending.kind == PendingDecision.Kind.CHARGE_CONTACT:
		_key(KEY_ENTER)
		await _idle()
	_check(MeleeZone.enemy_ids_within(state, state.get_model(80)).has(81), "80 in melee with 81")
	await _shot("10_skirmisher_in_melee_stays")

	print("capture_model_keywords: %d failed checks" % _failures)
	quit(1 if _failures > 0 else 0)


func _sources(result: RollResult) -> Array[StringName]:
	var sources: Array[StringName] = []
	for modifier: RollModifier in result.modifiers:
		sources.append(modifier.source)
	return sources


func _panel_bbcode() -> String:
	var labels: Array[Node] = _main.hud().find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)
	return (labels[1] as RichTextLabel).text


func _panel_text() -> String:
	var labels: Array[Node] = _main.hud().find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)
	return (labels[1] as RichTextLabel).get_parsed_text()


func _rig(rolls: Array) -> void:
	_check(DiceRig.rig_sequence(_main.state, rolls), "dice rigged for %s" % str(rolls))


func _last_result(kind: RollRequest.Kind) -> RollResult:
	for i: int in range(_main.event_log.size() - 1, -1, -1):
		var event: GameEvent = _main.event_log[i]
		if event.kind == GameEvent.Kind.ROLL_RESOLVED and event.result.request.kind == kind:
			return event.result
	return null


func _last_event(kind: GameEvent.Kind) -> GameEvent:
	for i: int in range(_main.event_log.size() - 1, -1, -1):
		if _main.event_log[i].kind == kind:
			return _main.event_log[i]
	return null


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


func _end_activation(id: int) -> void:
	await _click_model(id)
	await _frames(2)
	await _click_control(_main.hud().find_child("EndActivationButton", true, false))
	await _idle()


func _pass_with(id: int) -> void:
	var view: ModelView = _main.get_node("Models/Model%d" % id)
	_look(view.base_position, 0.0, deg_to_rad(58), 16.0)
	await _click_model(id)
	await _frames(2)
	await _click_control(_main.hud().find_child("EndActivationButton", true, false))
	await _idle()


func _charges() -> void:
	await _frames(2)
	for i: int in 900:
		if _main.charge.is_ready():
			break
		await process_frame
	await _frames(3)


func _reach() -> void:
	await _idle()
	for i: int in 900:
		if not _main.move.has_move_preview() or _main.move.is_reach_ready():
			return
		await process_frame


func _idle() -> void:
	await _frames(2)
	while _main.is_busy():
		await process_frame
	await _frames(2)


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok: ", what)
	else:
		_failures += 1
		print("FAILED: ", what)


## A real click on the middle of the model's cylinder.
func _click_model(id: int) -> void:
	var view: ModelView = _main.get_node("Models/Model%d" % id)
	_click_world(view.base_position + Vector3(0, view.height * 0.5, 0))
	await _frames(3)


## A real left click on the middle of a control, through the window's input.
func _click_control(control: Control) -> void:
	if control == null:
		_check(false, "a control to click")
		return
	await _frames(2)
	var control_name: String = control.name
	var at: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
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
	print("clicked ", control_name)


func _click_world(point: Vector3) -> void:
	var at: Vector2 = root.get_final_transform() * _camera.unproject_position(point)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = true
	root.push_input(event)
	var release: InputEventMouseButton = event.duplicate()
	release.pressed = false
	root.push_input(release)


func _key(keycode: Key, ctrl: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.ctrl_pressed = ctrl
	event.pressed = true
	root.push_input(event)
	var release: InputEventKey = event.duplicate()
	release.pressed = false
	root.push_input(release)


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
