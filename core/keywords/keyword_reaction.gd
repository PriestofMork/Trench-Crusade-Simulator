class_name KeywordReaction
extends RollReaction
## The roll reaction of one keyword (Keyword.add_reaction()): after a roll of
## an attack made with an item that has the keyword, not negated by the
## attacker or the target, it asks Keyword.react().

var keyword: Keyword


func _init(p_keyword: Keyword) -> void:
	keyword = p_keyword
	id = p_keyword.id


func react(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var entry: KeywordEntry = Keywords.on_request(state, result.request, keyword.id)
	if entry != null:
		keyword.react(state, result, entry.value, events)
