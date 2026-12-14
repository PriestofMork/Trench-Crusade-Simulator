class_name FigureView
extends Node3D
## Brief 020: one miniature: its base with the player's rim, the figure in its
## pose, the items it carries (brief 020b: one set drawn, the other sheathed;
## brief 020c: the pose and where each item goes from grip marks,
## GripFitting), and one cheap shadow for all of it. Its origin is the
## underside of the base, its front is +Z. Drawing only.

const BASE_HEIGHT: float = 0.1
const RIM_WIDTH: float = 0.07
const BASE_COLOUR: Color = Color(0.17, 0.15, 0.13)
## The shadow is cast by the body at a coarse level of detail (this bias).
const SHADOW_LOD_BIAS: float = 0.05

## How the figure is coloured now (flags); part of the shared materials' key.
enum Look { ACTIVATED = 1, DIMMED = 2, SELECTED = 4, HIGHLIGHTED = 8 }

## The recoloured copies of the meshes' materials, by "<instance id>:<look>",
## shared by every figure.
static var _materials: Dictionary[String, Material] = {}
## The marks read from the 020 markers of poses that have none saved, by key.
static var _marker_marks: Dictionary[String, Dictionary] = {}

var _meshes: Array[MeshInstance3D] = []
## Per mesh, per surface: the material it has of its own (may be null).
var _own: Array[Array] = []
var _look: int = 0


## One item as drawn: its kind, slot, whether it is in the hands, its
## weapon's marks key, the gap of its second hand (-1 for none), and its
## nodes: `frame` is where it is clipped to, in the figure's space; `grip`
## (under it) holds the weapon's scene.
class Part:
	var id: StringName
	var kind: String
	var slot: String
	var drawn: bool
	var weapon: String
	var gap: float = -1.0
	var main_hand: String = ""
	var nudged: bool = false
	var frame: Node3D
	var grip: Node3D


## The figure pose's key in FigureFits (its scene's name).
var key: String = ""
## The setup scene's root.
var body: Node3D = null
var parts: Array[Part] = []
## How the pose was fitted to the loadout.
var fit: GripFitting.Result = null
## The marks used (from the fits, or the 020 markers if none are saved).
var marks: Dictionary = {}
## Brief 020d: how a rigged figure was posed, and its sockets (by name);
## null and empty for the static figures of 020 to 020c.
var rig: RiggedFigure.Pose = null
var rig_sockets: Dictionary[String, RigPosing.Socket] = {}


## The figure of `model`, or null if its unit has none here. `rim` is the
## material of the base's coloured rim (the cylinder's). `melee`: the melee
## set is drawn (else the ranged one). `fits`: the marks (the standard ones
## if null). `pose_path`: this pose's scene instead of the best one. A unit
## with a rigged figure (brief 020d) is posed by RiggedFigure instead.
static func create(
	model: ModelState, catalog: ItemCatalog, library: FigureLibrary, rim: Material,
	melee: bool = false, fits: FigureFits = null, pose_path: String = ""
) -> FigureView:
	if model.unit == null:
		return null
	# A faction's own versions of shared items (FigureLibrary.for_unit()).
	library = library.for_unit(model.unit.id)
	var ids: Array[StringName] = model.weapons + model.equipment
	if fits == null:
		fits = FigureFits.standard()
	# Brief 020d: a unit with a rig is drawn rigged; the static poses below
	# stay only for units that have none yet.
	var rig_path: String = library.rig_path(model.unit.id, ids)
	if rig_path != "" and pose_path == "":
		return RiggedFigure.create(model, catalog, library, rim, melee, fits, rig_path)
	var items: Array[Weapon] = []
	var kinds: Array[String] = []
	var grips: Array[GripMarks.Grips] = []
	var small: Array[int] = []
	for id: StringName in ids:
		var item: Weapon = catalog.get_item(id)
		if item == null or library.item_path(id) == "":
			continue
		if library.carried_on_hip(id):
			small.append(items.size())
		items.append(item)
		kinds.append(FigureChoice.kind_of(item, library.item_kind(id)))
		grips.append(fits.grips(library.weapon_key(id)))
	var paths: Array[String] = library.pose_paths(model.unit.id, ids)
	if pose_path != "":
		paths = [pose_path]
	if paths.is_empty():
		return null
	var keys: Array[String] = []
	var all_marks: Array[Dictionary] = []
	for path: String in paths:
		keys.append(FigureLibrary.key_of(path))
		all_marks.append(marks_of(fits, keys[-1], path))
	var result: GripFitting.Result = GripFitting.choose(fits, keys, all_marks, items, kinds, grips, melee, small)
	var path: String = paths[result.index]
	var scene: PackedScene = load(path) as PackedScene
	var figure: Node3D = scene.instantiate() as Node3D if scene != null else null
	if figure == null:
		return null
	var view: FigureView = FigureView.new()
	view.name = "Figure"
	view.key = result.key
	view.body = figure
	view.fit = result
	view.marks = all_marks[result.index]
	figure.scale *= fits.size(view.key)
	figure.position.y += BASE_HEIGHT + fits.lift(view.key)
	view.add_child(figure)
	view._collect(figure)
	var body_meshes: Array[MeshInstance3D] = view._meshes.duplicate()
	view._add_items(figure, items, kinds, library, fits)
	view._collect(view)
	for mesh_instance: MeshInstance3D in body_meshes:
		view._add_shadow(mesh_instance)
	view._add_base(model.base_radius_inches(), rim)
	return view


