extends SceneTree
## Checks for brief 011 (units, items and abilities), played through the
## game's own input and saved as screenshots: selection, the action buttons
## (Aim, Shoot, Dash, Move), clicking targets and the confirmation panel are
## real mouse clicks pushed into the window; only the dice are rigged.
##
## Needs the private data (data/private/, gitignored): the table's private
## models are the real units. Without it the tool says so and fails. It names
## no real unit, item or number itself: what it expects is read from the data.
##
## Run with a rendering driver (not --headless):
##   Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1600x900 -s tools/capture_units.gd -- <output folder>
##
## Model ids as in data/tables/height_test_table.json (private models last):
## 83 aims and shoots 84; 84 (an enemy with an AUTOMATIC PISTOL and a shield)
## Dashes; 85 (REGENERATE with Blessed Stigmata, 2 blood markers) moves and
## climbs the 4" tower.

const AIM_SUCCESS: Array = [4, 2, true, 7, 11]
const AGILE_SUCCESS: Array = [3, 2, true, 7, 11]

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
	for id: int in [83, 84, 85]:
		var model: ModelState = state.get_model(id)
		if model == null or model.unit == null or not state.rules.units.is_private(model.unit.id):
			print("capture_units: model %d is not a private unit; is data/private/ there?" % id)
			quit(1)
			return
	await _click_control(_main.hud().find_child("First0", true, false))
	await _idle()

	# 0. The panel of each real unit (ruling 14).
	_look(Vector3(30, 0, 26.5), PI, deg_to_rad(55), 14.0)
	for id: int in [83, 84, 85]:
		await _click_model(id)
		await _frames(3)
		var model: ModelState = state.get_model(id)
		print("panel %d: %s | %s" % [id, _panel_title(), _panel_text().replace("\n", " / ")])
		_check(_panel_title().contains(model.unit_name()), "panel %d shows its unit's name" % id)
		var armour: String = "Armour %s" % Hud.armour_text(model, state.rules.items)
		_check(_panel_text().contains(armour), "panel %d shows '%s'" % [id, armour])
		for ability: Ability in model.abilities:
			_check(_panel_text().contains(ability.label) and _panel_bbcode().contains("[hint=\"%s" % ability.meaning.left(12)), "panel %d lists %s with its rule on hover" % [id, ability.label])
		for tag: String in model.unit.factions + PackedStringArray([model.unit.rank]):
			_check(_panel_text().contains(tag), "panel %d shows the keyword %s" % [id, tag])
		for item_id: StringName in model.weapons + model.equipment:
			_check(_panel_text().contains(state.rules.items.get_item(item_id).name + ":"), "panel %d lists %s" % [id, item_id])
		var aim: Button = _main.hud().find_child("Action_aim", true, false) as Button
		_check(aim != null and aim.visible == model.has_ability(&"aim"), "the Aim button only for a model with Aim (%d)" % id)
		await _shot("0%d_panel_model_%d" % [[83, 84, 85].find(id) + 1, id])

	# 1. 83 aims (risky, +2 dice), then shoots 84: the shot has Aim's +2 (a
	#    miss, so the attack roll stays in the tray).
	await _click_model(83)
	await _frames(3)
	_rig([AIM_SUCCESS])
	await _click_control(_main.hud().find_child("Action_aim", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var aim_roll: RollResult = _last_result(RollRequest.Kind.SUCCESS)
	print("tray: ", _main.tray().text())
	_check(aim_roll != null and aim_roll.request.action_id == &"aim" and aim_roll.request.risky, "a risky Aim roll")
	_check(aim_roll != null and _dice_of(aim_roll, &"aim") == 2, "with +2 dice from Aim")
	_check(aim_roll != null and aim_roll.is_success() and state.turn.has_effect(&"aim"), "it succeeded: Aim is in effect")
	_check(_main.tray().text().contains("Aim: +2 dice on its ranged attacks this activation"), "the tray says so")
	await _shot("04_aim_roll")
	await _click_control(_main.hud().find_child("Action_shoot", true, false))
	await _frames(3)
	await _click_model(84)
	await _frames(3)
	print("confirm: ", _main.confirm_text().replace("\n", " / "))
	_check(_main.confirm_text().contains("Aim"), "the shot preview lists Aim")
	_rig([[2 + 2 + state.get_model(83).ranged, 2, true, 2, 6]])
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var shot: RollResult = _last_success_against(84)
	print("tray: ", _main.tray().text())
	_check(shot != null and _dice_of(shot, &"aim") == 2, "the shot had Aim +2")
	_check(_main.tray().text().contains("Aim"), "Aim in the tray")
	await _shot("05_shot_with_aim")
	await _end_activation(83)
	_check(not state.turn.has_effect(&"aim"), "Aim ends with the activation")

	# 2. 84 Dashes: Agile +1 die on the Dash roll.
	_look(Vector3(35, 0, 28.5), PI, deg_to_rad(55), 12.0)
	await _click_model(84)
	await _frames(3)
	_rig([AGILE_SUCCESS])
	await _click_control(_main.hud().find_child("Action_dash", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var dash: RollResult = _last_result(RollRequest.Kind.SUCCESS)
	print("tray: ", _main.tray().text())
	_check(dash != null and dash.request.action_id == &"dash" and _dice_of(dash, &"agile") == 1, "the Dash roll had Agile +1")
	_check(_main.tray().text().contains("Agile"), "Agile in the tray")
	await _reach()
	await _shot("06_dash_with_agile")
	await _end_activation(84)

	# 3. 85 (2 blood markers) moves: REGENERATE removes one at once, Blessed
	#    Stigmata gives a blessing marker for it; then it climbs the tower.
	_look(Vector3(25, 2, 26), PI * 0.75, deg_to_rad(50), 11.0)
	var nun: ModelState = state.get_model(85)
	var regenerate: int = int(nun.keyword_entry(&"regenerate").value)
	var removed: int = mini(regenerate, nun.marker_count(Markers.BLOOD))
	var blood_before: int = nun.marker_count(Markers.BLOOD)
	await _click_model(85)
	await _frames(3)
	await _click_control(_main.hud().find_child("Action_move", true, false))
	await _idle()
	print("tray: ", _main.tray().text())
	_check(nun.marker_count(Markers.BLOOD) == blood_before - removed, "REGENERATE removed %d, with no prompt" % removed)
	_check(nun.marker_count(Markers.BLESSING) == removed, "Blessed Stigmata: %d blessing marker" % removed)
	_check(_main.tray().text().contains("Regenerate") and _main.tray().text().contains("Blessed Stigmata"), "both in the tray")
	await _reach()
	await _shot("07_regenerate_with_blessed_stigmata")
	_check(_main.move.is_reach_ready(), "85's movement area is shown")
	_rig([AGILE_SUCCESS])
	await _click_world(Vector3(23.8, 4, 26))
	await _frames(4)
	print("confirm: ", _main.confirm_text().replace("\n", " / "))
	_check(_main.confirm_text().contains("needs rolls"), "the climb asks for confirmation")
	await _click_control(_main.find_child("ConfirmMoveButton", true, false))
	await _idle()
	await _answer_prompts()
	await _idle()
	var climb: RollResult = _last_result(RollRequest.Kind.SUCCESS)
	print("tray: ", _main.tray().text())
	_check(climb != null and climb.request.context.get(MoveExecution.MOVE_ROLL, &"") == &"climb", "a climb roll")
	_check(climb != null and _dice_of(climb, &"agile") == 1, "with Agile +1")
	_check(nun.position.y > 3.9, "85 is on the tower")
	await _shot("08_climb_with_agile")

	print("capture_units: %d failed checks" % _failures)
	quit(1 if _failures > 0 else 0)


func _dice_of(result: RollResult, source: StringName) -> int:
	for modifier: RollModifier in result.modifiers:
		if modifier.source == source:
			return modifier.dice
	return 0


func _panel_title() -> String:
	var labels: Array[Node] = _main.hud().find_child("ModelPanel", true, false).find_children("*", "RichTextLabel", true, false)
	return (labels[0] as RichTextLabel).get_parsed_text()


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


func _last_success_against(target_id: int) -> RollResult:
	for i: int in range(_main.event_log.size() - 1, -1, -1):
		var event: GameEvent = _main.event_log[i]
		if event.kind == GameEvent.Kind.ROLL_RESOLVED and event.result.request.kind == RollRequest.Kind.SUCCESS and event.result.request.target_id == target_id:
			return event.result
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
