class_name BlessedKeyword
extends Keyword
## BLESSED (X) (ruling 2 of brief 010b; a model keyword): the model starts the
## game with X blessing markers, capped like every marker (Markers.CAP).


func _init() -> void:
	super(&"blessed", "Blessed", "Starts the game with this many blessing markers.", Value.NUMBER, Holder.MODEL)


func on_game_start(_state: GameState, model: ModelState, value: Variant, events: Array[GameEvent]) -> void:
	var before: int = model.marker_count(Markers.BLESSING)
	model.set_markers(Markers.BLESSING, before + int(value))
	var gained: int = model.marker_count(Markers.BLESSING) - before
	if gained <= 0:
		return
	var reason: String = text(value)
	if gained < int(value):
		reason += " (at the cap of %d)" % Markers.CAP
	events.append(GameEvent.new(GameEvent.Kind.MARKERS_GAINED, model.player, model.id, {
		"marker": Markers.BLESSING, "count": gained, "reason": reason,
	}))
