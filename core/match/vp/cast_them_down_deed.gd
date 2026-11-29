class_name CastThemDownDeed
extends GloriousDeed
## Cast Them Down: a friendly model makes an enemy model fall 3" or more
## ("inches", default 3). Who made it fall (ruling 4 of brief 012): the model
## whose attack produced the Down result that led to the ledge roll
## (MODEL_FELL's cause).

var inches: float = 3.0


func _init() -> void:
	label = "Cast Them Down"
	meaning = "Make an enemy model fall 3\" or more (a Down result next to a ledge)."


func configure(settings: Dictionary, source: String, errors: PackedStringArray) -> void:
	super(settings, source, errors)
	inches = float(settings.get("inches", inches))


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if not Falling.is_fall(event) or not Within.at_least(float(event.data.get("height", 0.0)), inches):
		return
	var pair: Array[ModelState] = enemies_of(state, event)
	if pair.is_empty():
		return
	complete(match_state, pair[0].player, "Model %d made model %d fall %.1f\"." % [
		pair[0].id, pair[1].id, float(event.data["height"])
	], events)
