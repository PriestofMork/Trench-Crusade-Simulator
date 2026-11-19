extends SceneTree
## Checks for brief 010 (weapon keywords), played through the game's own
## input and saved as screenshots: selection, the action and weapon buttons,
## clicking targets (the AUTOMATIC next targets too), the confirmation panel,
## the marker prompts and the attack choice buttons are real mouse clicks
## pushed into the window; only the dice are rigged so each case comes out
## the way it is meant to show.
##
## Run with a rendering driver (not --headless):
##   Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1600x900 -s tools/capture_keywords.gd -- <output folder>
##
## Model ids as in data/tables/height_test_table.json: 55 (AUTOMATIC 3,
## ARMOUR PIERCING) shoots 56 (Armour 2), then switches to 57 and back; 58
## shoots 59 with its FLAMETHROWER; 60 fires its RELOAD mortar at 7; 61
## shoots its PISTOL at 62, in melee with it; 63 (STRONG) fights 64 and 65
## with its CLEAVE 2 axe and its flail.

const HIT: Array = [2, 2, true, 7, 11]
const MISS: Array = [2, 2, true, 2, 6]
const INJURY_BLOOD: Array = [2, 2, true, 3, 6]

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

	# 1. 55 shoots 56 with the Rivet Gun (AUTOMATIC 3, ARMOUR PIERCING): the
	#    hit's injury roll shows Armour Piercing in the tray; then the next
	#    targets are marked, a click switches to 57, another back to 56.
	_look(Vector3(40, 0, 45), 0.0, deg_to_rad(58), 17.0)
	await _click_model(55)
	await _idle()
	print("panel: ", _panel_text().replace("\n", " / "))
	_check(_panel_text().contains("Automatic (3)") and _panel_text().contains("Armour Piercing"), "the panel lists the weapon's keywords")
	_check(_panel_bbcode().contains("[hint="), "each keyword has its meaning on hover")
	await _shot("01_panel_with_keywords")
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	await _click_model(56)
	await _frames(3)
	print("confirm: ", _main.confirm_text().replace("\n", " / "))
	_check(_main.confirm_text().contains("3 attacks in a row"), "the confirmation says it makes 3 attacks")
	await _shot("02_automatic_confirm")
	_rig([HIT, INJURY_BLOOD, MISS, MISS])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var injury: RollResult = _last_result(RollRequest.Kind.INJURY)
	var tray_text: String = _main.tray().text()
	print("tray: ", tray_text)
	_check(injury != null and _sources(injury).has(&"armour_piercing"), "the injury roll had Armour Piercing")
	_check(tray_text.contains("Armour Piercing: Armour 2 → 1"), "the tray names the keyword: Armour Piercing: Armour 2 → 1")
	await _shot("03_armour_piercing_in_the_tray")
	_check(_main.next_target.active, "the next-target mode is open")
	var offered: Array[int] = _main.next_target.targets()
	print("next targets: ", offered)
	_check(offered.has(56) and offered.has(57), "56 and 57 are offered")
	_check(_main.shoot.label_text(57) == "next target" and _main.shoot.label_text(56) == "same target", "the next targets are marked (%s / %s)" % [_main.shoot.label_text(56), _main.shoot.label_text(57)])
	await _shot("04_automatic_next_targets_marked")
	await _click_model(57)
	await _idle()
	await _answer_prompts()
	await _idle()
	var second: GameEvent = _last_event(GameEvent.Kind.ATTACK_STARTED)
	_check(second != null and int(second.data["target_id"]) == 57, "the second attack switched to 57")
	await _shot("05_automatic_switched_to_57")
	_check(_main.next_target.active, "the third attack's targets are marked")
	await _click_model(56)
	await _idle()
	await _answer_prompts()
	await _idle()
	var attacks: Array[int] = []
	for event: GameEvent in _main.event_log:
		if event.kind == GameEvent.Kind.ATTACK_STARTED and event.model_id == 55:
			attacks.append(int(event.data["target_id"]))
	_check(str(attacks) == "[56, 57, 56]", "three attacks: 56, 57, 56 (%s)" % str(attacks))
	_check(not _main.next_target.active and state.resolution == null, "the Shoot is over")
	await _shot("06_automatic_chain_done")
	await _end_activation(55)
	await _pass_with(16)

	# 2. 58 shoots 59 with the Cinder Projector (FLAMETHROWER, FIRE): no
	#    attack roll; the tray shows the automatic hit, then Fire's marker.
	_look(Vector3(36.5, 0, 42.5), 0.0, deg_to_rad(58), 13.0)
	await _click_model(58)
	await _idle()
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	await _click_control(_main.hud().find_child("ShootWeapon0", true, false))
	await _frames(3)
	await _click_model(59)
	await _frames(3)
	print("flamer confirm: ", _main.confirm_text().replace("\n", " / "))
	_check(_main.confirm_text().contains("no attack roll"), "the confirmation says there is no attack roll")
	var before: int = _main.event_log.size()
	_rig([INJURY_BLOOD])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var rolled_attack: bool = false
	for i: int in range(before, _main.event_log.size()):
		var event: GameEvent = _main.event_log[i]
		if event.kind == GameEvent.Kind.ROLL_RESOLVED and event.result.request.kind == RollRequest.Kind.SUCCESS:
			rolled_attack = true
	_check(not rolled_attack, "no attack roll was made")
	_check(_last_event(GameEvent.Kind.ATTACK_AUTO_HIT) != null, "an automatic hit")
	tray_text = _main.tray().text()
	print("tray: ", tray_text)
	_check(tray_text.contains("Flamethrower: hits model 59 automatically"), "the tray shows the automatic hit")
	_check(tray_text.contains("Fire: one more blood marker"), "and Fire's extra marker")
	_check(state.get_model(59).marker_count(Markers.BLOOD) == 2, "59 has two blood markers (%d)" % state.get_model(59).marker_count(Markers.BLOOD))
	await _shot("07_flamethrower_auto_hit_in_the_tray")
	await _end_activation(58)
	await _pass_with(17)

	# 3. 60 fires its Mortar Tube (HEAVY, RELOAD, DEADLY) at 7: the
	#    activation ends after the Shoot.
	_look(Vector3(26.5, 0, 44.5), 0.0, deg_to_rad(58), 12.0)
	await _click_model(60)
	await _idle()
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	await _click_model(7)
	await _frames(3)
	_rig([MISS])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var ended: GameEvent = _last_event(GameEvent.Kind.ACTIVATION_ENDED)
	print("ended: ", ended.data if ended != null else {})
	_check(ended != null and ended.model_id == 60 and String(ended.data["reason"]).begins_with("Reload"), "Reload ended 60's activation")
	_check(state.turn.active_model_id == -1 and state.turn.has_activated(60), "60 is done")
	_check(_main.tray().text().contains("Reload"), "the tray says Reload ended it")
	await _shot("08_reload_ends_the_activation")
	await _pass_with(18)

	# 4. 61 (in melee with 62) shoots its Spur Pistol (PISTOL) at 62: no
	#    shooting-into-melee d6.
	_look(Vector3(3, 0, 34.5), 0.0, deg_to_rad(58), 9.0)
	await _click_model(61)
	await _idle()
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	_check(_main.shoot.active, "a model in melee may open shoot mode with a pistol")
	await _click_model(62)
	await _frames(3)
	print("pistol label: ", _main.shoot.label_text(62))
	await _shot("09_pistol_in_melee_target")
	before = _main.event_log.size()
	_rig([HIT, INJURY_BLOOD])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var into: bool = false
	for i: int in range(before, _main.event_log.size()):
		if _main.event_log[i].kind == GameEvent.Kind.SHOT_INTO_MELEE:
			into = true
	_check(not into, "no shooting-into-melee d6")
	var shot: RollResult = _last_result(RollRequest.Kind.SUCCESS)
	_check(shot != null and shot.request.target_id == 62 and shot.request.actor_id == 61, "61 shot 62")
	_check(state.get_model(62).marker_count(Markers.BLOOD) == 1, "62 took a blood marker")
	await _shot("10_pistol_shot_in_melee")
	await _end_activation(61)
	await _pass_with(19)

	# 5. 63 (STRONG) fights 64 and 65: the Reaping Axe (CLEAVE 2, two-handed)
	#    first, both its attacks main-hand, then the flail off-hand.
	_look(Vector3(7.5, 0, 34), 0.0, deg_to_rad(58), 9.0)
	await _click_model(63)
	await _idle()
	await _click_control(_main.hud().find_child("Action_fight", true, false))
	await _frames(3)
	print("fight: ", _main.confirm_text().replace("\n", " / "))
	_check(_main.confirm_text().contains("Reaping Axe") and _main.confirm_text().contains("2 attacks"), "the fight lists the axe's two attacks")
	await _shot("11_cleave_fight_summary")
	_rig([MISS, MISS, MISS])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	_check(state.pending != null and state.pending.kind == PendingDecision.Kind.ATTACK_CHOICE, "the first attack's target is asked")
	await _shot("12_cleave_first_target")
	await _click_control(_main.hud().find_child("Attack0_64", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	await _click_control(_main.hud().find_child("Attack0_65", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	await _shot("13_cleave_second_attack")
	await _click_control(_main.hud().find_child("Attack1_64", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var fights: Array[GameEvent] = []
	for event: GameEvent in _main.event_log:
		if event.kind == GameEvent.Kind.ATTACK_STARTED and event.model_id == 63:
			fights.append(event)
	_check(fights.size() == 3, "three attacks (%d)" % fights.size())
	if fights.size() == 3:
		_check(int(fights[0].data["slot"]) == 0 and int(fights[1].data["slot"]) == 0, "two with the axe")
		_check(int(fights[0].data["target_id"]) == 64 and int(fights[1].data["target_id"]) == 65, "against 64, then 65")
		_check(not fights[1].data["off_hand"], "the axe's second attack is main-hand")
		_check(int(fights[2].data["slot"]) == 1 and fights[2].data["off_hand"], "the flail is off-hand")
	print("tray: ", _main.tray().text())
	_check(_main.tray().text().contains("Off-hand attack"), "the tray shows the off-hand -1")
	await _shot("14_cleave_done_flail_off_hand")

	print("capture_keywords: %d failed checks" % _failures)
	quit(1 if _failures > 0 else 0)


func _sources(result: RollResult) -> Array[StringName]:
	var sources: Array[StringName] = []
	for modifier: RollModifier in result.modifiers:
		sources.append(modifier.source)
	return sources


func _panel_bbcode() -> String:
	var labels: Array[Node] = _main.hud().find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)
	return (labels[1] as RichTextLabel).text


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
