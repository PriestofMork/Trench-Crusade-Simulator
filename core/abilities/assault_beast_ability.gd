class_name AssaultBeastAbility
extends Ability
## Assault Beast (War Wolf): its two built-in melee weapons (the unit's
## pre-equipped ones, first the Chainsaw Mouth, then the Shredding Claws)
## take no hands. A Fight attacks once with either, or twice: the Mouth,
## then the Claws as an off-hand attack (-1 die). The second attack is the
## player's choice (the Fight may stop). Their RISKY keyword does the rest.


func _init() -> void:
	super(&"assault_beast", "Assault Beast", "Its built-in Mouth and Claws take no hands. A Fight attacks with either, or with the Mouth and then the Claws (off-hand, -1 die).")


func built_in_weapons_take_no_hands() -> bool:
	return true


func fight_options(_state: GameState, attacker: ModelState, attack: AttackResolution, options: Array[Vector2i]) -> Array[Vector2i]:
	if attack.main_slot == -1 or attacker.unit == null:
		return options
	var built_in: Array[StringName] = attacker.unit.pre_equipped
	if built_in.size() < 2:
		return options
	var first: StringName = attacker.weapons[attack.main_slot] if attack.main_slot < attacker.weapons.size() else &""
	if first != built_in[0]:
		# The Claws (or another weapon) first: no second built-in attack.
		var result: Array[Vector2i] = []
		for option: Vector2i in options:
			if not built_in.has(attacker.weapons[option.x]):
				result.append(option)
		return result
	return options


func fight_may_stop(_state: GameState, _attacker: ModelState, attack: AttackResolution) -> bool:
	return attack.attacks_made > 0
