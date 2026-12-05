@tool
class_name TcMapSettings
extends RefCounted
## The map editor's switches (brief 016, ruling 4), shared by the dock and
## the nodes: snapping, hex snapping, and the rules view. Editor only; the
## game never reads them.

## Move steps (inches) and turn steps (degrees) while snapping.
const MOVE_STEP: float = 0.25
const TURN_STEP: float = 15.0
const HEX_TURN_STEP: float = 60.0
## Rules view colours, by tag (translucent boxes over the visuals).
const RULES_COLOURS: Dictionary[TerrainPiece.Tag, Color] = {
	TerrainPiece.Tag.NONE: Color(0.25, 0.85, 0.35, 0.45),
	TerrainPiece.Tag.SHEER: Color(0.95, 0.25, 0.2, 0.5),
	TerrainPiece.Tag.LADDER: Color(1.0, 0.8, 0.15, 0.55),
	TerrainPiece.Tag.IMPASSABLE: Color(0.55, 0.2, 0.85, 0.55),
}
const SEE_THROUGH_COLOUR: Color = Color(0.3, 0.75, 1.0, 0.3)
## A starting box from the TTS importer, not refined yet (brief 017).
const AUTO_COLOUR: Color = Color(1.0, 0.45, 0.0, 0.5)
const GROUP: StringName = &"tc_map_nodes"

static var snap: bool = true
## Kit pieces snap to hex centres and 60° turns (for hex trench tiles).
static var hex: bool = false
## Distance between neighbouring hex centres, inches.
static var hex_size: float = 4.0
## Draw every collision block as a coloured translucent box.
static var rules_view: bool = false
## The ground brushes' settings (GroundSheet's own names).
static var painting: Dictionary[StringName, Variant] = {
	&"brush": GroundSheet.Brush.NONE, &"radius": 2.0, &"strength": 0.5, &"soft": 0.7, &"set_height": 1.0,
	&"trench_width": 2.7, &"trench_depth": 2.0, &"style": Ground.Style.BOARD,
	&"mound_width": 6.0, &"mound_height": 2.0, &"mound_steepness": 35.0,
	&"line": false, &"corner_radius": 0.0,
}
static var _busy: bool = false
## Pieces placed in this editing session that still follow the ground, with
## the place they were last put.
static var _following: Dictionary[int, Vector3] = {}
static var _seen: Dictionary[int, bool] = {}
## A piece this near the ground lies on it, inches.
const GROUND_REACH: float = 0.15


static func _map_of(node: Node) -> MapRoot:
	var parent: Node = node.get_parent()
	while parent != null:
		if parent is MapRoot:
			return parent
		parent = parent.get_parent()
	return null


static func _table_point(node: Node3D, root: MapRoot) -> Vector2:
	var at: Vector3 = relative_transform(node, root).origin
	return Vector2(at.x, at.z)


static func _table_height(node: Node3D, root: MapRoot) -> float:
	return relative_transform(node, root).origin.y


## A node just added in the editor (it has no owner yet; one loaded with the
## scene does) and not set at a height of its own: it lies on the ground, and
## follows it until it is moved up or down by hand (brief 021).
static func note_new(node: Node3D) -> void:
	if not Engine.is_editor_hint() or node.owner != null or _seen.has(node.get_instance_id()):
		return
	_seen[node.get_instance_id()] = true
	var root: MapRoot = _map_of(node)
	if root == null or root.sheet == null:
		return
	if node.position == Vector3.ZERO or absf(root.ground_height(_table_point(node, root)) - _table_height(node, root)) < GROUND_REACH:
		_following[node.get_instance_id()] = node.position
		follow_ground(node)


## Puts a new piece onto the ground after it was moved about.
static func follow_ground(node: Node3D) -> void:
	var id: int = node.get_instance_id()
	if _busy or not _following.has(id):
		return
	var root: MapRoot = _map_of(node)
	if root == null:
		return
	var lift: float = node.position.y - _following[id].y
	var moved: bool = not Vector2(node.position.x, node.position.z).is_equal_approx(Vector2(_following[id].x, _following[id].z))
	if not moved and absf(lift) > MOVE_STEP / 2.0:
		_following.erase(id)
		return
	_busy = true
	node.position.y += root.ground_height(_table_point(node, root)) - _table_height(node, root)
	_busy = false
	_following[id] = node.position


## Snaps `node`'s position and turn about the vertical axis after the user
## moved it; `piece`: it is a kit piece (hex snapping applies to those).
static func snap_node(node: Node3D, piece: bool) -> void:
	if not snap or _busy:
		return
	var position: Vector3 = node.position
	var turn: float = rad_to_deg(node.rotation.y)
	if hex and piece:
		var centre: Vector2 = hex_centre(Vector2(position.x, position.z), hex_size)
		position = Vector3(centre.x, snappedf(position.y, MOVE_STEP), centre.y)
		turn = snappedf(turn, HEX_TURN_STEP)
	else:
		position = position.snapped(Vector3.ONE * MOVE_STEP)
		turn = snappedf(turn, TURN_STEP)
	var rotation: Vector3 = Vector3(node.rotation.x, deg_to_rad(turn), node.rotation.z)
	# On the ground it stays exactly on it, whatever its height.
	var root: MapRoot = _map_of(node)
	if root != null and root.sheet != null and absf(node.position.y - position.y) < MOVE_STEP:
		if absf(root.ground_height(_table_point(node, root)) - _table_height(node, root)) < GROUND_REACH:
			position.y = node.position.y
	if position.is_equal_approx(node.position) and is_equal_approx(rotation.y, node.rotation.y):
		return
	_busy = true
	node.position = position
	node.rotation = rotation
	_busy = false


## The nearest centre of a hex grid with neighbours `size` apart (one
## neighbour along +x, a centre at the origin).
static func hex_centre(p: Vector2, size: float) -> Vector2:
	if size <= 0.0:
		return p
	var row: float = p.y / (size * sqrt(3.0) / 2.0)
	var col: float = p.x / size - row / 2.0
	# Cube rounding: (col, row, -col - row).
	var x: float = roundf(col)
	var z: float = roundf(row)
	var y: float = roundf(-col - row)
	var dx: float = absf(x - col)
	var dz: float = absf(z - row)
	var dy: float = absf(y + col + row)
	if dx > dy and dx > dz:
		x = -y - z
	elif dz > dy:
		z = -x - y
	return Vector2((x + z / 2.0) * size, z * size * sqrt(3.0) / 2.0)


## The transform of `node` relative to `ancestor` (composed up the parents,
## so it works outside the scene tree too).
static func relative_transform(node: Node3D, ancestor: Node) -> Transform3D:
	var result: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != null and parent != ancestor:
		if parent is Node3D:
			result = (parent as Node3D).transform * result
		parent = parent.get_parent()
	return result


## The turn about the vertical axis of a basis, degrees (Node3D.rotation.y's sign).
static func yaw_degrees(basis: Basis) -> float:
	return rad_to_deg(atan2(-basis.x.z, basis.x.x))


## Whether a basis turns about anything but the vertical axis.
static func is_tilted(basis: Basis) -> bool:
	return basis.y.normalized().dot(Vector3.UP) < 0.9999


## Redraws every map editor node in the tree (after a switch changed).
static func redraw_all(tree: SceneTree) -> void:
	if tree != null:
		tree.call_group(GROUP, &"redraw")
