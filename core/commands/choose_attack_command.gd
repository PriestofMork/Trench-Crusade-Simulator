class_name ChooseAttackCommand
extends Command
## Answers ATTACK_CHOICE: `player` (the attacker's owner) picks the weapon
## slot and target of the next attack of a Fight, or the weapon of a free
## attack (ruling 8 and 14 of brief 009).

var player: int
var slot: int
var target_id: int


func _init(p_player: int, p_slot: int, p_target_id: int) -> void:
	player = p_player
	slot = p_slot
	target_id = p_target_id


func validate(state: GameState) -> String:
	return Attacks.choice_error(state, player, slot, target_id)


func apply(state: GameState) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	Attacks.choose(state, slot, target_id, events)
	return events
