class_name ResistAndBiteDeed
extends GloriousDeed
## Resist and Bite: a friendly model that began its activation Down (it stood
## up at the start: MODEL_STOOD_UP) takes an enemy model Out of Action in
## that activation, by any attack of its own (a fall its attack caused
## included). Keeps the activating model and whether it began Down.


func _init() -> void:
	label = "Resist and Bite"
	meaning = "A model that began its activation Down takes an enemy model Out of Action in that activation."


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	var activation: Dictionary = match_state.scratch_of(id)
	match event.kind:
		GameEvent.Kind.ACTIVATION_STARTED:
			activation["model"] = event.model_id
			activation["began_down"] = false
		GameEvent.Kind.MODEL_STOOD_UP:
			if int(activation.get("model", -1)) == event.model_id:
				activation["began_down"] = true
		GameEvent.Kind.ACTIVATION_ENDED, GameEvent.Kind.TURN_STARTED:
			activation.clear()
		GameEvent.Kind.MODEL_OUT_OF_ACTION:
			var cause_id: int = int(event.data.get(Cause.CAUSE_ID, -1))
			if cause_id == -1 or cause_id != int(activation.get("model", -1)) or not activation.get("began_down", false):
				return
			var pair: Array[ModelState] = enemies_of(state, event)
			if not pair.is_empty():
				complete(match_state, pair[0].player, "Model %d began its activation Down and took model %d Out of Action." % [
					pair[0].id, pair[1].id
				], events)
