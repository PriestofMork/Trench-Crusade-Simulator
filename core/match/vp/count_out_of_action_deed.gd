class_name CountOutOfActionDeed
extends GloriousDeed
## Brief 026: one friendly model takes "models" enemy models Out of Action
## during the game, with attacks of "attack_kind" ("melee", "ranged", or ""
## for any). Out of Action through a fall the attack caused counts only for
## "" (any). Keeps, per model, how many it has taken out. Killer Instinct
## (two in melee), Head Hunter (two ranged), Reaper (three, any way).

var models: int = 2
var attack_kind: StringName = &""


func _init(p_label: String = "", p_models: int = 2, p_kind: StringName = &"") -> void:
	label = p_label
	models = p_models
	attack_kind = p_kind
	var how: String = "" if p_kind == &"" else (" with melee attacks" if p_kind == Attacks.MELEE else " with ranged attacks")
	meaning = "One model takes %d enemy models Out of Action%s during the game." % [p_models, how]


func observe(state: GameState, match_state: MatchState, event: GameEvent, events: Array[GameEvent]) -> void:
	if event.kind != GameEvent.Kind.MODEL_OUT_OF_ACTION:
		return
	if attack_kind != &"" and (event.data.get(Cause.VIA_FALL, false) or event.data.get(Cause.ATTACK_KIND, &"") != attack_kind):
		return
	var pair: Array[ModelState] = enemies_of(state, event)
	if pair.is_empty():
		return
	var counts: Dictionary = match_state.scratch_of(id)
	var key: String = str(pair[0].id)
	counts[key] = int(counts.get(key, 0)) + 1
	if int(counts[key]) >= models:
		complete(match_state, pair[0].player, "Model %d has taken %d enemy models Out of Action." % [pair[0].id, models], events)
