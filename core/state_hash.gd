class_name StateHash
extends RefCounted
## A hash of the game state (brief 015, ruling 8): both computers compute it
## after each applied command and compare. Built from plain data in a fixed
## order (sorted keys), so equal states give equal hashes: the models, the
## turn, warband flags, what core waits for, the dice service's position, the
## length of the command log and the match.


static func of(state: GameState) -> String:
	return JSON.stringify(data(state), "", true, true).sha256_text()


## The plain data the hash is made from.
static func data(state: GameState) -> Dictionary:
	var models: Array = []
	for model: ModelState in state.models:
		models.append({
			"id": model.id, "player": model.player, "position": DataReader.vec3(model.position), "base_mm": model.base_mm,
			"movement": model.movement, "down": model.down, "out_of_action": model.out_of_action,
			"markers": _keyed(model.markers), "spent": DataReader.names(model.spent_keywords), "uses": _keyed(model.item_uses),
			"weapons": DataReader.names(model.weapons), "equipment": DataReader.names(model.equipment),
			"cover_until_moved": String(model.cover_until_moved), "deployable": String(model.deployable),
			"hidden": model.hidden, "removed": model.removed,
		})
	var t: TurnState = state.turn
	var activated: Array = t.activated.keys()
	activated.sort()
	var result: Dictionary = {
		"models": models,
		"turn": {
			"turn": t.turn, "first": t.first_player, "to_act": t.player_to_act, "active": t.active_model_id,
			"activated": activated, "actions": DataReader.names(t.actions_used), "moved": t.move_action_used,
			"stood_up": t.stood_up, "charged": t.charged.duplicate(), "shots": t.shots.duplicate(), "effects": DataReader.names(t.effects),
			"team": t.team_ids.duplicate(), "parked": _keyed(t.parked), "team_hits": _keyed(t.team_hits), "forced": t.forced_model_id,
			"harrowing": t.harrowing.duplicate(),
		},
		"mines": _keyed(state.mines),
		"fireteams": state.fireteams.map(func(pair: Vector2i) -> Array: return [pair.x, pair.y]),
		"flags": [_keyed(state.warbands[0].flags), _keyed(state.warbands[1].flags)],
		"dice": str(state.dice.get_state()),
		"history": state.history.size(),
		"rolling": state.active_roll != null,
		"resolving": state.resolution != null,
		"interrupts": state.interrupts.size(),
		"pending": null,
		"match": null,
	}
	var p: PendingDecision = state.pending
	if p != null:
		result["pending"] = {
			"kind": int(p.kind), "player": p.player, "model": p.model_id, "budget": p.budget, "prompt": p.prompt,
			"by": p.by_id, "can_stop": p.can_stop, "entry": p.entry, "zone": p.zone, "action": String(p.action_id),
		}
	var m: MatchState = state.match_state
	if m != null:
		result["match"] = {
			"phase": int(m.phase), "zones": m.zones.duplicate(), "vp": m.vp.duplicate(), "winner": m.winner,
			"late": m.late_stage, "last_placer": m.last_placer, "to_place": str(m.to_place), "end": m.end_reason,
			"random": m.hash_data(),
		}
	return result


## A dictionary with string keys (JSON object keys), values as they are.
static func _keyed(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in source:
		result[str(key)] = source[key]
	return result
