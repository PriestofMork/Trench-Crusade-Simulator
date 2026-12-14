class_name FeignedRetreatDeed
extends GloriousDeed
## Feigned Retreat (brief 026): a friendly model takes a Retreat action, then
## later in the same activation hits, with a ranged attack, an enemy it was
## within 1" of at the start of that activation: one it retreated from
## (RETREAT_STARTED "enemies"). A hit is an injury roll of its ranged attack
## against that enemy.


func _init() -> void:
	label = "Feigned Retreat"
	meaning = "Retreat, then hit with a ranged attack, in the same activation, an enemy you were within 1\" of."


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	var memo: Dictionary = match_state.scratch_of(id)
	match event.kind:
		GameEvent.Kind.ACTIVATION_STARTED, GameEvent.Kind.TURN_STARTED:
			memo.clear()
		GameEvent.Kind.RETREAT_STARTED:
			if not event.data.get("puppet", false):
				memo["model"] = event.model_id
				memo["enemies"] = (event.data.get("enemies", []) as Array).duplicate()
		GameEvent.Kind.ROLL_RESOLVED:
			var request: RollRequest = event.result.request if event.result != null else null
			if request == null or request.kind != RollRequest.Kind.INJURY or request.context.get(Attacks.ATTACK_KIND, &"") != Attacks.RANGED:
				return
			if request.actor_id != int(memo.get("model", -1)) or not (memo.get("enemies", []) as Array).has(request.target_id):
				return
			var model: ModelState = state.get_model(request.actor_id)
			if model != null and state.turn.in_activation(model.id):
				complete(match_state, model.player, "Model %d retreated from model %d, then shot it." % [model.id, request.target_id], events)
