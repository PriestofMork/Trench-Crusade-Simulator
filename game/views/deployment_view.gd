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
## The scenario the zones are drawn for (brief 026: a random scenario's
## changes once its parts are confirmed), and the ground.
var scenario: Scenario = null
var _ground: Ground = null
## Brief 026: where a reinforcement may go (its zone, a tunnel's circle).
var _areas: Array[MeshInstance3D] = []
var _areas_key: String = ""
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


## Builds a patch per zone of `p_scenario` (again when the scenario changes).
func setup(p_scenario: Scenario, ground: Ground = null) -> void:
	scenario = p_scenario
	_ground = ground
	for patch: MeshInstance3D in _zones:
		remove_child(patch)
		patch.queue_free()
	_zones.clear()
	_materials.clear()
	for zone: DeploymentZone in p_scenario.zones:
		var mesh: ImmediateMesh = ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Vector3 in patch_points(zone.polygon, LIFT, ground):
			mesh.surface_add_vertex(p)
		mesh.surface_end()
		var patch: MeshInstance3D = MeshInstance3D.new()
		patch.name = "Zone_%s" % zone.name
		patch.mesh = mesh
		var material: StandardMaterial3D = _material(Color(0.8, 0.8, 0.8, ZONE_ALPHA))
		patch.material_override = material
		add_child(patch)
		_zones.append(patch)
		_materials.append(material)


## The triangles of a flat polygon `lift` above the table, or lying on the
## shaped ground (its cells whose middle is in the polygon).
static func patch_points(polygon: PackedVector2Array, lift: float, ground: Ground = null) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	if ground == null:
		for index: int in Geometry2D.triangulate_polygon(polygon):
			points.append(Vector3(polygon[index].x, lift, polygon[index].y))
		return points
	var box: Rect2 = Rect2(polygon[0] / Ground.CELL, Vector2.ZERO)
	for p: Vector2 in polygon:
		box = box.expand(p / Ground.CELL)
	for iz: int in range(maxi(floori(box.position.y), 0), mini(ceili(box.end.y), ground.cells_z)):
		for ix: int in range(maxi(floori(box.position.x), 0), mini(ceili(box.end.x), ground.cells_x)):
			if Geometry2D.is_point_in_polygon((Vector2(ix, iz) + Vector2(0.5, 0.5)) * Ground.CELL, polygon):
				ground.cell_triangles(ix, iz, points, PackedVector3Array())
	for k: int in points.size():
		points[k].y += lift
	return points


## Shows the zones during deployment, in their owners' colours, the zone of
## `active_player` (-1: none) brighter; hides them once the game is on.
func show_zones(state: GameState, active_player: int) -> void:
	var m: MatchState = state.match_state
	if m != null and m.scenario != scenario:
		setup(m.scenario, _ground)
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
	var radius: float = BaseSizes.radius_inches(base_mm)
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


## Brief 026: shows `polygons` as bright patches (where a reinforcement may
## go); an empty list hides them.
func show_areas(polygons: Array[PackedVector2Array]) -> void:
	var key: String = str(polygons)
	if key == _areas_key:
		return
	_areas_key = key
	for patch: MeshInstance3D in _areas:
		remove_child(patch)
		patch.queue_free()
	_areas.clear()
	for polygon: PackedVector2Array in polygons:
		var mesh: ImmediateMesh = ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Vector3 in patch_points(polygon, LIFT * 2.0, _ground):
			mesh.surface_add_vertex(p)
		mesh.surface_end()
		var patch: MeshInstance3D = MeshInstance3D.new()
		patch.name = "ReserveArea%d" % _areas.size()
		patch.mesh = mesh
		patch.material_override = _material(Color(0.35, 0.9, 0.45, ACTIVE_ALPHA))
		add_child(patch)
		_areas.append(patch)


func ghost_allowed() -> bool:
	return _ghost_material.albedo_color == ALLOWED_COLOUR


static func _material(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
