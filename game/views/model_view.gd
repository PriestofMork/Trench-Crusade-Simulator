class_name ModelView
extends MeshInstance3D
## Draws one model as its miniature (FigureView, brief 020), or as its rules
## cylinder, coloured by owner: base diameter by height. The cylinder is drawn
## when there is no figure for it here, or when asked for (show_cylinder()).
## A Down model lies on its side; an Out of Action model is not shown. Moves
## are played back segment by segment: walks slide, climbs go straight up or
## down the wall, jumps follow an arc and drops and falls come straight down.
## Only displays a ModelState; it never changes one.

const PLAYER_COLOURS: Array[Color] = [
	Color(0.75, 0.18, 0.15),  # player 0: red
	Color(0.18, 0.35, 0.75),  # player 1: blue
]
const SELECTED_RING_COLOUR: Color = Color(1.0, 0.92, 0.55)
const SLIDE_SPEED_INCHES_PER_SECOND: float = 10.0
const FALL_SPEED_INCHES_PER_SECOND: float = 14.0
## How far above the higher ledge a jump's arc rises, inches.
const JUMP_ARC_HEIGHT: float = 1.0
const ARC_STEPS: int = 12

var model_id: int = -1
var radius: float = 0.0
var height: float = 0.0

var _colour: Color
var _material: StandardMaterial3D
var _ring: MeshInstance3D
var _tween: Tween
var _label: Label3D
## Brief 026b: the ring in the player's colour under the base (dimmed once
## activated), the Down marker and the blood badge; the name label shows
## only while the model is hovered or selected.
var _player_ring: MeshInstance3D
var _player_ring_material: StandardMaterial3D
var _down_label: Label3D
var _blood_label: Label3D
var _hovered: bool = false
var _name: String = ""
var _selected: bool = false
## Marked as one the hovered charge position would also charge (multi-charge).
var _highlighted: bool = false
var _activated: bool = false
var _down: bool = false
## Dimmed by the sight overview: the selected model cannot see it (brief 008).
var _dimmed: bool = false
## Where the underside of the base is, and the up direction it is drawn
## with: tilted to sit flush on a slope, the same tilt its sight cylinder
## has (SightCylinder.tilt_at(), ruling 2 of brief 008).
var _base: Vector3 = Vector3.ZERO
var _up: Vector3 = Vector3.UP
## The game whose terrain decides the tilt (set by main; only read).
var state: GameState = null

var _cylinder: CylinderMesh
## The miniature, or null.
var _figure: FigureView = null
var _show_cylinder: bool = false
## Brief 020b: the melee set is drawn (else the ranged one), and whether the
## model was in melee when last shown (DrawnSet).
var _melee_drawn: bool = false
var _in_melee: bool = false
var _model: ModelState = null

## The underside of the base; the view follows it, tilting to the floor.
var base_position: Vector3:
	get:
		return _base
	set(value):
		_base = value
		_apply_transform()


func setup(model: ModelState) -> void:
	model_id = model.id
	name = "Model%d" % model.id
	height = model.height_inches()
	radius = model.base_radius_inches()
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	_cylinder = cylinder
	_material = StandardMaterial3D.new()
	_colour = PLAYER_COLOURS[model.player]
	_material.albedo_color = _colour
	material_override = _material
	_build_ring()
	_build_label()
	_model = model
	_build_figure()
	if _figure != null and state != null:
		_turn_to(Vector3(state.table_width / 2.0, 0.0, state.table_depth / 2.0) - model.position)
	_show_shape()
	sync(model)


## The figure with the set drawn now (replacing the one there was, facing
## the same way).
func _build_figure() -> void:
	var facing: float = 0.0
	if _figure != null:
		facing = _figure.rotation.y
		remove_child(_figure)
		_figure.queue_free()
	var catalog: ItemCatalog = state.rules.items if state != null else ItemCatalog.standard()
	_figure = FigureView.create(_model, catalog, FigureLibrary.standard(), _material, _melee_drawn)
	if _figure != null:
		_figure.position.y = -height / 2.0
		_figure.rotation.y = facing
		add_child(_figure)


## Brief 020b: draws the melee set (`melee`) or the ranged one.
func set_melee_drawn(melee: bool) -> void:
	if melee == _melee_drawn:
		return
	_melee_drawn = melee
	if _figure == null:
		return
	_build_figure()
	_show_shape()
	_apply_look()


