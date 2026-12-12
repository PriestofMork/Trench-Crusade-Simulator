class_name Attacks
extends RefCounted
## Shooting, fighting and free attacks (docs/rules/attacks.md; briefs 009 and
## 010), staged like a move with rolls in it (AttackResolution on
## GameState.resolution, carried on by each roll's on_resolved):
##
## 1. the target check (Shoot: when the action is declared; ShootBehaviour);
## 2. shooting into melee: a d6 if the target is in melee (not for a shot at
##    an enemy the shooter is itself in melee with: a weapon that may be shot
##    in melee, PISTOL); on 1-3 the attack goes against one of the
##    attacker's own models in that melee (picked at random through the dice
##    service if there are several), on 4-6 against the chosen enemy; a new
##    target that is not a legal target (sight, range) means a miss;
## 3. the attack roll: a success roll that may be critical, with the context
##    the modifier providers read (attack kind, off-hand, weapon); or none,
##    if a keyword of the weapon says it hits automatically (FLAMETHROWER);
## 4. on a hit, the injury roll against the target (a critical noted in its
##    context); InjuryResultReaction applies the result;
## BLAST (brief 014): the attack is made against a point (the target's base
## centre, or a point on a floor: start_shoot() with `has_point`), with no
## shooting-into-melee d6; on a hit every model Blast.hits() names gets an
## injury roll, the chosen target first, then nearest first, only the chosen
## target with the critical die. A miss with SCATTER (total below 7) asks
## the opponent where the point goes, exactly 7 - total inches away and in
## sight of it (SCATTER decision; a miss if no such spot exists), and the
## blast hits there with no roll. FUMBLE: an attack roll of 2 hits the attacker itself.
## 5. the next attack: of a Fight (each melee weapon, as many times as its
##    keywords say: CLEAVE), of a Shoot (AUTOMATIC: the weapon's further
##    attacks, each against a target the player picks among the legal ones
##    its keywords offer), of a free attack (CLEAVE), or the end. At the end,
##    a keyword of the weapon shot may end the activation (RELOAD).
##
## No modifier is worked out here and no keyword is named: modifiers come
## from providers in the Ruleset, weapon properties through Keywords.

const RANGED: StringName = &"ranged"
const MELEE: StringName = &"melee"
## Context ids on attack and injury requests.
const ATTACK_KIND: StringName = &"attack_kind"
## Context id on an attack's injury roll: the sources of the attack roll's
## modifiers (brief 012: the Sniper deed needs long range and cover).
const ATTACK_MODIFIERS: StringName = &"attack_modifiers"
const OFF_HAND: StringName = &"off_hand"
const CRITICAL: StringName = &"critical"
const FREE_ATTACK: StringName = &"free_attack"
const SLOT: StringName = &"weapon_slot"
## Shooting into melee: a d6 of this or less hits one of the attacker's own models.
const INTO_MELEE_OWN_MAX: int = 3
## Context id on the attack roll at a point on the ground (BLAST): the
## point (Vector3); the request then has no target model.
const TARGET_POINT: StringName = &"target_point"
## SCATTER: a missed roll scatters by this minus its total, inches.
const SCATTER_FROM: int = 7
## FUMBLE: an attack roll of this total hits the attacker.
const FUMBLE_TOTAL: int = 2
## Context id on an injury roll (brief 023): the attacker's Fireteam partner
## hit this target earlier in the joint activation (Concentrated Attack).
const CONCENTRATED: StringName = &"concentrated_attack"
## Brief 024: ATTACK_CHOICE answered with this slot stops the Fight (can_stop).
const STOP: int = -1
## Brief 024: on an injury roll, the model was the attack's own target (the
## declared one on a success, or the one under a scattered point), not just
## caught in the blast (Infernal Strike).
const PRIMARY: StringName = &"primary_target"
## Brief 024: on a blast's injury rolls, the blast's point (Duck).
const BLAST_POINT: StringName = &"blast_point"


## Edge to edge between the two models' cylinders, in 3D, ignoring terrain.
static func distance(a: ModelState, b: ModelState) -> float:
	return MeleeZone.gap(a, b)


static func in_range(weapon: Weapon, a: ModelState, b: ModelState) -> bool:
	return Within.inches(distance(a, b), weapon.range_inches)


