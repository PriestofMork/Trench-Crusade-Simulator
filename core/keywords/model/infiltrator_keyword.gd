class_name InfiltratorKeyword
extends Keyword
## INFILTRATOR (rulings 5, 6 and 11 of brief 012; a model keyword): where the
## scenario allows it, the model is placed after every other model, anywhere
## on the table where it can stop, out of line of sight of every enemy model
## and at least 8" (edge to edge) from the closest one; not limited to its
## deployment zone. Used only by deployment (Deployment).

const MIN_DISTANCE: float = 8.0


func _init() -> void:
	super(&"infiltrator", "Infiltrator",
		"Deploys after the other models, anywhere out of every enemy's line of sight and at least 8\" from the closest enemy.",
		Value.NONE, Holder.MODEL)


func deploys_last(_value: Variant) -> bool:
	return true


func late_placement_error(state: GameState, player: int, position: Vector3, base_mm: int, _value: Variant) -> String:
	var radius: float = BaseSizes.radius_inches(base_mm)
	var height: float = BaseSizes.height_inches(base_mm)
	var enemies: Array[ModelState] = []
	# Cheap first: the distance to every enemy, then sight only if all are far enough.
	for model: ModelState in state.models_on_table():
		if model.player == player or model.is_deployable():
			continue
		var gap: float = MeleeZone.cylinder_gap(position, radius, height, model.position, model.base_radius_inches(), model.height_inches())
		if not Within.at_least(gap, MIN_DISTANCE):
			return "Infiltrator: %.1f\" from enemy model %d; it must be at least 8\" from every enemy." % [gap, model.id]
		enemies.append(model)
	var candidate: SightCylinder = SightCylinder.at(state, position, base_mm)
	for model: ModelState in enemies:
		var cylinder: SightCylinder = SightCylinder.for_model(state, model)
		if state.rules.sight.check_between(state, cylinder, candidate, PackedInt32Array([model.id])).visible:
			return "Infiltrator: enemy model %d can see this spot; it must be out of sight of every enemy." % model.id
	return ""
