class_name Keywords
extends RefCounted
## Questions about the keywords of items and models, asked through the hooks
## of Keyword (never by naming a keyword). Every answer leaves out a keyword
## that a model involved negates (NEGATE (X), ruling 25 of brief 010): the
## item's own model, and for an attack the target too.


## The keywords of `item` that none of `models` negates.
static func active(item: Weapon, models: Array[ModelState]) -> Array[KeywordEntry]:
	var result: Array[KeywordEntry] = []
	if item == null:
		return result
	for entry: KeywordEntry in item.keywords:
		if not negated_by(entry.id(), models):
			result.append(entry)
	return result


## Whether one of `models` negates keyword `id`.
static func negated_by(id: StringName, models: Array[ModelState]) -> bool:
	for model: ModelState in models:
		if model != null and model.negates(id):
			return true
	return false


## Keyword `id` of `item`, unless one of `models` negates it; or null.
static func entry_of(item: Weapon, id: StringName, models: Array[ModelState]) -> KeywordEntry:
	for entry: KeywordEntry in active(item, models):
		if entry.id() == id:
			return entry
	return null


## The models a roll involves: its actor and its target.
static func involved(state: GameState, request: RollRequest) -> Array[ModelState]:
	var models: Array[ModelState] = []
	for model_id: int in [request.actor_id, request.target_id]:
		var model: ModelState = state.get_model(model_id)
		if model != null:
			models.append(model)
	return models


## The active keywords of the weapon of an attack roll (its context has an
## attack kind), or none for any other roll.
static func of_request(state: GameState, request: RollRequest) -> Array[KeywordEntry]:
	if not request.context.has(Attacks.ATTACK_KIND):
		return []
	return active(state.rules.items.get_item(request.weapon_id), involved(state, request))


## Keyword `id` of the weapon of an attack roll, or null.
static func on_request(state: GameState, request: RollRequest, id: StringName) -> KeywordEntry:
	for entry: KeywordEntry in of_request(state, request):
		if entry.id() == id:
			return entry
	return null


## Whether a keyword of the attack's weapon takes the place of provider
## `provider_id` on this roll.
static func suppressed(state: GameState, request: RollRequest, provider_id: StringName) -> bool:
	for entry: KeywordEntry in of_request(state, request):
		if entry.keyword.suppresses(provider_id, request):
			return true
	return false


## Every item `model` carries: its weapons, then its equipment.
static func items_of(catalog: ItemCatalog, model: ModelState) -> Array[Weapon]:
	var items: Array[Weapon] = []
	for id: StringName in model.weapons + model.equipment:
		var item: Weapon = catalog.get_item(id)
		if item != null:
			items.append(item)
	return items


## How many attacks one use of `item` by `wielder` makes, in an attack of
## `attack_kind` (Attacks.RANGED or MELEE).
static func attack_count(item: Weapon, wielder: ModelState, attack_kind: StringName) -> int:
	var count: int = 1
	for entry: KeywordEntry in active(item, [wielder]):
		count = maxi(count, entry.keyword.attack_count(entry.value, attack_kind))
	return count


## Whether an attack with `item` by `attacker` against `target` makes an attack roll.
static func makes_attack_roll(item: Weapon, attacker: ModelState, target: ModelState) -> bool:
	for entry: KeywordEntry in active(item, [attacker, target]):
		if not entry.keyword.makes_attack_roll():
			return false
	return true


## The first keyword of `item` that stops it making an attack roll, or null.
static func no_roll_entry(item: Weapon, attacker: ModelState, target: ModelState) -> KeywordEntry:
	for entry: KeywordEntry in active(item, [attacker, target]):
		if not entry.keyword.makes_attack_roll():
			return entry
	return null


## The blast radius of `item` used by `wielder`, inches, or 0 for no BLAST.
static func blast_radius(item: Weapon, wielder: ModelState) -> float:
	var radius: float = 0.0
	for entry: KeywordEntry in active(item, [wielder]):
		radius = maxf(radius, entry.keyword.blast_radius(entry.value))
	return radius


## Whether a BLAST attack with `item` must target a model (a grenade).
static func blast_needs_model(item: Weapon, wielder: ModelState) -> bool:
	for entry: KeywordEntry in active(item, [wielder]):
		if entry.keyword.blast_needs_model():
			return true
	return false


## Whether a missed attack with `item` by `wielder` scatters.
static func scatters(item: Weapon, wielder: ModelState) -> bool:
	for entry: KeywordEntry in active(item, [wielder]):
		if entry.keyword.scatters():
			return true
	return false


## Whether an attack roll of 2 with `item` by `wielder` hits the wielder.
static func fumbles(item: Weapon, wielder: ModelState) -> bool:
	for entry: KeywordEntry in active(item, [wielder]):
		if entry.keyword.fumbles():
			return true
	return false


## Whether `item` counts as a melee weapon for `wielder`.
static func counts_as_melee(item: Weapon, wielder: ModelState) -> bool:
	if item == null:
		return false
	if item.is_melee():
		return true
	for entry: KeywordEntry in active(item, [wielder]):
		if entry.keyword.counts_as_melee():
			return true
	return false


