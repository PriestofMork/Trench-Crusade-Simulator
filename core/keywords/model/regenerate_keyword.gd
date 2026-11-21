class_name RegenerateKeyword
extends Keyword
## REGENERATE (X) (ruling 6 of brief 010b; a model keyword): at the start of
## the model's activation, before its first action, its player may remove up
## to X of its blood markers. An activation-start rule of its own (Rule,
## registered by install()): when the model has blood markers it asks an
## ACTIVATION_CHOICE decision offering 0 to X, no more than it has
## (ActivationChoiceCommand answers it; the activation then goes on). Not
## asked when it has none, nor when its own player may not remove its blood
## markers (GOLEM). Infection markers are not blood markers and stay.


## The rule: asks, and removes what was chosen.
class Rule:
	extends ActivationRule
	var keyword: RegenerateKeyword

	func _init(p_keyword: RegenerateKeyword) -> void:
		keyword = p_keyword
		id = p_keyword.id

	func on_activation_start(state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
		var most: int = keyword.most(model)
		if most <= 0:
			return
		var entry: KeywordEntry = Keywords.model_entry(model, keyword.id)
		var decision: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.ACTIVATION_CHOICE, model.player,
			"%s: remove up to %d of model %d's blood markers before it acts?" % [entry.text(), most, model.id]
		)
		decision.model_id = model.id
		decision.amount_max = most
		decision.action_id = keyword.id
		TurnFlow.ask(state, decision, events)

	func answer_error(_state: GameState, model: ModelState, amount: int) -> String:
		var most: int = keyword.most(model)
		if amount < 0 or amount > most:
			return "Remove between 0 and %d blood markers, not %d." % [most, amount]
		return ""

	func answer(_state: GameState, model: ModelState, amount: int, events: Array[GameEvent]) -> void:
		if amount <= 0:
			return
		model.set_markers(Markers.BLOOD, model.marker_count(Markers.BLOOD) - amount)
		events.append(GameEvent.new(GameEvent.Kind.MARKERS_REMOVED, model.player, model.id, {
			"marker": Markers.BLOOD, "count": amount, "reason": Keywords.model_entry(model, keyword.id).text(),
		}))


func _init() -> void:
	super(&"regenerate", "Regenerate", "At the start of its activation, before it acts, may remove up to this many blood markers.",
		Value.NUMBER, Holder.MODEL)


func install(rules: Ruleset) -> void:
	rules.add_activation_rule(Rule.new(self))


## The most blood markers `model` may remove now: X, no more than it has; 0
## without REGENERATE or when its own player may not remove them (GOLEM).
func most(model: ModelState) -> int:
	var entry: KeywordEntry = Keywords.model_entry(model, id)
	if entry == null or not Keywords.owner_may_remove_blood(model):
		return 0
	return mini(int(entry.value), model.marker_count(Markers.BLOOD))
