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


## The result an injury roll against `model` comes to after its abilities
## (Steadfast): [outcome, the ability that changed it or null].
static func convert_injury(state: GameState, model: ModelState, result: RollResult, outcome: StringName) -> Array:
	for ability: Ability in model.abilities:
		var converted: StringName = ability.convert_injury(state, model, result, outcome)
		if converted != outcome:
			return [converted, ability]
	return [outcome, null]


## The die of `model`'s charge bonus: 6, or less by an ability (Bulky: 3).
static func charge_bonus_sides(model: ModelState) -> int:
	var sides: int = 6
	for ability: Ability in model.abilities:
		var own: int = ability.charge_bonus_sides()
		if own > 0:
			sides = mini(sides, own)
	return sides


## Whether `model` ignores the penalties of keyword `keyword_id` on `item`.
static func ignores_penalty(state: GameState, model: ModelState, item: Weapon, keyword_id: StringName) -> bool:
	for ability: Ability in model.abilities:
		if ability.ignores_penalty(state, model, item, keyword_id):
			return true
	return false


## The targets of the next attack of a Shoot with `weapon`, narrowed by the
## attacker's abilities.
static func follow_up_targets(
	state: GameState, attacker: ModelState, weapon: Weapon, earlier: Array[int], candidates: Array[int]
) -> Array[int]:
	var result: Array[int] = candidates
	for ability: Ability in attacker.abilities:
		result = ability.follow_up_targets(state, attacker, weapon, earlier, result)
	return result


## Whether any ability of the roll's actor or of the marked model refuses
## markers spent on `request` by provider `provider_id`, the decider being
## the opponent of the marked model or not (Absolute Faith).
static func refuses_spending(
	state: GameState, request: RollRequest, marked: ModelState, provider_id: StringName, by_opponent: bool
) -> bool:
	for model: ModelState in [state.get_model(request.actor_id), marked]:
		if model == null:
			continue
		for ability: Ability in model.abilities:
			if ability.refuses_spending(state, request, model, provider_id, by_opponent):
				return true
	return false


## Whether `model` ignores keyword `id` by its own keywords or an aura of a
## model on the table (Onward, Christian Soldiers!).
static func negates(state: GameState, model: ModelState, id: StringName) -> bool:
	if model == null:
		return false
	if model.negates(id):
		return true
	for holder: ModelState in state.models:
		if not holder.on_table():
			continue
		for ability: Ability in holder.abilities:
			if ability.aura_negates(state, holder, model).has(id):
				return true
	return false


## Brief 024: `model` was just taken Out of Action: its abilities react
## (Dark Blessing, Fiery Exodus).
static func on_out_of_action(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	for ability: Ability in model.abilities:
		ability.on_out_of_action(state, model, events)


## The ability of `model` that may keep its activation going after a failed
## risky roll (Talisman), or null.
static func risky_failure_saver(state: GameState, model: ModelState) -> Ability:
	if model == null:
		return null
	for ability: Ability in model.abilities:
		if ability.can_save_risky_failure(state, model):
			return ability
	return null


## Whether an ability of `model` lets it take `action` again this activation.
static func allows_repeat(state: GameState, model: ModelState, action: ActionDef) -> bool:
	for ability: Ability in model.abilities:
		if ability.allows_repeat(state, model, action):
			return true
	return false


## Whether `model` makes no risky roll to climb or jump and no injury roll
## when it falls (Levitate).
static func floats(model: ModelState) -> bool:
	if model == null:
		return false
	for ability: Ability in model.abilities:
		if ability.floats():
			return true
	return false


## Whether `model`'s unit's fixed weapons take no hands (Assault Beast).
static func built_in_weapons_take_no_hands(model: ModelState) -> bool:
	for ability: Ability in model.abilities:
		if ability.built_in_weapons_take_no_hands():
			return true
	return false


## Why `player` may not deploy a late model (INFILTRATOR) at `position`
## with a base of `base_mm` because of an enemy's ability (Survey the Land), or "".
static func late_placement_error(state: GameState, player: int, position: Vector3, base_mm: int) -> String:
	for holder: ModelState in state.models_on_table():
		if holder.player == player:
			continue
		for ability: Ability in holder.abilities:
			var error: String = ability.late_placement_error(state, holder, player, position, base_mm)
			if error != "":
				return error
	return ""
