extends GutTest
## Brief 012, rulings 3, 8, 12 and 13: the number of turns, VP scoring
## order, the result, wiping out, and a finished game.


## A VP source for tests: `per_turn` VP to player `player` at the end of
## each turn, `at_end` at the end of the game, and 1 VP at once whenever a
## model goes Down (an event source); it writes what it did to `log`.
class TestSource:
	extends VpSource
	var player: int = 0
	var per_turn: int = 0
	var at_end: int = 0
	var log: Array[String] = []

	func observe(state: GameState, _match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
		if event.kind == GameEvent.Kind.OVERRIDE_APPLIED and String(event.data.get("text", "")).contains("is Down"):
			log.append("event")
			MatchFlow.award(state, 1 - player, 1, id, "a model went Down", events)

	func end_of_turn(state: GameState, _match_state: MatchState, events: Array[GameEvent]) -> void:
		log.append("turn %d" % state.turn.turn)
		if per_turn > 0:
			MatchFlow.award(state, player, per_turn, id, "end of turn", events)

	func end_of_game(state: GameState, _match_state: MatchState, events: Array[GameEvent]) -> void:
		log.append("game")
		if at_end > 0:
			MatchFlow.award(state, player, at_end, id, "end of game", events)


func _match(first: Array = ["drill_trooper", "drill_trooper"], second: Array = ["drill_trooper", "drill_trooper"]) -> GameState:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY, MatchHelper.warband(first), MatchHelper.warband(second))
	MatchHelper.deploy(state)
	return state


## A copy of the dummy scenario with `sources` as its VP sources.
func _with_sources(sources: Array[VpSource]) -> GameState:
	var scenario: Scenario = MatchHelper.scenario(MatchHelper.DUMMY)
	scenario.vp_sources = sources
	var state: GameState = MatchSetup.start(1, scenario, MatchHelper.map(), [
		MatchHelper.warband(["drill_trooper", "drill_trooper"]), MatchHelper.warband(["drill_trooper", "drill_trooper"])
	] as Array[Warband])
	MatchHelper.deploy(state)
	return state


func _source(player: int, per_turn: int, at_end: int) -> TestSource:
	var source: TestSource = TestSource.new()
	source.id = &"test_%d" % player
	source.player = player
	source.per_turn = per_turn
	source.at_end = at_end
	return source


func test_four_turns_then_the_game_ends() -> void:
	var state: GameState = _match()
	for turn: int in [1, 2, 3]:
		assert_eq(state.turn.turn, turn)
		MatchHelper.end_turn(state)
		assert_false(state.match_state.is_finished(), "after turn %d" % turn)
	assert_eq(state.turn.turn, 4)
	MatchHelper.end_turn(state)
	assert_true(state.match_state.is_finished(), "after the scenario's last turn")
	assert_eq(state.turn.turn, 4, "no turn 5")
	assert_eq(state.match_state.winner, MatchState.DRAW, "the dummy scenario has no VP: a draw")
	assert_true(state.match_state.end_reason.contains("Draw on 0 VP"), state.match_state.end_reason)
	assert_null(state.pending)


func test_the_last_turns_vp_come_first_then_the_end_of_game_vp() -> void:
	var first: TestSource = _source(0, 1, 0)
	var second: TestSource = _source(1, 0, 3)
	var state: GameState = _with_sources([first, second] as Array[VpSource])
	for i: int in 4:
		MatchHelper.end_turn(state)
	assert_eq(first.log, ["turn 1", "turn 2", "turn 3", "turn 4", "game"] as Array[String])
	var log: Array[Dictionary] = state.match_state.vp_log
	assert_eq(log.size(), 5)
	assert_eq([log[3]["text"], log[4]["text"]], ["end of turn", "end of game"], "turn 4's VP, then the game's")
	assert_eq(int(log[4]["turn"]), 4)
	assert_eq(state.match_state.vp, [4, 3] as Array[int])
	assert_eq(state.match_state.winner, 0, "more VP wins")
	assert_true(state.match_state.end_reason.contains("Player 1 wins on VP, 4 to 3"), state.match_state.end_reason)


