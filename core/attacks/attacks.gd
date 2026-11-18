class_name Attacks
extends RefCounted
## Shooting, fighting and free attacks (docs/rules/attacks.md; brief 009),
## staged like a move with rolls in it (AttackResolution on
## GameState.resolution, carried on by each roll's on_resolved):
##
## 1. the target check (Shoot: when the action is declared; ShootBehaviour);
## 2. shooting into melee: a d6 if the target is in melee; on 1-3 the attack
##    goes against one of the attacker's own models in that melee (picked at
##    random through the dice service if there are several), on 4-6 against
##    the chosen enemy; a new target that is not a legal target (sight,
##    range) means a miss;
## 3. the attack roll: a success roll that may be critical, with the context
##    the modifier providers read (attack kind, off-hand, weapon);
## 4. on a success, the injury roll against the target (a critical noted in
##    its context); InjuryResultReaction applies the result;
## 5. the next attack of a Fight, or the end.
##
## No modifier is worked out here: every one comes from a provider in the
## Ruleset reading the request (see core_rules.json, "attack_modifiers" and
## "context_flags").

const RANGED: StringName = &"ranged"
const MELEE: StringName = &"melee"
## Context ids on attack and injury requests.
const ATTACK_KIND: StringName = &"attack_kind"
const OFF_HAND: StringName = &"off_hand"
const CRITICAL: StringName = &"critical"
const FREE_ATTACK: StringName = &"free_attack"
const SLOT: StringName = &"weapon_slot"
## Shooting into melee: a d6 of this or less hits one of the attacker's own models.
const INTO_MELEE_OWN_MAX: int = 3
## Range is measured with this much slack (a model placed exactly at range is in it).
const RANGE_SLACK: float = 0.0001


## Edge to edge between the two models' cylinders, in 3D, ignoring terrain.
static func distance(a: ModelState, b: ModelState) -> float:
	return MeleeZone.gap(a, b)


static func in_range(weapon: Weapon, a: ModelState, b: ModelState) -> bool:
	return distance(a, b) <= weapon.range_inches + RANGE_SLACK


## More than half the weapon's range away (exactly half is not long range).
static func is_long_range(weapon: Weapon, a: ModelState, b: ModelState) -> bool:
	return distance(a, b) > weapon.range_inches / 2.0 + RANGE_SLACK


## The slot a shot uses: `slot`, or for -1 the model's only ranged weapon
## (-1 if it has none or several).
static func shot_slot(state: GameState, model: ModelState, slot: int) -> int:
	if slot != -1:
		return slot
	var slots: Array[int] = model.weapon_slots(state.rules.weapons, Weapon.Kind.RANGED)
	return slots[0] if slots.size() == 1 else -1


## Why `attacker` may not shoot `target_id` with the weapon in `slot`, or ""
## (ruling 3 of brief 009).
static func shot_error(state: GameState, attacker: ModelState, slot: int, target_id: int) -> String:
	var used: int = shot_slot(state, attacker, slot)
	if used == -1:
		return "Choose which ranged weapon to shoot with."
	var weapon: Weapon = attacker.weapon_in(state.rules.weapons, used)
	if weapon == null:
		return "Model %d has no weapon %d." % [attacker.id, used]
	if not weapon.is_ranged():
		return "%s is not a ranged weapon." % weapon.name
	return target_error(state, attacker, weapon, state.get_model(target_id), target_id)


## Why `target` is not a legal target for `weapon` (on the table, an enemy
## unless `enemy_only` is false, in range, visible), or "".
static func target_error(
	state: GameState, attacker: ModelState, weapon: Weapon, target: ModelState, target_id: int, enemy_only: bool = true
) -> String:
	if target == null:
		return "No model with id %d." % target_id
	if target.id == attacker.id:
		return "A model cannot attack itself."
	if not target.on_table():
		return "Model %d is Out of Action." % target.id
	if enemy_only and target.player == attacker.player:
		return "Model %d is not an enemy." % target.id
	if weapon.is_ranged() and not in_range(weapon, attacker, target):
		return "Model %d is out of range: %.1f\" away, %s reaches %s." % [
			target.id, distance(attacker, target), weapon.name, weapon.range_text()
		]
	if weapon.is_ranged() and not state.rules.sight.can_see(state, attacker, target):
		return "Model %d cannot see model %d." % [attacker.id, target.id]
	return ""