func is_melee_drawn() -> bool:
	return _melee_drawn


## An event of this model was played: Shoot, Charge, Fight and free attacks
## draw their set (DrawnSet).
func note_event(event: GameEvent) -> void:
	set_melee_drawn(DrawnSet.after_event(_melee_drawn, event))


## Puts the view where the model is, upright or lying Down, and hides it
## once it is Out of Action.
func sync(model: ModelState) -> void:
	visible = model.on_table()
	_down = model.down
	# CylinderMesh is centred on its origin; the model position is the base underside.
	_base = model.position
	if _down:
		rotation = Vector3(0.0, 0.0, PI / 2.0)
		position = model.position + Vector3(0.0, radius, 0.0)
		_place_labels(Vector3(radius + 0.5, 0.0, 0.0))
		for ring: MeshInstance3D in [_ring, _player_ring]:
			ring.position = Vector3(-radius + 0.025, 0.0, 0.0)
			ring.rotation = Vector3(0.0, 0.0, -PI / 2.0)
	else:
		_up = _target_up()
		_apply_transform()
		_place_labels(Vector3(0.0, height / 2.0 + 0.5, 0.0))
		for ring: MeshInstance3D in [_ring, _player_ring]:
			ring.position = Vector3(0.0, -height / 2.0 + 0.025, 0.0)
			ring.rotation = Vector3.ZERO


## Draws the rules cylinder instead of the figure (the L toggle).
func show_cylinder(on: bool) -> void:
	if on == _show_cylinder:
		return
	_show_cylinder = on
	_show_shape()


func _show_shape() -> void:
	var as_figure: bool = _figure != null and not _show_cylinder
	mesh = null if as_figure else _cylinder
	if _figure != null:
		_figure.visible = as_figure


## Turns the figure to face along `direction`, seen from above.
func _turn_to(direction: Vector3) -> void:
	if _figure != null and Vector2(direction.x, direction.z).length() > 0.01:
		_figure.rotation.y = atan2(direction.x, direction.z)


func set_selected(selected: bool) -> void:
	_selected = selected
	_ring.visible = selected
	_label.visible = _selected or _hovered
	_apply_look()


## The mouse is over the model: its name shows (brief 026b).
func set_hovered(hovered: bool) -> void:
	_hovered = hovered
	_label.visible = _selected or _hovered


## The name label's text ("" while hidden), for scripted checks.
func label_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for label: Label3D in [_label, _down_label, _blood_label]:
		if label.visible:
			parts.append(label.text)
	return " ".join(parts)


## Dims the model (the sight overview: the selected model cannot see it).
func set_dimmed(dimmed: bool) -> void:
	if dimmed == _dimmed:
		return
	_dimmed = dimmed
	_apply_look()


## Marks the model (a hovered charge position would charge it too).
func set_highlighted(highlighted: bool) -> void:
	_highlighted = highlighted
	_apply_look()


## Brief 026b: above the model only its name (while hovered or selected),
## "Down", and its blood markers as a red badge; the ring under its base in
## its player's colour, dimmed once it has activated (the roster and the
## unit card say the rest). `display_name` is ModelNames.name_of().
func show_status(model: ModelState, activated: bool, activating: bool, in_melee: bool = false, display_name: String = "") -> void:
	set_melee_drawn(DrawnSet.after_melee(_melee_drawn, _in_melee, in_melee))
	_in_melee = in_melee
	_activated = activated and not activating
	_name = display_name if display_name != "" else "Model %d" % model.id
	_label.text = _name
	_label.visible = _selected or _hovered
	_down_label.visible = model.down
	var blood: int = model.marker_count(Markers.BLOOD)
	_blood_label.text = str(blood)
	_blood_label.visible = blood > 0
	# Side by side when both show.
	_down_label.offset = Vector2(-22.0 if _blood_label.visible else 0.0, 0.0)
	_blood_label.offset = Vector2(34.0 if _down_label.visible else 0.0, 0.0)
	_label.offset = Vector2(0.0, 30.0 if (_down_label.visible or _blood_label.visible) else 0.0)
	var colour: Color = PLAYER_COLOURS[model.player].lightened(0.25)
	_player_ring_material.albedo_color = colour.lerp(Color(0.3, 0.3, 0.3), 0.6) if _activated else colour
	_apply_look()


