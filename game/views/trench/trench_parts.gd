class_name TrenchParts
extends RefCounted
## What all drawn trenches share (brief 021b): the materials, made once from
## assets/textures/trench/, and the row of sandbags. The row is made here in
## code; with the owner's private mesh on this computer that one is used
## instead, on every map alike.

const FOLDER: String = "res://assets/textures/trench"
const PRIVATE_MESH: String = "res://assets/private/trench/TrenchBaseAssets/wall_4-0/meshes/S_ENV_Cover_SM_Sandbag01.obj"
const PRIVATE_COLOUR: String = "res://assets/private/trench/TrenchBaseAssets/sandbag_barricade/textures/T_ENV_Cover_SM_Sandbag01_D.png"
const PRIVATE_NORMAL: String = "res://assets/private/trench/TrenchBaseAssets/sandbag_barricade/textures/T_ENV_Cover_SM_Sandbag01_N_rgb.png"
## The layers of the parts' texture, as the shader numbers them.
const LAYERS: Array[String] = ["old_wood_floor", "rough_wood", "worn_corrugated_iron", "rusty_corrugated_iron"]
## How deep the row lies in the ground: bases stand there (ruling 6).
const BAG_SUNK: float = 0.07
const BAG_HEIGHT: float = 0.24
const BAG_DEPTH: float = 0.79


## The sandbag row: x along it from 0 to `length`, y up from 0, z back from
## the front edge.
class Bags:
	extends RefCounted
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	## How open each point lies (dirt gathers where it does not).
	var open: PackedFloat32Array = PackedFloat32Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var length: float = 2.0
	## About how long one bag is.
	var each: float = 0.5
	## A place in the middle of a bag's texture, for the plain far row.
	var far_uv: Vector2 = Vector2.ZERO


static var _bags: Bags = null
static var _wood: ShaderMaterial = null
static var _cloth: ShaderMaterial = null
static var _mud: Dictionary[String, ShaderMaterial] = {}
static var _noise: Texture2D = null


static func has_private_bags() -> bool:
	return ResourceLoader.exists(PRIVATE_MESH) and ResourceLoader.exists(PRIVATE_COLOUR) and ResourceLoader.exists(PRIVATE_NORMAL)


static func bags() -> Bags:
	if _bags == null:
		_bags = _private_bags() if has_private_bags() else null
		if _bags == null:
			_bags = _made_bags()
		# Back from the edge is to the left of the way along: a mirrored frame.
		for k: int in range(0, _bags.indices.size(), 3):
			var other: int = _bags.indices[k + 1]
			_bags.indices[k + 1] = _bags.indices[k + 2]
			_bags.indices[k + 2] = other
	return _bags


static func _private_bags() -> Bags:
	var mesh: Mesh = load(PRIVATE_MESH) as Mesh
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var made: Bags = Bags.new()
	var arrays: Array = mesh.surface_get_arrays(0)
	var source: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	made.uvs = arrays[Mesh.ARRAY_TEX_UV]
	made.indices = arrays[Mesh.ARRAY_INDEX]
	# The mesh has z up and is 100 times too small.
	var box: AABB = mesh.get_aabb()
	var deep: float = BAG_DEPTH / box.size.y
	for k: int in source.size():
		var v: Vector3 = source[k] - box.position
		made.vertices.append(Vector3(v.x * 100.0, v.z * 100.0, (box.size.y - v.y) * deep))
		var n: Vector3 = normals[k]
		made.normals.append(Vector3(n.x, n.z, -n.y).normalized())
		made.open.append(lerpf(0.55, 1.0, clampf(v.z * 100.0 / 0.16, 0.0, 1.0)))
	made.length = box.size.x * 100.0
	made.each = 0.45
	# The highest point lies on a bag.
	var best: int = 0
	for k: int in made.vertices.size():
		if made.vertices[k].y > made.vertices[best].y:
			best = k
	made.far_uv = made.uvs[best]
	return made


