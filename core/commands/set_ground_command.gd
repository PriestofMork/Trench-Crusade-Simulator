class_name SetGroundCommand
extends Command
## Shapes the ground of the table (brief 021). Part of set-up: before any
## terrain or model is placed.

var ground: Ground


func _init(p_ground: Ground) -> void:
	ground = p_ground


func validate(state: GameState) -> String:
	if ground == null:
		return "No ground."
	if state.turn.turn != 0 or state.match_state != null:
		return "The game has already started."
	if state.ground != null or not state.models.is_empty() or not state.terrain.is_empty():
		return "The ground must be shaped before anything is placed on it."
	if ground.cells_x != maxi(ceili(state.table_width / Ground.CELL - 0.001), 1) or ground.cells_z != maxi(ceili(state.table_depth / Ground.CELL - 0.001), 1):
		return "The ground does not fit the table."
	return ""


func apply(state: GameState) -> Array[GameEvent]:
	state.set_ground(ground)
	return []


func to_data() -> Dictionary:
	return {
		"type": "set_ground", "width": ground.cells_x * Ground.CELL, "depth": ground.cells_z * Ground.CELL, "shape": ground.to_data(),
	}


static func from_data(r: DataReader) -> Command:
	var width: float = r.float_of("width")
	var depth: float = r.float_of("depth")
	var shape: Dictionary = r.dict_of("shape")
	if not r.ok():
		return null
	if not (width > 0.0 and depth > 0.0 and width <= 256.0 and depth <= 256.0):
		r.error = "Bad ground size."
		return null
	var errors: PackedStringArray = PackedStringArray()
	var made: Ground = Ground.parse(shape, width, depth, "Ground", errors)
	if made == null:
		r.error = "; ".join(errors)
		return null
	return SetGroundCommand.new(made)