## The attack roll for `attacker` against `target` with the weapon in
## `slot`, as data: what the pipeline rolls, and what the Shoot mode shows
## before the shot (RollPipeline.modifiers_for()).
static func attack_request(
	state: GameState, attacker: ModelState, target: ModelState, slot: int, attack_kind: StringName,
	off_hand: bool = false, action_id: StringName = &"", free: bool = false
) -> RollRequest:
	var weapon: Weapon = attacker.weapon_in(state.rules.weapons, slot)
	var what: String = "Free attack" if free else ("Shoot" if attack_kind == RANGED else "Melee attack")
	var request: RollRequest = RollRequest.success(
		attacker.player, attacker.id, action_id, false,
		"%s: %s%s against model %d" % [what, weapon.name if weapon != null else "?", " (off-hand)" if off_hand else "", target.id]
	)
	request.allows_critical = true
	request.target_id = target.id
	request.weapon_id = weapon.id if weapon != null else &""
	request.context = {ATTACK_KIND: attack_kind, OFF_HAND: off_hand, SLOT: slot, FREE_ATTACK: free}
	return request


## Shoot: one attack with the weapon in `slot` against `target_id` (already
## checked: ShootBehaviour.plan_for()).
static func start_shoot(
	state: GameState, model: ModelState, action: ActionDef, slot: int, target_id: int, events: Array[GameEvent]
) -> void:
	var attack: AttackResolution = _new_resolution(state, model, action.id, RANGED)
	state.resolution = attack
	_begin_attack(state, shot_slot(state, model, slot), target_id, events)


## Fight: one attack with each melee weapon, the player picking the weapon
## and target of each in turn (ATTACK_CHOICE) when there is a choice.
static func start_fight(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = _new_resolution(state, model, action.id, MELEE)
	attack.slots_left = model.weapon_slots(state.rules.weapons, Weapon.Kind.MELEE)
	state.resolution = attack
	_next_fight_attack(state, events)


## A free melee attack by `attacker` against `target` with one of its melee
## weapons (its player picks when it has more than one kind), inside the
## resolution under way; `done` is called once it is over.
static func start_free_attack(
	state: GameState, attacker: ModelState, target: ModelState, events: Array[GameEvent], done: Callable
) -> void:
	var slots: Array[int] = model_melee_slots(state, attacker)
	events.append(GameEvent.new(GameEvent.Kind.FREE_ATTACK, attacker.player, attacker.id, {
		"target_id": target.id, "no_weapon": slots.is_empty(),
	}))
	if slots.is_empty():
		done.call(state, events)
		return
	var attack: AttackResolution = _new_resolution(state, attacker, &"", MELEE)
	attack.model_id = state.turn.active_model_id
	attack.free = true
	attack.parent = state.resolution
	attack.done = done
	state.resolution = attack
	var options: Array[Vector2i] = []
	for slot: int in _distinct_slots(state, attacker, slots):
		options.append(Vector2i(slot, target.id))
	_choose_or_begin(state, attacker, options, "Free attack by model %d against model %d: choose its weapon." % [attacker.id, target.id], events)


static func model_melee_slots(state: GameState, model: ModelState) -> Array[int]:
	return model.weapon_slots(state.rules.weapons, Weapon.Kind.MELEE)


## Why `player` may not answer ATTACK_CHOICE with `slot` against `target_id`, or "".
static func choice_error(state: GameState, player: int, slot: int, target_id: int) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.ATTACK_CHOICE, player)
	if error != "":
		return error
	if not state.pending.attack_options.has(Vector2i(slot, target_id)):
		return "Not one of the attacks on offer: weapon %d against model %d." % [slot, target_id]
	return ""


