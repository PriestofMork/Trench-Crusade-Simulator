class_name ShootPointCommand
extends BeginActionCommand
## Shoot at a point on a floor rather than a model (rulings 1 and 2 of brief
## 014): `player` has `model_id` shoot the BLAST weapon in `weapon_slot`
## (-1: its only ranged weapon) at `point`. Everything else as for a Shoot
## (BeginActionCommand); the point is checked by Attacks.point_shot_error().

const SHOOT: StringName = &"shoot"

var point: Vector3


func _init(p_player: int, p_model_id: int, p_point: Vector3, p_weapon_slot: int = -1) -> void:
	super(p_player, p_model_id, SHOOT, -1, false, Transitions.DescentMode.DROP, p_weapon_slot)
	point = p_point


func _make_plan(state: GameState, model: ModelState, _action: ActionDef) -> ActionPlan:
	return ShootBehaviour.point_plan(state, model, weapon_slot, point)


func to_data() -> Dictionary:
	return {"type": "shoot_point", "player": player, "model_id": model_id, "point": DataReader.vec3(point), "weapon_slot": weapon_slot}


static func from_data(r: DataReader) -> Command:
	return ShootPointCommand.new(r.int_of("player", 0, 1), r.int_of("model_id"), r.vector3_of("point"), r.int_of("weapon_slot"))