## More than half the weapon's range away (exactly half is not long range).
static func is_long_range(weapon: Weapon, a: ModelState, b: ModelState) -> bool:
	return not Within.inches(distance(a, b), weapon.range_inches / 2.0)


## From `attacker`'s base edge to `point`, in 3D (ruling 2 of brief 014).
static func point_distance(attacker: ModelState, point: Vector3) -> float:
	return Blast.distance_to(attacker, point)


static func point_is_long_range(weapon: Weapon, attacker: ModelState, point: Vector3) -> bool:
	return not Within.inches(point_distance(attacker, point), weapon.range_inches / 2.0)


## The slot a shot uses: `slot`, or for -1 the weapon of the model's first
## Shoot this activation (a second Shoot), else its only ranged weapon (-1
## if it has none or several).
static func shot_slot(state: GameState, model: ModelState, slot: int) -> int:
	if slot != -1:
		return slot
	if state.turn.active_model_id == model.id and not state.turn.shots.is_empty():
		return state.turn.shots[0]
	var slots: Array[int] = model.weapon_slots(state.rules.items, Weapon.Kind.RANGED)
	return slots[0] if slots.size() == 1 else -1


## Why `attacker` may not shoot `target_id` with the weapon in `slot`, or ""
## (ruling 3 of brief 009): the weapon's own conditions now
## (ShootBehaviour.slot_error()), then the target.
static func shot_error(state: GameState, attacker: ModelState, slot: int, target_id: int) -> String:
	var used: int = shot_slot(state, attacker, slot)
	var error: String = shot_weapon_error(state, attacker, used)
	if error != "":
		return error
	var weapon: Weapon = attacker.weapon_in(state.rules.items, used)
	return shot_target_error(state, attacker, weapon, state.get_model(target_id), target_id)


## Why `attacker` may not shoot at `point` on a floor with the weapon in
## `slot`, or "" (rulings 1 and 2 of brief 014).
static func point_shot_error(state: GameState, attacker: ModelState, slot: int, point: Vector3) -> String:
	var used: int = shot_slot(state, attacker, slot)
	var error: String = shot_weapon_error(state, attacker, used)
	if error != "":
		return error
	return point_target_error(state, attacker, attacker.weapon_in(state.rules.items, used), point)


## Why `point` is not a legal target for `weapon` shot by `attacker`, or "":
## only a BLAST weapon that is not a grenade may target the ground; the
## point is on a floor, within range of the attacker's base edge, and the
## attacker sees it; a shooter in melee may only shoot an enemy it is in
## melee with.
static func point_target_error(state: GameState, attacker: ModelState, weapon: Weapon, point: Vector3) -> String:
	if Keywords.blast_radius(weapon, attacker) <= 0.0:
		return "%s can only target a model (it has no BLAST)." % weapon.name
	if Keywords.blast_needs_model(weapon, attacker):
		return "%s is a grenade: it must target a model, not the ground." % weapon.name
	var error: String = Blast.floor_error(state, point)
	if error != "":
		return error
	if MeleeZone.in_melee(state, attacker):
		return "In melee: model %d can only shoot an enemy it is in melee with." % attacker.id
	var distance: float = point_distance(attacker, point)
	if not Within.inches(distance, weapon.range_inches):
		return "That point is out of range: %.1f\" away, %s reaches %s." % [distance, weapon.name, weapon.range_text()]
	if not Blast.sees(state, point, attacker):
		return "Model %d cannot see that point." % attacker.id
	return ""


## Why `attacker` may not shoot the weapon in `used` now (its own conditions,
## not the target), or "".
static func shot_weapon_error(state: GameState, attacker: ModelState, used: int) -> String:
	if used == -1:
		return "Choose which ranged weapon to shoot with."
	var action: ActionDef = null
	for definition: ActionDef in state.rules.actions:
		if definition.behaviour is ShootBehaviour:
			action = definition
	if action != null:
		var error: String = ShootBehaviour.slot_error(state, attacker, action, used)
		if error != "":
			return error
	var weapon: Weapon = attacker.weapon_in(state.rules.items, used)
	if weapon == null:
		return "Model %d has no weapon %d." % [attacker.id, used]
	if not weapon.is_ranged():
		return "%s is not a ranged weapon." % weapon.name
	return ""


