extends GutTest
## Brief 012, rulings 9, 10 and 13: morale at the end of the turn.

## A morale roll of 2d6 (3d6 with LEADER) that passes, and one that fails.
const PASS: Array[int] = [5, 4, 1]
const FAIL: Array[int] = [1, 2, 1]


## A dummy-scenario match, deployed: player 1 has `first`, player 2 `second`.
func _match(first: Array, second: Array = ["drill_trooper", "drill_trooper"]) -> GameState:
	var state: GameState = MatchHelper.start(MatchHelper.DUMMY, MatchHelper.warband(first), MatchHelper.warband(second))
	MatchHelper.deploy(state)
	return state


## Ends every activation of the turn but the last (player 1 activates first),
## puts `down` Down and `out` Out of Action, loads `faces`, then ends the
## last activation, which ends the turn. Returns its events.
func _end_turn_with(state: GameState, down: Array[int], out: Array[int] = [], faces: Array[int] = []) -> Array[GameEvent]:
	MatchHelper.choose_first(state, 0)
	var last: int = -1
	for guard: int in 50:
		var t: TurnState = state.turn
		var left: Array[int] = []
		for model: ModelState in state.models_on_table():
			if not t.has_activated(model.id):
				left.append(model.id)
		if left.size() == 1 and t.active_model_id == -1:
			last = left[0]
			break
		var next: int = left[0]
		for id: int in left:
			if state.get_model(id).player == t.player_to_act:
				next = id
				break
		MatchHelper.run(state, EndActivationCommand.new(t.player_to_act, next))
	for id: int in down:
		MatchHelper.run(state, SetDownOverride.new(id, true))
	for id: int in out:
		state.get_model(id).out_of_action = true
	if not faces.is_empty():
		state.dice = AttackHelper.LoadedDice.new(faces)
	return MatchHelper.run(state, EndActivationCommand.new(state.turn.player_to_act, last)).events


func _checks(events: Array[GameEvent]) -> Array[GameEvent]:
	return MatchHelper.of_kind(events, GameEvent.Kind.MORALE_CHECK)


func test_half_or_more_down_or_out_of_action_checks() -> void:
	var units: Array = ["drill_trooper", "drill_trooper", "drill_trooper", "drill_trooper"]
	var below: GameState = _match(units)
	var ids: Array[int] = MatchHelper.ids_of(below, 0)
	assert_eq(_checks(_end_turn_with(below, [ids[0]])).size(), 0, "1 of 4: no check")
	assert_eq(below.turn.turn, 2, "the next turn starts")

	var half: GameState = _match(units)
	ids = MatchHelper.ids_of(half, 0)
	var events: Array[GameEvent] = _end_turn_with(half, [ids[0], ids[1]], [], PASS)
	var checks: Array[GameEvent] = _checks(events)
	assert_eq(checks.size(), 1, "exactly half: a check")
	assert_eq(checks[0].player, 0)
	assert_eq(String(checks[0].data["why"]), "2 of 4 Down or Out of Action")

	var above: GameState = _match(units)
	ids = MatchHelper.ids_of(above, 0)
	checks = _checks(_end_turn_with(above, [ids[0]], [ids[1], ids[2]], PASS))
	assert_eq(checks.size(), 1, "3 of 4, Out of Action counting too")
	assert_eq(String(checks[0].data["why"]), "3 of 4 Down or Out of Action")


func test_five_models_check_once_three_are_down() -> void:
	var units: Array = ["drill_trooper", "drill_trooper", "drill_trooper", "drill_trooper", "drill_trooper"]
	var two: GameState = _match(units)
	var ids: Array[int] = MatchHelper.ids_of(two, 0)
	assert_eq(_checks(_end_turn_with(two, [ids[0], ids[1]])).size(), 0, "2 of 5: no check")
	var three: GameState = _match(units)
	ids = MatchHelper.ids_of(three, 0)
	assert_eq(_checks(_end_turn_with(three, [ids[0], ids[1], ids[2]], [], PASS)).size(), 1, "3 of 5")


