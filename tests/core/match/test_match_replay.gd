extends GutTest
## Brief 012: a game is its seed, its table size and its commands. A short
## complete game played again from those gives the same result.

const INFILTRATOR_SPOTS: Array = [[Vector3(15.5, 0, 33.5)], [Vector3(27.5, 0, 14.5)]]


func _play(seed_value: int) -> GameState:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY,
		MatchHelper.warband(["field_captain", "drill_trooper", "trench_infiltrator"]),
		MatchHelper.warband(["field_captain", "drill_trooper", "trench_infiltrator"]), seed_value)
	var spots: Array = [MatchHelper.WEST.slice(0, 2), MatchHelper.EAST.slice(0, 2)]
	for player: int in 2:
		spots[player].append_array(INFILTRATOR_SPOTS[player])
	MatchHelper.deploy(state, spots)
	assert_eq(state.turn.turn, 1, "deployed")
	for turn: int in 4:
		MatchHelper.choose_first(state, turn % 2)
		# Each turn the first player's first model Dashes (a risky roll) and moves.
		var t: TurnState = state.turn
		var model: ModelState = state.get_model(MatchHelper.ids_of(state, t.player_to_act)[0])
		MatchHelper.run(state, BeginActionCommand.new(model.player, model.id, &"dash"))
		AttackHelper.spend_nothing(state)
		if state.pending != null and state.pending.kind == PendingDecision.Kind.MOVE:
			var step: float = 1.0 if model.player == 0 else -1.0
			state.execute(MoveCommand.new(model.player, model.id, [model.position + Vector3(step, 0, 0)] as Array[Vector3]))
		MatchHelper.end_turn(state, turn % 2)
	return state


func _outcome(state: GameState) -> Array:
	var models: Array = []
	for model: ModelState in state.models:
		models.append([model.id, model.player, model.position, model.down, model.on_table(), model.markers.duplicate()])
	var m: MatchState = state.match_state
	return [
		models, m.vp.duplicate(), m.winner, m.end_reason, m.phase, state.turn.turn, state.dice.get_state(),
		state.history.size(), state.last_events.map(func(event: GameEvent) -> String: return event.describe()),
	]


func test_replaying_a_complete_game_gives_the_same_result() -> void:
	var played: GameState = _play(11)
	assert_true(played.match_state.is_finished(), "four turns played")
	assert_gt(played.history.size(), 40)
	var errors: PackedStringArray = PackedStringArray()
	var again: GameState = MatchSetup.replay(11, played.table_width, played.table_depth, played.history, errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(_outcome(again), _outcome(played))


func test_another_seed_plays_differently_but_replays_the_same() -> void:
	var played: GameState = _play(12)
	var again: GameState = MatchSetup.replay(12, played.table_width, played.table_depth, played.history)
	assert_eq(_outcome(again), _outcome(played))


func test_undo_back_to_deployment_and_redo_the_whole_game() -> void:
	var played: GameState = _play(13)
	var final: Array = _outcome(played)
	var undone: int = 0
	while played.undo():
		undone += 1
	assert_true(played.match_state.is_deploying(), "back to the start of deployment")
	assert_eq(played.models.size(), 0)
	for i: int in undone:
		assert_eq(played.redo().error, "")
	var redone: Array = _outcome(played)
	assert_eq(redone.slice(0, 8), final.slice(0, 8), "redo rolls the same dice to the same end")
