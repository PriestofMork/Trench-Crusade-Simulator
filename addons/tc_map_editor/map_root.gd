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
## Shaped ground (brief 021) is painted with the TC Map dock's ground brushes
## (GroundSheet) and kept in the scene as `ground_shape`.

## The map's file name: data/maps/<map_id>.json (data/private/maps/ when it
## places a private kit piece). Letters, digits and underscores.
@export var map_id: String = "my_map"
@export var map_name: String = "My map"
@export var table_width: float = 48.0:
	set(value):
		table_width = maxf(value, 1.0)
		_fit_sheet()
		redraw()
@export var table_depth: float = 48.0:
	set(value):
		table_depth = maxf(value, 1.0)
		_fit_sheet()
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
## Everything random in the drawn trenches comes from this (brief 021b).
@export_range(0, 1000000000) var trench_seed: int = 1:
	set(value):
		trench_seed = clampi(value, 0, GameMap.MAX_SEED)
		redraw()
## Planks on the trench floors and ramps.
@export var duckboards: bool = true:
	set(value):
		duckboards = value
		redraw()
@export_multiline var notes: String = ""
## The painted ground as the scene file keeps it; {} for a flat table.
@export_storage var ground_shape: Dictionary = {}:
	get:
		if _stale:
			ground_shape = sheet.to_data() if sheet != null else {}
			_stale = false
		return ground_shape
	set(value):
		ground_shape = value
		_stale = false
		sheet = GroundSheet.from_data(value, table_width, table_depth) if not value.is_empty() else null
		_unread = not value.is_empty() and sheet == null
		redraw()

## The ground being painted, or null for a flat table.
var sheet: GroundSheet = null
var _stale: bool = false
## The scene's ground could not be read (it is kept as it is).
var _unread: bool = false
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
## The drawn trenches of each square, and the squares to draw again.
var _trenches: Dictionary[Vector2i, Node3D] = {}
var _to_draw: Dictionary[Vector2i, bool] = {}
var _changed_at: int = 0
var _ground_material: StandardMaterial3D = null
## For the rules view's colours: the ground with the rules' lookups.
var _indexed: Ground = null

var _drawn: Array[Node] = []
var _overlay_drawn: Array[Node] = []

const ZONE_COLOURS: Array[Color] = [Color(0.25, 0.5, 1.0, 0.25), Color(1.0, 0.3, 0.25, 0.25)]
const OBJECTIVE_COLOUR: Color = Color(1.0, 0.82, 0.2, 0.9)
## The ground in the rules view.
const FLAT_COLOUR: Color = Color(0.35, 0.5, 0.35)
const SLOPE_COLOUR: Color = Color(0.85, 0.7, 0.25)
const WALL_COLOUR: Color = Color(0.85, 0.2, 0.15)
const NO_STAND_COLOUR: Color = Color(0.5, 0.25, 0.75)
## Ground up to this steep is drawn as flat there, degrees.
const FLAT_DEGREES: float = 5.0
## How deep the sides of the painted table are drawn, inches.
const SIDE_DEPTH: float = 5.0
## A 32 mm base, inches.
const STAND_RADIUS: float = 0.63
## How far from a change its drawn trenches may change too, cells.
const TRENCH_REACH: int = 5
## Squares with trenches are drawn again only once the ground has not changed
## for this long, so drawing a line stays smooth (brief 021c), milliseconds.
const SETTLE_MS: int = 150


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
	_chunks.clear()
	_trenches.clear()
	_to_draw.clear()
	if not Engine.is_editor_hint():
		return
	var shape: Ground = sheet.ground if sheet != null else null
	if shape == null:
		_add(GroundView.build(table_width, table_depth, ground))
	else:
		_ground_material = _rules_material() if TcMapSettings.rules_view else GroundView.material_for(ground)
		_indexed = Ground.make(table_width, table_depth, shape.heights) if TcMapSettings.rules_view else null
		for cz: int in GroundMesh.chunks_z(shape):
			for cx: int in GroundMesh.chunks_x(shape):
				var part: MeshInstance3D = MeshInstance3D.new()
				part.material_override = _ground_material
				_chunks[Vector2i(cx, cz)] = part
				_add(part)
		_draw_squares(_chunks.keys())
	_draw_overlay()


