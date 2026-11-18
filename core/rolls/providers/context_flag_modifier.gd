class_name ContextFlagModifier
extends RollModifierProvider
## Plus or minus dice on rolls of the listed kinds whose context holds every
## value in `when` (compared as text), and, if `target_state` is set, whose
## target has that ModelState flag. Configured by data (core_rules.json,
## "context_flags"): the off-hand attack (-1 die), a critical's +1 die on the
## injury roll, a melee attack against a Down target (+1 die on the injury).

var when: Dictionary = {}
var target_state: StringName = &""
var kinds: Array[RollRequest.Kind] = []
var label: String
var dice: int


func _init(
	p_id: StringName, p_when: Dictionary, p_target_state: StringName, p_kinds: Array[RollRequest.Kind], p_label: String,
	p_dice: int
) -> void:
	id = p_id
	when = p_when
	target_state = p_target_state
	kinds = p_kinds
	label = p_label
	dice = p_dice


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	if not kinds.has(request.kind):
		return []
	for key: Variant in when:
		var have: Variant = request.context.get(StringName(String(key)))
		if have == null or str(have) != str(when[key]):
			return []
	if target_state != &"":
		var target: ModelState = state.get_model(request.target_id)
		if target == null or not bool(target.get(target_state)):
			return []
	return [RollModifier.new(label, dice, false, id)]