## Four lumpy pillows.
static func _made_bags() -> Bags:
	var made: Bags = Bags.new()
	var lumps: FastNoiseLite = FastNoiseLite.new()
	lumps.seed = 7
	lumps.frequency = 1.0
	lumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	lumps.fractal_type = FastNoiseLite.FRACTAL_NONE
	var round_count: int = 10
	var rows: int = 7
	var starts: PackedFloat32Array = PackedFloat32Array([0.0, 0.52, 0.97, 1.51, 2.0])
	made.far_uv = Vector2(0.5, 0.5)
	for bag: int in 4:
		var wide: float = (starts[bag + 1] - starts[bag]) * 0.5 + 0.02
		var middle: Vector3 = Vector3((starts[bag] + starts[bag + 1]) * 0.5, BAG_HEIGHT * 0.5, BAG_DEPTH * 0.5)
		var turn: float = [0.05, -0.07, 0.03, -0.04][bag]
		var first: int = made.vertices.size()
		for r: int in rows + 1:
			# From the front end of the bag to its back end.
			var w: float = lerpf(-1.0, 1.0, float(r) / rows)
			var full: float = pow(1.0 - pow(absf(w), 3.0), 0.5)
			for k: int in round_count:
				var a: float = TAU * k / round_count
				# A rounded box: flat on top, pinched at its ends.
				var c: Vector2 = Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.6), signf(sin(a)) * pow(absf(sin(a)), 0.7))
				var p: Vector3 = Vector3(c.x * wide * lerpf(0.8, 1.0, full), c.y * BAG_HEIGHT * 0.5 * maxf(full, 0.16), w * BAG_DEPTH * 0.5)
				# It sags in the middle.
				p.y -= 0.018 * (1.0 - w * w) * cos(c.x * 2.0)
				p.x += lumps.get_noise_3d(p.x * 4.0 + bag * 9.0, p.y * 4.0, p.z * 4.0) * 0.03
				p.y += lumps.get_noise_3d(p.x * 4.0, p.y * 4.0 + bag * 7.0, p.z * 4.0 + 30.0) * 0.03
				p.z += lumps.get_noise_3d(p.x * 3.0 + 60.0, bag * 5.0, p.z * 3.0) * 0.035 * absf(w)
				made.vertices.append(middle + p.rotated(Vector3.UP, turn))
				made.uvs.append(Vector2((c.x * wide + bag * 0.37 + (0.1 if c.y < 0.0 else 0.0)) * 1.4, w * 0.6 + c.y * 0.2))
				made.open.append(clampf(lerpf(0.45, 1.0, c.y * 0.5 + 0.5) * lerpf(1.0, 0.7, pow(absf(c.x), 4.0)), 0.0, 1.0))
		for r: int in rows:
			for k: int in round_count:
				var a: int = first + r * round_count + k
				var b: int = first + r * round_count + (k + 1) % round_count
				var mid: Vector3 = (made.vertices[a] + made.vertices[b + round_count]) * 0.5
				var n: Vector3 = (made.vertices[b] - made.vertices[a]).cross(made.vertices[a + round_count] - made.vertices[a])
				if n.dot(mid - middle) < 0.0:
					made.indices.append_array([a, b, a + round_count, b, b + round_count, a + round_count])
				else:
					made.indices.append_array([a, a + round_count, b, b, a + round_count, b + round_count])
		# Its two ends.
		for r: int in [0, rows]:
			for k: int in range(1, round_count - 1):
				var a: int = first + r * round_count
				made.indices.append_array([a, a + k + 1, a + k] if r == 0 else [a, a + k, a + k + 1])
	made.normals.resize(made.vertices.size())
	for k: int in range(0, made.indices.size(), 3):
		var a: Vector3 = made.vertices[made.indices[k]]
		var n: Vector3 = (made.vertices[made.indices[k + 2]] - a).cross(made.vertices[made.indices[k + 1]] - a)
		for j: int in 3:
			made.normals[made.indices[k + j]] += n
	for k: int in made.normals.size():
		made.normals[k] = made.normals[k].normalized()
	return made


# --- Materials ---------------------------------------------------------------


static func _texture(file: String) -> Texture2D:
	var path: String = FOLDER.path_join(file)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## The textures of LAYERS as one, or null where there is no graphics card
## (the images are not kept then).
static func _array(what: String) -> Texture2DArray:
	var images: Array[Image] = []
	for layer: String in LAYERS:
		var texture: Texture2D = _texture("%s_%s.jpg" % [layer, what])
		var image: Image = texture.get_image() if texture != null else null
		if image == null or image.is_empty() or (not images.is_empty() and (image.get_format() != images[0].get_format() or image.get_size() != images[0].get_size())):
			return null
		images.append(image)
	var made: Texture2DArray = Texture2DArray.new()
	return made if made.create_from_images(images) == OK else null


## Cloudy grey that repeats, for dirt.
static func _dirt() -> Texture2D:
	if _noise == null:
		var clouds: FastNoiseLite = FastNoiseLite.new()
		clouds.seed = 3
		clouds.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		clouds.frequency = 1.0 / 32.0
		clouds.fractal_octaves = 3
		var image: Image = clouds.get_seamless_image(256, 256)
		image.generate_mipmaps()
		_noise = ImageTexture.create_from_image(image)
	return _noise


static func wood_material() -> ShaderMaterial:
	if _wood == null:
		_wood = ShaderMaterial.new()
		_wood.shader = load("res://game/views/trench/trench_parts.gdshader")
		_wood.set_shader_parameter("albedo_layers", _array("albedo"))
		_wood.set_shader_parameter("normal_layers", _array("normal"))
		_wood.set_shader_parameter("dirt", _dirt())
	return _wood


static func bag_material() -> ShaderMaterial:
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = load("res://game/views/trench/trench_bags.gdshader")
		var own: bool = has_private_bags()
		_cloth.set_shader_parameter("albedo", load(PRIVATE_COLOUR) if own else _texture("hessian_230_albedo.jpg"))
		_cloth.set_shader_parameter("normals", load(PRIVATE_NORMAL) if own else _texture("hessian_230_normal.jpg"))
		# What brings the texture's mean colour to sand (178, 150, 100).
		_cloth.set_shader_parameter("tint", Vector3(1.0, 0.84, 0.66) if own else Vector3(1.72, 1.55, 1.2))
		_cloth.set_shader_parameter("dirt", _dirt())
	return _cloth


## Earth; what faces up takes on the map's ground texture.
static func mud_material(ground_name: String) -> ShaderMaterial:
	if not _mud.has(ground_name):
		var made: ShaderMaterial = ShaderMaterial.new()
		made.shader = load("res://game/views/trench/trench_mud.gdshader")
		made.set_shader_parameter("mud", _texture("brown_mud_03_albedo.jpg"))
		made.set_shader_parameter("mud_normal", _texture("brown_mud_03_normal.jpg"))
		var path: String = GroundView.texture_path(ground_name)
		made.set_shader_parameter("has_ground", path != "")
		if path != "":
			made.set_shader_parameter("ground", load(path))
		made.set_shader_parameter("ground_colour", GroundView.PLAIN_COLOUR)
		made.set_shader_parameter("ground_tile", GroundView.TILE_INCHES)
		_mud[ground_name] = made
	return _mud[ground_name]
