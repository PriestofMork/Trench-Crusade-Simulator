class_name TableBuilder
extends RefCounted
## Builds the scene's nodes for main.gd: the table top (the map's ground),
## the kit pieces' visual scenes, terrain and model views from the state, and
## the overlays and UI the session draws on.

const TRAY_WIDTH: float = 380.0
## A kit piece with a mesh heavier than this (triangles) is drawn piece by
## piece instead, so each copy gets its own level of detail (a MultiMesh
## spread over the table is always "near").
const SHARED_MAX_TRIANGLES: int = 2000
## A drawn mesh heavier than this casts no shadow: the shadow passes drew
## more triangles than the view on Relic Hunt (brief 018), and the heavy
## pieces (lanterns, poles) shade little of the table.
const SHADOW_MAX_TRIANGLES: int = 2000


## The ground and, for a map (brief 016), each placed kit piece's visual
## scene, loaded from its local folder by id (ruling 7). A kit piece placed
## more than once is drawn as one MultiMesh per mesh of its scene (brief 017,
## ruling 10: Relic Hunt places about 1,100 pieces from 58 kit pieces),
## unless its meshes are heavy (SHARED_MAX_TRIANGLES).
static func build_table(root: Node3D, state: GameState, map: GameMap = null) -> void:
	var trenches: TrenchLayout = null
	if state.ground != null:
		var runs: Array[PackedVector2Array] = map.duckboard_runs if map != null else []
		trenches = TrenchLayout.make(state.ground, map.trench_seed if map != null else 1, map == null or map.duckboards, Rect2i(0, 0, 10000, 10000), runs)
	root.add_child(GroundView.build(state.table_width, state.table_depth, map.ground if map != null else GameMap.PLAIN_GROUND, state.ground, trenches))
	if map == null:
		return
	var by_kit: Dictionary[StringName, Array] = {}
	for i: int in map.pieces.size():
		var kit: StringName = map.pieces[i].kit
		if not by_kit.has(kit):
			by_kit[kit] = []
		by_kit[kit].append(i)
	for kit: StringName in by_kit:
		var indices: Array = by_kit[kit]
		if indices.size() > 1 and _add_shared(root, kit, map, indices):
			continue
		for i: int in indices:
			var visual: Node3D = kit_visual(map.pieces[i])
			if visual != null:
				visual.name = "Kit%d" % i
				_no_shadows_if_heavy(visual)
				root.add_child(visual)


## Heavy meshes under `node` cast no shadow (SHADOW_MAX_TRIANGLES).
static func _no_shadows_if_heavy(node: Node) -> void:
	for child: Node in node.get_children():
		if child is MeshInstance3D and _triangles((child as MeshInstance3D).mesh) > SHADOW_MAX_TRIANGLES:
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadows_if_heavy(child)


## The transform a placed kit piece's visual stands at.
static func placement_transform(placement: GameMap.Placement) -> Transform3D:
	return Transform3D(placement.basis(), placement.at)


## The visual scene of a placed kit piece, placed; null if it has none here.
static func kit_visual(placement: GameMap.Placement) -> Node3D:
	var scene: PackedScene = _kit_scene(placement.kit)
	var visual: Node3D = scene.instantiate() as Node3D if scene != null else null
	if visual == null:
		return null
	visual.transform = placement_transform(placement)
	return visual


static func _kit_scene(kit: StringName) -> PackedScene:
	var path: String = KitPiece.scene_path(String(kit))
	if path == "" or not ResourceLoader.exists(path):
		push_warning("TableBuilder: kit piece '%s' has no scene here; only its rules blocks are drawn." % kit)
		return null
	return load(path) as PackedScene


## Draws every placement of `kit` (indices into map.pieces) as MultiMeshes,
## one per mesh in its scene. False (nothing added) if the scene has
## anything but meshes to draw, or a heavy mesh.
static func _add_shared(root: Node3D, kit: StringName, map: GameMap, indices: Array) -> bool:
	var scene: PackedScene = _kit_scene(kit)
	if scene == null:
		return true
	var sample: Node3D = scene.instantiate() as Node3D
	if sample == null:
		return true
	var meshes: Array[MeshInstance3D] = []
	var plain: bool = _collect_meshes(sample, meshes)
	for mesh_instance: MeshInstance3D in meshes:
		plain = plain and _triangles(mesh_instance.mesh) <= SHARED_MAX_TRIANGLES
	var shared: Array[MultiMeshInstance3D] = []
	if plain:
		for mesh_instance: MeshInstance3D in meshes:
			var local: Transform3D = _relative_to(mesh_instance, sample)
			var multi: MultiMesh = MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = _with_surface_materials(mesh_instance)
			multi.instance_count = indices.size()
			for k: int in indices.size():
				multi.set_instance_transform(k, placement_transform(map.pieces[indices[k]]) * local)
			var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
			node.name = "Kit_%s_%d" % [kit, shared.size()]
			node.multimesh = multi
			node.material_override = mesh_instance.material_override
			node.cast_shadow = mesh_instance.cast_shadow
			shared.append(node)
	sample.free()
	if not plain:
		return false
	for node: MultiMeshInstance3D in shared:
		root.add_child(node)
	return true


