class_name CharacteristicModifier
extends AttackModifier
## The attacker's characteristic on its attack rolls (ruling 1 of brief 009):
## the ModelState property `characteristic` (ranged, melee) as plus or minus
## dice. Nothing when it is 0.

var characteristic: StringName


func _init(p_id: StringName, p_attack_kind: StringName, p_label: String, p_characteristic: StringName) -> void:
	super(p_id, p_attack_kind, p_label, 0)
	characteristic = p_characteristic


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS or request.context.get(Attacks.ATTACK_KIND, &"") != attack_kind:
		return []
	var attacker: ModelState = state.get_model(request.actor_id)
	if attacker == null:
		return []
	var value: int = int(attacker.get(characteristic))
	if value == 0:
		return []
	return [RollModifier.new("%s %+d" % [label, value], value, false, id)]