func test_more_vp_for_player_two_and_a_draw() -> void:
	var losing: GameState = _with_sources([_source(0, 0, 1), _source(1, 0, 2)] as Array[VpSource])
	for i: int in 4:
		MatchHelper.end_turn(losing)
	assert_eq(losing.match_state.winner, 1)
	var drawn: GameState = _with_sources([_source(0, 0, 2), _source(1, 0, 2)] as Array[VpSource])
	for i: int in 4:
		MatchHelper.end_turn(drawn)
	assert_eq(drawn.match_state.winner, MatchState.DRAW, "equal VP: a draw")
	assert_eq(drawn.match_state.vp, [2, 2] as Array[int])


func test_an_event_source_scores_at_once() -> void:
	var source: TestSource = _source(0, 0, 0)
	var state: GameState = _with_sources([source] as Array[VpSource])
	MatchHelper.choose_first(state)
	var events: Array[GameEvent] = MatchHelper.run(state, SetDownOverride.new(MatchHelper.ids_of(state, 0)[0], true)).events
	assert_eq(source.log, ["event"] as Array[String])
	var scored: Array[GameEvent] = MatchHelper.of_kind(events, GameEvent.Kind.VP_SCORED)
	assert_eq(scored.size(), 1, "scored by the command's own events")
	assert_eq(state.match_state.vp, [0, 1] as Array[int])
	assert_true(state.undo())
	assert_eq(state.match_state.vp, [0, 0] as Array[int], "undo takes it back")


func test_a_warband_with_no_models_left_loses_at_once() -> void:
	var state: GameState = _match(["drill_trooper"], ["drill_trooper", "drill_trooper"])
	MatchHelper.choose_first(state)
	var mine: int = MatchHelper.ids_of(state, 0)[0]
	# The last model taken Out of Action by an injury result.
	state.get_model(mine).out_of_action = true
	var events: Array[GameEvent] = MatchHelper.run(state, SetMarkersOverride.new(MatchHelper.ids_of(state, 1)[0], Markers.BLOOD, 1)).events
	var ended: Array[GameEvent] = MatchHelper.of_kind(events, GameEvent.Kind.GAME_ENDED)
	assert_eq(ended.size(), 1, "at once, mid-turn")
	assert_eq(state.match_state.winner, 1)
	assert_true(state.match_state.end_reason.contains("no models left"))
	assert_eq(state.turn.turn, 1)


func test_a_finished_game_takes_no_command_but_undo() -> void:
	var state: GameState = _match()
	for i: int in 4:
		MatchHelper.end_turn(state)
	assert_true(state.match_state.is_finished())
	var model: int = MatchHelper.ids_of(state, 0)[0]
	var error: String = state.execute(SetDownOverride.new(model, true))
	assert_true(error.contains("The game is over"), error)
	assert_ne(state.execute(EndActivationCommand.new(0, model)), "")
	assert_true(state.undo(), "undo still works")
	assert_false(state.match_state.is_finished())
	assert_eq(state.redo().error, "", "and redo")
	assert_true(state.match_state.is_finished())


func test_a_turn_runs_on_the_existing_turn_flow() -> void:
	var state: GameState = _match(["drill_trooper"], ["drill_trooper", "drill_trooper"])
	assert_eq(state.pending.kind, PendingDecision.Kind.CHOOSE_FIRST_PLAYER, "turn 1: fewer models chooses")
	assert_eq(state.pending.player, 0)
	MatchHelper.end_turn(state)
	assert_eq(state.turn.turn, 2)
	assert_eq(state.match_state.phase, MatchState.Phase.PLAY)
	assert_not_null(state.pending, "turn 2 begins with the first-player decision")