func _draw_overlay() -> void:
	for node: Node in _overlay_drawn:
		node.queue_free()
	_overlay_drawn.clear()
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var shape: Ground = sheet.ground if sheet != null else null
	var scenario: Scenario = overlay()
	if scenario == null:
		return
	for i: int in scenario.zones.size():
		var zone: DeploymentZone = scenario.zones[i]
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.mesh = _patch(DeploymentView.patch_points(zone.polygon, 0.03 if shape == null else 0.06, shape))
		mesh.material_override = _overlay_material(ZONE_COLOURS[i % ZONE_COLOURS.size()])
		_add_overlay(mesh)
		_add_overlay(_label(zone.name, Vector3(_centroid(zone.polygon).x, ground_height(_centroid(zone.polygon)) + 0.5, _centroid(zone.polygon).y)))
	for objective: Scenario.Objective in scenario.objectives:
		var height: float = ground_height(objective.at)
		var pole: MeshInstance3D = MeshInstance3D.new()
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = 0.2
		cylinder.bottom_radius = 0.2
		cylinder.height = 6.0
		pole.mesh = cylinder
		pole.position = Vector3(objective.at.x, height + 3.0, objective.at.y)
		pole.material_override = _overlay_material(OBJECTIVE_COLOUR)
		_add_overlay(pole)
		var ring: MeshInstance3D = MeshInstance3D.new()
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.85
		torus.outer_radius = 1.0
		ring.mesh = torus
		ring.position = Vector3(objective.at.x, height + 0.05, objective.at.y)
		ring.material_override = _overlay_material(OBJECTIVE_COLOUR)
		_add_overlay(ring)
		_add_overlay(_label(objective.name, Vector3(objective.at.x, height + 6.8, objective.at.y)))
	if not is_equal_approx(scenario.table_width, table_width) or not is_equal_approx(scenario.table_depth, table_depth):
		_add_overlay(_label("%s needs a %s\" × %s\" table" % [scenario.name, scenario.table_width, scenario.table_depth], Vector3(table_width / 2.0, 4.0, -2.0)))


func _add_overlay(node: Node) -> void:
	add_child(node, false, Node.INTERNAL_MODE_FRONT)
	_overlay_drawn.append(node)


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


static func _patch(points: PackedVector3Array) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in points:
		tool.add_vertex(p)
	return tool.commit()


# --- The ground -----------------------------------------------------------


func ground_height(p: Vector2) -> float:
	return sheet.ground.height_at(p) if sheet != null else 0.0


## The ground as the exported map has it, or {} for a flat table.
func shape_data(problems: PackedStringArray) -> Dictionary:
	if _unread:
		problems.append("The scene's painted ground cannot be read.")
	var data: Dictionary = ground_shape.duplicate()
	data.erase("base")
	data.erase("runs")
	return data


## The sheet to paint on, made now if the table was flat; null if the scene's
## ground could not be read.
func sheet_to_paint() -> GroundSheet:
	if sheet == null and not _unread:
		sheet = GroundSheet.new(table_width, table_depth)
		redraw()
	return sheet


## Redraws the ground of these cells (while a stroke is painted). Squares
## with trenches follow in _process(), a few each frame.
func draw_cells(cells: Rect2i) -> void:
	if not cells.has_area():
		return
	_stale = true
	_changed_at = Time.get_ticks_msec()
	var grown: Rect2i = cells
	var trench: bool = not TcMapSettings.rules_view and _has_trench(cells.grow(TRENCH_REACH))
	if trench:
		grown = cells.grow(TRENCH_REACH).intersection(Rect2i(0, 0, sheet.ground.cells_x, sheet.ground.cells_z))
	var low: Vector2i = grown.position / GroundMesh.CHUNK
	var high: Vector2i = (grown.end - Vector2i.ONE) / GroundMesh.CHUNK
	for cz: int in range(low.y, high.y + 1):
		for cx: int in range(low.x, high.x + 1):
			if trench or _trenches.has(Vector2i(cx, cz)):
				# The bare ground at once; its walls and boards once it settles.
				if cells.intersects(Rect2i(Vector2i(cx, cz) * GroundMesh.CHUNK, Vector2i.ONE * GroundMesh.CHUNK)):
					_draw_chunk(Vector2i(cx, cz), null)
				_to_draw[Vector2i(cx, cz)] = true
			else:
				_draw_chunk(Vector2i(cx, cz), null)


