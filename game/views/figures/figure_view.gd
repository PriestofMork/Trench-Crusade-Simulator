class_name FigureView
extends Node3D
## Brief 020: one miniature: its base with the player's rim, the figure in its
## pose, the items it carries, and one cheap shadow for all of it. Its origin
## is the underside of the base, its front is +Z. Drawing only.

const BASE_HEIGHT: float = 0.1
const RIM_WIDTH: float = 0.07
const BASE_COLOUR: Color = Color(0.17, 0.15, 0.13)
## The shadow is cast by the body at a coarse level of detail (this bias).
const SHADOW_LOD_BIAS: float = 0.05
## Third and later items at one marker move out by this each.
const CARRY_STEP: float = 0.08

## How the figure is coloured now (flags); part of the shared materials' key.
enum Look { ACTIVATED = 1, DIMMED = 2, SELECTED = 4, HIGHLIGHTED = 8 }

## The recoloured copies of the meshes' materials, by "<instance id>:<look>",
## shared by every figure.
static var _materials: Dictionary[String, Material] = {}

var _meshes: Array[MeshInstance3D] = []
## Per mesh, per surface: the material it has of its own (may be null).
var _own: Array[Array] = []
var _look: int = 0


## The figure of `model`, or null if its unit has none here. `rim` is the
## material of the base's coloured rim (the cylinder's).
static func create(model: ModelState, catalog: ItemCatalog, library: FigureLibrary, rim: Material) -> FigureView:
	if model.unit == null:
		return null
	var ids: Array[StringName] = model.weapons + model.equipment
	var items: Array[Weapon] = []
	for id: StringName in ids:
		if catalog.get_item(id) != null:
			items.append(catalog.get_item(id))
	var path: String = library.figure_path(model.unit.id, FigureChoice.pose(items), ids)
	var scene: PackedScene = load(path) as PackedScene if path != "" else null
	var figure: Node3D = scene.instantiate() as Node3D if scene != null else null
	if figure == null:
		return null
	var view: FigureView = FigureView.new()
	view.name = "Figure"
	figure.position.y += BASE_HEIGHT
	view.add_child(figure)
	view._collect(figure)
	var body: Array[MeshInstance3D] = view._meshes.duplicate()
	view._add_items(figure, items, library)
	view._collect(view)
	for mesh_instance: MeshInstance3D in body:
		view._add_shadow(mesh_instance)
	view._add_base(model.base_radius_inches(), rim)
	return view


## Recolours the figure: Look flags. The meshes' own materials when 0.
func show_look(look: int) -> void:
	if look == _look:
		return
	_look = look
	for i: int in _meshes.size():
		for surface: int in _own[i].size():
			var own: Material = _own[i][surface]
			_meshes[i].set_surface_override_material(surface, own if look == 0 else _tinted(own, look))


static func _tinted(own: Material, look: int) -> Material:
	var key: String = "%d:%d" % [own.get_instance_id() if own != null else 0, look]
	if _materials.has(key):
		return _materials[key]
	var material: StandardMaterial3D = own.duplicate() as StandardMaterial3D if own is StandardMaterial3D else StandardMaterial3D.new()
	if look & Look.ACTIVATED:
		material.albedo_color = material.albedo_color * Color(0.5, 0.5, 0.5)
	if look & Look.DIMMED:
		material.albedo_color = material.albedo_color * Color(0.45, 0.45, 0.48)
	if look & (Look.SELECTED | Look.HIGHLIGHTED):
		var strong: bool = look & Look.HIGHLIGHTED != 0
		material.emission_enabled = true
		material.emission = Color(1.0, 0.75, 0.2) if strong else Color(1.0, 0.95, 0.8)
		material.emission_energy_multiplier = 0.07 if strong else 0.025
	_materials[key] = material
	return material


