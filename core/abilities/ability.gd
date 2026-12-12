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


# --- Brief 023 -------------------------------------------------------------------


## The upgrade a unit with this ability may buy for a model in the warband
## builder (Trench Mole), or &"" for none.
func upgrade_id() -> StringName:
	return &""


## Brief 024: every upgrade id this ability offers, of which a model takes
## at most one (the Legionnaire: Ranged or Melee). Default: upgrade_id().
func upgrade_ids() -> Array[StringName]:
	return [upgrade_id()] if upgrade_id() != &"" else [] as Array[StringName]


## The label of upgrade `upgrade` (one of upgrade_ids()).
func upgrade_option_label(_upgrade: StringName) -> String:
	return upgrade_label()


## Brief 024: what upgrade `upgrade` changes in the model's characteristics,
## by ModelState property name ({"ranged": 1}): the new value of each.
func upgrade_stats(_upgrade: StringName) -> Dictionary:
	return {}


## The upgrade's label, cost (ducats) and the model keywords it gives.
func upgrade_label() -> String:
	return label


func upgrade_cost() -> int:
	return 0


func upgrade_keywords() -> Array[KeywordEntry]:
	return []


## How many models of a warband may take the upgrade, when everything else
## in it (the models without the upgrade, with their items) costs
## `others_ducats` and `without_upgrade` models of the units offering it
## have not taken it (brief 024: Legionnaires); -1 for no limit.
func upgrade_limit(_others_ducats: int, _without_upgrade: int = 0) -> int:
	return -1


## The reason shown with the limit ("the others cost 950 ducats").
func upgrade_limit_text(others_ducats: int, _without_upgrade: int) -> String:
	return "the others cost %d ducats" % others_ducats


## A deployed piece of an item with this ability counts as this many extra
## standing models for morale (Site of Worship), all such pieces together at
## most morale_bonus_cap() (-1: no cap).
func morale_bonus() -> int:
	return 0


func morale_bonus_cap() -> int:
	return -1


## Why an enemy of `holder` (which has this ability) may not deploy a late
## model (INFILTRATOR) of `player` at `position` with a base of `base_mm`, or
## "" (Survey the Land).
func late_placement_error(_state: GameState, _holder: ModelState, _player: int, _position: Vector3, _base_mm: int) -> String:
	return ""


## Melee weapons a model with this ability carries to use instead of all its
## other melee weapons (Dug In: the Shovel as a two-handed melee weapon), by
## built-in item id (ItemCatalog.add_rules_item()). Empty for none.
func alternative_melee_weapons() -> Array[StringName]:
	return []


## At the start of the game (when the first turn begins), for `model`.
func on_game_start(_state: GameState, _model: ModelState, _events: Array[GameEvent]) -> void:
	pass


# --- Brief 024 -------------------------------------------------------------------


## When `model`, which has this ability, has just been taken Out of Action
## (Dark Blessing, Fiery Exodus).
func on_out_of_action(_state: GameState, _model: ModelState, _events: Array[GameEvent]) -> void:
	pass


## Whether `model` (with this ability) may keep its activation going after
## its risky roll failed, once a game, if its player says so (Talisman). The
## ability records the use itself (use_saving()).
func can_save_risky_failure(_state: GameState, _model: ModelState) -> bool:
	return false


func use_saving(_state: GameState, _model: ModelState, _events: Array[GameEvent]) -> void:
	pass


## Whether `model` (with this ability) may take `action` once more this
## activation although it took it already (Harrowing Assault: a second Fight).
func allows_repeat(_state: GameState, _model: ModelState, _action: ActionDef) -> bool:
	return false


## Whether the unit's own fixed weapons (pre-equipped) take no hands (the
## War Wolf's built-in weapons; Assault Beast).
func built_in_weapons_take_no_hands() -> bool:
	return false


## The attacks a Fight by `attacker` (with this ability) may make next,
## from `options` (Attacks.fight_options()): Assault Beast orders them.
## `attack` is the Fight under way.
func fight_options(_state: GameState, _attacker: ModelState, _attack: AttackResolution, options: Array[Vector2i]) -> Array[Vector2i]:
	return options


## Whether `attacker` (with this ability) may stop a Fight before its next
## attack (Assault Beast: a second attack is its choice).
func fight_may_stop(_state: GameState, _attacker: ModelState, _attack: AttackResolution) -> bool:
	return false


## After one melee attack of `attacker` (with this ability) is over, in the
## Fight `attack` (Harrowing Assault notes a target taken Down or Out of
## Action by its item).
func after_melee_attack(_state: GameState, _attacker: ModelState, _attack: AttackResolution) -> void:
	pass


## After `attacker`'s Fight action is over (Harrowing Assault: the 3" move).
## Returns whether it opened something the player answers.
func after_fight(_state: GameState, _attacker: ModelState, _events: Array[GameEvent]) -> bool:
	return false


## Whether a model with this ability makes no risky roll to climb or jump
## and no injury roll when it falls (Levitate).
func floats() -> bool:
	return false


## After the injury roll of a blast hit by an item with this ability against
## `model_id` (Mighty Explosion); `done(state, events)` carries the blast on.
## Returns whether it took over (and will call `done`).
func after_blast_injury(_state: GameState, _attack: AttackResolution, _model_id: int, _events: Array[GameEvent], _done: Callable) -> bool:
	return false


## The most models of the unit with this ability a warband may have, given
## the roster's `base_max` (-1: none) and what everything else in the
## warband costs, `others_ducats` (Artillery Witch Battery).
func roster_max(base_max: int, _others_ducats: int) -> int:
	return base_max
