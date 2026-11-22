class_name TreatAbility
extends AbilityAction
## Treat (the Medi-Kit; ruling 7 of brief 013): a risky action. On a success
## the player picks one: remove one blood marker from the model or a friendly
## model within 1", or stand up a Down friendly model within 1". Only what
## would do something is offered (a model with blood markers its own player
## may remove: not a GOLEM's; a Down model other than the medic). Nothing to
## pick: the action is unavailable.

const ACTION: StringName = &"treat"
const RANGE: float = 1.0
const REMOVE_BLOOD: int = 0
const STAND_UP: int = 1


func _init() -> void:
	super(&"treat", "Treat", "Risky action: on a success, remove 1 blood marker from the model or a friendly model within 1\", or stand up a Down friendly model within 1\".", ACTION)


func options_for(state: GameState, model: ModelState) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for other: ModelState in AbilityAction.friends_within(state, model, RANGE, true):
		if other.marker_count(Markers.BLOOD) > 0 and Keywords.owner_may_remove_blood(other):
			result.append(Vector2i(other.id, REMOVE_BLOOD))
		if other.id != model.id and other.down:
			result.append(Vector2i(other.id, STAND_UP))
	return result


func option_label(_state: GameState, option: Vector2i) -> String:
	return ("Stand up model %d" if option.y == STAND_UP else "Remove a blood marker from model %d") % option.x


func nothing_text() -> String:
	return "Treat: no model within 1\" has blood markers or is Down."


func apply_option(state: GameState, _model: ModelState, option: Vector2i, events: Array[GameEvent]) -> void:
	var target: ModelState = state.get_model(option.x)
	if target == null:
		return
	if option.y == STAND_UP:
		target.down = false
		events.append(GameEvent.new(GameEvent.Kind.MODEL_STOOD_UP, target.player, target.id, {"reason": label}))
		return
	target.set_markers(Markers.BLOOD, target.marker_count(Markers.BLOOD) - 1)
	events.append(GameEvent.new(GameEvent.Kind.MARKERS_REMOVED, target.player, target.id, {
		"marker": Markers.BLOOD, "count": 1, "reason": label, "ability": id,
	}))
