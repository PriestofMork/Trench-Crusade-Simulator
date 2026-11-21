class_name BlessedStigmataAbility
extends Ability
## Blessed Stigmata (ruling 9 of brief 011): each blood marker REGENERATE
## removes from the model gives it one blessing marker (up to the cap of 6).
## Nothing for blood markers removed any other way, and nothing for a model
## without REGENERATE (it never removes any).

## The keyword whose removals count.
const SOURCE: StringName = &"regenerate"


func _init() -> void:
	super(&"blessed_stigmata", "Blessed Stigmata", "Each blood marker Regenerate removes from it gives it one blessing marker.")


func on_markers_removed(
	_state: GameState, model: ModelState, marker: StringName, count: int, source: StringName, events: Array[GameEvent]
) -> void:
	if marker != Markers.BLOOD or source != SOURCE or count <= 0:
		return
	var before: int = model.marker_count(Markers.BLESSING)
	model.set_markers(Markers.BLESSING, before + count)
	var gained: int = model.marker_count(Markers.BLESSING) - before
	if gained > 0:
		events.append(GameEvent.new(GameEvent.Kind.MARKERS_GAINED, model.player, model.id, {
			"marker": Markers.BLESSING, "count": gained, "reason": label, "ability": id,
		}))
