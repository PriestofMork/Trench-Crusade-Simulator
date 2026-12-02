@tool
@icon("res://addons/tc_map_editor/icons/block_box.svg")
class_name BlockBox
extends Node3D
## A rules block (brief 016): a box the rules see, with its tags as inspector
## properties. Two uses:
## - in a kit piece's scene, a collision block (Export kit piece writes it to
##   kit.json, in the piece's own coordinates);
## - in a map scene (under MapRoot), a blockout block (Export map writes it
##   to the map's "blocks").
## The node's origin is the centre of the block's footprint at its underside;
## `size` is [own x, height, own z] in inches (1 Godot unit = 1 inch). Turn it
## about the vertical axis only (Check reports a tilted block). A scale on
## the node scales the size. In the editor it draws itself: blockout blocks
## always, collision blocks in a kit scene always (translucent), collision
## blocks of a placed kit piece only in the rules view. The game never shows
## these nodes; it draws from the exported JSON.

enum Tag { NONE, SHEER, LADDER, IMPASSABLE }
enum CoverWidth { EVERY_BASE, UP_TO_40MM, UP_TO_50MM, UP_TO_60MM }
const COVER_MM: Array[int] = [0, 40, 50, 60]
const TAG_NAMES: Array[String] = ["none", "sheer", "ladder", "impassable"]

## Footprint along its own x and z, and its height (y), inches.
@export var size: Vector3 = Vector3(2, 1, 2):
	set(value):
		size = value.max(Vector3(0.05, 0.05, 0.05))
		redraw()
## docs/rules/terrain.md, "Tags".
@export var tag: Tag = Tag.NONE:
	set(value):
		tag = value
		redraw()
## Does not block line of sight (docs/rules/line-of-sight.md).
@export var see_through: bool = false:
	set(value):
		see_through = value
		redraw()
## The largest base it covers (docs/rules/attacks.md, "Cover").
@export var cover: CoverWidth = CoverWidth.EVERY_BASE
## Blockout only: blocks of one group are one terrain piece for objectives.
@export var group: String = ""
## A starting box made by the TTS importer (brief 017): drawn in the warning
## colour and listed by Check until you refine it and untick this.
@export var auto: bool = false:
	set(value):
		auto = value
		redraw()
## Blockout only, editor only: the colour to draw it in (from TTS); none
## (all zero) draws it by its tags.
@export var colour: Color = Color(0, 0, 0, 0):
	set(value):
		colour = value
		redraw()

var _mesh: MeshInstance3D = null


func is_ramp() -> bool:
	return false


func _enter_tree() -> void:
	add_to_group(TcMapSettings.GROUP)
	TcMapSettings.note_new(self)


func _ready() -> void:
	set_notify_local_transform(true)
	redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and Engine.is_editor_hint() and _kit_instance() == null:
		TcMapSettings.snap_node(self, false)
		if _in_map():
			TcMapSettings.follow_ground(self)


## The KitInstance this block belongs to (a placed piece's collision), or null.
func _kit_instance() -> KitInstance:
	var parent: Node = get_parent()
	while parent != null:
		if parent is KitInstance:
			return parent
		parent = parent.get_parent()
	return null


func _in_map() -> bool:
	var parent: Node = get_parent()
	while parent != null:
		if parent is MapRoot:
			return true
		parent = parent.get_parent()
	return false


## The block as a TerrainPiece in its own frame (for shape and colour).
func local_piece() -> TerrainPiece:
	var shape: TerrainPiece.Shape = TerrainPiece.Shape.RAMP if is_ramp() else TerrainPiece.Shape.BOX
	var piece: TerrainPiece = TerrainPiece.new(-1, Vector2.ZERO, Vector2(size.x, size.z), 0.0, 0.0, size.y, tag as TerrainPiece.Tag, shape, not see_through)
	piece.cover_max_base_mm = COVER_MM[cover]
	return piece


## Its MapBlock entry relative to `ancestor` (the kit scene's root or the
## MapRoot); problems (a tilted block) are added to `problems`.
func entry_in(ancestor: Node, problems: PackedStringArray) -> Dictionary:
	var t: Transform3D = TcMapSettings.relative_transform(self, ancestor)
	if TcMapSettings.is_tilted(t.basis):
		problems.append("%s is tilted: blocks may only turn about the vertical axis." % name)
	var scaled: Vector3 = size * t.basis.get_scale()
	var entry: Dictionary = {
		"name": String(name), "center": [t.origin.x, t.origin.z], "size": [scaled.x, scaled.y, scaled.z],
		"base": t.origin.y, "turn": TcMapSettings.yaw_degrees(t.basis), "shape": "ramp" if is_ramp() else "box",
		"tag": TAG_NAMES[tag], "blocks_sight": not see_through, "cover_max_base_mm": COVER_MM[cover],
	}
	if group.strip_edges() != "":
		entry["group"] = group.strip_edges()
	if auto:
		entry["auto"] = true
	var shaped: bool = ancestor is MapRoot and (ancestor as MapRoot).sheet != null
	if t.origin.y < -0.001 and not shaped:
		problems.append("%s reaches below the table (its underside is at %s\")." % [name, snappedf(t.origin.y, 0.01)])
	var checked: Dictionary = MapBlock.parse(entry, String(name), problems, shaped)
	return MapBlock.to_data(checked) if not checked.is_empty() else {}


func redraw() -> void:
	if not is_inside_tree():
		return
	if _mesh != null:
		_mesh.queue_free()
		_mesh = null
	if not Engine.is_editor_hint():
		return
	var in_piece: bool = _kit_instance() != null
	if in_piece and not TcMapSettings.rules_view:
		return
	var piece: TerrainPiece = local_piece()
	_mesh = MeshInstance3D.new()
	if is_ramp():
		_mesh.mesh = TerrainView._wedge_mesh(piece)
	else:
		var box: BoxMesh = BoxMesh.new()
		box.size = size
		_mesh.mesh = box
		_mesh.position = Vector3(0, size.y / 2.0, 0)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	var blockout: bool = _in_map() and not in_piece and not TcMapSettings.rules_view
	if blockout:
		material.albedo_color = TerrainView.colour_for(piece)
		if colour != Color(0, 0, 0, 0):
			material.albedo_color = Color(colour, maxf(colour.a, 0.3))
		if see_through or material.albedo_color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color.a = minf(material.albedo_color.a, 0.35) if see_through else material.albedo_color.a
	else:
		material.albedo_color = TcMapSettings.SEE_THROUGH_COLOUR if see_through else TcMapSettings.RULES_COLOURS[tag as TerrainPiece.Tag]
		if auto:
			material.albedo_color = TcMapSettings.AUTO_COLOUR
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.no_depth_test = in_piece
		material.render_priority = 1
	_mesh.material_override = material
	add_child(_mesh, false, Node.INTERNAL_MODE_BACK)
