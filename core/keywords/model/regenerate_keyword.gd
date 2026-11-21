class_name RegenerateKeyword
extends Keyword
## REGENERATE (X) (ruling 6 of brief 010b, ruling 10 of brief 011; a model
## keyword): at the start of the model's activation, before its first action,
## it removes up to X of its blood markers (no more than it has). Automatic:
## no choice, no prompt. An activation-start rule of its own (Rule,
## registered by install()). Nothing when its own player may not remove its
## blood markers (GOLEM). Infection markers are not blood markers and stay.
## The model's abilities hear of what it removed (Abilities: Blessed
## Stigmata).


## The rule: removes what it may.
class Rule:
	extends ActivationRule
	var keyword: RegenerateKeyword

	func _init(p_keyword: RegenerateKeyword) -> void:
		keyword = p_keyword
		id = p_keyword.id

	func on_activation_start(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
		var count: int = keyword.most(model)
		if count <= 0:
			return
		model.set_markers(Markers.BLOOD, model.marker_count(Markers.BLOOD) - count)
		events.append(GameEvent.new(GameEvent.Kind.MARKERS_REMOVED, model.player, model.id, {
			"marker": Markers.BLOOD, "count": count, "reason": Keywords.model_entry(model, keyword.id).text(),
			"keyword": keyword.id,
		}))
		Abilities.on_markers_removed(state, model, Markers.BLOOD, count, keyword.id, events)


func _init() -> void:
	super(&"regenerate", "Regenerate", "At the start of its activation, before it acts, removes up to this many of its blood markers.",
		Value.NUMBER, Holder.MODEL)


func install(rules: Ruleset) -> void:
	rules.add_activation_rule(Rule.new(self))


## The most blood markers `model` removes now: X, no more than it has; 0
## without REGENERATE or when its own player may not remove them (GOLEM).
func most(model: ModelState) -> int:
	var entry: KeywordEntry = Keywords.model_entry(model, id)
	if entry == null or not Keywords.owner_may_remove_blood(model):
		return 0
	return mini(int(entry.value), model.marker_count(Markers.BLOOD))
