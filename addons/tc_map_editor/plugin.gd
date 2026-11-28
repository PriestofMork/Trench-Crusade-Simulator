@tool
extends EditorPlugin
## The map editor plugin (brief 016): adds the "TC Map" dock. The node types
## (MapRoot, KitInstance, BlockBox, BlockRamp) are global classes, so they
## appear in Add Child Node on their own.

var _dock: Control


func _enter_tree() -> void:
	_dock = preload("res://addons/tc_map_editor/map_dock.gd").new()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null