## target_error() for a shot, and a shooter in melee (with a weapon that may
## be shot there) may only shoot an enemy it is in melee with.
static func shot_target_error(state: GameState, attacker: ModelState, weapon: Weapon, target: ModelState, target_id: int) -> String:
	var error: String = target_error(state, attacker, weapon, target, target_id)
	if error != "":
		return error
	if MeleeZone.in_melee(state, attacker) and not MeleeZone.enemy_ids_within(state, attacker).has(target_id):
		return "In melee: model %d can only shoot an enemy it is in melee with." % attacker.id
	return ""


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
	if weapon.is_ranged() and target.player != attacker.player and Hiding.target_error(target) != "":
		# Brief 024: a hidden model is never picked as a ranged target.
		return Hiding.target_error(target)
	if weapon.is_ranged() and not in_range(weapon, attacker, target):
		return "Model %d is out of range: %.1f\" away, %s reaches %s." % [
			target.id, distance(attacker, target), weapon.name, weapon.range_text()
		]
	if weapon.is_ranged() and not state.rules.sight.can_see(state, attacker, target):
		return "Model %d cannot see model %d." % [attacker.id, target.id]
	return ""


## Whether a shot by `attacker` with `weapon` at `target` goes through the
## shooting-into-melee d6: the target is in melee, unless the shooter is in
## melee with it with a weapon that may be shot there.
static func shoots_into_melee(state: GameState, attacker: ModelState, weapon: Weapon, target: ModelState) -> bool:
	if not MeleeZone.in_melee(state, target):
		return false
	if MeleeZone.is_within(MeleeZone.gap(attacker, target)) and Keywords.shoots_in_melee(weapon, attacker):
		return false
	return true


## The attack roll for `attacker` against `target` with the weapon in
## `slot`, as data: what the pipeline rolls, and what the Shoot mode shows
## before the shot (RollPipeline.modifiers_for()).
## `target` null: an attack at `point` on the ground (BLAST; brief 014).
static func attack_request(
	state: GameState, attacker: ModelState, target: ModelState, slot: int, attack_kind: StringName,
	off_hand: bool = false, action_id: StringName = &"", free: bool = false, point: Vector3 = Vector3.ZERO
) -> RollRequest:
	var weapon: Weapon = attacker.weapon_in(state.rules.items, slot)
	var what: String = "Free attack" if free else ("Shoot" if attack_kind == RANGED else "Melee attack")
	var against: String = ("model %d" % target.id) if target != null else "a point on the ground"
	var request: RollRequest = RollRequest.success(
		attacker.player, attacker.id, action_id, false,
		"%s: %s%s against %s" % [what, weapon.name if weapon != null else "?", " (off-hand)" if off_hand else "", against]
	)
	request.allows_critical = true
	request.target_id = target.id if target != null else -1
	request.weapon_id = weapon.id if weapon != null else &""
	request.context = {ATTACK_KIND: attack_kind, OFF_HAND: off_hand, SLOT: slot, FREE_ATTACK: free}
	if target == null:
		request.context[TARGET_POINT] = point
	return request


## Shoot: the attacks of the weapon in `slot`, the first against `target_id`,
## or with `has_point` against `point` on the ground (already checked:
## ShootBehaviour.plan_for()). A weapon with USES PER GAME counts a use.
static func start_shoot(
	state: GameState, model: ModelState, action: ActionDef, slot: int, target_id: int, events: Array[GameEvent],
	has_point: bool = false, point: Vector3 = Vector3.ZERO
) -> void:
	var attack: AttackResolution = _new_resolution(state, model, action.id, RANGED)
	state.resolution = attack
	# Brief 024: a ranged attack ends the shooter's hiding.
	Hiding.reveal(model, "it made a ranged attack", events)
	var used: int = shot_slot(state, model, slot)
	if state.turn.active_model_id == model.id:
		state.turn.shots.append(used)
	var weapon: Weapon = model.weapon_in(state.rules.items, used)
	if weapon != null and weapon.uses_per_game > 0:
		model.item_uses[used] = model.uses_of(used) + 1
	_begin_attack(state, used, -1 if has_point else target_id, events, point)


