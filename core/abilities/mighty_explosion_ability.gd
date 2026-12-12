class_name MightyExplosionAbility
extends Ability
## Mighty Explosion (Infernal Bomb): every model its blast hits and that is
## not taken Out of Action (Down ones too) is blown D3" in a straight line,
## rolled per model after its injury roll: the blast's target directly away
## from the attacker, every other model directly away from the blast's
## point (one exactly on the point is not blown). The blow-back is a
## LineMove (BLOWN): it stops at another model, impassable terrain or
## anything it could only cross by climbing; blown off a ledge it falls
## (Falling, with its injury roll).


func _init() -> void:
	super(&"mighty_explosion", "Mighty Explosion", "Every model hit and not taken Out of Action is blown D3\" straight away from the blast (its target: away from the attacker). It stops at models, impassable terrain and walls; off a ledge it falls.")


func after_blast_injury(state: GameState, attack: AttackResolution, model_id: int, events: Array[GameEvent], _done: Callable) -> bool:
	var model: ModelState = state.get_model(model_id)
	if model == null or not model.on_table() or model.is_deployable():
		return false
	if direction(state, attack, model) == Vector2.ZERO:
		return false
	var request: RollRequest = RollRequest.d3(attack.player, attack.attacker_id, model.id, attack.action_id, "%s: model %d blown back" % [label, model.id])
	request.on_resolved = MightyExplosionAbility.on_distance
	RollPipeline.start(state, request, events)
	return true


## Which way `model` is blown (x, z, unit length), or zero for not at all.
static func direction(state: GameState, attack: AttackResolution, model: ModelState) -> Vector2:
	var from: Vector3 = attack.point
	if model.id == attack.primary_id:
		from = state.get_model(attack.attacker_id).position
	var away: Vector2 = Vector2(model.position.x - from.x, model.position.z - from.z)
	if away.length() < LineMove.EPSILON * 10.0:
		return Vector2.ZERO
	return away.normalized()


static func on_distance(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var model: ModelState = state.get_model(result.request.target_id)
	var away: Vector2 = direction(state, attack, model)
	var line: LineMove.Plan = LineMove.plan(state, model, away, float(result.total), LineMove.Mode.BLOWN)
	events.append(GameEvent.new(GameEvent.Kind.BLOWN_AWAY, model.player, model.id, {
		"inches": result.total, "direction": away, "distance": line.cost, "reason": line.stop_reason,
		"falls": line.falls, "from": model.position, "to": line.end,
	}))
	attack.blown_falls = line.falls
	attack.blown_fall_over = line.fall_over
	if line.segments.is_empty():
		_after_line(state, model, events)
		return
	LineMove.run(state, model, line, attack.action_id, MightyExplosionAbility.on_end, {"blown": true}, events)


## StagedMove.on_end: back to the attack, then the fall if there is one.
static func on_end(state: GameState, staged: StagedMove, _stopped: bool, events: Array[GameEvent]) -> void:
	state.resolution = staged.parent
	_after_line(state, state.get_model(staged.model_id), events)


static func _after_line(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	if not attack.blown_falls or not model.on_table():
		Attacks.continue_blast(state, events)
		return
	attack.blown_falls = false
	var height: float = Falling.fall(state, model, attack.blown_fall_over, events, "blown off a ledge")
	if not Falling.hurts(height) or Abilities.floats(model):
		Attacks.continue_blast(state, events)
		return
	var request: RollRequest = Falling.injury_request(model, height, "falling %.1f\" after being blown off a ledge" % height)
	request.on_resolved = MightyExplosionAbility.on_fall_injury
	RollPipeline.start(state, request, events)


static func on_fall_injury(state: GameState, _result: RollResult, events: Array[GameEvent]) -> void:
	Attacks.continue_blast(state, events)
