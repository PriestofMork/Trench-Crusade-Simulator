class_name Ability
extends RefCounted
## One named ability of a unit (docs/rules/units.md; ruling 6 of brief 011),
## as a small rule of its own: each ability is a subclass in core/abilities/
## registered by id in the AbilityRegistry, like keywords. Units list
## abilities by id in data; an unknown one is refused. The rest of core never
## names an ability: it asks the abilities a model has through the hooks
## below (Abilities walks them). A hook that does nothing keeps the default.
##
## An ability plugs in as one or more of:
## - a roll modifier provider: roll_modifiers() on rolls the model with it
##   makes (add_modifiers() in install() registers the provider);
## - a reaction to an event of its model: on_markers_removed();
## - an action: install() adds an ActionDef whose `ability` is this one's id
##   (only a model with the ability may take it);
## - an activation rule: install() registers an ActivationRule.
## - brief 013: the hooks below on injury results, the charge bonus, the
##   base, loadouts, keyword penalties, AUTOMATIC's targets, Armour, marker
##   spending and auras that negate a keyword.
##
## An item's abilities are its model's too (Unit.profile()); one that only
## works for attacks with its item checks the request's weapon
## (item_has_it()).

var id: StringName
## As shown: "Blessed Stigmata".
var label: String
## Its rule in a line or two, for the hover text in the model panel.
var meaning: String


func _init(p_id: StringName, p_label: String, p_meaning: String) -> void:
	id = p_id
	label = p_label
	meaning = p_meaning


## Registers what this ability adds to the rules (nothing by default).
func install(_rules: Ruleset) -> void:
	pass


## Registers a provider asking roll_modifiers() for the rolls of a model
## with this ability.
func add_modifiers(rules: Ruleset) -> void:
	rules.add_modifier_provider(AbilityModifiers.new(self))


## Modifiers for `request`, a roll made by `model`, which has this ability.
func roll_modifiers(_state: GameState, _request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	return []


## Whether `request`'s weapon (an attack's) is an item with this ability.
func item_has_it(state: GameState, request: RollRequest) -> bool:
	var item: Weapon = state.rules.items.get_item(request.weapon_id)
	return item != null and item.abilities.has(self)


## The result of an injury roll against `model`, which has this ability,
## given the result so far (InjuryResultReaction.OUT_OF_ACTION, DOWN, BLOOD
## or NONE): the result it becomes instead (Steadfast: Down becomes a minor
## hit), or the same.
func convert_injury(_state: GameState, _model: ModelState, _result: RollResult, outcome: StringName) -> StringName:
	return outcome


## The die of the charge bonus of a model with this ability: 3 for a D3
## (Bulky), or 0 for no change (a D6).
func charge_bonus_sides() -> int:
	return 0


## The base, in mm, of a model with this ability, given `current` (Bulky:
## at least 40).
func base_mm(current: int) -> int:
	return current


## Why a model carrying `items` (`item`, which gives this ability, among
## them) may not, or "" (Bulky: no Trench Shield).
func loadout_error(_item: Weapon, _items: Array[Weapon]) -> String:
	return ""


## Whether `model` (with this ability) ignores the penalties of keyword
## `keyword_id` on `item` (Assault Drill: HEAVY on a melee weapon).
func ignores_penalty(_state: GameState, _model: ModelState, _item: Weapon, _keyword_id: StringName) -> bool:
	return false


## The targets the next attack of a Shoot with `weapon` may go against, from
## `candidates` (Focused Fire: the same one); `earlier` are the Shoot's
## targets so far.
func follow_up_targets(_state: GameState, _attacker: ModelState, _weapon: Weapon, _earlier: Array[int], candidates: Array[int]) -> Array[int]:
	return candidates


## The Armour the target counts as on `request`, an injury roll by `model`
## (with this ability), given `armour` so far (Bull's Eye: 0 on a critical).
func armour_after(_state: GameState, _request: RollRequest, _model: ModelState, armour: int) -> int:
	return armour


## Whether markers may not be spent on `request` by provider `provider_id`
## (`by_opponent`: the decider is the opponent of `model`, the model whose
## markers they are... or the roll's actor; see Abilities.refuses_spending()).
func refuses_spending(_state: GameState, _request: RollRequest, _model: ModelState, _provider_id: StringName, _by_opponent: bool) -> bool:
	return false


## Keywords `model` ignores because `holder` (with this ability) is near
## (Onward, Christian Soldiers!: NEGATE FEAR within 8").
func aura_negates(_state: GameState, _holder: ModelState, _model: ModelState) -> Array[StringName]:
	return []


## After a rule removed `count` markers of `marker` from `model`, which has
## this ability; `source` is the id of the rule that removed them (a keyword:
## REGENERATE).
func on_markers_removed(
	_state: GameState, _model: ModelState, _marker: StringName, _count: int, _source: StringName, _events: Array[GameEvent]
) -> void:
	pass
