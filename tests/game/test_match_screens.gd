extends GutTest
## Brief 012: the start screen, deployment on the table, the match panel,
## the morale prompt and the end screen, through main.gd's seams.

const PAIR: String = "res://data/warbands/skirmish_pair.json"

var main: Node3D


func _start(scenario: String = MatchHelper.DUMMY, seed_value: int = 5) -> void:
	main = load("res://game/main.tscn").instantiate()
	main.include_private = false
	main.match_config = {"scenario": scenario, "map": "res://data/maps/no_mans_land.json", "warbands": PackedStringArray([PAIR, PAIR]), "seed": seed_value}
	add_child_autoqfree(main)


func _idle() -> void:
	for i: int in 400:
		if not main.is_busy():
			return
		main.tray().skip()
		await get_tree().process_frame


func test_the_start_screen_lists_scenarios_and_warbands() -> void:
	var screen: StartScreen = load(StartScreen.START_SCENE).instantiate()
	add_child_autoqfree(screen)
	assert_true(screen.scenario_paths.has(MatchHelper.CLAIM))
	assert_true(screen.scenario_paths.has(MatchHelper.DUMMY))
	assert_eq(screen.scenario_paths[screen.scenario_pick], MatchHelper.CLAIM, "Claim No Man's Land picked first")
	for path: String in Warband.files(Warband.FOLDER, ""):
		assert_true(screen.warband_paths.has(path), path)
	assert_not_null(screen.find_child("TestTableButton", true, false), "the sandbox stays reachable")
	assert_not_null(screen.find_child("NewGameButton", true, false))
	screen.show_setup()
	(screen.find_child("Scenario%d" % screen.scenario_paths.find(MatchHelper.DUMMY), true, false) as Button).pressed.emit()
	(screen.find_child("Warband1_0", true, false) as Button).pressed.emit()
	var config: Dictionary = screen.config()
	assert_eq(config["scenario"], MatchHelper.DUMMY)
	assert_eq(config["map"], "res://data/maps/no_mans_land.json", "the map made for Claim No Man's Land picked first")
	assert_true(screen.map_paths.has("res://data/maps/trench_yard.json"), "maps are listed")
	assert_eq((config["warbands"] as PackedStringArray)[1], screen.warband_paths[0])
	assert_typeof(config["seed"], TYPE_INT)


func test_the_main_menu_buttons_open_their_pages() -> void:
	var screen: StartScreen = load(StartScreen.START_SCENE).instantiate()
	var opened: Array[String] = []
	screen.swap_hook = func(scene: Node) -> void:
		opened.append(scene.scene_file_path if scene != null else "quit")
		if scene != null:
			scene.free()
	add_child_autoqfree(screen)
	var press: Callable = func(button_name: String) -> void:
		(screen.find_child(button_name, true, false) as Button).pressed.emit()
	press.call("PlayButton")
	assert_true((screen.find_child("NewGameButton", true, false) as Button).is_visible_in_tree(), "PLAY: the game entries")
	assert_true((screen.find_child("LoadButton", true, false) as Button).is_visible_in_tree())
	screen.show_page(screen.find_child("MainPage", true, false))
	press.call("RulesButton")
	assert_true(screen.find_child("RulesPage", true, false).visible, "RULES COMPENDIUM: the placeholder page")
	screen.show_page(screen.find_child("MainPage", true, false))
	press.call("OptionsButton")
	assert_true((screen.find_child("TestTableButton", true, false) as Button).is_visible_in_tree(), "OPTIONS: the tools")
	assert_true((screen.find_child("FittingRoomButton", true, false) as Button).is_visible_in_tree())
	press.call("WarbandsButton")
	press.call("QuitButton")
	assert_eq(opened, [StartScreen.BUILDER_SCENE, "quit"] as Array[String], "WARBAND BUILDER, then EXIT")