## Answers ATTACK_CHOICE.
static func choose(state: GameState, slot: int, target_id: int, events: Array[GameEvent]) -> void:
	state.pending = null
	_begin_attack(state, slot, target_id, events)


static func _new_resolution(state: GameState, model: ModelState, action_id: StringName, kind: StringName) -> AttackResolution:
	var attack: AttackResolution = AttackResolution.new()
	attack.model_id = model.id if state.turn.active_model_id == model.id else state.turn.active_model_id
	attack.attacker_id = model.id
	attack.player = model.player
	attack.action_id = action_id
	attack.attack_kind = kind
	return attack


## One slot per different weapon among `slots` (two of the same weapon are
## one choice).
static func _distinct_slots(state: GameState, model: ModelState, slots: Array[int]) -> Array[int]:
	var seen: Array[StringName] = []
	var result: Array[int] = []
	for slot: int in slots:
		var id: StringName = model.weapons[slot]
		if not seen.has(id):
			seen.append(id)
			result.append(slot)
	return result


## The attacks a Fight may make next: each different weapon left against
## each enemy in melee with the attacker.
static func fight_options(state: GameState, attack: AttackResolution) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var enemies: Array[int] = MeleeZone.enemy_ids_within(state, attacker)
	for slot: int in _distinct_slots(state, attacker, attack.slots_left):
		for enemy: int in enemies:
			options.append(Vector2i(slot, enemy))
	return options


