class_name FortifyAbility
extends AbilityAction
## Fortify (Combat Engineer; brief 023): a risky action; on a success the
## model has COVER until it moves (ModelState.cover_until_moved); a failure
## ends the activation (risky).

const ACTION: StringName = &"fortify"


func _init() -> void:
	super(&"fortify", "Fortify", "Risky action: on a success, COVER until it moves.", ACTION)


func options_for(_state: GameState, model: ModelState) -> Array[Vector2i]:
	return [Vector2i(model.id, 0)]


func apply_option(_state: GameState, model: ModelState, _option: Vector2i, events: Array[GameEvent]) -> void:
	CoverUntilMoved.give(model, id, label, events)
