class_name DeploymentView
extends Node3D
## Deployment on the table (brief 012): the scenario's zones as faint
## patches in their owner's colour, the zone of the player placing now
## brighter, and a ghost base where the hovered model would go, green when
## the spot is allowed and red when it is not. Placeholder look. Only
## displays; it never changes the state.

const ZONE_ALPHA: float = 0.12
const ACTIVE_ALPHA: float = 0.3
const LIFT: float = 0.03
const ALLOWED_COLOUR: Color = Color(0.35, 0.9, 0.45, 0.55)
const REFUSED_COLOUR: Color = Color(0.95, 0.3, 0.25, 0.55)

var _zones: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _ghost: MeshInstance3D
var _ghost_material: StandardMaterial3D


func _init() -> void:
	name = "DeploymentView"
	_ghost_material = _material(ALLOWED_COLOUR)
	_ghost = MeshInstance3D.new()
	_ghost.name = "DeployGhost"
	_ghost.material_override = _ghost_material
	_ghost.visible = false
	add_child(_ghost)


## Builds a patch per zone of `scenario` (once).
func setup(scenario: Scenario) -> void:
	for zone: DeploymentZone in scenario.zones:
		var mesh: ImmediateMesh = ImmediateMesh.new()
		var triangles: PackedInt32Array = Geometry2D.triangulate_polygon(zone.polygon)
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for index: int in triangles:
			var p: Vector2 = zone.polygon[index]
			mesh.surface_add_vertex(Vector3(p.x, LIFT, p.y))
		mesh.surface_end()
		var patch: MeshInstance3D = MeshInstance3D.new()
		patch.name = "Zone_%s" % zone.name
		patch.mesh = mesh
		var material: StandardMaterial3D = _material(Color(0.8, 0.8, 0.8, ZONE_ALPHA))
		patch.material_override = material
		add_child(patch)
		_zones.append(patch)
		_materials.append(material)


## Shows the zones during deployment, in their owners' colours, the zone of
## `active_player` (-1: none) brighter; hides them once the game is on.
func show_zones(state: GameState, active_player: int) -> void:
	var m: MatchState = state.match_state
	for i: int in _zones.size():
		_zones[i].visible = m != null and m.is_deploying()
		var owner: int = m.zones.find(i) if m != null else -1
		var colour: Color = ModelView.PLAYER_COLOURS[owner] if owner >= 0 else Color(0.8, 0.8, 0.8)
		var active: bool = owner >= 0 and owner == active_player and not m.late_stage
		colour.a = ACTIVE_ALPHA if active else ZONE_ALPHA
		_materials[i].albedo_color = colour


## The ghost base of `base_mm` at `position` (null hides it).
func show_ghost(position: Variant, base_mm: int, allowed: bool) -> void:
	if position == null:
		_ghost.visible = false
		return
	var cylinder: CylinderMesh = _ghost.mesh as CylinderMesh
	var radius: float = BaseSizes.mm_to_inches(base_mm) / 2.0
	var height: float = BaseSizes.height_inches(base_mm)
	if cylinder == null or not is_equal_approx(cylinder.top_radius, radius):
		cylinder = CylinderMesh.new()
		cylinder.top_radius = radius
		cylinder.bottom_radius = radius
		cylinder.height = height
		_ghost.mesh = cylinder
	var at: Vector3 = position
	_ghost.position = at + Vector3(0, height / 2.0, 0)
	_ghost_material.albedo_color = ALLOWED_COLOUR if allowed else REFUSED_COLOUR
	_ghost.visible = true


func ghost_visible() -> bool:
	return _ghost.visible


func ghost_allowed() -> bool:
	return _ghost_material.albedo_color == ALLOWED_COLOUR


static func _material(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