func test_the_check_is_a_success_roll_and_leader_adds_a_die_while_standing() -> void:
	var units: Array = ["field_captain", "drill_trooper", "drill_trooper", "drill_trooper"]
	var standing: GameState = _match(units)
	var ids: Array[int] = MatchHelper.ids_of(standing, 0)
	var events: Array[GameEvent] = _end_turn_with(standing, [ids[1], ids[2]], [], PASS)
	var roll: RollResult = AttackHelper.rolls_of(events, RollRequest.Kind.SUCCESS)[0]
	assert_eq(roll.request.label, "Morale check")
	assert_true(roll.request.context.has(Morale.CONTEXT))
	assert_eq(roll.request.actor_id, -1, "the warband's roll, no model's")
	var leader: RollModifier = AttackHelper.modifier(roll.modifiers, &"leader")
	assert_not_null(leader, "LEADER on the table and not Down: +1 die")
	assert_eq(leader.dice, 1)
	assert_eq(roll.dice.size(), 3)

	var down: GameState = _match(units)
	ids = MatchHelper.ids_of(down, 0)
	events = _end_turn_with(down, [ids[0], ids[1]], [], PASS)
	roll = AttackHelper.rolls_of(events, RollRequest.Kind.SUCCESS)[0]
	assert_null(AttackHelper.modifier(roll.modifiers, &"leader"), "the LEADER is Down: no die")
	assert_eq(roll.dice.size(), 2)

	var gone: GameState = _match(units)
	ids = MatchHelper.ids_of(gone, 0)
	events = _end_turn_with(gone, [ids[1]], [ids[0]], PASS)
	roll = AttackHelper.rolls_of(events, RollRequest.Kind.SUCCESS)[0]
	assert_null(AttackHelper.modifier(roll.modifiers, &"leader"), "Out of Action: no die")
	# Not the LEADER of the other warband either.
	var theirs: GameState = _match(["drill_trooper", "drill_trooper"], ["field_captain", "drill_trooper"])
	ids = MatchHelper.ids_of(theirs, 0)
	events = _end_turn_with(theirs, [ids[0]], [], PASS)
	roll = AttackHelper.rolls_of(events, RollRequest.Kind.SUCCESS)[0]
	assert_null(AttackHelper.modifier(roll.modifiers, &"leader"), "an enemy LEADER does not help")


func test_a_pass_does_nothing() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"])
	var ids: Array[int] = MatchHelper.ids_of(state, 0)
	var events: Array[GameEvent] = _end_turn_with(state, [ids[0]], [], PASS)
	var results: Array[GameEvent] = MatchHelper.of_kind(events, GameEvent.Kind.MORALE_RESULT)
	assert_eq(results.size(), 1)
	assert_true(results[0].data["passed"])
	assert_false(Morale.is_shaken(state, 0))
	assert_eq(state.turn.turn, 2)


func test_the_first_failure_is_a_choice_shaken_or_flee() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"])
	var ids: Array[int] = MatchHelper.ids_of(state, 0)
	_end_turn_with(state, [ids[0]], [], FAIL)
	assert_eq(state.pending.kind, PendingDecision.Kind.MORALE_CHOICE)
	assert_eq(state.pending.player, 0)
	assert_eq(state.turn.turn, 1, "the turn waits for the choice")
	assert_ne(state.execute(MoraleChoiceCommand.new(1, false)), "", "player 1's choice")
	var events: Array[GameEvent] = MatchHelper.run(state, MoraleChoiceCommand.new(0, false)).events
	assert_eq(MatchHelper.of_kind(events, GameEvent.Kind.WARBAND_SHAKEN).size(), 1)
	assert_true(Morale.is_shaken(state, 0))
	assert_eq(state.turn.turn, 2, "then the turn goes on")


func test_fleeing_on_the_first_failure_loses_at_once() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"])
	var ids: Array[int] = MatchHelper.ids_of(state, 0)
	_end_turn_with(state, [ids[0]], [], FAIL)
	var events: Array[GameEvent] = MatchHelper.run(state, MoraleChoiceCommand.new(0, true)).events
	assert_eq(MatchHelper.of_kind(events, GameEvent.Kind.WARBAND_FLED).size(), 1)
	assert_true(state.match_state.is_finished())
	assert_eq(state.match_state.winner, 1, "its opponent wins")
	assert_true(state.match_state.end_reason.contains("flees"))


func test_shaken_makes_the_models_success_rolls_risky() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"])
	var ids: Array[int] = MatchHelper.ids_of(state, 0)
	_end_turn_with(state, [ids[0]], [], FAIL)
	MatchHelper.run(state, MoraleChoiceCommand.new(0, false))
	MatchHelper.choose_first(state, 0)
	var dash: RollRequest = RollRequest.success(0, ids[1], &"dash", false, "Dash")
	var modifier: RollModifier = AttackHelper.modifier(RollPipeline.modifiers_for(state, dash), WarbandState.ALL_SUCCESS_ROLLS_RISKY)
	assert_not_null(modifier, "Shaken: every success roll of its models is risky")
	assert_true(modifier.makes_risky)
	var enemy: RollRequest = RollRequest.success(1, MatchHelper.ids_of(state, 1)[0], &"dash", false, "Dash")
	assert_null(AttackHelper.modifier(RollPipeline.modifiers_for(state, enemy), WarbandState.ALL_SUCCESS_ROLLS_RISKY), "not the other warband's")
	var morale: RollRequest = RollRequest.success(0, -1, &"", false, "Morale check")
	morale.context = {Morale.CONTEXT: true}
	assert_null(AttackHelper.modifier(RollPipeline.modifiers_for(state, morale), WarbandState.ALL_SUCCESS_ROLLS_RISKY), "not the warband's own morale roll")


