class_name KeywordModifiers
extends RollModifierProvider
## The roll modifier provider of one keyword (Keyword.add_modifiers()): on
## the rolls of an attack made with an item that has the keyword, not negated
## by the attacker or the target, it asks Keyword.roll_modifiers().

var keyword: Keyword


func _init(p_keyword: Keyword) -> void:
	keyword = p_keyword
	id = p_keyword.id


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	var entry: KeywordEntry = Keywords.on_request(state, request, keyword.id)
	if entry == null:
		return []
	return keyword.roll_modifiers(state, request, entry.value)