## The pose's marks: name to GripMarks.Hand, from the fits, or read from the
## 020 markers of its setup scene when the fits have none for it.
static func marks_of(fits: FigureFits, figure_key: String, path: String) -> Dictionary:
	var result: Dictionary = {}
	if fits.has_figure(figure_key):
		for name_: String in GripMarks.FIGURE_MARKS:
			var hand: GripMarks.Hand = fits.mark(figure_key, name_)
			if hand != null:
				result[name_] = hand
		return result
	if not _marker_marks.has(figure_key):
		_marker_marks[figure_key] = marker_marks(path)
	return _marker_marks[figure_key]


## Marks standing in for a pose with none saved: its 020 markers, a hand's
## pole along the marker's Y and its front along Z; the back and hip poles
## pointing down the marker's Y.
static func marker_marks(path: String) -> Dictionary:
	var result: Dictionary = {}
	var scene: PackedScene = load(path) as PackedScene if path != "" else null
	if scene == null:
		return result
	var root: Node3D = scene.instantiate() as Node3D
	var names: Dictionary[String, String] = {
		GripMarks.RIGHT_HAND: FigureChoice.RIGHT_HAND, GripMarks.LEFT_HAND: FigureChoice.LEFT_HAND,
		GripMarks.BACK: FigureChoice.BACK, GripMarks.LEFT_HIP: FigureChoice.HIP,
	}
	for name_: String in names:
		var marker: Node3D = root.get_node_or_null(names[name_]) as Node3D
		if marker == null:
			continue
		var t: Transform3D = marker.transform
		var b: Basis = t.basis.orthonormalized()
		var hand: bool = GripMarks.HANDS.has(name_)
		result[name_] = GripMarks.Hand.new(t.origin, b.y if hand else -b.y, b.z)
	root.free()
	return result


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


func _add_items(figure: Node3D, items: Array[Weapon], kinds: Array[String], library: FigureLibrary, fits: FigureFits) -> void:
	for placement: FigureChoice.Placement in fit.placements:
		var i: int = placement.index
		var item: Weapon = items[i]
		var scene: PackedScene = load(library.item_path(item.id)) as PackedScene
		if scene == null or not fit.frames.has(i):
			continue
		var part: Part = Part.new()
		part.id = item.id
		part.kind = kinds[i]
		part.slot = placement.slot
		part.drawn = placement.drawn
		part.weapon = library.weapon_key(item.id)
		part.gap = fit.gaps.get(i, -1.0)
		part.main_hand = fit.main_hands.get(i, "")
		part.nudged = fits.nudge(key, item.id) != null
		part.grip = Node3D.new()
		part.grip.name = "Grip"
		part.grip.add_child(scene.instantiate())
		part.frame = Node3D.new()
		part.frame.name = "Item_%s" % item.id
		part.frame.transform = fit.frames[i]
		part.frame.add_child(part.grip)
		figure.add_child(part.frame)
		parts.append(part)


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
