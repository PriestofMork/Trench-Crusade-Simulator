class_name GodIsWithUsAbility
extends AbilityAction
## God is With Us! (Trench Cleric; ruling 7 of brief 013): a risky action. On
## a success one blessing marker on the Cleric or on a friendly model within
## 6", the player picking (a model at the cap of 6 is not offered).

const ACTION: StringName = &"god_is_with_us"
const RANGE: float = 6.0


func _init() -> void:
	super(&"god_is_with_us", "God is With Us!", "Risky action: on a success, one blessing marker on this model or a friendly model within 6\".", ACTION)


func options_for(state: GameState, model: ModelState) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for other: ModelState in AbilityAction.friends_within(state, model, RANGE, true):
		if other.marker_count(Markers.BLESSING) < Markers.CAP:
			result.append(Vector2i(other.id, 0))
	return result


func option_label(_state: GameState, option: Vector2i) -> String:
	return "Blessing marker on model %d" % option.x


func apply_option(state: GameState, _model: ModelState, option: Vector2i, events: Array[GameEvent]) -> void:
	var target: ModelState = state.get_model(option.x)
	if target == null:
		return
	target.set_markers(Markers.BLESSING, target.marker_count(Markers.BLESSING) + 1)
	events.append(GameEvent.new(GameEvent.Kind.MARKERS_GAINED, target.player, target.id, {
		"marker": Markers.BLESSING, "count": 1, "reason": label, "ability": id,
	}))
