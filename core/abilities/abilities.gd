class_name Abilities
extends RefCounted
## Questions about the abilities of models, asked through the hooks of
## Ability (never by naming an ability).


## Tells `model`'s abilities that a rule (`source`) removed `count` markers
## of `marker` from it (REGENERATE: Blessed Stigmata).
static func on_markers_removed(
	state: GameState, model: ModelState, marker: StringName, count: int, source: StringName, events: Array[GameEvent]
) -> void:
	for ability: Ability in model.abilities:
		ability.on_markers_removed(state, model, marker, count, source, events)