## Fight: the attacks of each melee weapon (one each, more with CLEAVE), the
## player picking the weapon and target of each in turn (ATTACK_CHOICE) when
## there is a choice. A two-handed melee weapon goes first (ruling 20).
static func start_fight(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = _new_resolution(state, model, action.id, MELEE)
	for slot: int in model.weapon_slots(state.rules.items, Weapon.Kind.MELEE):
		for i: int in Keywords.attack_count(model.weapon_in(state.rules.items, slot), model, MELEE):
			attack.slots_left.append(slot)
	state.resolution = attack
	_next_fight_attack(state, events)


## A free melee attack by `attacker` against `target` with one of its melee
## weapons (its player picks when it has more than one kind; its keywords
## may give it more attacks: CLEAVE), inside the resolution under way;
## `done` is called once it is over.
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
	for slot: int in _distinct_slots(attacker, slots, -1):
		options.append(Vector2i(slot, target.id))
	_choose_or_begin(state, attacker, options, "Free attack by model %d against model %d: choose its weapon." % [attacker.id, target.id], events)


## Whether the weapon in `slot` is one `model` uses instead of all its other
## melee weapons (the Shovel of Dug In; brief 023).
static func is_alternative(model: ModelState, slot: int) -> bool:
	return slot >= 0 and slot < model.weapons.size() and ItemCatalog.is_rules_item(model.weapons[slot])


static func model_melee_slots(state: GameState, model: ModelState) -> Array[int]:
	return model.weapon_slots(state.rules.items, Weapon.Kind.MELEE)


## Why `player` may not answer ATTACK_CHOICE with `slot` against `target_id`, or "".
static func choice_error(state: GameState, player: int, slot: int, target_id: int) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.ATTACK_CHOICE, player)
	if error != "":
		return error
	if slot == STOP and state.pending.can_stop:
		return ""
	if not state.pending.attack_options.has(Vector2i(slot, target_id)):
		return "Not one of the attacks on offer: weapon %d against model %d." % [slot, target_id]
	return ""


## Answers ATTACK_CHOICE.
static func choose(state: GameState, slot: int, target_id: int, events: Array[GameEvent]) -> void:
	if slot == STOP:
		stop_fight(state, events)
		return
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


## One slot per different choice among `slots`: two of the same weapon are
## one choice, unless one of them is the main-hand weapon `main_slot`.
static func _distinct_slots(model: ModelState, slots: Array[int], main_slot: int) -> Array[int]:
	var seen: Array[String] = []
	var result: Array[int] = []
	for slot: int in slots:
		var key: String = "%s/%s" % [model.weapons[slot], slot == main_slot]
		if not seen.has(key):
			seen.append(key)
			result.append(slot)
	return result


## The attacks a Fight may make next: each different weapon left against
## each enemy in melee with the attacker. The first attack, if the model has
## a two-handed melee weapon among them, must be with it (ruling 20).
static func fight_options(state: GameState, attack: AttackResolution) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var enemies: Array[int] = MeleeZone.enemy_ids_within(state, attacker)
	var slots: Array[int] = attack.slots_left
	if attack.slot != -1 and slots.has(attack.slot):
		# The weapon just used has attacks left (CLEAVE (X)): they are all
		# made with it, only their targets are chosen.
		slots = [attack.slot] as Array[int]
	elif attack.main_slot == -1:
		var two_handed: Array[int] = []
		var alternatives: Array[int] = []
		for slot: int in slots:
			if is_alternative(attacker, slot):
				# Used instead of every other melee weapon (the Shovel; brief 023).
				alternatives.append(slot)
			elif built_in_free(attacker, slot):
				# Brief 024 (Assault Beast): built-in weapons hold no hands.
				continue
			elif Keywords.two_handed_melee(attacker.weapon_in(state.rules.items, slot), attacker):
				two_handed.append(slot)
		if not two_handed.is_empty():
			slots = two_handed + alternatives
	for slot: int in _distinct_slots(attacker, slots, attack.main_slot):
		for enemy: int in enemies:
			options.append(Vector2i(slot, enemy))
	# Brief 024: the attacker's abilities may narrow them (Assault Beast).
	for ability: Ability in attacker.abilities:
		options = ability.fight_options(state, attacker, attack, options)
	return options


## Whether `slot` holds one of the unit's own weapons and they take no hands
## (brief 024, Assault Beast).
static func built_in_free(attacker: ModelState, slot: int) -> bool:
	if attacker.unit == null or slot < 0 or slot >= attacker.weapons.size():
		return false
	return attacker.unit.pre_equipped.has(attacker.weapons[slot]) and Abilities.built_in_weapons_take_no_hands(attacker)


