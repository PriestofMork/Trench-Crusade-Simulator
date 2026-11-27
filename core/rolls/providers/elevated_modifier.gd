class_name ElevatedModifier
extends AttackModifier
## docs/rules/attacks.md, "Ranged attack" (ruling 5 of brief 009): the
## attacker's floor is at least `height` above the floor the target stands on.

const SLACK: float = 0.0001

var height: float


func _init(p_id: StringName, p_attack_kind: StringName, p_label: String, p_dice: int, p_height: float) -> void:
	super(p_id, p_attack_kind, p_label, p_dice)
	height = p_height


func applies_to(_state: GameState, _request: RollRequest, attacker: ModelState, target: ModelState) -> bool:
	return attacker.position.y - target.position.y >= height - SLACK


func applies_to_point(_state: GameState, _request: RollRequest, attacker: ModelState, point: Vector3) -> bool:
	return attacker.position.y - point.y >= height - SLACK
