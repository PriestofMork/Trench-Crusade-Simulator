class_name PlaceTerrainCommand
extends Command
## Adds a terrain piece to the table. See TerrainPiece for what the fields mean.

var footprint_center: Vector2
## Footprint size along the piece's own x and z axes in x and z, height in y.
var size: Vector3
var rotation: float
var base_height: float
var tag: TerrainPiece.Tag
var shape: TerrainPiece.Shape
var blocks_sight: bool
## The largest base it gives cover to, in mm (TerrainPiece.cover_max_base_mm).
var cover_max_base_mm: int = TerrainPiece.COVERS_EVERY_BASE
## Id of the placed piece, set by apply().
var placed_terrain_id: int = -1


func _init(
	p_footprint_center: Vector2,
	p_size: Vector3,
	p_rotation: float = 0.0,
	p_base_height: float = 0.0,
	p_tag: TerrainPiece.Tag = TerrainPiece.Tag.NONE,
	p_shape: TerrainPiece.Shape = TerrainPiece.Shape.BOX,
	p_blocks_sight: bool = true
) -> void:
	footprint_center = p_footprint_center
	size = p_size
	rotation = p_rotation
	base_height = p_base_height
	tag = p_tag
	shape = p_shape
	blocks_sight = p_blocks_sight


func validate(state: GameState) -> String:
	if size.x <= 0.0 or size.y <= 0.0 or size.z <= 0.0:
		return "Terrain size must be positive, got %s." % str(size)
	if base_height < 0.0 and state.ground == null:
		return "Terrain may not reach below the table, got base height %s." % base_height
	if cover_max_base_mm != TerrainPiece.COVERS_EVERY_BASE and not TerrainPiece.COVER_WIDTHS.has(cover_max_base_mm):
		return "A cover width tag must be one of %s mm, got %d." % [str(TerrainPiece.COVER_WIDTHS), cover_max_base_mm]
	return ""


func apply(state: GameState) -> Array[GameEvent]:
	var piece: TerrainPiece = state.add_terrain(
		footprint_center, Vector2(size.x, size.z), rotation, base_height, size.y, tag, shape, blocks_sight
	)
	piece.cover_max_base_mm = cover_max_base_mm
	placed_terrain_id = piece.id
	return []


func to_data() -> Dictionary:
	return {
		"type": "place_terrain", "footprint_center": [footprint_center.x, footprint_center.y], "size": DataReader.vec3(size),
		"rotation": rotation, "base_height": base_height, "tag": int(tag), "shape": int(shape), "blocks_sight": blocks_sight,
		"cover_max_base_mm": cover_max_base_mm,
	}


static func from_data(r: DataReader) -> Command:
	var command: PlaceTerrainCommand = PlaceTerrainCommand.new(
		r.vector2_of("footprint_center"), r.vector3_of("size"), r.float_of("rotation"), r.float_of("base_height"),
		r.int_of("tag", 0, TerrainPiece.Tag.size() - 1) as TerrainPiece.Tag,
		r.int_of("shape", 0, TerrainPiece.Shape.size() - 1) as TerrainPiece.Shape, r.bool_of("blocks_sight")
	)
	command.cover_max_base_mm = r.int_of("cover_max_base_mm")
	return command