func test_shaken_checks_next_turn_even_above_the_threshold_and_a_pass_clears_it() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"])
	var ids: Array[int] = MatchHelper.ids_of(state, 0)
	_end_turn_with(state, [ids[0]], [], FAIL)
	MatchHelper.run(state, MoraleChoiceCommand.new(0, false))
	# Turn 2: model 1 stands up when it activates; nobody is Down at the end.
	var events: Array[GameEvent] = _end_turn_with(state, [], [], PASS)
	var checks: Array[GameEvent] = _checks(events)
	assert_eq(checks.size(), 1, "Shaken: it checks again")
	assert_true(String(checks[0].data["why"]).contains("Shaken"))
	var results: Array[GameEvent] = MatchHelper.of_kind(events, GameEvent.Kind.MORALE_RESULT)
	assert_true(results[0].data["passed"] and results[0].data["was_shaken"])
	assert_false(Morale.is_shaken(state, 0), "passing removes Shaken")
	assert_eq(_checks(_end_turn_with(state, [])).size(), 0, "and the turn after there is no check")


func test_failing_while_shaken_flees_and_loses() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"])
	var ids: Array[int] = MatchHelper.ids_of(state, 0)
	_end_turn_with(state, [ids[0]], [], FAIL)
	MatchHelper.run(state, MoraleChoiceCommand.new(0, false))
	var events: Array[GameEvent] = _end_turn_with(state, [], [], FAIL)
	assert_null(state.pending, "no choice this time")
	assert_eq(MatchHelper.of_kind(events, GameEvent.Kind.WARBAND_FLED).size(), 1)
	assert_true(state.match_state.is_finished())
	assert_eq(state.match_state.winner, 1)


func test_the_first_player_of_the_turn_checks_first() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"], ["drill_trooper", "drill_trooper"])
	var mine: Array[int] = MatchHelper.ids_of(state, 0)
	var theirs: Array[int] = MatchHelper.ids_of(state, 1)
	# Player 2 activates first this turn.
	MatchHelper.choose_first(state, 1)
	MatchHelper.run(state, EndActivationCommand.new(1, theirs[0]))
	MatchHelper.run(state, EndActivationCommand.new(0, mine[0]))
	MatchHelper.run(state, EndActivationCommand.new(1, theirs[1]))
	MatchHelper.run(state, SetDownOverride.new(mine[0], true))
	MatchHelper.run(state, SetDownOverride.new(theirs[0], true))
	state.dice = AttackHelper.LoadedDice.new([6, 6, 6, 6])
	var events: Array[GameEvent] = MatchHelper.run(state, EndActivationCommand.new(0, mine[1])).events
	var checks: Array[GameEvent] = _checks(events)
	assert_eq(checks.size(), 2)
	assert_eq([checks[0].player, checks[1].player], [1, 0], "player 2 activated first: it checks first")
	var kinds: Array[GameEvent.Kind] = GameEvent.kinds(events)
	assert_lt(kinds.rfind(GameEvent.Kind.MORALE_RESULT), kinds.find(GameEvent.Kind.TURN_SCORED), "morale, then end-of-turn VP")
	assert_lt(kinds.find(GameEvent.Kind.TURN_SCORED), kinds.rfind(GameEvent.Kind.TURN_STARTED), "then the next turn")
	var deeds: Array[GameEvent] = MatchHelper.of_kind(events, GameEvent.Kind.DEED_COMPLETED)
	assert_eq(deeds.size(), 0, "the dummy scenario has no deeds")


func test_undo_takes_a_morale_choice_back() -> void:
	var state: GameState = _match(["drill_trooper", "drill_trooper"])
	var ids: Array[int] = MatchHelper.ids_of(state, 0)
	_end_turn_with(state, [ids[0]], [], FAIL)
	MatchHelper.run(state, MoraleChoiceCommand.new(0, true))
	assert_true(state.match_state.is_finished())
	assert_true(state.undo(), "a finished game can still be undone")
	assert_false(state.match_state.is_finished())
	assert_eq(state.pending.kind, PendingDecision.Kind.MORALE_CHOICE)
	MatchHelper.run(state, MoraleChoiceCommand.new(0, false))
	assert_true(Morale.is_shaken(state, 0))
