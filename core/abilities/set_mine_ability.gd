class_name SetMineAbility
extends AbilityAction
## Set Mine (Combat Engineer; brief 023, ruling 6): an action for a model in
## contact with a terrain piece whose footprint is at most 8" by 8" and that
## is not MINED. A success roll with +2 dice; on a success the piece (the
## player picks one if there are several) becomes MINED (GameState.mines).

const ACTION: StringName = &"set_mine"
const DICE: int = 2


func _init() -> void:
	super(&"set_mine", "Set Mine", "Action, in contact with a piece up to 8\" by 8\" that is not mined: success roll with +2 dice; on a success the piece is MINED.", ACTION, false)


## The action, and its +2 dice (roll_modifiers()).
func install(rules: Ruleset) -> void:
	super(rules)
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind == RollRequest.Kind.SUCCESS and request.action_id == ACTION:
		return [RollModifier.new(label, DICE, false, id)]
	return []


func options_for(state: GameState, model: ModelState) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for piece: TerrainPiece in Mines.mineable_pieces(state, model):
		result.append(Vector2i(piece.id, 0))
	return result


func option_label(_state: GameState, option: Vector2i) -> String:
	return "Mine terrain piece %d" % option.x


func nothing_text() -> String:
	return "Set Mine: not in contact with a piece up to 8\" by 8\" that is not mined."


func apply_option(state: GameState, model: ModelState, option: Vector2i, events: Array[GameEvent]) -> void:
	Mines.set_mine(state, model, option.x, events)
