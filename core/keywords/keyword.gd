class_name Keyword
extends RefCounted
## One keyword (docs/rules/keywords.md; brief 010), as a small rule of its
## own: each keyword is a subclass in core/keywords/ registered by name in the
## KeywordRegistry. Weapons, equipment and models list keywords in data; the
## rest of core never names a keyword, it asks the keywords an item or model
## has through the hooks below (Keywords walks them). A hook that does
## nothing for a keyword keeps the default.
##
## A keyword plugs in as one or more of:
## - a roll modifier provider: roll_modifiers() on rolls of an attack made
##   with an item that has it (install() registers the provider); or its own
##   provider, registered in install();
## - a roll reaction: react() after a roll of an attack made with it;
## - an action availability rule: shot_error(), error_after_shot(),
##   lifts_shoot_exclusion(), allows_charge_bonus();
## - a weapon property read by the attack resolution and the hand count:
##   attack_count(), makes_attack_roll(), and the others below;
## - for a model keyword (brief 010b): a result converter on the injury
##   result (convert_injury()), a game-start rule (on_game_start()), a charge
##   reaction (react_to_charge()), or an activation-start rule or roll
##   modifier provider of its own, registered in install().
##
## NEGATE (X) (ruling 25): a keyword is ignored wherever a model involved
## negates it, on its own items and on attacks against it (Keywords.active()).

## What a keyword's data value is.
enum Value {
	## No value: the tag "ASSAULT".
	NONE,
	## A whole number of at least 1: "AUTOMATIC(3)".
	NUMBER,
	## One or more keyword names: "NEGATE(FIRE)", "NEGATE(FIRE, GAS)".
	KEYWORDS,
	## A whole number other than 0, plus or minus (brief 013): "-1 DICE".
	SIGNED,
}

## Where a keyword may be listed.
enum Holder { ITEM, MODEL }

## The item kinds of keywords that are only for weapons used with Shoot.
const RANGED_KINDS: Array[Weapon.Kind] = [Weapon.Kind.RANGED, Weapon.Kind.GRENADE]

var id: StringName
## As shown: "Armour Piercing".
var label: String
## Its effect in one line, for the hover text in the model panel.
var meaning: String
var value_kind: Value = Value.NONE
var holder: Holder = Holder.ITEM
## Item kinds it may be on (empty: any).
var kinds: Array[Weapon.Kind] = []


func _init(
	p_id: StringName, p_label: String, p_meaning: String, p_value_kind: Value = Value.NONE,
	p_holder: Holder = Holder.ITEM, p_kinds: Array[Weapon.Kind] = []
) -> void:
	id = p_id
	label = p_label
	meaning = p_meaning
	value_kind = p_value_kind
	holder = p_holder
	kinds = p_kinds


## Registers what this keyword adds to the rules (nothing by default). A
## keyword with roll_modifiers() calls add_modifiers(), one with react()
## add_reaction(); one that needs its own provider registers it here.
func install(_rules: Ruleset) -> void:
	pass


## Registers a provider asking roll_modifiers() for the rolls of attacks made
## with an item that has this keyword.
func add_modifiers(rules: Ruleset) -> void:
	rules.add_modifier_provider(KeywordModifiers.new(self))


## Registers a reaction asking react() after the rolls of attacks made with
## an item that has this keyword (after the injury result is applied).
func add_reaction(rules: Ruleset) -> void:
	rules.add_reaction(KeywordReaction.new(self))


## Whether an item with this keyword is set up on the table as a piece of
## its own (DEPLOYABLE; brief 023).
func deploys_as_piece() -> bool:
	return false


# --- Rolls ---------------------------------------------------------------------


## Modifiers for `request`, a roll of an attack made with an item that has
## this keyword (with `value`), not negated by the attacker or target.
func roll_modifiers(_state: GameState, _request: RollRequest, _value: Variant) -> Array[RollModifier]:
	return []


