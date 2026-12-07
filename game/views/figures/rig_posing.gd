class_name RigPosing
extends RefCounted
## Brief 020d: posing a rigged figure on the standard humanoid skeleton
## (Godot's SkeletonProfileHumanoid names: Hips, RightHand, LeftLowerArm ...),
## the way action games do it:
##   1. a stance from the stance library (a one-frame animation, retargeted
##      by bone name: every rig is imported with the same BoneMap profile and
##      a fixed silhouette, tools/rig/setup_rig_import.gd);
##   2. the weapon's main grip in the main hand's grip socket (hold());
##   3. the off hand reaching the weapon's support grip (plan_reach(),
##      solve(): the clavicle helping, then a two-bone solve set straight
##      into the bone poses);
##   4. hand poses from the library on the finger bones, if the rig has any.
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

## The two hands can not hold a staff closer together than this (rig units,
## the figure being about 1 tall).
const HAND_WIDTH: float = 0.07
## Reaching (owner feedback, as games do it): past a comfortable reach
## (a fraction of the arm's length) the clavicle turns toward the target,
## within limits (degrees forward and up; FigureFits.shoulder_limits()), as
## far as brings the reach back to comfortable; then the two-bone IK runs
## from the new shoulder. Soft IK: past SOFT_START the arm eases toward
## SOFT_MAX of its length and is never quite straight.
const COMFORT: float = 0.85
const SHOULDER_FORWARD: float = 22.0
const SHOULDER_UP: float = 10.0
const SOFT_START: float = 0.9
const SOFT_MAX: float = 0.97
## Below this bend (degrees) a stance's arm is taken as straight: its elbow
## gives no hint.
const STANCE_BEND: float = 25.0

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


## The off hand's reach to its grip, worked out before bending (plan_reach()).
class Reach:
	var side: String = LEFT
	## Where the wrist (the hand bone's head) must go and how the hand must
	## turn, in the skeleton's space.
	var wrist: Vector3 = Vector3.ZERO
	var hand_basis: Basis = Basis.IDENTITY
	var elbow_hint: Vector3 = Vector3.ZERO
	## How far the socket stays from its grip (0 when it reaches).
	var error: float = 0.0
	## The wrist's distance from the shoulder in arm lengths, before and
	## after the clavicle turned, and how far it turned (degrees forward, up).
	var fraction_before: float = 0.0
	var fraction: float = 0.0
	var shoulder_turn: Vector2 = Vector2.ZERO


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


## A sensible socket from the bone alone: the grip in the hand's middle, the
## pole pointing forward and the knuckles along the hand; the shield on the
## back of the forearm; the back behind the chest; the hips at the belt's
## sides. Directions are taken in the skeleton's space at rest (the fixed
## silhouette, so the same for every rig).
static func standard_socket(skeleton: Skeleton3D, name_: String) -> Socket:
	var s: Socket = Socket.new()
	s.name = name_
	s.bone = BONES.get(name_, "")
	var bone: int = skeleton.find_bone(s.bone)
	if bone == -1:
		return s
	var rest: Transform3D = global_rest(skeleton, bone)
	var along: Vector3 = rest.basis.y.normalized()
	var length: float = _bone_length(skeleton, bone)
	var at: Vector3 = rest.origin
	var pole: Vector3 = Vector3(0, 0, 1)
	var front: Vector3 = along
	match name_:
		GRIP_R, GRIP_L:
			var knuckle: int = skeleton.find_bone(s.bone.trim_suffix("Hand") + "MiddleProximal")
			if knuckle != -1:
				# A hand with fingers: the haft lies under the knuckles, in
				# the ring the curled fingers make (the palm faces down at rest).
				var reach: float = global_rest(skeleton, knuckle).origin.distance_to(rest.origin)
				at += along * reach * GRIP_ALONG + Vector3.DOWN * reach * GRIP_DOWN
			else:
				at += along * length * 0.55 + Vector3.DOWN * length * 0.15
		SHIELD:
			at += along * length * 0.5 + Vector3.UP * length * 0.12
			pole = along
			front = Vector3.UP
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
	var to_bone: Transform3D = rest.orthonormalized().affine_inverse()
	s.hand = GripMarks.Hand.new(to_bone * at, to_bone.basis * pole, to_bone.basis * front)
	return s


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


## Where the off hand holds the weapon placed at `weapon` (step 3): on the
## part it may hold (TWO: from the grip to the second point, a hand's width
## from the main hand at least; RANGED: the barrel), at the point nearest
## `near` (the off hand's socket after the stance). Its pole runs along that
## part toward the far end; TWO: knuckles as the weapon's up arrow; RANGED:
## under the barrel, the knuckles across it. Null if there is no such part.
static func support(weapon: Transform3D, grips: GripMarks.Grips, kind: String, near: Vector3) -> GripMarks.Hand:
	if kind == GripMarks.ONE or not grips.has_second:
		return null
	var a: Vector3 = weapon * grips.held_from(kind)
	var b: Vector3 = weapon * grips.second
	var ab: Vector3 = b - a
	var length: float = ab.length()
	if length < 0.000001:
		return null
	var low: float = 0.0
	if kind == GripMarks.TWO:
		low = minf(HAND_WIDTH / length, 1.0)
	var t: float = clampf((near - a).dot(ab) / (length * length), low, 1.0)
	var dir: Vector3 = ab / length
	var up: Vector3 = (weapon.basis * grips.front).normalized()
	var front: Vector3 = up if kind == GripMarks.TWO else dir.cross(up)
	return GripMarks.Hand.new(a + ab * t, dir, front)


