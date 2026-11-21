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


## After a rule removed `count` markers of `marker` from `model`, which has
## this ability; `source` is the id of the rule that removed them (a keyword:
## REGENERATE).
func on_markers_removed(
	_state: GameState, _model: ModelState, _marker: StringName, _count: int, _source: StringName, _events: Array[GameEvent]
) -> void:
	pass
