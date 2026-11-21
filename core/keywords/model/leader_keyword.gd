class_name LeaderKeyword
extends Keyword
## LEADER (ruling 10 of brief 012; a model keyword): +1 die on the morale
## check of its warband while at least one of its LEADER models is on the
## table and not Down (docs/rules/morale.md). Used only by the morale check:
## it registers a modifier provider for rolls with the morale context
## (Morale.CONTEXT); the morale check itself never names it.

const DICE: int = 1


func _init() -> void:
	super(&"leader", "Leader", "+1 die on its warband's morale checks while it is on the table and not Down.", Value.NONE, Holder.MODEL)


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(Provider.new(self))


## The provider: +1 die on a morale check of a warband with a standing LEADER.
class Provider:
	extends RollModifierProvider
	var keyword: LeaderKeyword

	func _init(p_keyword: LeaderKeyword) -> void:
		keyword = p_keyword
		id = p_keyword.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.SUCCESS or not request.context.has(Morale.CONTEXT):
			return []
		for model: ModelState in state.models_on_table():
			if model.player == request.roller and not model.down and model.keyword_entry(keyword.id) != null:
				return [RollModifier.new("Leader: model %d on the table and not Down" % model.id, DICE, false, id)]
		return []
