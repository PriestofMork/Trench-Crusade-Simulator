class_name ArmIK
extends RefCounted
## Brief 020e: the fitting room's arm handles. A hand is put somewhere and
## the arm follows (two-bone IK, the elbow toward a pole point), turning a
## hand turns its forearm (pronation, supination), and the clavicle is
## turned to lift or swing the shoulder. Works on the skeleton's bones in
## the skeleton's space; drawing only.

## The bones a pose sets (brief 020e: arms, shoulders, spine and head),
## where the rig has them.
const SIDES: Array[String] = [RigPosing.RIGHT, RigPosing.LEFT]
const ARM: Array[String] = ["Shoulder", "UpperArm", "LowerArm", "Hand"]
const BODY: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "Head"]


## Every bone a pose sets that the rig has.
static func pose_bones(skeleton: Skeleton3D) -> Array[String]:
	var names: Array[String] = []
	for name_: String in BODY:
		names.append(name_)
	for side: String in SIDES:
		for part: String in ARM:
			names.append(side + part)
	var result: Array[String] = []
	for name_: String in names:
		if skeleton.find_bone(name_) != -1:
			result.append(name_)
	return result


## The hand bone's transform (skeleton space).
static func hand_of(skeleton: Skeleton3D, side: String) -> Transform3D:
	var hand: int = skeleton.find_bone(side + "Hand")
	return RigPosing.global_pose(skeleton, hand) if hand != -1 else Transform3D.IDENTITY


## The elbow's position (skeleton space).
static func elbow_of(skeleton: Skeleton3D, side: String) -> Vector3:
	var lower: int = skeleton.find_bone(side + "LowerArm")
	return RigPosing.global_pose(skeleton, lower).origin if lower != -1 else Vector3.ZERO


## The shoulder joint's position (the upper arm's head).
static func shoulder_of(skeleton: Skeleton3D, side: String) -> Vector3:
	var upper: int = skeleton.find_bone(side + "UpperArm")
	return RigPosing.global_pose(skeleton, upper).origin if upper != -1 else Vector3.ZERO


## Puts `side`'s hand bone at `hand` (skeleton space, orthonormal): the
## upper arm and forearm aimed so the elbow bends toward `pole`, the forearm
## rolled with the hand. Out of reach, the arm points at the hand, straight.
static func solve(skeleton: Skeleton3D, side: String, hand: Transform3D, pole: Vector3) -> void:
	var upper: int = skeleton.find_bone(side + "UpperArm")
	var lower: int = skeleton.find_bone(side + "LowerArm")
	var hand_bone: int = skeleton.find_bone(side + "Hand")
	if upper == -1 or lower == -1 or hand_bone == -1:
		return
	var a: float = skeleton.get_bone_rest(lower).origin.length()
	var b: float = skeleton.get_bone_rest(hand_bone).origin.length()
	var shoulder: Vector3 = RigPosing.global_pose(skeleton, upper).origin
	var to: Vector3 = hand.origin - shoulder
	var d: float = clampf(to.length(), absf(a - b) + 0.0001, a + b - 0.0001)
	var along: Vector3 = to.normalized() if to.length() > 0.000001 else Vector3.DOWN
	var side_way: Vector3 = pole - shoulder
	side_way -= along * along.dot(side_way)
	if side_way.length() < 0.000001:
		side_way = along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP)
	side_way = side_way.normalized()
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	var h: float = sqrt(maxf(a * a - x * x, 0.0))
	var elbow: Vector3 = shoulder + along * x + side_way * h
	var wrist: Vector3 = shoulder + along * d
	RigPosing._aim(skeleton, upper, lower, elbow)
	RigPosing._aim(skeleton, lower, hand_bone, wrist)
	RigPosing._turn_forearm(skeleton, lower, hand_bone, hand.basis)
	var lower_basis: Basis = RigPosing.global_pose(skeleton, lower).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(hand_bone, (lower_basis.inverse() * hand.basis.orthonormalized()).get_rotation_quaternion())


## Moves `side`'s hand, turned as it is, so its grip socket `s` comes to
## `target` (skeleton space): a hand attaching to a weapon's marker point.
## The elbow keeps its way.
static func attach(skeleton: Skeleton3D, side: String, s: RigPosing.Socket, target: Vector3) -> void:
	var grip: GripMarks.Hand = RigPosing.posed(skeleton, s)
	if grip == null:
		return
	var hand: Transform3D = hand_of(skeleton, side).orthonormalized()
	hand.origin += target - grip.at
	solve(skeleton, side, hand, elbow_of(skeleton, side))


