class_name TrenchView
extends RefCounted
## The drawn trenches of one square as nodes (brief 021b): the full ones up
## close, the plain ones from further off; the plain ones cast the shadows.

## Further off than this the plain meshes are drawn, inches.
const NEAR: float = 34.0


## The trench parts of a square, or null if it has none.
static func build(layout: TrenchLayout, square: Vector2i, ground_name: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Trench_%d_%d" % [square.x, square.y]
	for far: bool in [false, true]:
		var mesh: TrenchMesh = TrenchMesh.build(layout, square, far)
		_add(root, mesh.parts, TrenchParts.wood_material(), far)
		_add(root, mesh.bags, TrenchParts.bag_material(), far)
		_add(root, mesh.mud, TrenchParts.mud_material(ground_name), far)
	if root.get_child_count() == 0:
		root.free()
		return null
	return root


static func _add(root: Node3D, mesh: ArrayMesh, material: Material, far: bool) -> void:
	if mesh == null:
		return
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far:
		node.visibility_range_begin = NEAR
		var shadow: MeshInstance3D = MeshInstance3D.new()
		shadow.mesh = mesh
		shadow.material_override = material
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		root.add_child(shadow)
	else:
		node.visibility_range_end = NEAR
	root.add_child(node)
