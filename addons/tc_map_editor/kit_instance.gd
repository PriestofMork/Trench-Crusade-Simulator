@tool
@icon("res://addons/tc_map_editor/icons/kit_instance.svg")
class_name KitInstance
extends Node3D
## A placed kit piece in a map scene (brief 016): pick its kit piece from the
## list (the folders of assets/kit/ and assets/private/kit/), and it shows
## that piece's scene. Move it, turn it about the vertical axis and scale it
## uniformly; Export map writes its kit id, position, turn and scale. Its
## collision is the kit piece's (shown in the rules view), never edited here.

@export var kit_id: String = "":
	set(value):
		kit_id = value
		_rebuild()

var _visual: Node3D = null


func _validate_property(property: Dictionary) -> void:
	if property["name"] == "kit_id":
		property["hint"] = PROPERTY_HINT_ENUM_SUGGESTION
		property["hint_string"] = ",".join(KitPiece.ids())


func _enter_tree() -> void:
	add_to_group(TcMapSettings.GROUP)


func _ready() -> void:
	set_notify_local_transform(true)
	_rebuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and Engine.is_editor_hint():
		TcMapSettings.snap_node(self, true)


func redraw() -> void:
	pass


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _visual != null:
		_visual.queue_free()
		_visual = null
	var path: String = KitPiece.scene_path(kit_id)
	if path == "" or not ResourceLoader.exists(path):
		return
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	_visual = scene.instantiate() as Node3D
	if _visual != null:
		add_child(_visual, false, Node.INTERNAL_MODE_BACK)


## Its "pieces" entry relative to the MapRoot; problems are added to `problems`.
func entry_in(ancestor: Node, problems: PackedStringArray) -> Dictionary:
	if not KitPiece.is_valid_id(kit_id) or KitPiece.folder_of(kit_id) == "":
		problems.append("%s: pick a kit piece (kit_id '%s' is not one)." % [name, kit_id])
		return {}
	var t: Transform3D = TcMapSettings.relative_transform(self, ancestor)
	if TcMapSettings.is_tilted(t.basis):
		problems.append("%s is tilted: kit pieces may only turn about the vertical axis." % name)
	var scale_xyz: Vector3 = t.basis.get_scale()
	if not (is_equal_approx(scale_xyz.x, scale_xyz.y) and is_equal_approx(scale_xyz.x, scale_xyz.z)):
		problems.append("%s is scaled unevenly %s: kit pieces scale the same in every direction." % [name, scale_xyz])
	var entry: Dictionary = {"name": String(name), "kit": kit_id, "at": [t.origin.x, t.origin.y, t.origin.z]}
	var turn: float = MapBlock._round(TcMapSettings.yaw_degrees(t.basis))
	if turn != 0.0:
		entry["turn"] = turn
	if not is_equal_approx(scale_xyz.x, 1.0):
		entry["scale"] = MapBlock._round(scale_xyz.x)
	return entry