## Turns `side`'s clavicle so the shoulder joint moves toward `point`, the
## hand kept where it was (the arm solved again).
static func aim_shoulder(skeleton: Skeleton3D, side: String, point: Vector3) -> void:
	var clavicle: int = skeleton.find_bone(side + "Shoulder")
	var upper: int = skeleton.find_bone(side + "UpperArm")
	if clavicle == -1 or upper == -1:
		return
	var hand: Transform3D = hand_of(skeleton, side)
	var elbow: Vector3 = elbow_of(skeleton, side)
	RigPosing._aim(skeleton, clavicle, upper, point)
	solve(skeleton, side, hand, elbow)


## Turns the bone `name_` by `turn` (skeleton space, about its own head),
## the hands kept where they were.
static func turn_bone(skeleton: Skeleton3D, name_: String, turn: Basis) -> void:
	var bone: int = skeleton.find_bone(name_)
	if bone == -1:
		return
	var hands: Dictionary[String, Transform3D] = {}
	var elbows: Dictionary[String, Vector3] = {}
	for side: String in SIDES:
		hands[side] = hand_of(skeleton, side)
		elbows[side] = elbow_of(skeleton, side)
	var pose: Transform3D = RigPosing.global_pose(skeleton, bone)
	var parent: int = skeleton.get_bone_parent(bone)
	var parent_basis: Basis = RigPosing.global_pose(skeleton, parent).basis.orthonormalized() if parent != -1 else Basis.IDENTITY
	var turned: Basis = turn.orthonormalized() * pose.basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, (parent_basis.inverse() * turned).get_rotation_quaternion())
	for side: String in SIDES:
		# The trunk carries both arms, a clavicle its own; the head none.
		# An upper arm turned about its own length (its twist) keeps its hand too.
		if ["Spine", "Chest", "UpperChest"].has(name_) or name_ == side + "Shoulder" or name_ == side + "UpperArm":
			solve(skeleton, side, hands[side], elbows[side])


## The pose's bone rotations as saved: {bone: [x, y, z, w]}.
static func read_bones(skeleton: Skeleton3D) -> Dictionary:
	var result: Dictionary = {}
	for name_: String in pose_bones(skeleton):
		var q: Quaternion = skeleton.get_bone_pose_rotation(skeleton.find_bone(name_))
		result[name_] = [snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001), snappedf(q.w, 0.00001)]
	return result


## Sets the saved bone rotations on `skeleton`.
static func write_bones(skeleton: Skeleton3D, bones: Dictionary) -> void:
	for name_: String in bones:
		var bone: int = skeleton.find_bone(String(name_))
		var q: Array = bones[name_]
		if bone != -1 and q.size() == 4:
			skeleton.set_bone_pose_rotation(bone, Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized())


## Puts `to`'s arm where `from`'s is, mirrored across the figure's middle
## (X): its grip mark mirrored, its elbow and shoulder too. `sockets`: the
## rig's grip sockets (RigPosing.GRIP_R, GRIP_L).
static func mirror(skeleton: Skeleton3D, from: String, to: String, sockets: Dictionary[String, RigPosing.Socket]) -> void:
	var flip: Vector3 = Vector3(-1, 1, 1)
	var from_socket: RigPosing.Socket = sockets[RigPosing.GRIP_R if from == RigPosing.RIGHT else RigPosing.GRIP_L]
	var to_socket: RigPosing.Socket = sockets[RigPosing.GRIP_R if to == RigPosing.RIGHT else RigPosing.GRIP_L]
	var mark: GripMarks.Hand = RigPosing.posed(skeleton, from_socket)
	if mark == null:
		return
	var elbow: Vector3 = elbow_of(skeleton, from) * flip
	var shoulder: Vector3 = shoulder_of(skeleton, from) * flip
	var clavicle: int = skeleton.find_bone(to + "Shoulder")
	var upper: int = skeleton.find_bone(to + "UpperArm")
	if clavicle != -1 and upper != -1:
		RigPosing._aim(skeleton, clavicle, upper, shoulder)
	var target: GripMarks.Hand = mark.mirrored()
	solve(skeleton, to, hand_for(target, to_socket), elbow)


## The hand bone's transform that puts its grip socket's mark at `mark`.
static func hand_for(mark: GripMarks.Hand, socket: RigPosing.Socket) -> Transform3D:
	var local: Basis = GripMarks._frame(socket.hand.pole, socket.hand.front)
	var basis: Basis = GripMarks._frame(mark.pole, mark.front) * local.transposed()
	return Transform3D(basis, mark.at - basis * socket.hand.at)
