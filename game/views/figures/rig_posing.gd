class_name RigPosing
extends RefCounted
## Brief 020d: posing a rigged figure on the standard humanoid skeleton
## (Godot's SkeletonProfileHumanoid names: Hips, RightHand, LeftLowerArm ...),
## the way action games do it:
##   1. the figure as sculpted (base_pose()), then the pose the owner set
##      by hand in the fitting room (brief 020e: RiggedFigure.apply_pose(),
##      ArmIK);
##   2. the weapon's main grip in the main hand's grip socket (hold());
##   3. hand poses from the library on the finger bones, if the rig has any.
## A socket is a point and two directions on a bone (GripMarks.Hand: the
## pole through the fist from the little finger to the index finger, the
## front where the knuckles face), set once per rig. Drawing only.

## The sockets of a rig and the bones they sit on.
const GRIP_R: String = "grip_R"
const GRIP_L: String = "grip_L"
const SHIELD: String = "shield"
const BACK: String = "back"
const HIP_L: String = "hip_L"
const HIP_R: String = "hip_R"
const THIGH: String = "thigh"
const SOCKETS: Array[String] = [GRIP_R, GRIP_L, SHIELD, BACK, HIP_L, HIP_R, THIGH]
const BONES: Dictionary[String, String] = {
	GRIP_R: "RightHand", GRIP_L: "LeftHand", SHIELD: "LeftLowerArm", BACK: "UpperChest",
	HIP_L: "Hips", HIP_R: "Hips", THIGH: "RightUpperLeg",
}
const RIGHT: String = "Right"
const LEFT: String = "Left"

## Hand poses (ruling 5): finger curls by grip.
const FIST: String = "fist"
const PISTOL_GRIP: String = "pistol_grip"
const SUPPORT_PALM: String = "support_palm"
const STRAP: String = "strap"
const OPEN: String = "open"
const HAND_POSES: Array[String] = [FIST, PISTOL_GRIP, SUPPORT_PALM, STRAP, OPEN]
## In the library a hand pose is the animation "hand_<pose>", posing the
## right hand's fingers; the left hand takes it mirrored by name.
const HAND_POSE_PREFIX: String = "hand_"
const FINGER_PROBE: String = "IndexProximal"
## A standard grip on a hand with fingers: how far toward the knuckles and
## how far below them, in wrist-to-knuckle lengths.
const GRIP_ALONG: float = 0.85
const GRIP_DOWN: float = 0.35

## The stance libraries loaded, by path: stance name to Animation.
static var _libraries: Dictionary[String, Dictionary] = {}


## A socket: its bone and its mark in the bone's space. `standard`: made
## from the bone, not set by the owner.
class Socket:
	var name: String = ""
	var bone: String = ""
	var hand: GripMarks.Hand = GripMarks.Hand.new()
	var standard: bool = true

	func write() -> Dictionary:
		var d: Dictionary = hand.write()
		d["bone"] = bone
		return d


# --- Stance library -------------------------------------------------------------


## The stances (and hand poses) of the library at `path`: name to Animation.
## Read once; reload_stances() reads it again.
static func stances(path: String) -> Dictionary:
	if path == "":
		return {}
	if not _libraries.has(path):
		_libraries[path] = _read_library(path, ResourceLoader.CACHE_MODE_REUSE)
	return _libraries[path]


static func reload_stances(path: String) -> void:
	_libraries[path] = _read_library(path, ResourceLoader.CACHE_MODE_REPLACE_DEEP)


static func _read_library(path: String, mode: ResourceLoader.CacheMode) -> Dictionary:
	var result: Dictionary = {}
	if not ResourceLoader.exists(path):
		return result
	var scene: PackedScene = ResourceLoader.load(path, "", mode) as PackedScene
	if scene == null:
		return result
	var root: Node = scene.instantiate()
	for player: Node in root.find_children("*", "AnimationPlayer", true, false):
		for name_: StringName in (player as AnimationPlayer).get_animation_list():
			result[String(name_)] = (player as AnimationPlayer).get_animation(name_)
	root.free()
	return result


