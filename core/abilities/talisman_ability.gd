class_name TalismanAbility
extends Ability
## Talisman (Unholy Trinket): once per game, when the carrier's risky roll
## fails, its player may say the activation does not end
## (RiskyFailureReaction asks). The use is kept with the model's spent
## keywords (spent_keywords), so undo, saves and the state hash have it.

const SPENT: StringName = &"talisman"


func _init() -> void:
	super(&"talisman", "Talisman", "Once per game, when its risky roll fails, its player may keep its activation going.")


func can_save_risky_failure(_state: GameState, model: ModelState) -> bool:
	return not model.spent_keywords.has(SPENT)


func use_saving(_state: GameState, model: ModelState, events: Array[GameEvent]) -> void:
	model.spent_keywords.append(SPENT)
	events.append(GameEvent.new(GameEvent.Kind.ABILITY_USED, model.player, model.id, {
		"ability": id, "text": "%s: the failed risky roll does not end its activation" % label,
	}))
