class_name AttackModifier
extends RollModifierProvider
## Base for the modifiers of attack rolls (brief 009): the provider applies
## to success rolls of attacks of `attack_kind` (Attacks.RANGED or MELEE, from
## the request's context) and adds `dice` with `label` when applies_to() says
## so. The attacker is the roll's actor, the target its target. Configured by
## data (core_rules.json, "attack_modifiers").

var attack_kind: StringName
var label: String
var dice: int


func _init(p_id: StringName, p_attack_kind: StringName, p_label: String, p_dice: int) -> void:
	id = p_id
	attack_kind = p_attack_kind
	label = p_label
	dice = p_dice


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS or request.context.get(Attacks.ATTACK_KIND, &"") != attack_kind:
		return []
	var attacker: ModelState = state.get_model(request.actor_id)
	var target: ModelState = state.get_model(request.target_id)
	if attacker == null or Keywords.suppressed(state, request, id):
		return []
	if target != null:
		if not applies_to(state, request, attacker, target):
			return []
	elif not request.context.has(Attacks.TARGET_POINT) or not applies_to_point(state, request, attacker, request.context[Attacks.TARGET_POINT]):
		return []
	return [RollModifier.new(label, dice, false, id)]


func applies_to(_state: GameState, _request: RollRequest, _attacker: ModelState, _target: ModelState) -> bool:
	return false


## For an attack at a point on the ground (BLAST; brief 014, ruling 3): no
## target model. Only long range and elevation apply there.
func applies_to_point(_state: GameState, _request: RollRequest, _attacker: ModelState, _point: Vector3) -> bool:
	return false