## After a roll of an attack made with an item that has this keyword (the
## injury result already applied).
func react(_state: GameState, _result: RollResult, _value: Variant, _events: Array[GameEvent]) -> void:
	pass


## Armour the target counts as having on an injury roll from this item
## (`armour` is what it counts as so far).
func armour_after(armour: int, _value: Variant) -> int:
	return armour


## Whether this keyword takes the place of the provider `provider_id` on
## rolls of attacks made with its item.
func suppresses(_provider_id: StringName, _request: RollRequest) -> bool:
	return false


# --- Attacks -------------------------------------------------------------------


## How many attacks one use of the item makes in an attack of
## `attack_kind` (Attacks.RANGED or MELEE): 1 unless more.
func attack_count(_value: Variant, _attack_kind: StringName) -> int:
	return 1


## Whether the attack makes an attack roll (no roll: it hits automatically,
## never a critical).
func makes_attack_roll() -> bool:
	return true


## Further targets for the next of several ranged attacks (`earlier` are
## the declared targets of this Shoot so far, the last one just attacked),
## before the legality check; empty: none.
func follow_up_targets(_state: GameState, _attacker: ModelState, _earlier: Array[int], _value: Variant) -> Array[int]:
	return []


## The blast radius of the item, inches (BLAST (X); brief 014), or 0.
func blast_radius(_value: Variant) -> float:
	return 0.0


## Whether a BLAST item with this keyword must target a model, never the
## ground (GRENADE; ruling 1 of brief 014).
func blast_needs_model() -> bool:
	return false


## Whether a missed attack with the item scatters (SCATTER).
func scatters() -> bool:
	return false


## Whether an attack roll of 2 with the item hits its own attacker (FUMBLE).
func fumbles() -> bool:
	return false


## Whether the activation ends once the Shoot action with the item is over.
func ends_activation_after_shoot() -> bool:
	return false


## Whether the item counts as a melee weapon too (a ranged weapon).
func counts_as_melee() -> bool:
	return false


## Whether the item may be shot while its model is in melee (at an enemy it
## is in melee with, with no shooting-into-melee d6).
func shoots_in_melee() -> bool:
	return false


## Other characteristics (ModelState properties) a melee attack with the
## item may use instead of Melee, the better one counting.
func other_melee_characteristics() -> Array[StringName]:
	return []


# --- Actions -------------------------------------------------------------------


## Whether shooting with the item leaves Charge and Fight allowed in the same
## activation, and the other way round.
func lifts_shoot_exclusion() -> bool:
	return false


## Why `model` may not Shoot with the item now, or "".
func shot_error(_state: GameState, _model: ModelState, _weapon: Weapon) -> String:
	return ""


## Why `model`, having shot with the item this activation, may not take
## `action` now, or "".
func error_after_shot(_state: GameState, _model: ModelState, _weapon: Weapon, _action: ActionDef) -> String:
	return ""


## Whether a model with the item adds the charge bonus (the D6) to a charge.
func allows_charge_bonus() -> bool:
	return true


# --- Hands and loadouts -------------------------------------------------------


## The hands the item takes (x melee, y ranged), from what it takes so far.
func adjust_hands(need: Vector2i, _weapon: Weapon) -> Vector2i:
	return need


## Whether the item always takes two hands, whatever the model.
func always_two_handed() -> bool:
	return false


## How many items with this keyword a model may carry (0: any number).
func max_per_model() -> int:
	return 0


## The hands (x melee, y ranged) a shield carried with `weapon`, an item
## with this keyword, does not take (SHIELD COMBO; brief 013).
func shield_hands_freed(_weapon: Weapon, _model: ModelState) -> Vector2i:
	return Vector2i.ZERO


## Whether a model with this keyword always counts as in cover (COVER).
func always_in_cover() -> bool:
	return false


# --- Model keywords ------------------------------------------------------------