func test_deployment_on_the_table() -> void:
	_start()
	var state: GameState = main.state
	assert_eq(main.setup_errors, PackedStringArray())
	assert_not_null(state.match_state)
	assert_eq(state.models.size(), 0)
	# Equal numbers: the roll-off first (the HUD's turn prompt).
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_OFF)
	assert_true(main.hud().press("RollOffButton"))
	await _idle()
	assert_eq(state.pending.kind, PendingDecision.Kind.DEPLOY)
	assert_true(main.deploy.active, "the deploy mode while a model is to be placed")
	assert_true(main.match_hud().text().contains("Deployment"))
	var player: int = state.pending.player
	var list: Node = main.match_hud().find_child("DeployList", true, false)
	assert_eq(list.get_child_count(), 1, "the field captain; the infiltrator waits for the late stage")
	var spot: Vector3 = MatchHelper.WEST[0] if player == 0 else MatchHelper.EAST[0]
	assert_eq(main.deploy.spot_error(player, 0, spot), "")
	assert_true(main.deploy.spot_error(player, 0, Vector3(24, 0, 2)).contains("wholly within"))
	assert_eq(main.session().send(DeployModelCommand.new(player, 0, spot)), "")
	await _idle()
	assert_true(main.has_node("Models/Model1"), "a view for the placed model")
	assert_eq(main.session().sender.undo(), "")
	await _idle()
	await get_tree().process_frame
	assert_false(main.session().views.has(1), "undo takes the model and its view back")
	assert_eq(state.pending.player, player)


func test_the_zone_pick_and_the_match_panel() -> void:
	_start(MatchHelper.CLAIM)
	var state: GameState = main.state
	assert_true(main.hud().press("RollOffButton"))
	await _idle()
	while state.pending.kind == PendingDecision.Kind.ROLL_OFF:
		assert_true(main.hud().press("RollOffButton"))
		await _idle()
	assert_eq(state.pending.kind, PendingDecision.Kind.CHOOSE_ZONE)
	assert_true(main.match_hud().prompt_text().contains("pick your deployment zone"))
	var picker: int = state.pending.player
	(main.match_hud().find_child("Zone1", true, false) as Button).pressed.emit()
	await _idle()
	assert_eq(state.match_state.zones[picker], 1)
	var text: String = main.match_hud().text()
	assert_true(text.contains("Claim No Man's Land"), text)
	assert_true(text.contains("Ruined chapel"), text)
	assert_true(text.contains("Hold Your Ground"), text)
	assert_true(text.contains("0 VP"), text)


func test_the_morale_prompt_and_the_end_screen() -> void:
	_start()
	var state: GameState = main.state
	MatchHelper.deploy(state, [MatchHelper.WEST.slice(0, 1) + [Vector3(15.5, 0, 33.5)], MatchHelper.EAST.slice(0, 1) + [Vector3(27.5, 0, 14.5)]])
	main.session().refresh_all()
	assert_eq(state.turn.turn, 1)
	assert_false(main.deploy.active)
	MatchHelper.choose_first(state, 0)
	var mine: Array[int] = MatchHelper.ids_of(state, 0)
	var theirs: Array[int] = MatchHelper.ids_of(state, 1)
	MatchHelper.run(state, EndActivationCommand.new(0, mine[0]))
	MatchHelper.run(state, EndActivationCommand.new(1, theirs[0]))
	MatchHelper.run(state, EndActivationCommand.new(0, mine[1]))
	MatchHelper.run(state, SetDownOverride.new(mine[0], true))
	state.dice = AttackHelper.LoadedDice.new([1, 1, 1])
	assert_eq(main.session().send(EndActivationCommand.new(1, theirs[1])), "")
	await _idle()
	assert_eq(state.pending.kind, PendingDecision.Kind.MORALE_CHOICE)
	assert_true(main.match_hud().prompt_text().contains("Shaken"))
	assert_true(main.tray().text().contains("Morale check"), main.tray().text())
	(main.match_hud().find_child("MoraleShaken", true, false) as Button).pressed.emit()
	await _idle()
	assert_true(Morale.is_shaken(state, 0))
	assert_true(main.match_hud().text().contains("Shaken"))
	assert_true(main.hud().find_child("Status", true, false) != null)
	for i: int in 3:
		MatchHelper.end_turn(state)
		if state.match_state.is_finished():
			break
	main.session().refresh_all()
	assert_true(state.match_state.is_finished())
	assert_true(main.end_screen().visible, "the end screen")
	assert_true(main.end_screen().text().contains("VP"), main.end_screen().text())
	assert_not_null(main.end_screen().find_child("NewGameButton", true, false))
	assert_not_null(main.end_screen().find_child("QuitButton", true, false))
	(main.end_screen().find_child("EndUndoButton", true, false) as Button).pressed.emit()
	await _idle()
	assert_false(main.end_screen().visible, "undo leaves the finished game")
