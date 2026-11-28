extends GutTest
## Brief 012, rulings 5 to 7 and 11: deployment.

const INFILTRATOR_SPOTS: Array[Vector3] = [Vector3(15.5, 0, 33.5), Vector3(27.5, 0, 14.5)]


func _deployers(state: GameState, count: int) -> Array[int]:
	var order: Array[int] = []
	var used: Array[int] = [0, 0]
	for i: int in count:
		var pending: PendingDecision = state.pending
		if pending.kind == PendingDecision.Kind.ROLL_OFF:
			MatchHelper.run(state, RollOffCommand.new(0))
			pending = state.pending
		assert_eq(pending.kind, PendingDecision.Kind.DEPLOY)
		var player: int = pending.player
		order.append(player)
		var spots: Array[Vector3] = MatchHelper.WEST if player == 0 else MatchHelper.EAST
		MatchHelper.run(state, DeployModelCommand.new(player, state.match_state.stage_entries(player)[0], spots[used[player]]))
		used[player] += 1
	return order


func test_more_models_places_first_then_they_alternate() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["drill_trooper", "drill_trooper"]), MatchHelper.warband(["drill_trooper", "drill_trooper", "drill_trooper"]))
	assert_eq(state.match_state.zones, [0, 1] as Array[int], "the dummy scenario: player 1 West, player 2 East")
	assert_eq(state.pending.kind, PendingDecision.Kind.DEPLOY, "no roll-off: player 2 has more models")
	assert_eq(state.pending.player, 1)
	assert_eq(_deployers(state, 5), [1, 0, 1, 0, 1] as Array[int])
	assert_true(state.match_state.phase == MatchState.Phase.PLAY, "every model placed: the game starts")
	assert_eq(state.turn.turn, 1)
	assert_not_null(state.pending, "turn 1 begins with the first-player decision")


func test_one_side_done_the_other_places_the_rest() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["drill_trooper", "drill_trooper", "drill_trooper", "drill_trooper"]), MatchHelper.warband(["drill_trooper"]))
	assert_eq(_deployers(state, 5), [0, 1, 0, 0, 0] as Array[int])
	assert_eq(state.turn.turn, 1)


func test_equal_numbers_roll_off_and_the_winner_places_first() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["drill_trooper", "drill_trooper"]), MatchHelper.warband(["drill_trooper", "drill_trooper"]), 7)
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_OFF)
	assert_true(state.pending.prompt.contains("places the first model"))
	var result: CommandResult = MatchHelper.run(state, RollOffCommand.new(1))
	var rolls: Array[GameEvent] = MatchHelper.of_kind(result.events, GameEvent.Kind.ROLL_RESOLVED)
	var winner: int = rolls[rolls.size() - 1].result.winner
	assert_ne(winner, -1)
	assert_eq(state.pending.kind, PendingDecision.Kind.DEPLOY)
	assert_eq(state.pending.player, winner, "the roll-off winner places first")
	assert_eq(MatchHelper.of_kind(result.events, GameEvent.Kind.DEPLOYMENT_ORDER).size(), 1)


func test_a_drawn_roll_off_is_rolled_again() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["drill_trooper"]), MatchHelper.warband(["drill_trooper"]))
	state.dice = AttackHelper.LoadedDice.new([3, 3, 2, 5])
	MatchHelper.run(state, RollOffCommand.new(0))
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_OFF, "drawn: again")
	assert_true(state.pending.prompt.contains("places the first model"), "still about deployment")
	MatchHelper.run(state, RollOffCommand.new(0))
	assert_eq(state.pending.kind, PendingDecision.Kind.DEPLOY)
	assert_eq(state.pending.player, 1, "5 beats 2")


func test_models_go_wholly_within_their_own_zone_where_they_can_stop() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["drill_trooper", "drill_trooper"]), MatchHelper.warband(["drill_trooper"]))
	assert_eq(state.pending.player, 0)
	var zone_error: String = state.execute(DeployModelCommand.new(0, 0, Vector3(45, 0, 10)))
	assert_true(zone_error.contains("wholly within your deployment zone (West)"), zone_error)
	var edge: String = state.execute(DeployModelCommand.new(0, 0, Vector3(11.8, 0, 10)))
	assert_true(edge.contains("wholly within"), "the base crosses the zone's edge: %s" % edge)
	var crate: String = state.execute(DeployModelCommand.new(0, 0, Vector3(5, 0, 24)))
	assert_true(crate.contains("could end a move"), "inside the crate: %s" % crate)
	assert_eq(state.execute(DeployModelCommand.new(0, 0, Vector3(5, 1, 24))), "", "on top of the crate is fine")
	var overlap: String = state.execute(DeployModelCommand.new(1, 0, Vector3(45, 0, 10)))
	assert_eq(overlap, "", "player 2's go")
	var turn_error: String = state.execute(DeployModelCommand.new(1, 0, Vector3(45, 0, 20)))
	assert_true(turn_error.contains("player 1's, not player 2's"), turn_error)
	var on_other: String = state.execute(DeployModelCommand.new(0, 1, Vector3(5.5, 1, 24)))
	assert_true(on_other.contains("overlap model"), on_other)
	var placed_again: String = state.execute(DeployModelCommand.new(0, 0, Vector3(3, 0, 3)))
	assert_true(placed_again.contains("not one of the models to place"), placed_again)


