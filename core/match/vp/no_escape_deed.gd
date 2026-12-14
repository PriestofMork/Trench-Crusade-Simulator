class_name NoEscapeDeed
extends GloriousDeed
## No Escape (brief 026): a friendly model charges, successfully, an enemy
## model it had no line of sight to at the start of its activation. Keeps
## where each activating model stood when its activation started
## (ACTIVATION_STARTED "at"); on a successful charge (CHARGED), checks sight
## from there to each enemy charged, where that enemy stands now.


func _init() -> void:
	label = "No Escape"
	meaning = "A model successfully charges an enemy it could not see at the start of its activation."


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	var starts: Dictionary = match_state.scratch_of(id)
	match event.kind:
		GameEvent.Kind.TURN_STARTED:
			starts.clear()
		GameEvent.Kind.ACTIVATION_STARTED:
			if event.data.has("at"):
				starts[str(event.model_id)] = event.data["at"]
		GameEvent.Kind.CHARGED:
			var charger: ModelState = state.get_model(event.model_id)
			var key: String = str(event.model_id)
			if charger == null or not starts.has(key):
				return
			var from: SightCylinder = SightCylinder.at(state, starts[key], charger.base_mm, charger.id)
			for each: Variant in event.data.get("charged", []):
				var enemy: ModelState = state.get_model(int(each))
				if enemy == null or enemy.player == charger.player:
					continue
				var seen: SightResult = state.rules.sight.check_between(state, from, SightCylinder.for_model(state, enemy), PackedInt32Array([charger.id, enemy.id]))
				if not seen.visible:
					complete(match_state, charger.player, "Model %d charged model %d, which it could not see when its activation started." % [charger.id, enemy.id], events)
					return
