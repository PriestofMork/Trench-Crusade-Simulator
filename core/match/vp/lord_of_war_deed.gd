class_name LordOfWarDeed
extends GloriousDeed
## Lord of War: one friendly model takes two enemy models Out of Action with
## melee attacks in the same turn (free attacks included; Out of Action
## through a fall the attack caused does not count). Keeps, per turn, how
## many each model has taken out.


func _init() -> void:
	label = "Lord of War"
	meaning = "One model takes two enemy models Out of Action with melee attacks in the same turn."


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	var counts: Dictionary = match_state.scratch_of(id)
	if event.kind == GameEvent.Kind.TURN_STARTED:
		counts.clear()
		return
	if event.kind != GameEvent.Kind.MODEL_OUT_OF_ACTION or event.data.get(Cause.VIA_FALL, false):
		return
	if event.data.get(Cause.ATTACK_KIND, &"") != Attacks.MELEE:
		return
	var pair: Array[ModelState] = enemies_of(state, event)
	if pair.is_empty():
		return
	var key: String = str(pair[0].id)
	counts[key] = int(counts.get(key, 0)) + 1
	if int(counts[key]) >= 2:
		complete(match_state, pair[0].player, "Model %d took two enemy models Out of Action in melee this turn." % pair[0].id, events)