func _apply_look() -> void:
	var base: Color = _colour.lerp(Color(0.35, 0.35, 0.35), 0.65) if _activated else _colour
	if _dimmed:
		base = base.lerp(Color(0.12, 0.12, 0.14), 0.7)
	_material.albedo_color = base
	_material.emission_enabled = _selected or _highlighted
	if _highlighted:
		_material.emission = Color(1.0, 0.75, 0.2)
		_material.emission_energy_multiplier = 0.9
	else:
		_material.emission = base.lerp(Color.WHITE, 0.6) if _selected else Color.BLACK
		_material.emission_energy_multiplier = 0.35
	if _figure != null:
		_figure.show_look(
			(FigureView.Look.ACTIVATED if _activated else 0) | (FigureView.Look.DIMMED if _dimmed else 0)
			| (FigureView.Look.SELECTED if _selected else 0) | (FigureView.Look.HIGHLIGHTED if _highlighted else 0)
		)


## Animates the view along `path` (positions of the base, start first, with
## climbs and drops already split into their vertical and horizontal parts) at
## one steady speed, as one motion, and calls `on_done` at the end. Parts
## straight down are falls: a little faster, speeding up.
func slide_along(path: Array[Vector3], on_done: Callable) -> void:
	if _tween != null and _tween.is_running():
		_tween.kill()
	_down = false
	_tween = create_tween()
	for i: int in range(1, path.size()):
		var step: Vector3 = path[i] - path[i - 1]
		var length: float = step.length()
		if length < 0.0001:
			continue
		var falling: bool = step.y < -0.5 and Vector2(step.x, step.z).length() < 0.01
		_tween.tween_callback(_turn_to.bind(step))
		var speed: float = FALL_SPEED_INCHES_PER_SECOND if falling else SLIDE_SPEED_INCHES_PER_SECOND
		var tweener: PropertyTweener = _tween.tween_property(self, "base_position", path[i], length / speed)
		if falling:
			tweener.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(on_done)


## Puts the view at `base` (the underside of the base), standing, without
## reading the state: for the end of a played move, before later events
## (going Down, Out of Action) are shown.
func place_at(base: Vector3) -> void:
	_down = false
	_base = base
	_apply_transform()


## Eases the tilt towards the floor under the base, so it changes smoothly
## while moving (from level to a ramp and back).
func _process(delta: float) -> void:
	if _down or not visible:
		return
	var target: Vector3 = _target_up()
	if _up.is_equal_approx(target):
		return
	_up = _up.slerp(target, clampf(delta * 12.0, 0.0, 1.0)).normalized()
	_apply_transform()


func _target_up() -> Vector3:
	if state == null:
		return Vector3.UP
	return SightCylinder.tilt_at(state, _base, radius)


## The up direction the model is drawn with now (eased towards the floor's
## while it moves; the floor's own once it is still).
func drawn_up() -> Vector3:
	return _up


## Upright or tilted to `_up`, the base underside at `_base` (not when Down).
func _apply_transform() -> void:
	if _down:
		return
	var tilt: Basis = Basis(Quaternion(Vector3.UP, _up))
	transform = Transform3D(tilt, _base + _up * (height / 2.0))


## The points a jump from `a` to `b` passes through: an arc rising
## JUMP_ARC_HEIGHT above the higher end (b last, a left out).
static func jump_arc(a: Vector3, b: Vector3, to_middle_only: bool = false) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var top: float = maxf(a.y, b.y) + JUMP_ARC_HEIGHT
	var steps: int = ARC_STEPS / 2 if to_middle_only else ARC_STEPS
	for k: int in range(1, steps + 1):
		var t: float = float(k) / ARC_STEPS
		var flat: Vector3 = a.lerp(b, t)
		# A parabola through a.y at 0, top at the middle, b.y at 1.
		var y: float = (1.0 - t) * (1.0 - 2.0 * t) * a.y + 4.0 * t * (1.0 - t) * top + t * (2.0 * t - 1.0) * b.y
		points.append(Vector3(flat.x, y, flat.z))
	return points


