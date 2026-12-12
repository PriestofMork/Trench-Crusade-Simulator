class_name FieryExodusAbility
extends Ability
## Fiery Exodus (Hellbound Soul Contract): when the carrier is taken Out of
## Action, each enemy within 1" gets 1 blood marker, except models that
## negate FIRE.

const RANGE: float = 1.0
const FIRE: StringName = &"fire"


func _init() -> void:
	super(&"fiery_exodus", "Fiery Exodus", "When it is taken Out of Action, each enemy within 1\" gets 1 blood marker (not those with NEGATE FIRE).")


func on_out_of_action(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	for other: ModelState in state.models_on_table():
		if other.player == model.player or not other.is_fighter() or not Within.inches(MeleeZone.gap(model, other), RANGE):
			continue
		if Abilities.negates(state, other, FIRE):
			continue
		var before: int = other.marker_count(Markers.BLOOD)
		other.set_markers(Markers.BLOOD, before + 1)
		events.append(GameEvent.new(GameEvent.Kind.MARKERS_GAINED, other.player, other.id, {
			"marker": Markers.BLOOD, "count": other.marker_count(Markers.BLOOD) - before, "reason": label, "ability": id,
			"blood_before": before, "blood_after": other.marker_count(Markers.BLOOD),
		}))