func test_infiltrators_are_placed_last_out_of_sight_and_8_inches_away() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["field_captain", "trench_infiltrator", "drill_trooper"]),
		MatchHelper.warband(["field_captain", "drill_trooper", "trench_infiltrator"]))
	var m: MatchState = state.match_state
	assert_eq(m.late[0], [1], "player 1's infiltrator waits")
	assert_eq(m.late[1], [2])
	assert_eq(_deployers(state, 4).size(), 4)
	assert_true(m.late_stage, "the normal models are all placed")
	var last: int = m.last_placer
	assert_eq(state.pending.player, 1 - last, "the player who did not place the last model starts")
	var player: int = state.pending.player
	var entry: int = m.late[player][0]
	var spot: Vector3 = INFILTRATOR_SPOTS[player]
	# Not limited to the zone, but in sight of an enemy, or within 8": refused.
	var seen: String = state.execute(DeployModelCommand.new(player, entry, Vector3(24, 0, 2) if player == 0 else Vector3(24, 0, 46)))
	assert_true(seen.contains("can see this spot"), seen)
	var close: String = state.execute(DeployModelCommand.new(player, entry, Vector3(38, 0, 4) if player == 0 else Vector3(10, 0, 4)))
	assert_true(close.contains("at least 8\""), close)
	var stand: String = state.execute(DeployModelCommand.new(player, entry, Vector3(24, 0, 24)))
	assert_ne(stand, "", "inside the chapel's floor is not a place it can stop: %s" % stand)
	assert_eq(state.execute(DeployModelCommand.new(player, entry, spot)), "")
	var other: int = 1 - player
	assert_eq(state.pending.player, other, "alternating")
	assert_eq(state.execute(DeployModelCommand.new(other, m.late[other][0], INFILTRATOR_SPOTS[other])), "")
	assert_true(m.phase == MatchState.Phase.PLAY)
	assert_eq(state.turn.turn, 1)


func test_infiltrators_deploy_normally_in_claim_no_mans_land() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.CLAIM,
		MatchHelper.warband(["trench_infiltrator", "drill_trooper"]), MatchHelper.warband(["drill_trooper", "trench_infiltrator"]), 3)
	var m: MatchState = state.match_state
	assert_eq(m.late, [[], []] as Array[Array], "nothing held back")
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_OFF, "first a roll-off for the zones")
	assert_true(state.pending.prompt.contains("deployment zone"))
	MatchHelper.run(state, RollOffCommand.new(0))
	while state.pending.kind == PendingDecision.Kind.ROLL_OFF:
		MatchHelper.run(state, RollOffCommand.new(0))
	assert_eq(state.pending.kind, PendingDecision.Kind.CHOOSE_ZONE)
	var chooser: int = state.pending.player
	assert_ne(state.execute(ChooseZoneCommand.new(1 - chooser, 0)), "", "only the winner picks")
	assert_ne(state.execute(ChooseZoneCommand.new(chooser, 2)), "", "there are two zones")
	assert_eq(state.execute(ChooseZoneCommand.new(chooser, 1)), "")
	assert_eq(m.zones[chooser], 1)
	assert_eq(m.zones[1 - chooser], 0)
	assert_eq(state.pending.kind, PendingDecision.Kind.ROLL_OFF, "equal numbers: a roll-off for who places first")
	MatchHelper.run(state, RollOffCommand.new(0))
	while state.pending.kind == PendingDecision.Kind.ROLL_OFF:
		MatchHelper.run(state, RollOffCommand.new(0))
	var player: int = state.pending.player
	var own: Array[Vector3] = MatchHelper.WEST if m.zones[player] == 0 else MatchHelper.EAST
	var wrong: Array[Vector3] = MatchHelper.EAST if m.zones[player] == 0 else MatchHelper.WEST
	assert_true(state.execute(DeployModelCommand.new(player, 0, wrong[0])).contains("wholly within"), "its own zone only")
	assert_eq(state.execute(DeployModelCommand.new(player, 0, own[0])), "", "the infiltrator goes in its zone like any model")


func test_undo_during_deployment() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["drill_trooper", "drill_trooper"]), MatchHelper.warband(["drill_trooper"]))
	assert_false(state.can_undo(), "set-up itself is not undone")
	MatchHelper.run(state, DeployModelCommand.new(0, 0, MatchHelper.WEST[0]))
	MatchHelper.run(state, DeployModelCommand.new(1, 0, MatchHelper.EAST[0]))
	assert_eq(state.models.size(), 2)
	assert_true(state.undo())
	assert_eq(state.models.size(), 1, "the model is taken back")
	assert_eq(state.pending.kind, PendingDecision.Kind.DEPLOY)
	assert_eq(state.pending.player, 1, "and it is player 2's go again")
	assert_eq(state.match_state.to_place[1], [0])
	assert_true(state.undo())
	assert_eq(state.models.size(), 0)
	assert_false(state.undo(), "back to the start of deployment")
	assert_eq(state.redo().error, "")
	assert_eq(state.models.size(), 1)
	assert_eq(state.models[0].position, MatchHelper.WEST[0])


func test_deployment_is_its_own_phase() -> void:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY, MatchHelper.warband(["drill_trooper"]), MatchHelper.warband(["drill_trooper"]))
	assert_ne(state.execute(StartGameCommand.new()), "", "a match starts when deployment is over")
	assert_ne(state.execute(SetupMatchCommand.new(state.match_state.scenario, state.match_state.map, state.match_state.warbands)), "", "only once")
	MatchHelper.deploy(state)
	assert_ne(state.execute(DeployModelCommand.new(0, 0, MatchHelper.WEST[3])), "", "deployment is over")
	var models: Array[ModelState] = state.models
	assert_eq(models[0].unit.id, &"drill_trooper", "the model is its unit with its items")
	assert_eq(models[0].weapons, [&"bolt_carbine", &"hook_blade"] as Array[StringName])