## Whether `attacker` may stop its Fight before the next attack (brief 024).
static func fight_may_stop(state: GameState, attacker: ModelState, attack: AttackResolution) -> bool:
	if attack.attacks_made == 0:
		return false
	for ability: Ability in attacker.abilities:
		if ability.fight_may_stop(state, attacker, attack):
			return true
	return false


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
	var which: String = "first (main-hand)" if attack.attacks_made == 0 else "next (another weapon is off-hand, -1 die)"
	var prompt: String = "Model %d fights: choose the weapon and target of its %s attack." % [attacker.id, which]
	if fight_may_stop(state, attacker, attack):
		# Brief 024 (Assault Beast): a further attack is the player's choice.
		var decision: PendingDecision = PendingDecision.new(PendingDecision.Kind.ATTACK_CHOICE, attacker.player, prompt + " Or stop attacking.")
		decision.model_id = attacker.id
		decision.attack_options = options
		decision.can_stop = true
		TurnFlow.ask(state, decision, events)
		return
	_choose_or_begin(state, attacker, options, prompt, events)


## Brief 024: the player stops the Fight before its next attack (only when
## ATTACK_CHOICE says can_stop).
static func stop_fight(state: GameState, events: Array[GameEvent]) -> void:
	state.pending = null
	var attack: AttackResolution = state.resolution as AttackResolution
	attack.slots_left.clear()
	_finish(state, events)


## The next of a Shoot's attacks (AUTOMATIC): against one of the targets the
## weapon's keywords offer that is a legal target now; the player picks when
## there are several; none left means the remaining attacks are lost.
static func _next_shot(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.slot)
	var candidates: Array[int] = []
	for entry: KeywordEntry in Keywords.active(weapon, [attacker]):
		for id: int in entry.keyword.follow_up_targets(state, attacker, attack.targets, entry.value):
			if not candidates.has(id):
				candidates.append(id)
	# An ability of the weapon may narrow them (Focused Fire: the same target).
	candidates = Abilities.follow_up_targets(state, attacker, weapon, attack.targets, candidates)
	candidates.sort()
	var options: Array[Vector2i] = []
	for id: int in candidates:
		if shot_target_error(state, attacker, weapon, state.get_model(id), id) == "":
			options.append(Vector2i(attack.slot, id))
	if options.is_empty():
		events.append(GameEvent.new(GameEvent.Kind.ATTACKS_LOST, attack.player, attacker.id, {
			"lost": attack.slots_left.size(), "weapon": weapon.name, "after_id": attack.declared_target_id,
		}))
		attack.slots_left.clear()
		_finish(state, events)
		return
	_choose_or_begin(state, attacker, options, "Model %d's next attack with the %s (%d left): choose its target." % [
		attacker.id, weapon.name, attack.slots_left.size()
	], events)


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


