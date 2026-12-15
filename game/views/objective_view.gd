class_name ObjectiveView
extends Node3D
## The scenario's objectives on the table (brief 012): a ring around each
## objective's pieces and a label above it with its name; ring and label
## take the colour of whoever controls it (Objectives.controller()), and
## nothing is written for nobody (brief 026b). Placeholder look.
## Only displays; it never changes the state.

const NEUTRAL: Color = Color(0.85, 0.82, 0.7)

var _rings: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _labels: Array[Label3D] = []
var _names: PackedStringArray = PackedStringArray()
var _controllers: Array[int] = []


func _init() -> void:
	name = "ObjectiveView"


## A ring and a label per objective of the match (once).
func setup(state: GameState) -> void:
	var m: MatchState = state.match_state
	if m == null:
		return
	for i: int in m.objective_pieces.size():
		var low: Vector2 = Vector2(INF, INF)
		var high: Vector2 = Vector2(-INF, -INF)
		var top: float = 0.0 if state.ground == null else -INF
		for piece: TerrainPiece in state.terrain:
			if not m.objective_pieces[i].has(piece.id):
				continue
			var reach: float = piece.footprint_half_extents().length()
			low = low.min(piece.footprint_center - Vector2(reach, reach))
			high = high.max(piece.footprint_center + Vector2(reach, reach))
			top = maxf(top, piece.top_max())
		var centre: Vector2 = (low + high) / 2.0
		var radius: float = maxf((high - low).x, (high - low).y) / 2.0 + 0.5
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = radius - 0.12
		torus.outer_radius = radius + 0.12
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "Objective%d" % i
		ring.mesh = torus
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = NEUTRAL
		ring.material_override = material
		ring.position = Vector3(centre.x, 0.05, centre.y)
		if state.ground != null:
			var on_ground: PackedVector3Array = PackedVector3Array()
			MeleeView._add_ring(on_ground, GroundMesh.over(state.ground, ring.position), radius, 0.24, state.ground)
			ring.position = Vector3.ZERO
			MeleeView._set_mesh(ring, on_ground)
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_child(ring)
		var label: Label3D = Label3D.new()
		label.name = "ObjectiveLabel%d" % i
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.pixel_size = 0.012
		label.font_size = 64
		label.outline_size = 12
		label.position = Vector3(centre.x, top + 2.0, centre.y)
		add_child(label)
		_rings.append(ring)
		_materials.append(material)
		_labels.append(label)
		_names.append(m.scenario.objectives[i].name)


func refresh(state: GameState) -> void:
	var m: MatchState = state.match_state
	for i: int in _rings.size():
		var controller: int = Objectives.controller(state, m.objective_pieces[i])
		var colour: Color = UiStyle.player_colour(controller) if controller >= 0 else NEUTRAL
		_materials[i].albedo_color = colour
		_labels[i].modulate = colour
		_labels[i].text = _names[i]
		_controllers.resize(_rings.size())
		_controllers[i] = controller


## The label's text of objective `index` (for scripted checks).
func label_text(index: int) -> String:
	return _labels[index].text


## Who controls objective `index` as shown (its colour), or -1 (for scripted checks).
func controller_of(index: int) -> int:
	return _controllers[index] if index < _controllers.size() else -1
