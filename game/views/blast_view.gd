class_name BlastView
extends Node3D
## What brief 014 adds to the table: the circle of a BLAST weapon around the
## point it would hit (white, red when the point cannot be shot), a ring on
## the base of every model it would hit (enemies orange, the shooter's own
## models in a warning yellow), and for a scatter the ring at the exact
## distance, its spots in sight of the original point blue, the others red.
## Only displays what it is given; it never changes the state.

const BLAST_COLOUR: Color = Color(1.0, 1.0, 1.0, 0.9)
const INVALID_COLOUR: Color = Color(1.0, 0.35, 0.3, 0.9)
const ENEMY_COLOUR: Color = Color(1.0, 0.5, 0.2, 0.95)
const FRIEND_COLOUR: Color = Color(1.0, 0.92, 0.2, 0.95)
const SCATTER_COLOUR: Color = Color(0.6, 0.8, 1.0, 0.8)
const WIDTH: float = 0.1
const LIFT: float = 0.06

var _blast: MeshInstance3D
var _invalid: MeshInstance3D
var _enemies: MeshInstance3D
var _friends: MeshInstance3D
var _scatter: MeshInstance3D
var _scatter_bad: MeshInstance3D


func _init() -> void:
	name = "BlastView"
	_blast = _child("BlastCircle", BLAST_COLOUR)
	_invalid = _child("BlastInvalid", INVALID_COLOUR)
	_enemies = _child("BlastEnemies", ENEMY_COLOUR)
	_friends = _child("BlastFriends", FRIEND_COLOUR)
	_scatter = _child("ScatterCircle", SCATTER_COLOUR)
	_scatter_bad = _child("ScatterInvalid", INVALID_COLOUR)


## The blast circle of `radius` at `point` (the radius is counted to the
## nearest edge of a model, so the circle is where a base starts to count),
## and rings on the bases of `hit_ids`: `player`'s own in the warning colour.
func show_blast(state: GameState, point: Vector3, radius: float, hit_ids: Array[int], player: int, valid: bool = true) -> void:
	var circle: PackedVector3Array = PackedVector3Array()
	var lifted: Vector3 = point + Vector3(0.0, LIFT, 0.0)
	MeleeView._add_ring(circle, lifted, radius, WIDTH, state.ground)
	MeleeView._add_disc(circle, lifted, 0.12)
	MeleeView._set_mesh(_blast if valid else _invalid, circle)
	MeleeView._set_mesh(_invalid if valid else _blast, PackedVector3Array())
	var enemies: PackedVector3Array = PackedVector3Array()
	var friends: PackedVector3Array = PackedVector3Array()
	for id: int in hit_ids:
		var model: ModelState = state.get_model(id)
		var ring: PackedVector3Array = friends if model.player == player else enemies
		MeleeView._add_ring(ring, model.position + Vector3(0.0, LIFT + 0.01, 0.0), model.base_radius_inches() + 0.08, WIDTH * 1.4, state.ground)
		if model.player == player:
			friends = ring
		else:
			enemies = ring
	MeleeView._set_mesh(_enemies, enemies)
	MeleeView._set_mesh(_friends, friends)


## The ring a scattering point moves onto (exactly `distance` from `from`),
## with `spots` on it marked valid (blue) or not (red), as `valid` says.
func show_scatter(from: Vector3, distance: float, spots: Array[Vector3] = [], valid: Array[bool] = [], ground: Ground = null) -> void:
	var circle: PackedVector3Array = PackedVector3Array()
	MeleeView._add_ring(circle, from + Vector3(0.0, LIFT, 0.0), distance, WIDTH * 0.6, ground)
	MeleeView._add_disc(circle, from + Vector3(0.0, LIFT, 0.0), 0.08)
	var bad: PackedVector3Array = PackedVector3Array()
	for i: int in spots.size():
		var dot: Vector3 = spots[i] + Vector3(0.0, LIFT + 0.01, 0.0)
		if i < valid.size() and valid[i]:
			MeleeView._add_disc(circle, dot, 0.12)
		else:
			MeleeView._add_disc(bad, dot, 0.12)
	MeleeView._set_mesh(_scatter, circle)
	MeleeView._set_mesh(_scatter_bad, bad)


func clear_blast() -> void:
	for mesh: MeshInstance3D in [_blast, _invalid, _enemies, _friends]:
		MeleeView._set_mesh(mesh, PackedVector3Array())


func clear() -> void:
	clear_blast()
	MeleeView._set_mesh(_scatter, PackedVector3Array())
	MeleeView._set_mesh(_scatter_bad, PackedVector3Array())


func _child(child_name: String, colour: Color) -> MeshInstance3D:
	var child: MeshInstance3D = MeshInstance3D.new()
	child.name = child_name
	child.material_override = MeleeView._material(colour, 6)
	child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(child)
	return child