## The support grip as support() finds it near `near`, slid along the held
## part toward `side`'s shoulder only as far as brings it within a
## comfortable reach (`comfort` arm lengths), when it is beyond: a stance
## made for one figure's proportions still lets a shorter arm take hold.
static func comfortable_support(
	skeleton: Skeleton3D, side: String, weapon: Transform3D, grips: GripMarks.Grips, kind: String, near: Vector3, comfort: float
) -> GripMarks.Hand:
	var target: GripMarks.Hand = support(weapon, grips, kind, near)
	var upper: int = skeleton.find_bone(side + "UpperArm")
	var lower: int = skeleton.find_bone(side + "LowerArm")
	var hand: int = skeleton.find_bone(side + "Hand")
	if target == null or upper == -1 or lower == -1 or hand == -1:
		return target
	var want: float = (skeleton.get_bone_rest(lower).origin.length() + skeleton.get_bone_rest(hand).origin.length()) * comfort
	var shoulder: Vector3 = global_pose(skeleton, upper).origin
	if shoulder.distance_to(target.at) <= want:
		return target
	var nearest: GripMarks.Hand = support(weapon, grips, kind, shoulder)
	if shoulder.distance_to(nearest.at) >= shoulder.distance_to(target.at):
		return target
	var low: float = 0.0
	var high: float = 1.0
	if shoulder.distance_to(nearest.at) > want:
		return nearest
	for i: int in 20:
		var mid: float = (low + high) / 2.0
		if shoulder.distance_to(target.at.lerp(nearest.at, mid)) <= want:
			high = mid
		else:
			low = mid
	return support(weapon, grips, kind, target.at.lerp(nearest.at, high))


## The off hand (`side`) bending to put its socket on `target` (step 3,
## planned): where the wrist and hand must go, the elbow hint from the
## stance (the elbow pushed out from the shoulder-to-wrist line), and the
## reach error (how far the arm falls short or cannot fold).
## `limits`: "comfort", "forward", "up" (FigureFits.shoulder_limits());
## the clavicle's turn is set on the skeleton here (the IK leaves it alone).
static func plan_reach(skeleton: Skeleton3D, side: String, s: Socket, target: GripMarks.Hand, limits: Dictionary = {}) -> Reach:
	var reach: Reach = Reach.new()
	reach.side = side
	var upper: int = skeleton.find_bone(side + "UpperArm")
	var lower: int = skeleton.find_bone(side + "LowerArm")
	var hand: int = skeleton.find_bone(side + "Hand")
	if upper == -1 or lower == -1 or hand == -1:
		reach.error = INF
		return reach
	var local: Basis = GripMarks._frame(s.hand.pole, s.hand.front)
	reach.hand_basis = GripMarks._frame(target.pole, target.front) * local.transposed()
	reach.wrist = target.at - reach.hand_basis * s.hand.at
	var a: float = skeleton.get_bone_rest(lower).origin.length()
	var b: float = skeleton.get_bone_rest(hand).origin.length()
	var full: float = a + b
	var shoulder: Vector3 = global_pose(skeleton, upper).origin
	reach.fraction_before = shoulder.distance_to(reach.wrist) / full
	var clavicle: int = skeleton.find_bone(side + "Shoulder")
	var comfort: float = float(limits.get("comfort", COMFORT))
	if clavicle != -1 and reach.fraction_before > comfort:
		reach.shoulder_turn = _turn_shoulder(skeleton, clavicle, upper, reach.wrist, full * comfort,
			float(limits.get("forward", SHOULDER_FORWARD)), float(limits.get("up", SHOULDER_UP)))
		shoulder = global_pose(skeleton, upper).origin
	var elbow: Vector3 = global_pose(skeleton, lower).origin
	var d: float = shoulder.distance_to(reach.wrist)
	reach.fraction = d / full
	var wanted: Vector3 = reach.wrist
	if d > full * SOFT_START:
		var start: float = full * SOFT_START
		var span: float = full * (SOFT_MAX - SOFT_START)
		reach.wrist = shoulder + (wanted - shoulder).normalized() * (start + span * (1.0 - exp(-(d - start) / span)))
	reach.error = wanted.distance_to(reach.wrist) + maxf(0.0, absf(a - b) - d)
	# The elbow goes the way the stance bends it; an arm the stance leaves
	# nearly straight says nothing, and the elbow then goes the natural way.
	var line: Vector3 = (reach.wrist - shoulder).normalized() if d > 0.000001 else Vector3.DOWN
	var out: Vector3 = (elbow - shoulder) - line * line.dot(elbow - shoulder)
	var hand_at: Vector3 = global_pose(skeleton, hand).origin
	var bent: float = (elbow - shoulder).angle_to(hand_at - elbow)
	if out.length() < 0.000001 or bent < deg_to_rad(STANCE_BEND):
		out = _natural_elbow(side) - line * line.dot(_natural_elbow(side))
	reach.elbow_hint = shoulder + line * a + out.normalized() * (a + b)
	return reach


