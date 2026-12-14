class_name MarkerView
extends Node3D
## The markers of a random scenario on the table (brief 026): Take and Hold's
## objective markers, each a disc with a label naming who controls it
## (ObjectiveMarkers.controller()) in that player's colour, and the tunnel
## markers in their owner's colour. Placeholder look. Only displays; it never
## changes the state.

const NEUTRAL: Color = Color(0.85, 0.82, 0.7)
const HEIGHT: float = 0.12

var _discs: Array[MeshInstance3D] = []
var _labels: Array[Label3D] = []
var _key: String = ""


func _init() -> void:
	name = "MarkerView"


func refresh(state: GameState) -> void:
	var m: MatchState = state.match_state
	if m == null:
		return
	var spots: Array[Vector3] = m.markers.duplicate()
	var owners: Array[int] = []
	for i: int in m.markers.size():
		owners.append(-2)
	for player: int in 2:
		if m.tunnel_placed[player]:
			spots.append(m.tunnels[player])
			owners.append(player)
	var key: String = str(spots)
	if key != _key:
		_key = key
		_rebuild(spots)
	for i: int in spots.size():
		var colour: Color = NEUTRAL
		var text: String = ""
		if owners[i] >= 0:
			colour = UiStyle.player_colour(owners[i])
			text = "Tunnel\n%s" % UiStyle.player_name(owners[i])
		else:
			var controller: int = ObjectiveMarkers.controller(state, i) if m.phase == MatchState.Phase.PLAY or m.phase == MatchState.Phase.END_OF_TURN else -1
			colour = UiStyle.player_colour(controller) if controller >= 0 else NEUTRAL
			text = "Marker %d\n%s" % [i + 1, UiStyle.player_name(controller) if controller >= 0 else "nobody"]
		(_discs[i].material_override as StandardMaterial3D).albedo_color = colour
		_labels[i].modulate = colour
		_labels[i].text = text


func _rebuild(spots: Array[Vector3]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_discs.clear()
	_labels.clear()
	for i: int in spots.size():
		var disc: MeshInstance3D = MeshInstance3D.new()
		disc.name = "Marker%d" % i
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = ObjectiveMarkers.radius()
		cylinder.bottom_radius = ObjectiveMarkers.radius()
		cylinder.height = HEIGHT
		disc.mesh = cylinder
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		disc.material_override = material
		disc.position = spots[i] + Vector3(0, HEIGHT / 2.0, 0)
		add_child(disc)
		var label: Label3D = Label3D.new()
		label.name = "MarkerLabel%d" % i
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.pixel_size = 0.01
		label.font_size = 56
		label.outline_size = 12
		label.position = spots[i] + Vector3(0, 1.5, 0)
		add_child(label)
		_discs.append(disc)
		_labels.append(label)


## The label's text of marker `index` (for scripted checks).
func label_text(index: int) -> String:
	return _labels[index].text
