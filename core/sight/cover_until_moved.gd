class_name CoverUntilMoved
extends RefCounted
## COVER until the model moves (brief 023, ruling 7: Fortify, Dug In): a
## flag on the model (ModelState.cover_until_moved) that makes it count as in
## cover (Keywords.always_in_cover()); any move of its own clears it
## (MoveExecution).


## `model` has COVER until it moves, by ability `ability_id` (`label` shown).
static func give(model: ModelState, ability_id: StringName, label: String, events: Array[GameEvent]) -> void:
	model.cover_until_moved = ability_id
	events.append(GameEvent.new(GameEvent.Kind.COVER_CHANGED, model.player, model.id, {"ability": ability_id, "label": label}))


## The model moved: the flag is gone.
static func clear(model: ModelState, events: Array[GameEvent]) -> void:
	if model.cover_until_moved == &"":
		return
	var was: StringName = model.cover_until_moved
	model.cover_until_moved = &""
	events.append(GameEvent.new(GameEvent.Kind.COVER_CHANGED, model.player, model.id, {"ability": was, "lost": true}))