static func _next_fight_attack(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	if attack.end_reason != "" or not attacker.on_table() or attack.slots_left.is_empty():
		_finish(state, events)
		return
	var options: Array[Vector2i] = fight_options(state, attack)
	if options.is_empty():
		_finish(state, events)
		return
	var which: String = "first (main-hand)" if attack.attacks_made == 0 else "next (off-hand, -1 die)"
	_choose_or_begin(state, attacker, options, "Model %d fights: choose the weapon and target of its %s attack." % [attacker.id, which], events)


## Makes the attack if there is only one to make, else asks which.
static func _choose_or_begin(
	state: GameState, attacker: ModelState, options: Array[Vector2i], prompt: String, events: Array[GameEvent]
) -> void:
	if options.size() == 1:
		_begin_attack(state, options[0].x, options[0].y, events)
		return
	var decision: PendingDecision = PendingDecision.new(PendingDecision.Kind.ATTACK_CHOICE, attacker.player, prompt)
	decision.model_id = attacker.id
	decision.attack_options = options
	TurnFlow.ask(state, decision, events)


static func _begin_attack(state: GameState, slot: int, target_id: int, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var weapon: Weapon = attacker.weapon_in(state.rules.weapons, slot)
	attack.slot = slot
	attack.declared_target_id = target_id
	attack.target_id = target_id
	attack.slots_left.erase(slot)
	var off_hand: bool = attack.attacks_made > 0
	attack.attacks_made += 1
	events.append(GameEvent.new(GameEvent.Kind.ATTACK_STARTED, attacker.player, attacker.id, {
		"target_id": target_id, "weapon_id": weapon.id, "weapon": weapon.name, "slot": slot,
		"attack_kind": attack.attack_kind, "off_hand": off_hand, "free": attack.free,
	}))
	var target: ModelState = state.get_model(target_id)
	if attack.attack_kind == RANGED and MeleeZone.in_melee(state, target):
		var request: RollRequest = RollRequest.d6(attacker.player, attacker.id, target_id, attack.action_id, "Shooting into melee")
		request.weapon_id = weapon.id
		request.on_resolved = _on_into_melee
		RollPipeline.start(state, request, events)
		return
	_attack_roll(state, events)


static func _on_into_melee(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var declared: ModelState = state.get_model(attack.declared_target_id)
	var own: Array[ModelState] = []
	if result.total <= INTO_MELEE_OWN_MAX:
		for model: ModelState in MeleeZone.enemies_within(state, declared):
			if model.player == attacker.player:
				own.append(model)
	if not own.is_empty():
		var picked: ModelState = own[0] if own.size() == 1 else own[state.dice.pick(own.size())]
		attack.target_id = picked.id
	events.append(GameEvent.new(GameEvent.Kind.SHOT_INTO_MELEE, attacker.player, attacker.id, {
		"roll": result.total, "declared_id": declared.id, "target_id": attack.target_id,
		"own": attack.target_id != declared.id, "picked_from": own.size(),
	}))
	if attack.target_id != declared.id:
		var weapon: Weapon = attacker.weapon_in(state.rules.weapons, attack.slot)
		var error: String = target_error(state, attacker, weapon, state.get_model(attack.target_id), attack.target_id, false)
		if error != "":
			_miss(state, attack, "the shot goes towards model %d, not a legal target (%s)" % [attack.target_id, error.trim_suffix(".")], events)
			_attack_over(state, events)
			return
	_attack_roll(state, events)


static func _attack_roll(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var target: ModelState = state.get_model(attack.target_id)
	var request: RollRequest = attack_request(
		state, attacker, target, attack.slot, attack.attack_kind, attack.attacks_made > 1, attack.action_id, attack.free
	)
	request.on_resolved = _on_attack_roll
	RollPipeline.start(state, request, events)


static func _on_attack_roll(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var target: ModelState = state.get_model(attack.target_id)
	if not result.is_success() or not target.on_table():
		_miss(state, attack, "the attack roll failed", events)
		_attack_over(state, events)
		return
	var weapon: Weapon = state.get_model(attack.attacker_id).weapon_in(state.rules.weapons, attack.slot)
	var request: RollRequest = RollRequest.injury(attack.player, attack.attacker_id, target.id)
	request.action_id = attack.action_id
	request.weapon_id = weapon.id
	request.label = "Injury roll: %s against model %d" % [weapon.name, target.id]
	request.context = {ATTACK_KIND: attack.attack_kind, CRITICAL: result.is_critical(), SLOT: attack.slot, FREE_ATTACK: attack.free}
	request.on_resolved = _on_injury
	RollPipeline.start(state, request, events)


static func _on_injury(state: GameState, _result: RollResult, events: Array[GameEvent]) -> void:
	_attack_over(state, events)


static func _miss(state: GameState, attack: AttackResolution, reason: String, events: Array[GameEvent]) -> void:
	events.append(GameEvent.new(GameEvent.Kind.ATTACK_MISSED, attack.player, attack.attacker_id, {
		"target_id": attack.target_id, "reason": reason,
	}))


## One attack is over: the next of a Fight, or the end.
static func _attack_over(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	if attack.action_id != &"" and attack.attack_kind == MELEE and not attack.free:
		_next_fight_attack(state, events)
		return
	_finish(state, events)


## The action (or free attack) is over: what it sat inside goes on, and an
## activation that had to end (a failed risky roll) ends now.
static func _finish(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	state.resolution = attack.parent
	events.append(GameEvent.new(GameEvent.Kind.ATTACKS_FINISHED, attack.player, attack.attacker_id, {"free": attack.free}))
	if attack.free:
		if attack.end_reason != "":
			if attack.parent != null:
				if attack.parent.end_reason == "":
					attack.parent.end_reason = attack.end_reason
			else:
				TurnFlow.end_activation_when_done(state, events, attack.end_reason)
		attack.done.call(state, events)
		return
	if attack.end_reason != "" and state.turn.active_model_id == attack.model_id:
		TurnFlow.end_activation(state, events, attack.end_reason)
