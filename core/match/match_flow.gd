class_name MatchFlow
extends RefCounted
## The match around the turns (brief 012): after every command applied in a
## match, GameState.submit() calls after_command(), which
## - shows every event of the command to the VP sources, in order
##   (VpSource.observe(): glorious deeds, VP on events);
## - ends the game at once when a warband has no models left on the table;
## - carries the end of a turn on (ruling 13) once nothing is pending: the
##   morale checks (the warband of the player who activated first that turn
##   first), then the end-of-turn VP, then the next turn, or after the last
##   one the end-of-game VP and the result (ruling 12).
## TurnFlow hands the end of a turn here (turn_over()); a morale check and
## its choice may wait on players like any decision, and the next command
## carries on from where it stopped. Events added here are observed too,
## before anything later is scored.


## The last activation of the turn is over (TurnFlow).
static func turn_over(state: GameState, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.phase = MatchState.Phase.END_OF_TURN
	m.end_step = MatchState.EndStep.MORALE
	var first: int = maxi(state.turn.first_player, 0)
	m.morale_queue = [first, 1 - first]
	state.turn.player_to_act = -1
	# Brief 026 (Tunnels): reinforcements not in by now are Out of Action.
	Reserves.end_of_turn(state, events)


## Runs after every command applied in a match; `events` are its events.
static func after_command(state: GameState, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	var seen: int = 0
	for guard: int in 10000:
		while seen < events.size():
			var event: GameEvent = events[seen]
			seen += 1
			for source: VpSource in m.scenario.vp_sources:
				source.observe(state, m, event, events)
		if m.is_finished():
			return
		if _wiped_out(state, events):
			continue
		if not _step(state, events) and seen >= events.size():
			return


## A warband with no models left on the table loses at once (both: a draw).
static func _wiped_out(state: GameState, events: Array[GameEvent]) -> bool:
	var m: MatchState = state.match_state
	if m.phase == MatchState.Phase.DEPLOYMENT or m.phase == MatchState.Phase.SCENARIO:
		return false
	var gone: Array[bool] = [true, true]
	for model: ModelState in state.models_on_table():
		if model.is_fighter():
			gone[model.player] = false
	# Brief 026: reinforcements still to come keep a warband in the game.
	for player: int in 2:
		if Reserves.waiting(state, player):
			gone[player] = false
	if not gone[0] and not gone[1]:
		return false
	if gone[0] and gone[1]:
		finish(state, MatchState.DRAW, "Both warbands have no models left on the table.", events)
	else:
		var loser: int = 0 if gone[0] else 1
		finish(state, 1 - loser, "%s has no models left on the table and loses." % _name(loser), events)
	return true


## One step of the end of a turn, if one can be taken now. Returns whether it took one.
static func _step(state: GameState, events: Array[GameEvent]) -> bool:
	var m: MatchState = state.match_state
	if m.phase != MatchState.Phase.END_OF_TURN:
		return false
	if state.pending != null or state.active_roll != null or state.resolution != null or not state.interrupts.is_empty():
		return false
	match m.end_step:
		MatchState.EndStep.MORALE:
			if m.morale_queue.is_empty():
				m.end_step = MatchState.EndStep.VP
				return true
			var player: int = m.morale_queue.pop_front()
			var why: String = Morale.reason(state, player)
			if why != "":
				Morale.check(state, player, why, events)
			return true
		MatchState.EndStep.VP:
			for source: VpSource in m.scenario.vp_sources:
				source.end_of_turn(state, m, events)
			events.append(GameEvent.new(GameEvent.Kind.TURN_SCORED, -1, -1, {"turn": state.turn.turn, "vp": m.vp.duplicate()}))
			m.end_step = MatchState.EndStep.NEXT
			return true
		MatchState.EndStep.NEXT:
			# Brief 026: at the end of turn 5 a D6 ends the game on 1-2.
			var rolled: bool = m.scenario.end_roll_turn > 0 and state.turn.turn == m.scenario.end_roll_turn
			if rolled and m.end_roll == 0:
				var request: RollRequest = RollRequest.d6(-1, -1, -1, &"", "Game length: the game ends on 1-2")
				request.on_resolved = _on_game_length
				RollPipeline.start(state, request, events)
				return true
			if state.turn.turn >= m.scenario.turns or (rolled and m.end_roll <= 2):
				for source: VpSource in m.scenario.vp_sources:
					source.end_of_game(state, m, events)
				var winner: int = MatchState.DRAW
				if m.vp[0] != m.vp[1]:
					winner = 0 if m.vp[0] > m.vp[1] else 1
				var text: String = "Draw on %d VP each." % m.vp[0]
				if winner != MatchState.DRAW:
					text = "%s wins on VP, %d to %d." % [_name(winner), m.vp[winner], m.vp[1 - winner]]
				finish(state, winner, "After turn %d: %s" % [state.turn.turn, text], events)
				return true
			m.phase = MatchState.Phase.PLAY
			TurnFlow.start_turn(state, events)
			return true
	return false


static func _on_game_length(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	state.match_state.end_roll = result.total
	events.append(GameEvent.new(GameEvent.Kind.GAME_LENGTH_ROLLED, -1, -1, {"roll": result.total, "ends": result.total <= 2}))


## Scores `amount` VP for `player` from source `source_id` (`text` says what for).
static func award(state: GameState, player: int, amount: int, source_id: StringName, text: String, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.vp[player] += amount
	m.vp_log.append({"turn": state.turn.turn, "player": player, "amount": amount, "source": source_id, "text": text})
	events.append(GameEvent.new(GameEvent.Kind.VP_SCORED, player, -1, {
		"amount": amount, "source": source_id, "text": text, "total": m.vp[player],
	}))


## `player`'s warband flees: it loses at once.
static func flee(state: GameState, player: int, events: Array[GameEvent]) -> void:
	events.append(GameEvent.new(GameEvent.Kind.WARBAND_FLED, player))
	finish(state, 1 - player, "%s's warband flees and loses." % _name(player), events)


## The game is over: `winner` (MatchState.DRAW for none), and why.
static func finish(state: GameState, winner: int, reason: String, events: Array[GameEvent]) -> void:
	var m: MatchState = state.match_state
	m.phase = MatchState.Phase.FINISHED
	m.winner = winner
	m.end_reason = reason
	state.pending = null
	state.turn.player_to_act = -1
	events.append(GameEvent.new(GameEvent.Kind.GAME_ENDED, winner, -1, {"reason": reason, "vp": m.vp.duplicate()}))


static func _name(player: int) -> String:
	return "Player %d" % (player + 1)
