@tool
@icon("res://addons/tc_map_editor/icons/map_root.svg")
class_name MapRoot
extends Node3D
## The root of a map scene (brief 016): the table (x from 0 to its width, z
## from 0 to its depth, the tabletop at y = 0; 1 unit = 1 inch), its ground
## texture, and what Export map writes it as. Put KitInstance, BlockBox and
## BlockRamp nodes under it (directly or inside plain Node3D folders). With a
## scenario picked for the overlay, its deployment zones and objective points
## are drawn on the table. Editor only: the game loads the exported JSON.

## The map's file name: data/maps/<map_id>.json (data/private/maps/ when it
## places a private kit piece). Letters, digits and underscores.
@export var map_id: String = "my_map"
@export var map_name: String = "My map"
@export var table_width: float = 48.0:
	set(value):
		table_width = maxf(value, 1.0)
		redraw()
@export var table_depth: float = 48.0:
	set(value):
		table_depth = maxf(value, 1.0)
		redraw()
## A folder of assets/textures/ground/, or "plain".
@export var ground: String = GameMap.PLAIN_GROUND:
	set(value):
		ground = value
		redraw()
## A scenario (its id in data/scenarios/) to draw on the table; "" for none.
@export var scenario_overlay: String = "":
	set(value):
		scenario_overlay = value
		redraw()
@export_multiline var notes: String = ""

var _drawn: Array[Node] = []

const ZONE_COLOURS: Array[Color] = [Color(0.25, 0.5, 1.0, 0.25), Color(1.0, 0.3, 0.25, 0.25)]
const OBJECTIVE_COLOUR: Color = Color(1.0, 0.82, 0.2, 0.9)


func _validate_property(property: Dictionary) -> void:
	if property["name"] == "ground":
		property["hint"] = PROPERTY_HINT_ENUM_SUGGESTION
		property["hint_string"] = ",".join(GroundView.names())
	elif property["name"] == "scenario_overlay":
		var ids: PackedStringArray = PackedStringArray([""])
		for path: String in Scenario.files():
			ids.append(path.get_file().get_basename())
		property["hint"] = PROPERTY_HINT_ENUM_SUGGESTION
		property["hint_string"] = ",".join(ids)


func _enter_tree() -> void:
	add_to_group(TcMapSettings.GROUP)


func _ready() -> void:
	redraw()


## The scenario of the overlay, or null.
func overlay() -> Scenario:
	if scenario_overlay == "":
		return null
	return Scenario.by_id(scenario_overlay, PackedStringArray())


func redraw() -> void:
	if not is_inside_tree():
		return
	for node: Node in _drawn:
		node.queue_free()
	_drawn.clear()
	if not Engine.is_editor_hint():
		return
	_add(GroundView.build(table_width, table_depth, ground))
	var scenario: Scenario = overlay()
	if scenario == null:
		return
	for i: int in scenario.zones.size():
		var zone: DeploymentZone = scenario.zones[i]
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.mesh = _flat_polygon(zone.polygon, 0.03)
		mesh.material_override = _overlay_material(ZONE_COLOURS[i % ZONE_COLOURS.size()])
		_add(mesh)
		_add(_label(zone.name, Vector3(_centroid(zone.polygon).x, 0.5, _centroid(zone.polygon).y)))
	for objective: Scenario.Objective in scenario.objectives:
		var pole: MeshInstance3D = MeshInstance3D.new()
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = 0.2
		cylinder.bottom_radius = 0.2
		cylinder.height = 6.0
		pole.mesh = cylinder
		pole.position = Vector3(objective.at.x, 3.0, objective.at.y)
		pole.material_override = _overlay_material(OBJECTIVE_COLOUR)
		_add(pole)
		var ring: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.85
		torus.outer_radius = 1.0
		ring.mesh = torus
		ring.position = Vector3(objective.at.x, 0.05, objective.at.y)
		ring.material_override = _overlay_material(OBJECTIVE_COLOUR)
		_add(ring)
		_add(_label(objective.name, Vector3(objective.at.x, 6.8, objective.at.y)))
	if not is_equal_approx(scenario.table_width, table_width) or not is_equal_approx(scenario.table_depth, table_depth):
		_add(_label("%s needs a %s\" × %s\" table" % [scenario.name, scenario.table_width, scenario.table_depth], Vector3(table_width / 2.0, 4.0, -2.0)))


func _add(node: Node) -> void:
	add_child(node, false, Node.INTERNAL_MODE_FRONT)
	_drawn.append(node)


func _label(text: String, at: Vector3) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.02
	label.font_size = 48
	label.outline_size = 10
	label.position = at
	return label


static func _overlay_material(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _centroid(polygon: PackedVector2Array) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	for p: Vector2 in polygon:
		sum += p
	return sum / maxf(polygon.size(), 1)


## A flat polygon on the table at height `y` (triangulated).
static func _flat_polygon(polygon: PackedVector2Array, y: float) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon)
	for index: int in indices:
		tool.add_vertex(Vector3(polygon[index].x, y, polygon[index].y))
	return tool.commit()
