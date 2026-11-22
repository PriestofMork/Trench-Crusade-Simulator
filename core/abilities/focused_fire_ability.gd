class_name FocusedFireAbility
extends Ability
## Focused Fire (Automatic Rifle; ruling 7 of brief 013): every attack of a
## Shoot with the item goes against its first target.


func _init() -> void:
	super(&"focused_fire", "Focused Fire", "All attacks of one Shoot with this weapon must target the same enemy.")


func follow_up_targets(_state: GameState, _attacker: ModelState, weapon: Weapon, earlier: Array[int], candidates: Array[int]) -> Array[int]:
	if weapon == null or not weapon.abilities.has(self) or earlier.is_empty():
		return candidates
	return candidates.filter(func(id: int) -> bool: return id == earlier[0])
