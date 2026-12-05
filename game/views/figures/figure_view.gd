class_name FigureView
extends Node3D
## Brief 020: one miniature: its base with the player's rim, the figure in its
## pose, the items it carries (brief 020b: one set drawn, the other sheathed,
## placed by FigureFits), and one cheap shadow for all of it. Its origin
## is the underside of the base, its front is +Z. Drawing only.

const BASE_HEIGHT: float = 0.1
const RIM_WIDTH: float = 0.07
const BASE_COLOUR: Color = Color(0.17, 0.15, 0.13)
## The shadow is cast by the body at a coarse level of detail (this bias).
const SHADOW_LOD_BIAS: float = 0.05
## Later items at one marker move out by this each.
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


## One item as drawn (brief 020b): its kind, slot, whether it is in the
## hands, where its placement came from (FigureFits.ITEM, KIND or MARKER),
## and its nodes: `frame` is the placement in the figure's space, `grip`
## (under it) the item's grip on every figure.
class Part:
	var id: StringName
	var kind: String
	var slot: String
	var drawn: bool
	var source: String
	var hidden: bool
	var frame: Node3D
	var grip: Node3D


## The figure pose's key in FigureFits (its scene's name).
var key: String = ""
## The setup scene's root.
var body: Node3D = null
var parts: Array[Part] = []


## The figure of `model`, or null if its unit has none here. `rim` is the
## material of the base's coloured rim (the cylinder's). `melee`: the melee
## set is drawn (else the ranged one). `fits`: the hand placements (the
## standard ones if null). `pose`: this pose instead of the drawn set's.
static func create(
	model: ModelState, catalog: ItemCatalog, library: FigureLibrary, rim: Material,
	melee: bool = false, fits: FigureFits = null, pose: String = ""
) -> FigureView:
	if model.unit == null:
		return null
	var ids: Array[StringName] = model.weapons + model.equipment
	var items: Array[Weapon] = []
	for id: StringName in ids:
		if catalog.get_item(id) != null:
			items.append(catalog.get_item(id))
	if fits == null:
		fits = FigureFits.standard()
	var wanted: String = pose if pose != "" else FigureChoice.pose(items, melee)
	var path: String = library.figure_path(model.unit.id, wanted, ids)
	if pose == "" and path != "":
		# A weapon this pose cannot hold stays sheathed: the pose follows what
		# is held instead.
		var unheld: Array[int] = unheld_items(items, library, fits, FigureLibrary.key_of(path))
		var again: String = FigureChoice.pose(items, melee, unheld)
		if again != wanted and library.figure_path(model.unit.id, again, ids) != "":
			path = library.figure_path(model.unit.id, again, ids)
		# The weapon in the hands may look better in another pose of the figure.
		var held: int = FigureChoice.main_weapon(items, melee, unheld)
		if held != -1:
			var kind: String = FigureChoice.kind_of(items[held], library.item_kind(items[held].id))
			var other: String = fits.pose_for(FigureLibrary.key_of(path), items[held].id, kind)
			if other != "" and library.figure_path(model.unit.id, other, ids) != "":
				path = library.figure_path(model.unit.id, other, ids)
	var scene: PackedScene = load(path) as PackedScene if path != "" else null
	var figure: Node3D = scene.instantiate() as Node3D if scene != null else null
	if figure == null:
		return null
	var view: FigureView = FigureView.new()
	view.name = "Figure"
	view.key = FigureLibrary.key_of(path)
	view.body = figure
	figure.scale *= fits.size(view.key)
	figure.position.y += BASE_HEIGHT + fits.lift(view.key)
	view.add_child(figure)
	view._collect(figure)
	var body_meshes: Array[MeshInstance3D] = view._meshes.duplicate()
	view._add_items(figure, items, library, fits, melee)
	view._collect(view)
	for mesh_instance: MeshInstance3D in body_meshes:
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