func _add_items(figure: Node3D, items: Array[Weapon], library: FigureLibrary) -> void:
	var drawn: Array[Weapon] = []
	var small: Array[int] = []
	for item: Weapon in items:
		if library.item_path(item.id) != "":
			if library.carried_on_hip(item.id):
				small.append(drawn.size())
			drawn.append(item)
	var hands: Array[String] = []
	for hand: String in [FigureChoice.RIGHT_HAND, FigureChoice.LEFT_HAND]:
		if figure.has_node(hand):
			hands.append(hand)
	var carried: Dictionary[String, int] = {}
	for placement: FigureChoice.Placement in FigureChoice.placements(drawn, hands, small):
		var marker: Node3D = figure.get_node_or_null(placement.marker) as Node3D
		var scene: PackedScene = load(library.item_path(drawn[placement.index].id)) as PackedScene
		if marker == null or scene == null:
			continue
		var visual: Node3D = scene.instantiate() as Node3D
		if hands.has(placement.marker):
			marker.add_child(visual)
			continue
		var count: int = carried.get(placement.marker, 0)
		carried[placement.marker] = count + 1
		var spot: Node3D = marker if count == 0 else _further_spot(figure, marker, placement.marker, count)
		spot.add_child(visual)
		visual.transform = carried_transform(bounds(visual)) * visual.transform


## The second item on the back crosses the first, on the hip it hangs on the
## other side; later ones move out a little from those.
func _further_spot(figure: Node3D, marker: Node3D, marker_name: String, count: int) -> Node3D:
	var spot: Node3D = Node3D.new()
	figure.add_child(spot)
	spot.transform = marker.transform
	if count % 2 == 1:
		# The marker mirrored left to right (the item itself is not mirrored).
		var q: Quaternion = marker.quaternion
		spot.quaternion = Quaternion(q.x, -q.y, -q.z, q.w)
		spot.scale = marker.scale
		if marker_name == FigureChoice.HIP:
			spot.position.x = -marker.position.x
	var outward: int = count if marker_name == FigureChoice.BACK else count / 2
	spot.position.z -= CARRY_STEP * outward
	return spot


## How an item with these bounds hangs at a marker: centred, its longest side
## along the marker's Y (its + end down), its thinnest along Z.
static func carried_transform(box: AABB) -> Transform3D:
	var axes: Array[int] = [0, 1, 2]
	axes.sort_custom(func(a: int, b: int) -> bool: return box.size[a] > box.size[b])
	var up: Vector3 = Vector3.ZERO
	up[axes[0]] = -1.0
	var out: Vector3 = Vector3.ZERO
	out[axes[2]] = 1.0
	# The rows of a rotation that takes `up` to Y and `out` to Z.
	var turn: Basis = Basis(up.cross(out), up, out).transposed()
	return Transform3D(turn, turn * -box.get_center())


## The bounds of the meshes under `node`, in its parent's space.
static func bounds(node: Node3D, to_parent: Transform3D = Transform3D.IDENTITY) -> AABB:
	var here: Transform3D = to_parent * node.transform
	var result: AABB = AABB()
	var found: bool = false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		result = here * (node as MeshInstance3D).mesh.get_aabb()
		found = true
	for child: Node in node.get_children():
		if child is Node3D:
			var inner: AABB = bounds(child as Node3D, here)
			if inner.size != Vector3.ZERO:
				result = result.merge(inner) if found else inner
				found = true
	return result


## Notes the drawn meshes; they cast no shadow of their own (_add_shadow()).
func _collect(node: Node) -> void:
	for child: Node in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null and not _meshes.has(child):
			var mesh_instance: MeshInstance3D = child
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var own: Array[Material] = []
			for surface: int in mesh_instance.mesh.get_surface_count():
				own.append(mesh_instance.get_active_material(surface))
			_meshes.append(mesh_instance)
			_own.append(own)
		_collect(child)


func _add_base(radius: float, rim: Material) -> void:
	_add_disc(radius, 0.0, BASE_HEIGHT - 0.01, rim)
	var top: StandardMaterial3D = StandardMaterial3D.new()
	top.albedo_color = BASE_COLOUR
	top.roughness = 1.0
	_add_disc(radius - RIM_WIDTH, BASE_HEIGHT / 2.0, BASE_HEIGHT, top)


func _add_shadow(body: MeshInstance3D) -> void:
	var shadow: MeshInstance3D = MeshInstance3D.new()
	shadow.mesh = body.mesh
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.lod_bias = SHADOW_LOD_BIAS
	body.add_child(shadow)


## A disc from `bottom` to `top`, measured up from the base's underside.
func _add_disc(radius: float, bottom: float, top: float, material: Material) -> void:
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = top - bottom
	cylinder.radial_segments = 32
	cylinder.rings = 0
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.mesh = cylinder
	disc.material_override = material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = (top + bottom) / 2.0
	add_child(disc)
