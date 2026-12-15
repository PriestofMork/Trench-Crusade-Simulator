class_name ModelNames
extends RefCounted
## What the battle screen calls a model (brief 026b, ruling 3): its unit's
## name, with a number only when two models of the same warband share it
## ("Trench Infiltrator 2", counted in id order). A model with no unit (the
## test table) is "Model <id>".


static func name_of(state: GameState, model: ModelState) -> String:
	if model == null:
		return ""
	var unit_name: String = model.unit_name()
	if unit_name == "":
		return "Model %d" % model.id
	var number: int = 0
	var count: int = 0
	for other: ModelState in state.models:
		if other.player != model.player or other.unit_name() != unit_name:
			continue
		count += 1
		if other.id <= model.id:
			number += 1
	return unit_name if count < 2 else "%s %d" % [unit_name, number]


## The name by id ("" for no model).
static func of_id(state: GameState, id: int) -> String:
	return name_of(state, state.get_model(id))
