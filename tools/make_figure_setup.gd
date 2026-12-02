extends SceneTree
## Brief 020: makes the first version of the miniatures' setup scenes in
## assets/glbModels/setup/ (private), from first_guess.json there. A scene
## that exists is never touched: delete it to have it made again.
##
##   Godot --headless --path . -s tools/make_figure_setup.gd
##
## It also sets the textures Godot extracted from the meshes to be compressed
## and no larger than needed: they load many times faster. Afterwards import
## the project once (open the editor, or Godot --headless --path . --import).
##
## first_guess.json (positions and directions in the mesh's own space):
##   "figures": {"<scene>": {"mesh": "Units/X.glb", "scale": 1.5, "texture": optional,
##       "colour": optional, "weapons": 1.0 (how much bigger its weapons are),
##       "markers": {"RightHand": {"at": [x,y,z], "forward": [..], "up": [..]}, ...}}}
##   "weapons": {"<scene>": {"parts": [{"mesh": "Armory/X.glb", "scale": 0.9,
##       "grip": [x,y,z], "forward": [..], "up": [..], "offset": optional}]}}
## A hand marker's +Z is where a gun points, its +Y where a blade points. A
## weapon scene has its grip at the origin, barrels along +Z, blades along +Y.

const FOLDER: String = "res://assets/glbModels/"
const SETUP: String = FOLDER + "setup/"

## The largest texture side, by folder.
const TEXTURE_LIMITS: Dictionary[String, int] = {"Units/": 2048, "Armory/": 1024}

var _made: int = 0


func _initialize() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var data: Variant = DataFile.read_object(SETUP + "first_guess.json", errors)
	if data == null:
		push_error("; ".join(errors))
		quit(1)
		return
	for id: String in data["figures"]:
		_save(id, _figure.bind(data["figures"][id]))
	for id: String in data["weapons"]:
		_save(id, _weapon.bind(data["weapons"][id]))
	var textures: int = 0
	for folder: String in TEXTURE_LIMITS:
		textures += _compress_textures(FOLDER + folder, TEXTURE_LIMITS[folder])
	print("make_figure_setup: %d textures to import again" % textures)
	print("make_figure_setup: %d scenes made" % _made)
	quit()


func _save(id: String, build: Callable) -> void:
	var path: String = SETUP + id + ".tscn"
	if FileAccess.file_exists(path):
		return
	var root_node: Node3D = build.call()
	root_node.name = id.validate_node_name()
	for child: Node in root_node.get_children():
		child.owner = root_node
	var scene: PackedScene = PackedScene.new()
	scene.pack(root_node)
	var error: Error = ResourceSaver.save(scene, path)
	if error != OK:
		push_error("%s: %s" % [path, error_string(error)])
	else:
		_made += 1
	root_node.free()


## Sets the import settings of the uncompressed textures in `folder`; returns how many.
func _compress_textures(folder: String, limit: int) -> int:
	var changed: int = 0
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".jpg.import") and not file.ends_with(".png.import"):
			continue
		var settings: ConfigFile = ConfigFile.new()
		if settings.load(folder + file) != OK or int(settings.get_value("params", "compress/mode", 0)) != 0:
			continue
		settings.set_value("params", "compress/mode", 2)
		settings.set_value("params", "process/size_limit", limit)
		settings.save(folder + file)
		changed += 1
	return changed


func _figure(guess: Dictionary) -> Node3D:
	var root_node: Node3D = Node3D.new()
	var scale: float = guess["scale"]
	var mesh: Node3D = _mesh(guess)
	mesh.scale = Vector3.ONE * scale
	root_node.add_child(mesh)
	for marker_name: String in guess["markers"]:
		var entry: Dictionary = guess["markers"][marker_name]
		var marker: Marker3D = Marker3D.new()
		marker.name = marker_name
		marker.gizmo_extents = 0.15
		marker.transform = Transform3D(_frame(entry).scaled(Vector3.ONE * float(guess.get("weapons", 1.0))), _vector(entry["at"]) * scale)
		root_node.add_child(marker)
	return root_node


func _weapon(guess: Dictionary) -> Node3D:
	var root_node: Node3D = Node3D.new()
	for part: Dictionary in guess["parts"]:
		var mesh: Node3D = _mesh(part)
		var turn: Basis = _frame(part).inverse() * float(part["scale"])
		mesh.transform = Transform3D(turn, turn * -_vector(part["grip"]) + _vector(part.get("offset", [0, 0, 0])))
		root_node.add_child(mesh)
	return root_node


## The mesh file as a node: a .glb as an instance, an .obj as a MeshInstance3D.
func _mesh(guess: Dictionary) -> Node3D:
	var resource: Resource = load(FOLDER + String(guess["mesh"]))
	if resource is PackedScene:
		return (resource as PackedScene).instantiate() as Node3D
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = "Mesh"
	node.mesh = resource as Mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.roughness = 0.9
	if guess.has("texture"):
		material.albedo_texture = load(FOLDER + String(guess["texture"]))
	if guess.has("colour"):
		material.albedo_color = Color(String(guess["colour"]))
	for surface: int in node.mesh.get_surface_count():
		node.set_surface_override_material(surface, material)
	return node


## The frame with Z along "forward" and Y as near "up" as that allows.
func _frame(entry: Dictionary) -> Basis:
	var z: Vector3 = _vector(entry.get("forward", [0, 0, 1])).normalized()
	var x: Vector3 = _vector(entry.get("up", [0, 1, 0])).cross(z).normalized()
	return Basis(x, z.cross(x), z)


static func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
