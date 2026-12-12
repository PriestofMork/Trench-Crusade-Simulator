class_name TurnState
extends RefCounted
## Where the game is in the turn sequence (docs/rules/turn-structure.md).
## Plain data; changed only through TurnFlow by commands.

## 0 until the game starts.
var turn: int = 0
## The player who chose (or was chosen) to activate first this turn, or -1.
var first_player: int = -1
## The player whose turn it is to activate a model, or -1 while that is not
## decided yet.
var player_to_act: int = -1
## The model whose activation is under way, or -1 between activations.
var active_model_id: int = -1
## Ids of the models that have activated (or are activating) this turn.
var activated: Dictionary[int, bool] = {}
## Ids of the actions the active model has taken this activation.
var actions_used: Array[StringName] = []
## Whether the active model has taken a move action this activation.
var move_action_used: bool = false
## Whether the active model stood up at the start of this activation.
var stood_up: bool = false
## Ids of the models the active model charged this activation (ruling 8 of
## brief 007: every enemy within 1" where the charge ended), for later rules.
var charged: Array[int] = []
## The weapon slots the active model has shot with this activation, one per
## Shoot action (brief 010: a second Shoot, HEAVY, ASSAULT, RELOAD).
var shots: Array[int] = []
## Rules in effect for the active model for the rest of this activation, by
## id (Aim after a successful Aim roll; ruling 7 of brief 011).
var effects: Array[StringName] = []
## Brief 023, Fireteams: the models of the joint activation under way (the
## active one first when it began), empty for a model activating alone.
var team_ids: Array[int] = []
## The activation fields (fields()) of the team member that is not acting
## right now, by model id. switch_to() swaps them with the active ones.
var parked: Dictionary[int, Dictionary] = {}
## Per team member, the ids of the enemies its attacks hit in this joint
## activation (Concentrated Attack).
var team_hits: Dictionary[int, Array] = {}
## Hold Your Fire! (brief 023): the model the player to act must activate
## next, or -1. Cleared when an activation begins or the turn ends.
var forced_model_id: int = -1
## Brief 024, Harrowing Assault: the enemies the active model's Tartarus
## Claws took Down or Out of Action this activation (its 3" move was then
## offered; empty if not). A per-model field (fields()).
var harrowing: Array[int] = []


func has_activated(model_id: int) -> bool:
	return activated.has(model_id)


func has_effect(effect_id: StringName) -> bool:
	return effects.has(effect_id)


func action_used(action_id: StringName) -> bool:
	return actions_used.has(action_id)


## The per-model fields of the activation under way (everything but the
## active model's id), as copies.
func fields() -> Dictionary:
	return {
		"actions_used": actions_used.duplicate(), "move_action_used": move_action_used, "stood_up": stood_up,
		"charged": charged.duplicate(), "shots": shots.duplicate(), "effects": effects.duplicate(),
		"harrowing": harrowing.duplicate(),
	}


func load_fields(data: Dictionary) -> void:
	actions_used.assign(data.get("actions_used", []))
	move_action_used = data.get("move_action_used", false)
	stood_up = data.get("stood_up", false)
	charged.assign(data.get("charged", []))
	shots.assign(data.get("shots", []))
	effects.assign(data.get("effects", []))
	harrowing.assign(data.get("harrowing", []))


func clear_fields() -> void:
	actions_used.clear()
	move_action_used = false
	stood_up = false
	charged.clear()
	shots.clear()
	effects.clear()
	harrowing.clear()


## Makes parked team member `model_id` the active one, parking the one that
## was (Fireteams). Doing it again the other way puts things back.
func switch_to(model_id: int) -> void:
	if not parked.has(model_id):
		return
	var data: Dictionary = parked[model_id]
	parked.erase(model_id)
	parked[active_model_id] = fields()
	load_fields(data)
	active_model_id = model_id


## Whether `model_id` is in the activation under way (active, or its parked partner).
func in_activation(model_id: int) -> bool:
	return model_id != -1 and (active_model_id == model_id or parked.has(model_id))


## The copy undo snapshots keep.
func copy() -> TurnState:
	var c: TurnState = TurnState.new()
	c.turn = turn
	c.first_player = first_player
	c.player_to_act = player_to_act
	c.active_model_id = active_model_id
	c.activated = activated.duplicate()
	c.actions_used = actions_used.duplicate()
	c.move_action_used = move_action_used
	c.stood_up = stood_up
	c.charged = charged.duplicate()
	c.shots = shots.duplicate()
	c.effects = effects.duplicate()
	c.team_ids = team_ids.duplicate()
	c.parked = parked.duplicate(true)
	c.team_hits = team_hits.duplicate(true)
	c.forced_model_id = forced_model_id
	c.harrowing = harrowing.duplicate()
	return c
