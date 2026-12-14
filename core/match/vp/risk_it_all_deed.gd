class_name RiskItAllDeed
extends GloriousDeed
## Risk It All (brief 026): a friendly model passes two risky rolls in one
## activation, each a success or a critical success. Counts the risky
## success rolls of each model in the activation under way.


func _init() -> void:
	label = "Risk It All"
	meaning = "A model passes two risky rolls in one activation."


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	var counts: Dictionary = match_state.scratch_of(id)
	match event.kind:
		GameEvent.Kind.ACTIVATION_STARTED:
			counts.clear()
		GameEvent.Kind.ROLL_RESOLVED:
			var result: RollResult = event.result
			if result == null or result.request.kind != RollRequest.Kind.SUCCESS or not result.risky or not result.is_success():
				return
			var model: ModelState = state.get_model(result.request.actor_id)
			if model == null or not state.turn.in_activation(model.id):
				return
			var key: String = str(model.id)
			counts[key] = int(counts.get(key, 0)) + 1
			if int(counts[key]) >= 2:
				complete(match_state, model.player, "Model %d passed two risky rolls in one activation." % model.id, events)
