class_name ShowOfMercyDeed
extends GloriousDeed
## Show of Mercy (brief 026): a friendly model takes a Retreat action while
## within 1" of an enemy model that is Down (the enemies it retreats from).


func _init() -> void:
	label = "Show of Mercy"
	meaning = "A model retreats while within 1\" of a Down enemy model."


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind != GameEvent.Kind.RETREAT_STARTED or event.data.get("puppet", false):
		return
	for each: Variant in event.data.get("enemies", []):
		var enemy: ModelState = state.get_model(int(each))
		if enemy != null and enemy.player != event.player and enemy.down and not enemy.is_deployable():
			complete(match_state, event.player, "Model %d retreated from Down model %d." % [event.model_id, enemy.id], events)
			return