## Keywords a model with this keyword ignores.
func negated(_value: Variant) -> Array[StringName]:
	return []


## Whether the model may carry one two-handed melee weapon in one melee hand.
func one_handed_two_hander() -> bool:
	return false


## Model keywords that, on the same model, make this one not apply (GOLEM
## yields to TOUGH; ruling 5 of brief 010b). Data giving a model both is
## warned about, not refused (KeywordRegistry.warn_yielding()).
func yields_to() -> Array[StringName]:
	return []


## At the start of the game (StartGameCommand), for a model with this
## keyword (BLESSED: its blessing markers).
func on_game_start(_state: GameState, _model: ModelState, _value: Variant, _events: Array[GameEvent]) -> void:
	pass


## The result of an injury roll against a model with this keyword, given the
## result so far (InjuryResultReaction.OUT_OF_ACTION, DOWN, BLOOD or NONE):
## the result it becomes instead (GOLEM, TOUGH: Out of Action becomes Down),
## or the same. A keyword that changes it may record that it did (TOUGH,
## once a game) and says so in converted_text().
func convert_injury(_state: GameState, _model: ModelState, _result: RollResult, outcome: StringName, _value: Variant) -> StringName:
	return outcome


## What the tray says when this keyword changed an injury result
## ("Tough: Out of Action becomes Down").
func converted_text(from: StringName, to: StringName) -> String:
	return "%s: %s becomes %s" % [label, InjuryResultReaction.outcome_label(from), InjuryResultReaction.outcome_label(to)]


## Whether the model's own player can never remove its blood markers (GOLEM:
## REGENERATE and anything later removes none).
func locks_own_blood_removal() -> bool:
	return false


## When the model with this keyword is declared as the target of a charge
## (`charge` on GameState.resolution, before the charge D6): starts its
## reaction and returns true (SKIRMISHER), or returns false. A reaction
## that starts calls ChargeExecution.after_reaction() once it is over.
func react_to_charge(_state: GameState, _model: ModelState, _charge: ChargeResolution, _value: Variant, _events: Array[GameEvent]) -> bool:
	return false


## Deployment (brief 012): whether a model with this keyword is placed after
## the others, where the scenario allows it (INFILTRATOR).
func deploys_last(_value: Variant) -> bool:
	return false


## Deployment: why `player` may not place a model of `base_mm` with this
## keyword at `position` in the late stage (deploys_last()), or "". Asked
## instead of "wholly within its own zone"; the model must still be able to
## stop there (DeployModelCommand checks that).
func late_placement_error(_state: GameState, _player: int, _position: Vector3, _base_mm: int, _value: Variant) -> String:
	return ""


## "Automatic (3)", "Negate (Fire, Gas)", "Deadly".
## As a tag is written in data and shown in the model panel (brief 013b):
## "HEAVY", "AUTOMATIC(3)", "+1 DICE", "NEGATE(GAS, FEAR)".
func tag_text(value: Variant) -> String:
	var name: String = label.to_upper()
	match value_kind:
		Value.NUMBER:
			return "%s(%d)" % [name, int(value)]
		Value.SIGNED:
			return "%+d %s" % [int(value), name]
		Value.KEYWORDS:
			var names: PackedStringArray = PackedStringArray()
			for id: Variant in value:
				names.append(KeywordRegistry.label_of(StringName(String(id))).to_upper())
			return "%s(%s)" % [name, ", ".join(names)]
	return name


func text(value: Variant) -> String:
	match value_kind:
		Value.NUMBER:
			return "%s (%d)" % [label, int(value)]
		Value.SIGNED:
			return "%+d %s" % [int(value), label]
		Value.KEYWORDS:
			var names: PackedStringArray = PackedStringArray()
			for name: Variant in value:
				names.append(KeywordRegistry.label_of(StringName(String(name))))
			return "%s (%s)" % [label, ", ".join(names)]
	return label