## Poses `skeleton` as `animation` at its start, bone by bone by name; bones
## it does not name keep their pose. `filter`: only bones it returns true for.
static func apply(skeleton: Skeleton3D, animation: Animation, filter: Callable = Callable()) -> void:
	if animation == null:
		return
	for track: int in animation.get_track_count():
		var bone_name: String = String(animation.track_get_path(track).get_concatenated_subnames())
		var bone: int = skeleton.find_bone(bone_name)
		if bone == -1 or (filter.is_valid() and not filter.call(bone_name)):
			continue
		match animation.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone, animation.rotation_track_interpolate(track, 0.0))
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone, animation.position_track_interpolate(track, 0.0))
			Animation.TYPE_SCALE_3D:
				skeleton.set_bone_pose_scale(bone, animation.scale_track_interpolate(track, 0.0))


## Whether the rig has finger bones (hand poses apply).
static func has_fingers(skeleton: Skeleton3D) -> bool:
	return skeleton.find_bone(RIGHT + FINGER_PROBE) != -1


## Curls `side`'s fingers into `pose` from the library: that side's own
## finger tracks, else the right hand's mirrored. Nothing without finger
## bones or without that pose in the library.
static func apply_hand_pose(skeleton: Skeleton3D, side: String, pose: String, library: Dictionary) -> bool:
	var animation: Animation = library.get(HAND_POSE_PREFIX + pose)
	if animation == null or not has_fingers(skeleton):
		return false
	var own: bool = false
	for track: int in animation.get_track_count():
		var bone_name: String = String(animation.track_get_path(track).get_concatenated_subnames())
		if bone_name.begins_with(side) and _is_finger(bone_name):
			own = true
			break
	var source: String = side if own else RIGHT
	for track: int in animation.get_track_count():
		var bone_name: String = String(animation.track_get_path(track).get_concatenated_subnames())
		if not bone_name.begins_with(source) or not _is_finger(bone_name):
			continue
		var bone: int = skeleton.find_bone(side + bone_name.substr(source.length()))
		if bone == -1 or animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var q: Quaternion = animation.rotation_track_interpolate(track, 0.0)
		if source != side:
			q = Quaternion(q.x, -q.y, -q.z, q.w)
		skeleton.set_bone_pose_rotation(bone, q)
	return true


static func _is_finger(bone_name: String) -> bool:
	for finger: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		if bone_name.contains(finger):
			return true
	return false


# --- Sockets ---------------------------------------------------------------------


## The socket `name` of the rig: from `record` (FigureFits) when set, else
## the standard one made from its bone's rest.
static func socket(skeleton: Skeleton3D, name_: String, record: Variant = null) -> Socket:
	if record is Dictionary and (record as Dictionary).has("at"):
		var s: Socket = Socket.new()
		s.name = name_
		s.bone = String((record as Dictionary).get("bone", BONES.get(name_, "")))
		s.hand = GripMarks.Hand.read(record)
		s.standard = false
		return s
	return standard_socket(skeleton, name_)