## Turns the clavicle about its head toward `wrist` (in the plane of the
## shoulder and the wrist), as little as brings the shoulder within `want`
## of it, at most `forward` degrees round and `up` degrees up. Returns the
## turn (degrees forward, up).
static func _turn_shoulder(skeleton: Skeleton3D, clavicle: int, upper: int, wrist: Vector3, want: float, forward: float, up: float) -> Vector2:
	var head: Vector3 = global_pose(skeleton, clavicle).origin
	var arm: Vector3 = global_pose(skeleton, upper).origin - head
	var to: Vector3 = wrist - head
	var axis: Vector3 = arm.cross(to)
	if axis.length() < 0.000001:
		return Vector2.ZERO
	axis = axis.normalized()
	var most: float = arm.angle_to(to)
	var turned: Callable = func(t: float) -> Vector3: return arm.rotated(axis, t)
	var angles: Callable = func(v: Vector3) -> Vector2:
		var round_: float = absf(Vector2(arm.x, arm.z).angle_to(Vector2(v.x, v.z)))
		var lift: float = absf(asin(clampf(v.normalized().y, -1.0, 1.0)) - asin(clampf(arm.normalized().y, -1.0, 1.0)))
		return Vector2(rad_to_deg(round_), rad_to_deg(lift))
	# Least turn that is enough, and most the limits allow (both monotonic).
	var need: float = most
	var low: float = 0.0
	for i: int in 24:
		var mid: float = (low + need) / 2.0
		if (head + turned.call(mid)).distance_to(wrist) <= want:
			need = mid
		else:
			low = mid
	var allowed: float = 0.0
	var high: float = need
	var limit: Vector2 = angles.call(turned.call(need))
	if limit.x <= forward and limit.y <= up:
		allowed = need
	else:
		for i: int in 24:
			var mid: float = (allowed + high) / 2.0
			var at: Vector2 = angles.call(turned.call(mid))
			if at.x <= forward and at.y <= up:
				allowed = mid
			else:
				high = mid
	var parent: int = skeleton.get_bone_parent(clavicle)
	var parent_basis: Basis = global_pose(skeleton, parent).basis.orthonormalized() if parent != -1 else Basis.IDENTITY
	var now: Basis = global_pose(skeleton, clavicle).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(clavicle, (parent_basis.inverse() * Basis(axis, allowed) * now).get_rotation_quaternion())
	return angles.call(turned.call(allowed))


## Bends the arm as planned (an analytic two-bone solve, set straight into
## the bone poses: no IK node, no tree, nothing per frame): the elbow in the
## plane of the shoulder, the wrist and the elbow hint, the upper arm and
## forearm turned the least way onto it, the hand turned as planned.
## (TwoBoneIK3D was dropped: its pole needs each rig's bone axes, and without
## them it bent elbows any way, up included.)
static func solve(skeleton: Skeleton3D, reach: Reach) -> void:
	var upper: int = skeleton.find_bone(reach.side + "UpperArm")
	var lower: int = skeleton.find_bone(reach.side + "LowerArm")
	var hand: int = skeleton.find_bone(reach.side + "Hand")
	if upper == -1 or lower == -1 or hand == -1:
		return
	var a: float = skeleton.get_bone_rest(lower).origin.length()
	var b: float = skeleton.get_bone_rest(hand).origin.length()
	var shoulder: Vector3 = global_pose(skeleton, upper).origin
	var to: Vector3 = reach.wrist - shoulder
	var d: float = clampf(to.length(), absf(a - b) + 0.000001, (a + b) * 0.9999)
	var u: Vector3 = to.normalized()
	var side: Vector3 = (reach.elbow_hint - shoulder) - u * u.dot(reach.elbow_hint - shoulder)
	if side.length() < 0.000001:
		side = _natural_elbow(reach.side) - u * u.dot(_natural_elbow(reach.side))
	side = side.normalized()
	var cos_a: float = clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var elbow: Vector3 = shoulder + (u * cos_a + side * sqrt(1.0 - cos_a * cos_a)) * a
	_aim(skeleton, upper, lower, elbow)
	_aim(skeleton, lower, hand, shoulder + u * d)
	var lower_basis: Basis = global_pose(skeleton, lower).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(hand, (lower_basis.inverse() * reach.hand_basis).get_rotation_quaternion())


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


## Where an elbow goes when the stance does not say: down, a little out and back.
static func _natural_elbow(side: String) -> Vector3:
	return Vector3(0.35 if side == LEFT else -0.35, -1.0, -0.15).normalized()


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
