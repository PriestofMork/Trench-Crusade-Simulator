class_name LiveDangerouslyDeed
extends GloriousDeed
## Live Dangerously (brief 026): one friendly model takes two Retreat
## actions during the game (a Puppet Master's move is not its action).


func _init() -> void:
	label = "Live Dangerously"
	meaning = "One model takes two Retreat actions during the game."


func observe(_state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind != GameEvent.Kind.RETREAT_STARTED or event.data.get("puppet", false):
		return
	var counts: Dictionary = match_state.scratch_of(id)
	var key: String = str(event.model_id)
	counts[key] = int(counts.get(key, 0)) + 1
	if int(counts[key]) >= 2:
		complete(match_state, event.player, "Model %d retreated twice." % event.model_id, events)