## A sensible socket from the bone alone, on the rig as it stands now (its
## base pose, RiggedFigure.sockets_for(), facing +Z): the grip in the hollow
## of the fist, the pole from the little finger's knuckle to the index's
## (else forward) and the knuckles along the hand; the shield on the outside
## of the forearm; the back behind the chest; the hips at the belt's sides.
static func standard_socket(skeleton: Skeleton3D, name_: String) -> Socket:
	var s: Socket = Socket.new()
	s.name = name_
	s.bone = BONES.get(name_, "")
	var bone: int = skeleton.find_bone(s.bone)
	if bone == -1:
		return s
	var now: Transform3D = global_pose(skeleton, bone).orthonormalized()
	var along: Vector3 = now.basis.y.normalized()
	var length: float = _bone_length(skeleton, bone)
	var at: Vector3 = now.origin
	var pole: Vector3 = Vector3(0, 0, 1)
	var front: Vector3 = along
	match name_:
		GRIP_R, GRIP_L:
			var side: String = s.bone.trim_suffix("Hand")
			var palm: Vector3 = palm_side(skeleton, side)
			var index: int = skeleton.find_bone(side + "IndexProximal")
			var little: int = skeleton.find_bone(side + "LittleProximal")
			var knuckle: int = skeleton.find_bone(side + "MiddleProximal")
			if knuckle != -1:
				var knuckles: Vector3 = global_pose(skeleton, knuckle).origin
				along = (knuckles - at).normalized()
				front = along
				var reach: float = knuckles.distance_to(at)
				at += along * reach * GRIP_ALONG + palm * reach * GRIP_DOWN
			else:
				at += along * length * 0.55 + palm * length * 0.15
			if index != -1 and little != -1:
				pole = global_pose(skeleton, index).origin - global_pose(skeleton, little).origin
			else:
				# Index above little with the thumb up: for a right hand the
				# knuckle line crossed with the palm, mirrored on the left.
				pole = along.cross(palm) if side == RIGHT else palm.cross(along)
		SHIELD:
			var outside: Vector3 = -palm_side(skeleton, LEFT)
			at += along * length * 0.5 + outside * length * 0.12
			pole = along
			front = outside
		BACK:
			at += Vector3(0, -0.1, -0.13)
			pole = Vector3(0.6, 0.8, 0).normalized()
			front = Vector3(0, 0, -1)
		HIP_L, HIP_R:
			var x: float = 1.0 if name_ == HIP_L else -1.0
			at += Vector3(0.12 * x, 0.05, 0.0)
			pole = Vector3(0.2 * x, -0.8, -0.55).normalized()
			front = Vector3(-0.2 * x, -0.55, 0.8).normalized()
		THIGH:
			at += Vector3(-0.05, -0.08, 0.0)
			pole = Vector3.DOWN
			front = Vector3(0, 0, 1)
	var to_bone: Transform3D = now.affine_inverse()
	s.hand = GripMarks.Hand.new(to_bone * at, to_bone.basis * pole, to_bone.basis * front)
	return s


## Out of `side`'s palm as the hand is now: where the curled middle finger's
## tip lies, square to the hand; with straight or no fingers, toward the
## body's middle if the arm hangs, else down.
static func palm_side(skeleton: Skeleton3D, side: String) -> Vector3:
	var hand: int = skeleton.find_bone(side + "Hand")
	if hand == -1:
		return Vector3.DOWN
	var wrist: Transform3D = global_pose(skeleton, hand)
	var along: Vector3 = wrist.basis.y.normalized()
	var knuckle: int = skeleton.find_bone(side + "MiddleProximal")
	var tip: int = skeleton.find_bone(side + "MiddleDistal")
	if knuckle != -1 and tip != -1:
		along = (global_pose(skeleton, knuckle).origin - wrist.origin).normalized()
		var v: Vector3 = global_pose(skeleton, tip).origin - global_pose(skeleton, knuckle).origin
		var n: Vector3 = v - along * v.dot(along)
		if n.length() > 0.2 * v.length():
			return n.normalized()
	var to_middle: Vector3 = Vector3(-wrist.origin.x, 0, 0)
	var guess: Vector3 = to_middle if absf(along.dot(Vector3.DOWN)) > 0.6 else Vector3.DOWN
	var n2: Vector3 = guess - along * guess.dot(along)
	return n2.normalized() if n2.length() > 0.000001 else Vector3.DOWN


## How long a bone is: to its first child, else half its parent's length.
static func _bone_length(skeleton: Skeleton3D, bone: int) -> float:
	var children: PackedInt32Array = skeleton.get_bone_children(bone)
	if not children.is_empty():
		return skeleton.get_bone_rest(children[0]).origin.length()
	var parent: int = skeleton.get_bone_parent(bone)
	return skeleton.get_bone_rest(bone).origin.length() * 0.5 if parent != -1 else 0.1


