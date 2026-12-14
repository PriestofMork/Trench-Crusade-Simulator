extends GutTest
## Brief 015: commands as plain data, the state hash and the match record.


## One sample of every command type.
func _samples() -> Array[Command]:
	var place: PlaceModelCommand = PlaceModelCommand.for_unit(1, Vector3(1.5, 0, 2.25), &"drill_trooper", [&"bolt_carbine"] as Array[StringName])
	place.markers = {&"blood": 2}
	var terrain: PlaceTerrainCommand = PlaceTerrainCommand.new(Vector2(3, 4), Vector3(2, 1.5, 3), 0.7, 0.5, TerrainPiece.Tag.LADDER, TerrainPiece.Shape.RAMP, false)
	terrain.cover_max_base_mm = 40
	var a: Warband = MatchHelper.warband(["drill_trooper"])
	var b: Warband = MatchHelper.warband(["field_captain"], "Other")
	return [
		BeginActionCommand.new(0, 3, &"charge", 7, true, Transitions.DescentMode.CLIMB_DOWN, 1),
		ShootPointCommand.new(1, 4, Vector3(10.125, 0.5, 20.0 / 3.0), 2),
		ChooseAttackCommand.new(0, 1, 9),
		ChooseAttackOrderCommand.new(1, [4, 2, 6] as Array[int]),
		ChooseContactCommand.new(0, 3),
		ChooseFirstPlayerCommand.new(1, 0),
		ChooseOptionCommand.new(0, 2),
		ChooseZoneCommand.new(1, 1),
		DeclineMoveCommand.new(0),
		DeployModelCommand.new(1, 2, Vector3(45, 0, 4.5)),
		EndActivationCommand.new(0, 5),
		MoraleChoiceCommand.new(1, true),
		LineMoveCommand.new(0, Vector2(0.6, -0.8), 4.5),
		MoveCommand.new(0, 2, [Vector3(1, 0, 1), Vector3(2.0 / 7.0, 1.5, 3)] as Array[Vector3], Transitions.DescentMode.CLIMB_DOWN),
		place,
		PlaceDeployableCommand.new(1, Vector3(3, 0, 4.5)),
		terrain,
		RollChoiceCommand.new(1, 0, [1, 0, 2] as Array[int]),
		RollOffCommand.new(0),
		ScatterCommand.new(0, Vector3(5, 0, 6.5)),
		SetGroundCommand.new(Ground.make(2.0, 2.0, PackedFloat32Array())),
		SetupMatchCommand.new(MatchHelper.scenario(MatchHelper.CLAIM), MatchHelper.map(), [a, b] as Array[Warband]),
		StartGameCommand.new(),
		DownResultOverride.new(3),
		SetDownOverride.new(2, true),
		SetMarkersOverride.new(1, &"blessing", 4),
		SetWarbandFlagOverride.new(1, &"all_success_rolls_risky", true),
		RollScenarioPartCommand.new(0, "deeds"),
		PickScenarioPartCommand.new(0, "deed2", "reaper"),
		ConfirmScenarioCommand.new(1, {"deployment": "tunnels", "battlefield": "trench_lines", "victory": "take_and_hold", "deeds": ["reaper", "no_escape", "fickle_luck", "sharpshooter"]}),
		PlaceMarkerCommand.new(1, 20.5, 30.25),
		SetGroupsCommand.new(0, [3, 1] as Array[int]),
		ActivateReserveCommand.new(1, 4),
		PlaceReserveCommand.new(0, Vector3(28, 0, 19.5)),
		EndTurnCommand.new(1),
	]


static func _json(data: Variant) -> String:
	return JSON.stringify(data, "", true, true)


func test_every_command_type_round_trips_through_json() -> void:
	var seen: Dictionary = {}
	for command: Command in _samples():
		var data: Dictionary = command.to_data()
		seen[data["type"]] = true
		var errors: PackedStringArray = PackedStringArray()
		var back: Command = CommandData.from_data(JSON.parse_string(_json(data)), errors)
		assert_eq(errors, PackedStringArray(), data["type"])
		assert_not_null(back, data["type"])
		if back != null:
			assert_eq(back.get_script(), command.get_script(), data["type"])
			assert_eq(_json(back.to_data()), _json(data), data["type"])
	assert_eq(seen.size(), CommandData.types().size(), "a sample of every type")


func test_bad_command_data_is_refused() -> void:
	for bad: Variant in [
		"move", {"type": "teleport"}, {"type": "move", "player": 0, "model_id": 1},
		{"type": "end_activation", "player": 0, "model_id": 1.5},
		{"type": "end_activation", "player": 2, "model_id": 1},
		{"type": "scatter", "player": 0, "point": [1, "x", 2]},
		{"type": "setup_match", "scenario": "../../secret", "warbands": [{}, {}]},
	]:
		var errors: PackedStringArray = PackedStringArray()
		assert_null(CommandData.from_data(bad, errors), str(bad))
		assert_eq(errors.size(), 1, str(bad))


func test_a_saved_match_loads_with_the_same_hash() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["field_captain", "drill_trooper"]), MatchHelper.warband(["field_captain", "drill_trooper"]), 5)
	MatchHelper.deploy(state)
	MatchHelper.choose_first(state, 0)
	var model: ModelState = state.get_model(MatchHelper.ids_of(state, state.turn.player_to_act)[0])
	MatchHelper.run(state, BeginActionCommand.new(model.player, model.id, &"dash"))
	AttackHelper.spend_nothing(state)
	var text: String = _json(MatchRecord.of(state))
	var errors: PackedStringArray = PackedStringArray()
	var loaded: GameState = MatchRecord.build(JSON.parse_string(text), errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(StateHash.of(loaded), StateHash.of(state))
	state.undo()
	assert_ne(StateHash.of(loaded), StateHash.of(state), "a different state hashes differently")


func test_a_record_with_a_set_up_command_in_its_list_is_refused() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY, MatchHelper.warband(["drill_trooper"]), MatchHelper.warband(["drill_trooper"]))
	var record: Dictionary = MatchRecord.of(state)
	record["commands"] = [StartGameCommand.new().to_data()]
	var errors: PackedStringArray = PackedStringArray()
	assert_null(MatchRecord.build(JSON.parse_string(_json(record)), errors))
	assert_string_contains(errors[0], "set-up only")


func test_fresh_seeds_differ() -> void:
	assert_ne(Dice.fresh_seed(), Dice.fresh_seed())