## A path as it is drawn and played, from its points (start first) and how
## each segment is taken: climbs straight up or down the wall at the touch
## point, drops off the edge then straight down, jumps along an arc. Given
## the height field, walks follow shaped ground.
static func shown_path(path: Array[Vector3], kinds: Array, field: HeightField = null) -> Array[Vector3]:
	var shown: Array[Vector3] = [path[0]]
	for i: int in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var kind: Transitions.Kind = kinds[i - 1] if i - 1 < kinds.size() else Transitions.Kind.WALK
		match kind:
			Transitions.Kind.GAP_JUMP:
				shown.append_array(jump_arc(a, b))
			Transitions.Kind.WALK, Transitions.Kind.NONE:
				if field != null and field.ground != null:
					var count: int = maxi(ceili(a.distance_to(b) / Ground.CELL), 1)
					for k: int in range(1, count):
						shown.append(field.on_way(a, b, a.lerp(b, float(k) / count)))
				shown.append(b)
			_:
				if b.y > a.y:
					shown.append(Vector3(a.x, b.y, a.z))
				else:
					shown.append(Vector3(b.x, a.y, b.z))
				shown.append(b)
	return shown


## Distance along the ray to where it hits this model's cylinder, or INF if it misses.
## `direction` must be normalised for the result to be in inches.
func ray_hit_distance(origin: Vector3, direction: Vector3) -> float:
	if not visible:
		return INF
	var base: Vector3 = _base
	var best: float = INF
	# Side of the cylinder.
	var ox: float = origin.x - base.x
	var oz: float = origin.z - base.z
	var a: float = direction.x * direction.x + direction.z * direction.z
	if a > 0.000001:
		var b: float = 2.0 * (ox * direction.x + oz * direction.z)
		var c: float = ox * ox + oz * oz - radius * radius
		var disc: float = b * b - 4.0 * a * c
		if disc >= 0.0:
			var t: float = (-b - sqrt(disc)) / (2.0 * a)
			var y: float = origin.y + direction.y * t
			if t > 0.0 and y >= base.y and y <= base.y + height:
				best = t
	# Top cap.
	if absf(direction.y) > 0.000001:
		var t: float = (base.y + height - origin.y) / direction.y
		if t > 0.0:
			var p: Vector3 = origin + direction * t
			if Vector2(p.x - base.x, p.z - base.z).length() <= radius:
				best = minf(best, t)
	return best


func _build_label() -> void:
	_label = _make_label("Status", 24, Color.WHITE, Color(0.05, 0.04, 0.03))
	_label.visible = false
	_down_label = _make_label("DownMarker", 22, Color(1.0, 0.45, 0.35), Color(0.12, 0.02, 0.0))
	_down_label.text = "DOWN"
	_down_label.visible = false
	_blood_label = _make_label("BloodBadge", 24, Color.WHITE, Color(0.75, 0.05, 0.05))
	_blood_label.outline_size = 18
	_blood_label.visible = false
	_place_labels(Vector3(0.0, height / 2.0 + 0.5, 0.0))


func _make_label(node_name: String, font_size: int, colour: Color, outline: Color) -> Label3D:
	var label: Label3D = Label3D.new()
	label.name = node_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0012
	label.font_size = font_size
	label.outline_size = 8
	label.modulate = colour
	label.outline_modulate = outline
	add_child(label)
	return label


func _place_labels(at: Vector3) -> void:
	for label: Label3D in [_label, _down_label, _blood_label]:
		label.position = at


func _build_ring() -> void:
	_ring = _ring_node("SelectionRing", radius + 0.16, radius + 0.28, SELECTED_RING_COLOUR)
	_ring.visible = false
	_player_ring = _ring_node("PlayerRing", radius + 0.02, radius + 0.12, PLAYER_COLOURS[0])
	_player_ring_material = _player_ring.material_override


func _ring_node(node_name: String, inner: float, outer: float, colour: Color) -> MeshInstance3D:
	var vertices: PackedVector3Array = PackedVector3Array()
	var segments: int = 48
	for k: int in segments:
		var d0: Vector3 = Vector3(cos(TAU * k / segments), 0, sin(TAU * k / segments))
		var d1: Vector3 = Vector3(cos(TAU * (k + 1) / segments), 0, sin(TAU * (k + 1) / segments))
		vertices.append_array([d0 * inner, d1 * inner, d1 * outer, d0 * inner, d1 * outer, d0 * outer])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var ring_mesh: ArrayMesh = ArrayMesh.new()
	ring_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = colour
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = node_name
	ring.mesh = ring_mesh
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Just above the table, measured from the cylinder's centre.
	ring.position = Vector3(0.0, -height / 2.0 + 0.025, 0.0)
	add_child(ring)
	return ring