## `target_id` -1: a BLAST attack at `point` on the ground.
static func _begin_attack(state: GameState, slot: int, target_id: int, events: Array[GameEvent], point: Vector3 = Vector3.ZERO) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var weapon: Weapon = attacker.weapon_in(state.rules.items, slot)
	var target: ModelState = state.get_model(target_id)
	attack.slot = slot
	attack.attack_modifiers.clear()
	attack.declared_target_id = target_id
	attack.target_id = target_id
	attack.blast_hits.clear()
	attack.critical_id = -1
	attack.primary_id = -1
	# BLAST (brief 014): the point is the target's base centre, or the one chosen.
	attack.has_point = attack.attack_kind == RANGED and Keywords.blast_radius(weapon, attacker) > 0.0
	attack.point = target.position if target != null else point
	if attack.attack_kind == RANGED and target != null:
		attack.targets.append(target_id)
	attack.slots_left.erase(slot)
	if attack.main_slot == -1:
		attack.main_slot = slot
		if attack.free or attack.attack_kind == RANGED:
			# The further attacks of the one weapon used (AUTOMATIC, CLEAVE).
			for i: int in Keywords.attack_count(weapon, attacker, attack.attack_kind) - 1:
				attack.slots_left.append(slot)
	if attack.attack_kind == MELEE and not attack.free and attack.attacks_made == 0:
		# A weapon used instead of the others (the Shovel) is used alone, or not at all.
		for other: int in attack.slots_left.duplicate():
			if is_alternative(attacker, slot) != is_alternative(attacker, other) or (is_alternative(attacker, other) and other != slot):
				attack.slots_left.erase(other)
	attack.off_hand = attack.attack_kind == MELEE and slot != attack.main_slot
	attack.attacks_made += 1
	var started: Dictionary = {
		"target_id": target_id, "weapon_id": weapon.id, "weapon": weapon.name, "slot": slot,
		"attack_kind": attack.attack_kind, "off_hand": attack.off_hand, "free": attack.free,
		"number": attack.attacks_made, "left": attack.slots_left.size(),
	}
	if attack.has_point:
		started["point"] = attack.point
		started["blast"] = Keywords.blast_radius(weapon, attacker)
	events.append(GameEvent.new(GameEvent.Kind.ATTACK_STARTED, attacker.player, attacker.id, started))
	# A BLAST attack makes no shooting-into-melee d6: it hits the whole melee
	# instead (see _blast).
	if attack.attack_kind == RANGED and not attack.has_point and shoots_into_melee(state, attacker, weapon, target):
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
			if model.player == attacker.player and not model.is_deployable():
				own.append(model)
	if not own.is_empty():
		var picked: ModelState = own[0] if own.size() == 1 else own[state.dice.pick(own.size())]
		attack.target_id = picked.id
	events.append(GameEvent.new(GameEvent.Kind.SHOT_INTO_MELEE, attacker.player, attacker.id, {
		"roll": result.total, "declared_id": declared.id, "target_id": attack.target_id,
		"own": attack.target_id != declared.id, "picked_from": own.size(),
	}))
	if attack.target_id != declared.id:
		var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.slot)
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
	var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.slot)
	var no_roll: KeywordEntry = Keywords.no_roll_entry(weapon, attacker, target)
	if no_roll != null:
		events.append(GameEvent.new(GameEvent.Kind.ATTACK_AUTO_HIT, attack.player, attacker.id, {
			"target_id": attack.target_id, "keyword": no_roll.keyword.label, "weapon": weapon.name,
		}))
		if attack.has_point:
			_blast(state, attack.target_id, false, events)
		else:
			_injury_roll(state, false, events)
		return
	var request: RollRequest = attack_request(
		state, attacker, target, attack.slot, attack.attack_kind, attack.off_hand, attack.action_id, attack.free, attack.point
	)
	request.on_resolved = _on_attack_roll
	RollPipeline.start(state, request, events)


static func _on_attack_roll(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.slot)
	var target: ModelState = state.get_model(attack.target_id)
	attack.attack_modifiers.clear()
	for modifier: RollModifier in result.modifiers:
		if modifier.source != &"" and not attack.attack_modifiers.has(modifier.source):
			attack.attack_modifiers.append(modifier.source)
	# FUMBLE (ruling 8a of brief 014): a 2 lands at the attacker's feet.
	if result.total == FUMBLE_TOTAL and Keywords.fumbles(weapon, attacker):
		_fumble(state, events)
		return
	if not result.is_success() or (target != null and not target.on_table()):
		if attack.has_point and result.total < SCATTER_FROM and Keywords.scatters(weapon, attacker):
			var distance: int = SCATTER_FROM - result.total
			if Blast.any_scatter_spot(state, attack.point, float(distance)):
				_ask_scatter(state, distance, events)
				return
			_miss(state, attack, "it cannot scatter: no spot %d\" away has sight to the target point" % distance, events)
			_attack_over(state, events)
			return
		_miss(state, attack, "the attack roll failed", events)
		_attack_over(state, events)
		return
	if attack.has_point:
		_blast(state, attack.target_id, result.is_critical(), events)
		return
	_injury_roll(state, result.is_critical(), events)


## FUMBLE: a hit against the attacker itself, no critical die: a blast at
## the centre of its base, or one injury roll against it.
static func _fumble(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.slot)
	events.append(GameEvent.new(GameEvent.Kind.FUMBLED, attack.player, attacker.id, {"weapon": weapon.name}))
	if attack.has_point:
		attack.point = attacker.position
		_blast(state, -1, false, events)
		return
	attack.target_id = attacker.id
	_injury_roll(state, false, events)


## SCATTER: the opponent moves the point exactly `distance` inches.
static func _ask_scatter(state: GameState, distance: int, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.SCATTER, 1 - attack.player,
		"The blast missed and scatters: move its point exactly %d\", to a spot in sight of it." % distance
	)
	decision.model_id = attack.attacker_id
	decision.scatter_from = attack.point
	decision.budget = float(distance)
	TurnFlow.ask(state, decision, events)


