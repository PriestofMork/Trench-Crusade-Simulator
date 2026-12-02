class_name GroundView
extends RefCounted
## The table's ground (brief 016, ruling 5): a flat slab whose top is the
## tabletop (y = 0, x in [0, width], z in [0, depth]), textured with the
## ground texture a map names: assets/textures/ground/<name>/albedo.(jpg|png),
## tiled every TILE_INCHES. "plain", or a name with no texture, gives the
## plain fallback colour. With shaped ground (brief 021) it is the ground's own
## mesh instead (GroundMesh). Used by the game and by the map editor.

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


## The ground of a `width` × `depth` table: a slab, or the shaped ground with
## its trenches (brief 021b) if their layout is given.
static func build(width: float, depth: float, ground_name: String, shape: Ground = null, trenches: TrenchLayout = null) -> Node3D:
	var material: StandardMaterial3D = material_for(ground_name)
	if shape != null:
		return _shaped(shape, material, ground_name, trenches)
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(width, THICKNESS, depth)
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "TableTop"
	ground.mesh = box
	ground.material_override = material
	ground.position = Vector3(width / 2.0, -THICKNESS / 2.0, depth / 2.0)
	return ground


static func _shaped(shape: Ground, material: StandardMaterial3D, ground_name: String, trenches: TrenchLayout) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "TableTop"
	var bottom: float = -GroundMesh.SIDE_DEPTH
	for h: float in shape.heights:
		bottom = minf(bottom, h - GroundMesh.SIDE_DEPTH)
	for cz: int in GroundMesh.chunks_z(shape):
		for cx: int in GroundMesh.chunks_x(shape):
			var part: MeshInstance3D = MeshInstance3D.new()
			part.mesh = GroundMesh.chunk(shape, cx, cz, bottom, Callable(), trenches)
			part.material_override = material
			root.add_child(part)
			var walls: Node3D = TrenchView.build(trenches, Vector2i(cx, cz), ground_name) if trenches != null else null
			if walls != null:
				root.add_child(walls)
	return root


## The material of ground `ground_name`, projected along the world's axes, so
## it does not stretch on walls.
static func material_for(ground_name: String) -> StandardMaterial3D:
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
	return material