func _has_trench(cells: Rect2i) -> bool:
	var ground_now: Ground = sheet.ground
	cells = cells.intersection(Rect2i(0, 0, ground_now.cells_x, ground_now.cells_z))
	var near: Rect2 = Rect2(Vector2(cells.position) * Ground.CELL, Vector2(cells.size) * Ground.CELL).grow(TrenchLayout.RUN_WIDTH)
	for line: PackedVector2Array in sheet.runs:
		for k: int in line.size():
			var q: Vector2 = line[mini(k + 1, line.size() - 1)]
			for t: int in ceili(line[k].distance_to(q)) + 1:
				if near.has_point(line[k].move_toward(q, t)):
					return true
	for iz: int in range(cells.position.y, cells.end.y):
		for ix: int in range(cells.position.x, cells.end.x):
			if ground_now.marks[iz * ground_now.cells_x + ix] != 0:
				return true
	return false


func _process(_delta: float) -> void:
	if _to_draw.is_empty() or sheet == null or Time.get_ticks_msec() - _changed_at < SETTLE_MS:
		return
	# One square a frame, so painting stays quick.
	var next: Vector2i = _to_draw.keys()[0]
	_to_draw.erase(next)
	_draw_squares([next])


## Draws squares of the ground with their trenches.
func _draw_squares(squares: Array) -> void:
	if squares.is_empty():
		return
	var layout: TrenchLayout = null
	if not TcMapSettings.rules_view:
		var box: Rect2i = Rect2i(squares[0], Vector2i.ONE)
		for at: Vector2i in squares:
			box = box.merge(Rect2i(at, Vector2i.ONE))
		layout = TrenchLayout.make(sheet.ground, trench_seed, duckboards, box, sheet.runs)
	for at: Vector2i in squares:
		if _trenches.has(at):
			_drawn.erase(_trenches[at])
			_trenches[at].queue_free()
			_trenches.erase(at)
		_draw_chunk(at, layout)
		var walls: Node3D = TrenchView.build(layout, at, ground) if layout != null else null
		if walls != null:
			_trenches[at] = walls
			_add(walls)


## After a whole stroke over these cells: the rules view's colours near it and
## the scenario overlay follow it.
func stroke_done(cells: Rect2i) -> void:
	_stale = true
	if TcMapSettings.rules_view:
		_indexed = Ground.make(table_width, table_depth, sheet.ground.heights)
		draw_cells(cells.grow(ceili(STAND_RADIUS / Ground.CELL) + Ground.RELAX_ROUNDS).intersection(Rect2i(0, 0, _indexed.cells_x, _indexed.cells_z)))
	if scenario_overlay != "":
		_draw_overlay()


## For undo and redo.
func put_patch(patch: GroundSheet.Patch, which: int) -> void:
	var to_paint: GroundSheet = sheet_to_paint()
	if to_paint == null or not Rect2i(0, 0, to_paint.ground.nodes_x, to_paint.ground.nodes_z).encloses(patch.corners):
		return
	var cells: Rect2i = to_paint.put(patch, which)
	draw_cells(cells)
	stroke_done(cells)


func _fit_sheet() -> void:
	if sheet != null:
		sheet = sheet.fitted(table_width, table_depth)
		_stale = true


func _draw_chunk(at: Vector2i, layout: TrenchLayout) -> void:
	if not _chunks.has(at):
		return
	var rules: bool = TcMapSettings.rules_view
	_chunks[at].mesh = GroundMesh.chunk(sheet.ground, at.x, at.y, -SIDE_DEPTH, _rules_colour if rules else Callable(), layout)


func _rules_colour(a: Vector3, b: Vector3, c: Vector3, wall: bool) -> Color:
	if wall:
		return WALL_COLOUR
	var middle: Vector3 = (a + b + c) / 3.0
	var p: Vector2 = Vector2(middle.x, middle.z)
	# While a stroke is painted the lookups are those before it; walls it made
	# show at once, where nothing can stand when it ends.
	if _indexed != null and _indexed.wall_distance(p) < STAND_RADIUS + Ground.CELL:
		var here: float = _indexed.height_at(p)
		if _indexed.blocking_distance(p, here, STAND_RADIUS) < STAND_RADIUS - Ground.WALL_SLACK or _indexed.support_share(p, STAND_RADIUS) < 0.5:
			return NO_STAND_COLOUR
	var up: Vector3 = (b - a).cross(c - a).normalized()
	return SLOPE_COLOUR if absf(up.y) < cos(deg_to_rad(FLAT_DEGREES)) else FLAT_COLOUR


static func _rules_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	return material