## The socket as posed now, in the skeleton's space (null without its bone).
static func posed(skeleton: Skeleton3D, s: Socket) -> GripMarks.Hand:
	var bone: int = skeleton.find_bone(s.bone)
	if bone == -1:
		return null
	var pose: Transform3D = global_pose(skeleton, bone).orthonormalized()
	return GripMarks.Hand.new(pose * s.hand.at, pose.basis * s.hand.pole, pose.basis * s.hand.front)


## The socket on `bone` that is `mark` (in the skeleton's space) as posed now.
static func socket_at(skeleton: Skeleton3D, name_: String, bone_name: String, mark: GripMarks.Hand) -> Socket:
	var s: Socket = Socket.new()
	s.name = name_
	s.bone = bone_name
	s.standard = false
	var to_bone: Transform3D = global_pose(skeleton, skeleton.find_bone(bone_name)).orthonormalized().affine_inverse()
	s.hand = GripMarks.Hand.new(to_bone * mark.at, to_bone.basis * mark.pole, to_bone.basis * mark.front)
	return s


# --- Holding -----------------------------------------------------------------------


## The weapon in a socket (step 2): its main grip on the socket's point, its
## grip line along the socket's pole and its up arrow (GripMarks "front")
## toward the knuckles. The grip line: ONE its axis; TWO from the grip to the
## second point; RANGED the up arrow (the hand holds it like a pistol grip),
## the barrel then pointing where the knuckles face. `scale`: the weapon's
## size in the skeleton's units. The weapon scene's transform in the
## skeleton's space.
static func hold(mark: GripMarks.Hand, grips: GripMarks.Grips, kind: String, scale: float) -> Transform3D:
	var line: Vector3 = grips.axis
	var up: Vector3 = grips.front
	if kind == GripMarks.TWO:
		line = grips.direction(GripMarks.TWO)
	elif kind == GripMarks.RANGED:
		line = grips.front
		up = grips.direction(GripMarks.RANGED)
	var basis: Basis = GripMarks._frame(mark.pole, mark.front) * GripMarks._frame(line, up).transposed() * scale
	return Transform3D(basis, mark.at - basis * grips.grip)


## Rolls the forearm bone `lower` about its own length by the turn the hand
## (`hand`, to end at `hand_basis`) would make there: the forearm turns the
## hand (pronation, supination) and the wrist only bends (owner feedback: a
## hand comes straight out of the forearm, turned by the forearm's twist).
static func _turn_forearm(skeleton: Skeleton3D, lower: int, hand: int, hand_basis: Basis) -> void:
	var axis: Vector3 = skeleton.get_bone_rest(hand).origin
	if axis.length() < 0.000001:
		return
	axis = axis.normalized()
	var lower_basis: Basis = global_pose(skeleton, lower).basis.orthonormalized()
	var rel: Quaternion = (lower_basis.inverse() * hand_basis.orthonormalized()).get_rotation_quaternion()
	var rest: Quaternion = skeleton.get_bone_rest(hand).basis.get_rotation_quaternion()
	var off: Quaternion = rel * rest.inverse()
	var along: float = Vector3(off.x, off.y, off.z).dot(axis)
	var twist: Quaternion = Quaternion(axis.x * along, axis.y * along, axis.z * along, off.w)
	if twist.length() < 0.000001:
		return
	twist = twist.normalized()
	var now: Quaternion = skeleton.get_bone_pose_rotation(lower)
	skeleton.set_bone_pose_rotation(lower, (now * twist).normalized())


## Turns `bone` the least way so its child `child` comes to lie toward `at`.
static func _aim(skeleton: Skeleton3D, bone: int, child: int, at: Vector3) -> void:
	var pose: Transform3D = global_pose(skeleton, bone)
	var now: Vector3 = global_pose(skeleton, child).origin - pose.origin
	var want: Vector3 = at - pose.origin
	if now.length() < 0.000001 or want.length() < 0.000001:
		return
	var turn: Quaternion = Quaternion(now.normalized(), want.normalized())
	var parent: int = skeleton.get_bone_parent(bone)
	var parent_basis: Basis = global_pose(skeleton, parent).basis.orthonormalized() if parent != -1 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(bone, (parent_basis.inverse() * Basis(turn) * pose.basis.orthonormalized()).get_rotation_quaternion())


