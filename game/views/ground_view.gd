class_name GroundView
extends RefCounted
## The table's ground (brief 016, ruling 5): a flat slab whose top is the
## tabletop (y = 0, x in [0, width], z in [0, depth]), textured with the
## ground texture a map names: assets/textures/ground/<name>/albedo.(jpg|png),
## tiled every TILE_INCHES. "plain", or a name with no texture, gives the
## plain fallback colour. Used by the game and by the map editor.

const FOLDER: String = "res://assets/textures/ground"
const THICKNESS: float = 1.0
const TILE_INCHES: float = 12.0
const PLAIN_COLOUR: Color = Color(0.36, 0.31, 0.24)


## The ground textures there are (folder names with an albedo image), sorted.
static func names() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray([GameMap.PLAIN_GROUND])
	if DirAccess.dir_exists_absolute(FOLDER):
		var folders: PackedStringArray = DirAccess.get_directories_at(FOLDER)
		folders.sort()
		for folder: String in folders:
			if texture_path(folder) != "":
				result.append(folder)
	return result


## The albedo image of ground `ground_name`, or "".
static func texture_path(ground_name: String) -> String:
	if not ground_name.is_valid_ascii_identifier() or ground_name == GameMap.PLAIN_GROUND:
		return ""
	for extension: String in ["jpg", "png"]:
		var path: String = FOLDER.path_join(ground_name).path_join("albedo.%s" % extension)
		if ResourceLoader.exists(path):
			return path
	return ""


## The ground slab for a `width` × `depth` table.
static func build(width: float, depth: float, ground_name: String) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(width, THICKNESS, depth)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = PLAIN_COLOUR
	var path: String = texture_path(ground_name)
	if path != "":
		var texture: Texture2D = load(path) as Texture2D
		if texture != null:
			material.albedo_color = Color.WHITE
			material.albedo_texture = texture
			material.uv1_triplanar = true
			material.uv1_world_triplanar = true
			material.uv1_scale = Vector3.ONE / TILE_INCHES
			material.roughness = 1.0
	elif ground_name != GameMap.PLAIN_GROUND:
		push_warning("GroundView: no ground texture '%s'; using the plain ground." % ground_name)
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "TableTop"
	ground.mesh = box
	ground.material_override = material
	ground.position = Vector3(width / 2.0, -THICKNESS / 2.0, depth / 2.0)
	return ground
