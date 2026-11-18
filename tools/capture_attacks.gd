extends SceneTree
## Checks for brief 009 (shooting, fighting, injuries), played through the
## game's own input and saved as screenshots. Selection, the action buttons,
## clicking targets, the confirmation panel, the marker prompts (Bloodbath
## included), the override panel and the free-attack order are all real
## mouse clicks pushed into the window; only the dice are rigged (as the
## tests do) so each case comes out the way it is meant to show.
##
## Run with a rendering driver (not --headless):
##   Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1600x900 -s tools/capture_attacks.gd -- <output folder>
##
## Model ids as in data/tables/height_test_table.json: 44 shoots 45 behind
## the sandbag at long range; 46 shoots 47, in melee with 48; 49 on the
## tower shoots 50 below; 53 (two Hook Blades) fights 54; 24 retreats from
## 25 and 26.

const HIT: Array = [2, 2, true, 7, 11]
const MISS: Array = [2, 2, true, 2, 6]
const INJURY_BLOOD: Array = [2, 2, true, 2, 6]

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

	# 1. 44 shoots 45: long range and cover, shown on the target and in the tray.
	_look(Vector3(10, 0, 9.5), 0.0, deg_to_rad(55), 17.0)
	await _click_model(44)
	await _idle()
	await _shot("01_selected_shooter_profile")
	_check(_panel_text().contains("Ranged +1") and _panel_text().contains("Bolt Carbine: ranged, 2 hands, 22\""), "the panel shows the profile and weapons: %s" % _panel_text().replace("\n", " / "))
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	_check(_main.shoot.active, "shoot mode is open")
	print("shoot mode opened in %.1f ms" % _main.shoot.build_ms)
	_check(_main.shoot.build_ms < 20.0, "opening shoot mode under 20 ms (%.1f)" % _main.shoot.build_ms)
	await _shot("02_shoot_mode_targets")
	_check(_main.shoot.label_text(45) == "can shoot", "45 is marked: %s" % _main.shoot.label_text(45))
	await _click_model(45)
	await _frames(3)
	await _shot("03_target_selected_long_range_and_cover")
	var label: String = _main.shoot.label_text(45)
	print("target label: ", label)
	print("confirm: ", _main.confirm_text().replace("\n", " / "))
	_check(label.contains("Long range") and label.contains("Target in cover"), "the label shows long range and cover")
	_rig([HIT, INJURY_BLOOD])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	_main.tray().skip()
	await _idle()
	# The attack roll is the first: show it again for the screenshot by
	# checking the event log, then the injury in the tray.
	var attack: RollResult = _last_result(RollRequest.Kind.SUCCESS)
	var sources: Array[StringName] = []
	for modifier: RollModifier in attack.modifiers:
		sources.append(modifier.source)
	print("attack roll: ", attack.describe(), " ", sources)
	_check(sources.has(&"long_range") and sources.has(&"cover"), "the attack roll had long range and cover")
	await _shot("04_after_the_shot_injury_in_the_tray")
	print("tray: ", _main.tray().text())
	_check(_main.tray().text().contains("Armour"), "the injury roll shows Armour taken off the total")
	_check(state.get_model(45).marker_count(Markers.BLOOD) == 1, "45 has a blood marker")
	await _end_activation(44)
	await _pass_with(16)

	# 2. 46 shoots 47, in melee with 48: the d6 sends it against 48.
	_look(Vector3(27, 0, 10), 0.0, deg_to_rad(55), 14.0)
	await _click_model(46)
	await _idle()
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	await _click_model(47)
	await _frames(3)
	print("into-melee label: ", _main.shoot.label_text(47))
	_check(_main.shoot.label_text(47).contains("in melee"), "the label says the target is in melee")
	await _shot("05_into_melee_target")
	_rig([[1, 1, true, 2, 2], [3, 2, true, 7, 11], INJURY_BLOOD])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _frames(40)
	await _shot("06_into_melee_d6_in_the_tray")
	await _idle()
	await _answer_prompts()
	await _idle()
	var into: GameEvent = _last_event(GameEvent.Kind.SHOT_INTO_MELEE)
	_check(into != null and into.data["own"] and into.data["target_id"] == 48, "a 2: the shot goes against 48")
	_check(_last_result(RollRequest.Kind.SUCCESS).request.target_id == 48, "the attack roll was against 48")
	await _shot("07_into_melee_hit_own_model")
	await _end_activation(46)
	await _pass_with(17)

	# 3. 50 gets 6 blood markers (override panel); 49 on the tower shoots
	#    it, elevated; the attacker's player spends them on a Bloodbath and
	#    50 is taken Out of Action.
	_look(Vector3(44, 0, 26.5), deg_to_rad(-30), deg_to_rad(50), 13.0)
	await _click_model(50)
	await _frames(3)
	_key(KEY_O)
	await _frames(3)
	for i: int in 6:
		await _click_control(_main.override_panel().find_child("More_blood", true, false))
		await _idle()
	_key(KEY_O)
	_check(state.get_model(50).marker_count(Markers.BLOOD) == 6, "50 has 6 blood markers")
	await _click_model(49)
	await _idle()
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	await _click_model(50)
	await _frames(3)
	print("elevated label: ", _main.shoot.label_text(50))
	_check(_main.shoot.label_text(50).contains("Elevated"), "the label shows the elevated position")
	await _shot("08_elevated_shot_at_a_bloodied_target")
	_rig([[4, 2, true, 7, 11], [3, 3, true, 13, 18]])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	_check(state.pending != null and state.pending.kind == PendingDecision.Kind.ROLL_CHOICE, "the blood and Bloodbath prompt")
	await _shot("09_bloodbath_prompt")
	print("prompt: ", state.pending.prompt if state.pending != null else "")
	await _click_control(_main.tray().prompt_button("Pick0_6"))
	await _click_control(_main.tray().prompt_button("Pick1_1"))
	await _click_control(_main.tray().prompt_button("SpendPicked"))
	await _frames(40)
	await _shot("10_bloodbath_injury_roll")
	await _idle()
	await _answer_prompts()
	print("tray: ", _main.tray().text())
	var injury: RollResult = _last_result(RollRequest.Kind.INJURY)
	_check(injury.dice_kept == 3, "the Bloodbath kept 3 dice (%s)" % injury.describe())
	_check(state.get_model(50).out_of_action, "50 is Out of Action")
	_check(not _main.get_node("Models/Model50").visible, "and no longer drawn")
	await _shot("11_out_of_action_gone")
	await _end_activation(49)
	await _pass_with(18)

	# 4. 53 fights 54 with two Hook Blades: the second is off-hand.
	_look(Vector3(27.6, 0, 30), 0.0, deg_to_rad(55), 10.0)
	await _click_model(53)
	await _idle()
	await _click_control(_main.hud().find_child("Action_fight", true, false))
	await _frames(3)
	await _shot("12_fight_lists_both_weapons")
	print("fight: ", _main.confirm_text().replace("\n", " / "))
	_check(_main.confirm_text().contains("off hand"), "the second weapon is off-hand")
	_rig([[3, 2, true, 7, 11], INJURY_BLOOD, MISS])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	await _shot("13_second_attack_off_hand_in_the_tray")
	print("tray: ", _main.tray().text())
	_check(_main.tray().text().contains("Off-hand attack"), "the tray shows the off-hand -1")
	var started: int = 0
	for event: GameEvent in _main.event_log:
		if event.kind == GameEvent.Kind.ATTACK_STARTED and event.model_id == 53:
			started += 1
	_check(started == 2, "two attacks (%d)" % started)
	await _end_activation(53)
	await _pass_with(19)

	# 5. 24 retreats from 25 and 26: real free attacks, then the move.
	_look(Vector3(44.5, 0, 16), 0.0, deg_to_rad(58), 13.0)
	await _click_model(24)
	await _idle()
	await _click_control(_main.hud().find_child("Action_retreat", true, false))
	await _frames(3)
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _click_control(_main.hud().find_child("Attacker26", true, false))
	await _frames(3)
	_rig([HIT, [3, 2, true, 2, 6], MISS])
	await _click_control(_main.hud().find_child("Attacker25", true, false))
	await _frames(40)
	await _shot("14_free_attack_roll_in_the_tray")
	await _idle()
	await _answer_prompts()
	await _idle()
	var free: int = 0
	for event: GameEvent in _main.event_log:
		if event.kind == GameEvent.Kind.ATTACK_STARTED and event.data.get("free", false):
			free += 1
	_check(free == 2, "two real free attacks (%d)" % free)
	_check(state.get_model(24).marker_count(Markers.BLOOD) == 1, "26's hit placed a blood marker")
	_check(state.pending != null and state.pending.kind == PendingDecision.Kind.MOVE, "then the retreat move")
	await _shot("15_after_the_free_attacks_retreat_move")

	print("capture_attacks: %d failed checks" % _failures)
	quit(1 if _failures > 0 else 0)


func _rig(rolls: Array) -> void:
	_check(DiceRig.rig_sequence(_main.state, rolls), "dice rigged for %s" % str(rolls))


func _panel_text() -> String:
	var labels: Array[Node] = _main.hud().find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)
	return (labels[1] as RichTextLabel).get_parsed_text()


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
