class_name TableBuilder
extends RefCounted
## Builds the scene's nodes for main.gd: the table top (the map's ground),
## the kit pieces' visual scenes, terrain and model views from the state, and
## the overlays and UI the session draws on.

const TRAY_WIDTH: float = 420.0


## The ground and, for a map (brief 016), each placed kit piece's visual
## scene, loaded from its local folder by id (ruling 7).
static func build_table(root: Node3D, state: GameState, map: GameMap = null) -> void:
	root.add_child(GroundView.build(state.table_width, state.table_depth, map.ground if map != null else GameMap.PLAIN_GROUND))
	if map == null:
		return
	for i: int in map.pieces.size():
		var visual: Node3D = kit_visual(map.pieces[i])
		if visual != null:
			visual.name = "Kit%d" % i
			root.add_child(visual)


## The visual scene of a placed kit piece, placed; null if it has none here.
static func kit_visual(placement: GameMap.Placement) -> Node3D:
	var path: String = KitPiece.scene_path(String(placement.kit))
	if path == "" or not ResourceLoader.exists(path):
		push_warning("TableBuilder: kit piece '%s' has no scene here; only its rules blocks are drawn." % placement.kit)
		return null
	var scene: PackedScene = load(path) as PackedScene
	var visual: Node3D = scene.instantiate() as Node3D if scene != null else null
	if visual == null:
		return null
	visual.position = placement.at
	visual.rotation = Vector3(0.0, deg_to_rad(placement.turn), 0.0)
	visual.scale = Vector3.ONE * placement.scale
	return visual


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
## Returns the layer.
static func build_overlays(parent: Node3D, session: Session) -> CanvasLayer:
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
	session.hud = Hud.new()
	layer.add_child(session.hud)
	session.tray = DiceTray.new()
	session.tray.custom_minimum_size = Vector2(TRAY_WIDTH, 0)
	layer.add_child(session.tray)
	session.prompt = ConfirmPrompt.new()
	layer.add_child(session.prompt)
	return layer