func _add_items(figure: Node3D, items: Array[Weapon], library: FigureLibrary, fits: FigureFits, melee: bool) -> void:
	var drawn: Array[Weapon] = []
	var kinds: Array[String] = []
	var small: Array[int] = []
	var chosen: Dictionary = {}
	for item: Weapon in items:
		if library.item_path(item.id) == "":
			continue
		var kind: String = FigureChoice.kind_of(item, library.item_kind(item.id))
		if library.carried_on_hip(item.id):
			small.append(drawn.size())
		chosen[drawn.size()] = {
			"drawn": fits.chosen_slot(key, item.id, kind, true), "sheathed": fits.chosen_slot(key, item.id, kind, false),
		}
		drawn.append(item)
		kinds.append(kind)
	var hands: Array[String] = []
	for hand: String in [FigureChoice.RIGHT_HAND, FigureChoice.LEFT_HAND]:
		if figure.has_node(hand):
			hands.append(hand)
	var unheld: Array[int] = unheld_items(drawn, library, fits, key)
	for placement: FigureChoice.Placement in FigureChoice.placements(drawn, hands, melee, small, chosen, unheld):
		var item: Weapon = drawn[placement.index]
		var scene: PackedScene = load(library.item_path(item.id)) as PackedScene
		if scene == null:
			continue
		var part: Part = Part.new()
		part.id = item.id
		part.kind = kinds[placement.index]
		part.slot = placement.slot
		part.drawn = placement.drawn
		part.hidden = fits.hidden(key, item.id)
		part.grip = Node3D.new()
		part.grip.name = "Grip"
		part.grip.transform = fits.grip(item.id)
		part.grip.add_child(scene.instantiate())
		part.frame = Node3D.new()
		part.frame.name = "Item_%s" % item.id
		part.frame.add_child(part.grip)
		part.frame.visible = not part.hidden
		figure.add_child(part.frame)
		var source: Array = [""]
		var saved: Variant = fits.placement(key, item.id, part.kind, part.slot, source)
		part.source = source[0]
		part.frame.transform = saved if saved is Transform3D else marker_frame(placement.slot, placement.count, part.grip)
		parts.append(part)


## The items (by index) the figure pose `figure_key` cannot hold.
static func unheld_items(items: Array[Weapon], library: FigureLibrary, fits: FigureFits, figure_key: String) -> Array[int]:
	var result: Array[int] = []
	for i: int in items.size():
		if fits.is_unheld(figure_key, items[i].id, FigureChoice.kind_of(items[i], library.item_kind(items[i].id))):
			result.append(i)
	return result


## Where an item goes when nothing was saved for it (brief 020): at the
## slot's marker; on the back or a hip hung along it (carried_transform()),
## the second on the back crossing the first, later ones a little further
## out. `grip`: the item's grip node (its bounds).
func marker_frame(slot: String, count: int, grip: Node3D) -> Transform3D:
	var marker: Transform3D = marker_transform(slot)
	if slot == FigureChoice.RIGHT_HAND or slot == FigureChoice.LEFT_HAND:
		return marker
	if slot == FigureChoice.BACK and count % 2 == 1:
		marker = FigureFits.mirrored(marker)
	marker.origin.z -= CARRY_STEP * count
	return marker * carried_transform(bounds(grip))


## The slot's marker in the figure's space: RightHip is Hip mirrored when the
## scene has none; a missing hand falls back to the back; else the origin.
func marker_transform(slot: String) -> Transform3D:
	var names: Dictionary[String, String] = {FigureChoice.LEFT_HIP: FigureChoice.HIP}
	var node: Node3D = body.get_node_or_null(slot) as Node3D
	if node == null and names.has(slot):
		node = body.get_node_or_null(names[slot]) as Node3D
	if node == null and slot == FigureChoice.RIGHT_HIP:
		var left: Node3D = body.get_node_or_null(FigureChoice.HIP) as Node3D
		if left != null:
			return FigureFits.mirrored(_relative(left))
	if node == null and slot != FigureChoice.BACK:
		return marker_transform(FigureChoice.BACK)
	return _relative(node) if node != null else Transform3D.IDENTITY


## A node's transform in the figure's space.
func _relative(node: Node3D) -> Transform3D:
	var result: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != null and parent != body and parent is Node3D:
		result = (parent as Node3D).transform * result
		parent = parent.get_parent()
	return result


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
