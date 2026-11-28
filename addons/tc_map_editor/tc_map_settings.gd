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
static var _busy: bool = false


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
