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


func to_data() -> Dictionary:
	return {"type": "choose_attack", "player": player, "slot": slot, "target_id": target_id}


static func from_data(r: DataReader) -> Command:
	return ChooseAttackCommand.new(r.int_of("player", 0, 1), r.int_of("slot"), r.int_of("target_id"))
