extends GutTest
## Brief 012, ruling 4: objective control, and 2 VP per objective at the
## end of each turn.

const R32: float = 0.62992126

var state: GameState
var chapel: PackedInt32Array


## The Claim No Man's Land table with no match, to place models freely.
func before_each() -> void:
	state = GameState.new(1)
	var scenario: Scenario = MatchHelper.scenario(MatchHelper.CLAIM)
	var map: GameMap = MatchHelper.map()
	for command: Command in map.commands():
		assert_eq(state.execute(command), "")
	chapel = PackedInt32Array()
	for index: int in GameMap.objective_indices(map.terrain_entries(), scenario.objectives[0].at):
		chapel.append(state.terrain[index].id)


func _place(player: int, at: Vector3) -> int:
	var command: PlaceModelCommand = PlaceModelCommand.for_unit(player, at, &"drill_trooper", [&"bolt_carbine", &"hook_blade"] as Array[StringName])
	assert_eq(state.execute(command), "", "placing at %s" % at)
	return command.placed_model_id


## On the chapel's floor (its top is 0.25").
func _on(player: int, x: float) -> int:
	return _place(player, Vector3(x, 0.25, 23))


## Beside the chapel's west edge, with the base's edge `gap` from it.
func _near(player: int, z: float, gap: float = 0.8) -> int:
	return _place(player, Vector3(21.0 - gap - R32, 0, z))


func test_nobody_near_controls_nothing() -> void:
	assert_eq(Objectives.controller(state, chapel), -1)


func test_more_models_within_an_inch_controls() -> void:
	_near(0, 22)
	_near(0, 24)
	_near(1, 26)
	assert_eq(Objectives.controller(state, chapel), 0)
	var counts: Dictionary = Objectives.count(state, chapel)
	assert_eq(counts["near"], [2, 1])
	assert_eq(counts["on"], [0, 0])


func test_just_over_an_inch_away_does_not_count() -> void:
	_near(0, 22, 1.05)
	assert_eq(Objectives.controller(state, chapel), -1)
	_near(1, 26, 0.95)
	assert_eq(Objectives.controller(state, chapel), 1)


func test_a_tie_controls_nothing() -> void:
	_near(0, 22)
	_near(1, 26)
	assert_eq(Objectives.controller(state, chapel), -1)


func test_only_one_player_on_the_piece_controls_it() -> void:
	_on(0, 23)
	_near(1, 22)
	_near(1, 24)
	_near(1, 26)
	assert_eq(Objectives.controller(state, chapel), 0, "on the piece beats more models within 1\"")
	assert_true(Objectives.is_on(state, state.get_model(1), chapel))


func test_both_on_the_piece_more_models_controls() -> void:
	_on(0, 23)
	_on(1, 25)
	_near(1, 22)
	assert_eq(Objectives.controller(state, chapel), 1, "both on it: the count decides")


func test_down_counts_out_of_action_does_not() -> void:
	var down: int = _near(0, 22)
	var out: int = _near(0, 24)
	_near(1, 26)
	assert_eq(state.execute(SetDownOverride.new(down, true)), "")
	assert_eq(Objectives.controller(state, chapel), 0, "Down models count")
	state.get_model(out).out_of_action = true
	assert_eq(Objectives.controller(state, chapel), -1, "Out of Action models do not")


func test_within_an_inch_is_measured_in_3d() -> void:
	var high: ModelState = ModelState.new(99, 0, Vector3(24, 5, 24), 32)
	var piece: TerrainPiece = state.terrain[0]
	assert_almost_eq(Objectives.gap(high, piece), 5.0 - 0.25, 0.001, "straight above the floor: the vertical gap")
	var beside: ModelState = ModelState.new(98, 0, Vector3(21.0 - R32 - 0.5, 0, 24), 32)
	assert_almost_eq(Objectives.gap(beside, piece), 0.5, 0.001)
	var turned: TerrainPiece = state.terrain[11]
	assert_eq(turned.rotation, 0.0)
	var corner: ModelState = ModelState.new(97, 0, Vector3(27 + 1 + 3 * cos(PI / 4), 0, 6 + 2 + 3 * sin(PI / 4)), 32)
	assert_almost_eq(Objectives.gap(corner, turned), 3.0 - R32, 0.001, "edge to the footprint's corner")


func test_two_vp_per_objective_at_the_end_of_each_turn() -> void:
	var match_state: GameState = MatchHelper.start(MatchHelper.CLAIM,
		MatchHelper.warband(["drill_trooper", "drill_trooper", "drill_trooper"]), MatchHelper.warband(["drill_trooper", "drill_trooper", "drill_trooper"]), 2)
	MatchHelper.deploy(match_state)
	var mine: Array[int] = MatchHelper.ids_of(match_state, 0)
	var theirs: Array[int] = MatchHelper.ids_of(match_state, 1)
	# Set the models down where the test wants them (as a manual move would).
	match_state.get_model(mine[0]).position = Vector3(24, 0.25, 23)
	match_state.get_model(mine[1]).position = Vector3(18, 0, 6)
	match_state.get_model(theirs[0]).position = Vector3(30, 0, 38.8 - R32)
	MatchHelper.choose_first(match_state, 0)
	MatchHelper.end_turn(match_state)
	var log: Array[Dictionary] = match_state.match_state.vp_log
	assert_eq(log.size(), 3, "chapel and graveyard for player 1, farmhouse for player 2")
	assert_eq(match_state.match_state.vp, [4, 2] as Array[int])
	for entry: Dictionary in log:
		assert_eq(int(entry["amount"]), 2)
		assert_eq(entry["source"], &"objective_control")
		assert_eq(int(entry["turn"]), 1)
	MatchHelper.end_turn(match_state)
	assert_eq(match_state.match_state.vp, [8, 4] as Array[int], "again at the end of turn 2")