## Why `player` may not answer SCATTER with `point`, or "".
static func scatter_error(state: GameState, player: int, point: Vector3) -> String:
	var error: String = PendingDecision.check(state, PendingDecision.Kind.SCATTER, player)
	if error != "":
		return error
	return Blast.scatter_error(state, state.pending.scatter_from, state.pending.budget, point)


## Answers SCATTER: the point lands (on the highest floor there) and the
## blast hits around it, with no roll and no critical die.
static func scatter(state: GameState, point: Vector3, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var allowed: float = state.pending.budget
	state.pending = null
	var from: Vector3 = attack.point
	attack.point = Blast.landing(state, point)
	events.append(GameEvent.new(GameEvent.Kind.SCATTERED, attack.player, attack.attacker_id, {
		"from": from, "to": attack.point, "max": allowed,
		"distance": Vector2(from.x, from.z).distance_to(Vector2(attack.point.x, attack.point.z)),
	}))
	_blast(state, -1, false, events)


## A blast at attack.point hits (ruling 4): the models Blast.hits() names
## each get an injury roll, `critical_id` (the chosen model target, or -1)
## first, and the only one with the critical die if `critical`.
static func _blast(state: GameState, critical_id: int, critical: bool, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var attacker: ModelState = state.get_model(attack.attacker_id)
	var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.slot)
	var radius: float = Keywords.blast_radius(weapon, attacker)
	var hit: Array[int] = Blast.hits(state, attack.point, radius, attack.player)
	# A hit on a model in melee (not a scatter or a fumble) also hits every
	# model in that melee, each once (attacks.md, "Shooting into melee").
	if critical_id != -1:
		for id: int in Blast.melee_of(state, state.get_model(critical_id)):
			if not hit.has(id):
				hit.append(id)
	if critical_id != -1 and hit.has(critical_id):
		hit.erase(critical_id)
		hit.push_front(critical_id)
	attack.blast_hits = hit.duplicate()
	attack.critical_id = critical_id if critical else -1
	attack.primary_id = critical_id if critical_id != -1 else _model_under(state, attack.point, hit)
	events.append(GameEvent.new(GameEvent.Kind.BLAST_HITS, attack.player, attacker.id, {
		"point": attack.point, "radius": radius, "hit_ids": hit, "weapon": weapon.name,
	}))
	_next_blast_injury(state, events)


## The next injury roll of a blast, or the attack is over.
static func _next_blast_injury(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	while not attack.blast_hits.is_empty():
		var id: int = attack.blast_hits.pop_front()
		var model: ModelState = state.get_model(id)
		if model == null or not model.on_table():
			continue
		attack.target_id = id
		_injury_roll(state, id == attack.critical_id, events, _on_blast_injury)
		return
	_attack_over(state, events)


static func _on_blast_injury(state: GameState, _result: RollResult, events: Array[GameEvent]) -> void:
	# Brief 024: an ability of the weapon may act on the model first
	# (Mighty Explosion); it then calls continue_blast().
	var attack: AttackResolution = state.resolution as AttackResolution
	var weapon: Weapon = state.get_model(attack.attacker_id).weapon_in(state.rules.items, attack.slot)
	for ability: Ability in weapon.abilities:
		if ability.after_blast_injury(state, attack, attack.target_id, events, Callable()):
			return
	_next_blast_injury(state, events)


## Brief 024: the blast goes on with its next injury roll (once an ability
## that took over in after_blast_injury() is done; the attack is on
## GameState.resolution again).
static func continue_blast(state: GameState, events: Array[GameEvent]) -> void:
	_next_blast_injury(state, events)


## The model among `hit` whose base the point lies on (a scatter or a
## fumble landing on a model), or -1. The attacker's own base after a fumble
## counts too, so the caller sees it.
static func _model_under(state: GameState, point: Vector3, hit: Array[int]) -> int:
	for id: int in hit:
		var model: ModelState = state.get_model(id)
		if model != null and Vector2(model.position.x - point.x, model.position.z - point.z).length() <= model.base_radius_inches() + Within.SLACK:
			return id
	return -1


## `done` (default _on_injury) carries on once it is resolved.
static func _injury_roll(state: GameState, critical: bool, events: Array[GameEvent], done: Callable = Callable()) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	var target: ModelState = state.get_model(attack.target_id)
	var weapon: Weapon = state.get_model(attack.attacker_id).weapon_in(state.rules.items, attack.slot)
	var on_done: Callable = done if done.is_valid() else _on_injury
	if target.is_deployable():
		# Tear it Down! (brief 023): any hit removes a deployed piece, no injury roll.
		Deployables.remove(state, target, events, "hit by %s" % weapon.name)
		on_done.call(state, null, events)
		return
	var concentrated: bool = false
	if target.player != attack.player:
		concentrated = Fireteams.record_hit(state, attack.attacker_id, target.id)
	var request: RollRequest = RollRequest.injury(attack.player, attack.attacker_id, target.id)
	request.action_id = attack.action_id
	request.weapon_id = weapon.id
	request.label = "Injury roll: %s against model %d" % [weapon.name, target.id]
	request.context = {
		ATTACK_KIND: attack.attack_kind, CRITICAL: critical, SLOT: attack.slot, FREE_ATTACK: attack.free,
		ATTACK_MODIFIERS: attack.attack_modifiers.duplicate(),
	}
	if concentrated:
		request.context[CONCENTRATED] = true
	if attack.has_point:
		request.context[BLAST_POINT] = attack.point
		if target.id == attack.primary_id and target.player != attack.player:
			request.context[PRIMARY] = true
	request.on_resolved = on_done
	RollPipeline.start(state, request, events)


static func _on_injury(state: GameState, _result: RollResult, events: Array[GameEvent]) -> void:
	_attack_over(state, events)


static func _miss(state: GameState, attack: AttackResolution, reason: String, events: Array[GameEvent]) -> void:
	events.append(GameEvent.new(GameEvent.Kind.ATTACK_MISSED, attack.player, attack.attacker_id, {
		"target_id": attack.target_id, "reason": reason,
	}))


## One attack is over: the next of a Fight, of a Shoot or of a free attack,
## or the end. A failed risky roll (end_reason) or an attacker no longer
## standing on the table stops the rest.
static func _attack_over(state: GameState, events: Array[GameEvent]) -> void:
	var attack: AttackResolution = state.resolution as AttackResolution
	if attack.attack_kind == MELEE:
		# Brief 024: abilities note how the attack went (Harrowing Assault).
		var by: ModelState = state.get_model(attack.attacker_id)
		for ability: Ability in by.abilities:
			ability.after_melee_attack(state, by, attack)
	if attack.action_id != &"" and attack.attack_kind == MELEE and not attack.free:
		_next_fight_attack(state, events)
		return
	var attacker: ModelState = state.get_model(attack.attacker_id)
	if attack.slots_left.is_empty() or attack.end_reason != "" or not attacker.on_table():
		_finish(state, events)
		return
	if attack.free:
		var target: ModelState = state.get_model(attack.declared_target_id)
		if target == null or not target.on_table():
			_finish(state, events)
			return
		_begin_attack(state, attack.slots_left[0], target.id, events)
		return
	_next_shot(state, events)


## The action (or free attack) is over: what it sat inside goes on, and an
## activation that had to end (a failed risky roll, or a weapon shot whose
## keyword ends it: RELOAD) ends now.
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
	if attack.end_reason == "" and attack.attack_kind == RANGED and attack.main_slot != -1:
		var attacker: ModelState = state.get_model(attack.attacker_id)
		var weapon: Weapon = attacker.weapon_in(state.rules.items, attack.main_slot)
		var ends: KeywordEntry = Keywords.ends_activation_entry(weapon, attacker)
		if ends != null and attacker.on_table():
			attack.end_reason = "%s (%s)" % [ends.keyword.label, weapon.name]
	if attack.end_reason != "" and state.turn.active_model_id == attack.model_id:
		TurnFlow.end_activation(state, events, attack.end_reason)
		return
	if attack.attack_kind == MELEE and attack.end_reason == "" and state.turn.active_model_id == attack.model_id:
		# Brief 024: what the attacker's abilities do after its Fight (Harrowing Assault).
		var fighter: ModelState = state.get_model(attack.attacker_id)
		if fighter != null and fighter.on_table():
			for ability: Ability in fighter.abilities:
				if ability.after_fight(state, fighter, events):
					return
