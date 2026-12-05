class_name MineView
extends Node3D
## Brief 023: marks every MINED terrain piece (GameState.mines) for both
## players: a red see-through shell around the piece and a "MINED" label
## above it. Placeholder look.

const COLOUR: Color = Color(0.9, 0.15, 0.1, 0.35)

var _shown: Dictionary = {}


## Brings the marks in line with the pieces mined now.
func refresh(state: GameState) -> void:
	if _shown == state.mines:
		return
	_shown = state.mines.duplicate()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for piece: TerrainPiece in state.terrain:
		if not state.mines.has(piece.id):
			continue
		var shell: MeshInstance3D = MeshInstance3D.new()
		shell.name = "Mine%d" % piece.id
		var box: BoxMesh = BoxMesh.new()
		box.size = piece.bounds_size() + Vector3(0.3, 0.3, 0.3)
		shell.mesh = box
		shell.position = piece.bounds_center()
		shell.rotation = Vector3(0.0, piece.rotation, 0.0)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = COLOUR
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		shell.material_override = material
		add_child(shell)
		var label: Label3D = Label3D.new()
		label.text = "MINED"
		label.modulate = Color(1.0, 0.3, 0.2)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.pixel_size = 0.01
		label.position = Vector3(piece.footprint_center.x, piece.top_max() + 1.0, piece.footprint_center.y)
		add_child(label)