## Poses `skeleton` as the rig was sculpted (owner feedback: every figure is
## posed from its own base pose, nothing carried over from another rig): the
## pose its skin was bound in, which is the delivered file's, turned about
## the vertical to face the front (+Z) as its rest does (the import's rest
## fixer may turn it). Bones without a bind keep their rest under their parent.
## `base` (FigureFits.base_record()): a rig sculpted in a T-pose stands in
## its base pose instead (its stance, the hips lowered onto the ground), its
## hands gripping.
static func base_pose(skeleton: Skeleton3D, base: Dictionary = {}) -> void:
	_bind_pose(skeleton)
	_write_rotations(skeleton, base.get("bones", {}))
	var hips: Array = base.get("hips", [])
	var bone: int = skeleton.find_bone("Hips")
	if hips.size() == 3 and bone != -1:
		skeleton.set_bone_pose_position(bone, Vector3(float(hips[0]), float(hips[1]), float(hips[2])))


## The points of `skeleton` that may touch the ground, and their heights
## above it as it stands now (call it on the pose as sculpted): the feet and
## toes, a knee as high as its ankle (the kneecap's depth).
static func ground_points(skeleton: Skeleton3D) -> Dictionary:
	var lows: Dictionary = {}
	for side: String in [LEFT, RIGHT]:
		for part: String in ["Foot", "Toes"]:
			var bone: int = skeleton.find_bone(side + part)
			if bone != -1:
				lows[bone] = global_pose(skeleton, bone).origin.y
		var knee: int = skeleton.find_bone(side + "LowerLeg")
		var foot: int = skeleton.find_bone(side + "Foot")
		if knee != -1 and foot != -1:
			lows[knee] = global_pose(skeleton, foot).origin.y * 0.8
	return lows


## Moves the hips up or down until the lowest of `lows` (ground_points())
## is back on the ground.
static func ground(skeleton: Skeleton3D, lows: Dictionary) -> void:
	var hips: int = skeleton.find_bone("Hips")
	if hips == -1 or lows.is_empty():
		return
	var drop: float = INF
	for bone: int in lows:
		drop = minf(drop, global_pose(skeleton, bone).origin.y - float(lows[bone]))
	var parent: int = skeleton.get_bone_parent(hips)
	var above: Basis = global_pose(skeleton, parent).basis if parent != -1 else Basis()
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) - above.inverse() * Vector3(0, drop, 0))


## Opens `side`'s fingers to the base pose's empty hand (a hand holding
## nothing); nothing for a rig without one.
static func relax_hand(skeleton: Skeleton3D, side: String, base: Dictionary) -> void:
	var relaxed: Dictionary = base.get("relaxed", {})
	var own: Dictionary = {}
	for name_: String in relaxed:
		if name_.begins_with(side):
			own[name_] = relaxed[name_]
	_write_rotations(skeleton, own)


static func _write_rotations(skeleton: Skeleton3D, bones: Dictionary) -> void:
	for name_: String in bones:
		var bone: int = skeleton.find_bone(name_)
		var q: Array = bones[name_]
		if bone != -1 and q.size() == 4:
			skeleton.set_bone_pose_rotation(bone, Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized())


