class_name MeleeFreeAttack
extends FreeAttackHook
## Free attacks against a retreating model (docs/rules/attacks.md, "Fight
## action"; ruling 14 of brief 009): one melee attack with one melee weapon
## of the attacker's player's choice, with the normal modifiers (Attacks).


func resolve(state: GameState, attacker_id: int, target_id: int, events: Array[GameEvent], done: Callable) -> void:
	Attacks.start_free_attack(state, state.get_model(attacker_id), state.get_model(target_id), events, done)