## Whether `wielder` may shoot `item` while in melee.
static func shoots_in_melee(item: Weapon, wielder: ModelState) -> bool:
	for entry: KeywordEntry in active(item, [wielder]):
		if entry.keyword.shoots_in_melee():
			return true
	return false


## Whether shooting `item` leaves Charge and Fight allowed (and the other way round).
static func lifts_shoot_exclusion(item: Weapon, wielder: ModelState) -> bool:
	for entry: KeywordEntry in active(item, [wielder]):
		if entry.keyword.lifts_shoot_exclusion():
			return true
	return false


## The first keyword of `item` that ends the activation after a Shoot with it, or null.
static func ends_activation_entry(item: Weapon, wielder: ModelState) -> KeywordEntry:
	for entry: KeywordEntry in active(item, [wielder]):
		if entry.keyword.ends_activation_after_shoot():
			return entry
	return null


## Why `model` may not Shoot with `item` now, by its keywords, or "".
static func shot_error(state: GameState, model: ModelState, item: Weapon) -> String:
	for entry: KeywordEntry in active(item, [model]):
		var error: String = entry.keyword.shot_error(state, model, item)
		if error != "":
			return error
	return ""


## Why `model` may not take `action` after what it shot this activation, or "".
static func error_after_shots(state: GameState, model: ModelState, action: ActionDef) -> String:
	if state.turn.active_model_id != model.id:
		return ""
	for slot: int in state.turn.shots:
		var item: Weapon = model.weapon_in(state.rules.items, slot)
		for entry: KeywordEntry in active(item, [model]):
			var error: String = entry.keyword.error_after_shot(state, model, item, action)
			if error != "":
				return error
	return ""


## Whether `model` adds the charge bonus (the D6) to a charge.
static func allows_charge_bonus(state: GameState, model: ModelState) -> bool:
	return no_charge_bonus_entry(state, model) == null


## The keyword of `model`'s items that takes the charge bonus away, or null.
## An ability of the model may lift that for an item (Assault Drill, brief 013).
static func no_charge_bonus_entry(state: GameState, model: ModelState) -> KeywordEntry:
	for item: Weapon in items_of(state.rules.items, model):
		for entry: KeywordEntry in active(item, [model]):
			if not entry.keyword.allows_charge_bonus() and not Abilities.ignores_penalty(state, model, item, entry.id()):
				return entry
	return null


## Whether `model` always counts as in cover by its model keywords (COVER).
static func always_in_cover(model: ModelState) -> bool:
	if model == null:
		return false
	for entry: KeywordEntry in model.active_keywords():
		if entry.keyword.always_in_cover():
			return true
	return false


## Whether `item` takes two hands whatever its model (unless `model` negates that).
static func always_two_handed(item: Weapon, model: ModelState) -> bool:
	for entry: KeywordEntry in active(item, [model]):
		if entry.keyword.always_two_handed():
			return true
	return false


## Whether `item` is a two-handed melee weapon for `model` (ruling 20 of
## brief 010: it is the main-hand attack and goes first).
static func two_handed_melee(item: Weapon, model: ModelState) -> bool:
	return counts_as_melee(item, model) and (item.hands >= 2 or always_two_handed(item, model))



# --- Model keywords (brief 010b) ----------------------------------------------


## The model keyword `id` of `model` if it applies to it, or null.
static func model_entry(model: ModelState, id: StringName) -> KeywordEntry:
	return model.keyword_entry(id) if model != null else null


## Runs the game-start rule of every model keyword of every model (BLESSED).
static func on_game_start(state: GameState, events: Array[GameEvent]) -> void:
	for model: ModelState in state.models_on_table():
		for entry: KeywordEntry in model.active_keywords():
			entry.keyword.on_game_start(state, model, entry.value, events)


## The result an injury roll against `model` comes to after its model
## keywords (GOLEM, TOUGH): [outcome, the keyword that changed it or null].
## The first keyword that changes it decides.
static func convert_injury(state: GameState, model: ModelState, result: RollResult, outcome: StringName) -> Array:
	for entry: KeywordEntry in model.active_keywords():
		var converted: StringName = entry.keyword.convert_injury(state, model, result, outcome, entry.value)
		if converted != outcome:
			return [converted, entry.keyword]
	return [outcome, null]


## Whether `model`'s own player may remove its blood markers (not a GOLEM).
static func owner_may_remove_blood(model: ModelState) -> bool:
	for entry: KeywordEntry in model.active_keywords():
		if entry.keyword.locks_own_blood_removal():
			return false
	return true


## The model keyword of `model` that blocks its own player removing its
## blood markers, or null.
static func blood_lock_entry(model: ModelState) -> KeywordEntry:
	for entry: KeywordEntry in model.active_keywords():
		if entry.keyword.locks_own_blood_removal():
			return entry
	return null


## The declared target of `charge` reacts to it, if a model keyword of its
## has a reaction (SKIRMISHER): true if one started.
static func charge_reaction(state: GameState, charge: ChargeResolution, events: Array[GameEvent]) -> bool:
	var target: ModelState = state.get_model(charge.declared_id)
	if target == null or not target.on_table():
		return false
	for entry: KeywordEntry in target.active_keywords():
		if entry.keyword.react_to_charge(state, target, charge, entry.value, events):
			return true
	return false