static func _bind_pose(skeleton: Skeleton3D) -> void:
	skeleton.reset_bone_poses()
	var bind: Dictionary[int, Transform3D] = {}
	for mesh: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = (mesh as MeshInstance3D).skin
		if skin == null:
			continue
		for i: int in skin.get_bind_count():
			var bone: int = skeleton.find_bone(String(skin.get_bind_name(i)))
			if bone == -1:
				bone = skin.get_bind_bone(i)
			if bone >= 0:
				bind[bone] = skin.get_bind_pose(i).affine_inverse()
	if bind.is_empty():
		return
	var turn: Transform3D = Transform3D(_facing(skeleton, bind), Vector3.ZERO)
	var globals: Dictionary[int, Transform3D] = {}
	var todo: Array[int] = []
	todo.assign(skeleton.get_parentless_bones())
	while not todo.is_empty():
		var bone: int = todo.pop_front()
		var parent: int = skeleton.get_bone_parent(bone)
		var above: Transform3D = globals[parent] if parent != -1 else Transform3D.IDENTITY
		var global: Transform3D = turn * bind[bone] if bind.has(bone) else above * skeleton.get_bone_rest(bone)
		globals[bone] = global
		var local: Transform3D = above.affine_inverse() * global
		skeleton.set_bone_pose_position(bone, local.origin)
		skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())
		skeleton.set_bone_pose_scale(bone, local.basis.get_scale())
		todo.append_array(skeleton.get_bone_children(bone))


## The turn about the vertical bringing the feet as sculpted (heel to toes,
## both feet together) to point to the front (+Z): the delivered file may
## face another way. No turn without feet.
static func _facing(skeleton: Skeleton3D, bind: Dictionary[int, Transform3D]) -> Basis:
	var front: Vector3 = Vector3.ZERO
	for side: String in [LEFT, RIGHT]:
		var foot: int = skeleton.find_bone(side + "Foot")
		var toes: int = skeleton.find_bone(side + "Toes")
		if foot != -1 and toes != -1 and bind.has(foot) and bind.has(toes):
			front += (bind[toes].origin - bind[foot].origin).normalized()
	front.y = 0.0
	if front.length() < 0.000001:
		return Basis.IDENTITY
	return Basis(Vector3.UP, front.signed_angle_to(Vector3.BACK, Vector3.UP))


## Every bone's local pose, to put back with restore().
static func snapshot(skeleton: Skeleton3D) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for bone: int in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_pose(bone))
	return poses


static func restore(skeleton: Skeleton3D, poses: Array[Transform3D]) -> void:
	for bone: int in mini(poses.size(), skeleton.get_bone_count()):
		skeleton.set_bone_pose_position(bone, poses[bone].origin)
		skeleton.set_bone_pose_rotation(bone, poses[bone].basis.get_rotation_quaternion())
		skeleton.set_bone_pose_scale(bone, poses[bone].basis.get_scale())


## A bone's pose in the skeleton's space, from the local poses (the
## skeleton's own is only brought up to date in the tree).
static func global_pose(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var result: Transform3D = skeleton.get_bone_pose(bone)
	var parent: int = skeleton.get_bone_parent(bone)
	while parent != -1:
		result = skeleton.get_bone_pose(parent) * result
		parent = skeleton.get_bone_parent(parent)
	return result


## A bone's rest in the skeleton's space. (Skeleton3D.get_bone_global_rest()
## is avoided: called on a skeleton outside the tree, the poses set after it
## are never drawn, in Godot 4.7.2.)
static func global_rest(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var result: Transform3D = skeleton.get_bone_rest(bone)
	var parent: int = skeleton.get_bone_parent(bone)
	while parent != -1:
		result = skeleton.get_bone_rest(parent) * result
		parent = skeleton.get_bone_parent(parent)
	return result


## The figure's rig parts: its skeleton and its skinned meshes.
static func skeleton_of(node: Node) -> Skeleton3D:
	var found: Array[Node] = node.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


## How far the skeleton's space is below the meshes' own (the rig's root
## translation the importer left out), from the hips' bind pose: added to
## the rig's height so its feet stand on the base.
static func ground_offset(skeleton: Skeleton3D) -> float:
	for mesh: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = (mesh as MeshInstance3D).skin
		if skin == null:
			continue
		for i: int in skin.get_bind_count():
			var bone: int = skeleton.find_bone(String(skin.get_bind_name(i)))
			if bone == -1:
				bone = skin.get_bind_bone(i)
			if bone >= 0 and skeleton.get_bone_parent(bone) == -1:
				return skin.get_bind_pose(i).affine_inverse().origin.y - global_rest(skeleton, bone).origin.y
	return 0.0