## The visible meshes under `node` into `meshes`; false if something else
## visible is there (a light, a label), which a MultiMesh cannot draw.
static func _collect_meshes(node: Node, meshes: Array[MeshInstance3D]) -> bool:
	for child: Node in node.get_children():
		if child is MeshInstance3D:
			if (child as MeshInstance3D).mesh != null and (child as MeshInstance3D).visible:
				meshes.append(child)
		elif child is VisualInstance3D:
			return false
		if not _collect_meshes(child, meshes):
			return false
	return true


static func _triangles(mesh: Mesh) -> int:
	var count: int = 0
	if mesh is ArrayMesh:
		for k: int in mesh.get_surface_count():
			var indices: int = (mesh as ArrayMesh).surface_get_array_index_len(k)
			count += (indices if indices > 0 else (mesh as ArrayMesh).surface_get_array_len(k)) / 3
	return count


static func _relative_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var result: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != null and parent != ancestor:
		if parent is Node3D:
			result = (parent as Node3D).transform * result
		parent = parent.get_parent()
	return result


## The mesh with the instance's per-surface materials put into it (a
## MultiMesh draws only the mesh's own materials and one override).
static func _with_surface_materials(mesh_instance: MeshInstance3D) -> Mesh:
	var mesh: Mesh = mesh_instance.mesh
	var overrides: bool = false
	for k: int in mesh.get_surface_count():
		overrides = overrides or mesh_instance.get_surface_override_material(k) != null
	if not overrides:
		return mesh
	var copy: Mesh = mesh.duplicate()
	for k: int in copy.get_surface_count():
		var material: Material = mesh_instance.get_surface_override_material(k)
		if material != null:
			copy.surface_set_material(k, material)
	return copy


## The terrain views under `table_root`, and one view per model under
## `models_root`, into `views` by id. Terrain from a map's kit pieces has no
## view: their visual scenes show them (build_table()); blockout blocks do.
static func build_views(
	table_root: Node3D, models_root: Node3D, state: GameState, views: Dictionary[int, ModelView], map: GameMap = null
) -> void:
	var entries: Array[Dictionary] = map.terrain_entries() if map != null else [] as Array[Dictionary]
	for i: int in state.terrain.size():
		var piece: TerrainPiece = state.terrain[i]
		if i < entries.size() and String(entries[i]["source"]) == "piece":
			continue
		var terrain: TerrainView = TerrainView.new()
		terrain.setup(piece)
		table_root.add_child(terrain)
	for model: ModelState in state.models:
		var view: ModelView = ModelView.new()
		view.state = state
		view.setup(model)
		models_root.add_child(view)
		views[model.id] = view


## The 3D overlays under `parent` and the UI layer ("Ui"), into the session.
## Returns the battle screen's panel root (BattleUi, brief 026b) in the
## layer; the label by the cursor stays directly in the layer.
static func build_overlays(parent: Node3D, session: Session) -> BattleUi:
	session.indicator = MovementIndicator.new()
	parent.add_child(session.indicator)
	session.preview = PathPreview.new()
	parent.add_child(session.preview)
	session.melee_view = MeleeView.new()
	parent.add_child(session.melee_view)
	session.sight_view = SightView.new()
	parent.add_child(session.sight_view)
	session.blast_view = BlastView.new()
	parent.add_child(session.blast_view)

	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Ui"
	parent.add_child(layer)
	var label: Label = Label.new()
	label.name = "DistanceLabel"
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.12))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	layer.add_child(label)
	session.distance_label = label
	var ui: BattleUi = BattleUi.new()
	layer.add_child(ui)
	session.hud = Hud.new()
	ui.add_child(session.hud)
	session.tray = DiceTray.new()
	session.tray.custom_minimum_size = Vector2(TRAY_WIDTH, 0)
	ui.add_child(session.tray)
	session.prompt = ConfirmPrompt.new()
	ui.add_child(session.prompt)
	ui.hud = session.hud
	ui.tray = session.tray
	ui.prompt = session.prompt
	session.hud.message_logged.connect(session.tray.add_log)
	return ui
