class_name Hiding
extends RefCounted
## Brief 024, Hide (docs/rules/heretic-legion.md, Death Commando): a hidden
## model (ModelState.hidden) cannot be picked by an enemy as the target of a
## ranged attack or a charge (Attacks.target_error(), ChargePlanner). A BLAST
## still hits it, and models already in melee with it still fight it. It
## stops being hidden when it moves (any position change of its own: a move,
## a charge, a retreat, a fall, being moved), makes a ranged attack, or an
## enemy model comes within 1.5" of it (checked whenever a model moves).

## An enemy this close ends the hiding, inches (edge to edge).
const REVEAL: float = 1.5


## Why an enemy may not pick `target` as its target, or "".
static func target_error(target: ModelState) -> String:
	if target != null and target.hidden:
		return "Model %d is hidden (Hide): it cannot be picked as a target." % target.id
	return ""


## `model` is hidden now.
static func hide(model: ModelState, events: Array[GameEvent]) -> void:
	model.hidden = true
	events.append(GameEvent.new(GameEvent.Kind.HIDDEN_CHANGED, model.player, model.id, {"hidden": true}))


## `model` is no longer hidden (`why` for the log).
static func reveal(model: ModelState, why: String, events: Array[GameEvent]) -> void:
	if not model.hidden:
		return
	model.hidden = false
	events.append(GameEvent.new(GameEvent.Kind.HIDDEN_CHANGED, model.player, model.id, {"hidden": false, "reason": why}))


## `model` moved (or was moved, or fell): it is no longer hidden, and any
## hidden enemy it is now within 1.5" of is revealed.
static func after_move(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	reveal(model, "it moved", events)
	if not model.is_fighter():
		return
	for other: ModelState in state.models:
		if other.hidden and other.player != model.player and other.on_table():
			if Within.inches(MeleeZone.gap(model, other), REVEAL):
				reveal(other, "model %d came within %.1f\"" % [model.id, REVEAL], events)
