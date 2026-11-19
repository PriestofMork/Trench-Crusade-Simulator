class_name CharacteristicModifier
extends AttackModifier
## The attacker's characteristic on its attack rolls (ruling 1 of brief 009):
## the ModelState property `characteristic` (ranged, melee) as plus or minus
## dice. Nothing when it is 0. A keyword of the weapon may let the attack use
## another characteristic instead, the better one counting
## (Keyword.other_melee_characteristics(): a PISTOL in melee uses the better
## of Melee and Ranged; ruling 13 of brief 010).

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
	var text: String = label
	if attack_kind == Attacks.MELEE:
		var weapon: Weapon = state.rules.weapons.get_weapon(request.weapon_id)
		for entry: KeywordEntry in Keywords.active(weapon, Keywords.involved(state, request)):
			for other: StringName in entry.keyword.other_melee_characteristics():
				var other_value: int = int(attacker.get(other))
				if other_value > value:
					value = other_value
					text = "%s: %s, better than %s" % [entry.keyword.label, String(other).capitalize(), label]
	if value == 0:
		return []
	return [RollModifier.new(text, value, false, id)]
