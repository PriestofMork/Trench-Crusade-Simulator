extends SceneTree
## Makes the base pose of a rig sculpted in a T-pose (FigureFits.BASE_FILE):
## standing, arms hanging a little forward, elbows slightly bent, feet under
## the hips, hands curled to grip; and the relaxed fingers of an empty hand.
## Bone by bone from the rig's own bind pose, so it works for any rig on the
## humanoid profile.
##
##   godot --headless --path . -s tools/rig/make_base_pose.gd -- <rig key>...
##
## A rig key is the rigged file's name (Combat-Engineer). The key's entry in
## the file is replaced; the others are kept.

## How far below the horizontal the upper arm hangs, and its lean forward and
## out, in degrees; the elbow's bend.
const ARM_DOWN: float = 72.0
const ARM_FORWARD: float = 6.0
const ELBOW: float = 14.0
## The thigh out from straight down, the knee's bend, the feet turned out.
const LEG_OUT: float = 3.0
const KNEE: float = 4.0
const TOE_OUT: float = 8.0
## Finger curls, proximal, intermediate, distal, in degrees.
const GRIP: Dictionary = {
	"Index": [62.0, 78.0, 40.0], "Middle": [70.0, 82.0, 42.0],
	"Ring": [76.0, 82.0, 42.0], "Little": [82.0, 80.0, 42.0],
}
const RELAXED: Dictionary = {
	"Index": [10.0, 16.0, 8.0], "Middle": [15.0, 22.0, 10.0],
	"Ring": [20.0, 26.0, 12.0], "Little": [25.0, 30.0, 14.0],
}
const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Little"]
const PHALANGES: Array[String] = ["Proximal", "Intermediate", "Distal"]
const THUMB: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]
## The thumb: toward the palm, then its joints' curl.
const THUMB_GRIP: Array[float] = [30.0, 40.0, 35.0]
const THUMB_RELAXED: Array[float] = [8.0, 8.0, 8.0]


func _init() -> void:
	var file: String = ProjectSettings.globalize_path(FigureFits.BASE_FILE)
	var all: Dictionary = {}
	if FileAccess.file_exists(FigureFits.BASE_FILE):
		all = JSON.parse_string(FileAccess.get_file_as_string(FigureFits.BASE_FILE))
	for key: String in OS.get_cmdline_user_args():
		var scene: PackedScene = load("res://assets/glbModels/rigged/%s.glb" % key)
		if scene == null:
			push_error("No rig %s" % key)
			continue
		var body: Node3D = scene.instantiate()
		get_root().add_child(body)
		var skeleton: Skeleton3D = RigPosing.skeleton_of(body)
		all[key] = make(skeleton)
		print("make_base_pose: ", key)
		body.free()
	var out: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	out.store_string(JSON.stringify(all, "\t", true) + "\n")
	out.close()
	quit()


static func make(skeleton: Skeleton3D) -> Dictionary:
	RigPosing.base_pose(skeleton)
	var forward: Vector3 = Vector3(0, 0, 1)
	for side: String in [RigPosing.LEFT, RigPosing.RIGHT]:
		var out: float = 1.0 if side == RigPosing.LEFT else -1.0
		# Arms down, a little forward, the elbow bent.
		var upper: int = skeleton.find_bone(side + "UpperArm")
		var lower: int = skeleton.find_bone(side + "LowerArm")
		var hand: int = skeleton.find_bone(side + "Hand")
		var down: float = deg_to_rad(ARM_DOWN)
		var hang: Vector3 = Vector3(out * cos(down), -sin(down), 0)
		hang = (hang + forward * tan(deg_to_rad(ARM_FORWARD))).normalized()
		_aim(skeleton, upper, lower, hang)
		var fore: Vector3 = _dir(skeleton, lower, hand)
		_turn(skeleton, lower, Basis(fore.cross(forward).normalized(), deg_to_rad(ELBOW)))
		# Feet under the hips, the knee a little bent, the soles flat.
		var thigh: int = skeleton.find_bone(side + "UpperLeg")
		var shin: int = skeleton.find_bone(side + "LowerLeg")
		var foot: int = skeleton.find_bone(side + "Foot")
		var sole: Basis = RigPosing.global_pose(skeleton, foot).basis
		_aim(skeleton, thigh, shin, Vector3(out * sin(deg_to_rad(LEG_OUT)), -1, 0).normalized())
		var leg: Vector3 = _dir(skeleton, thigh, shin)
		var knee_axis: Vector3 = leg.cross(forward).normalized()
		_turn(skeleton, thigh, Basis(knee_axis, deg_to_rad(KNEE) * 0.5))
		_turn(skeleton, shin, Basis(knee_axis, -deg_to_rad(KNEE)))
		_set_global_basis(skeleton, foot, Basis(Vector3.UP, out * deg_to_rad(TOE_OUT)) * sole)
	var bones: Dictionary = {}
	var relaxed: Dictionary = {}
	for side: String in [RigPosing.LEFT, RigPosing.RIGHT]:
		var open: Dictionary = _snapshot_fingers(skeleton, side)
		_curl(skeleton, side, RELAXED, THUMB_RELAXED)
		relaxed.merge(_read(skeleton, _finger_names(skeleton, side)))
		_write(skeleton, open)
		_curl(skeleton, side, GRIP, THUMB_GRIP)
	for bone: int in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(bone)] = _quat(skeleton.get_bone_pose_rotation(bone))
	return {"bones": bones, "relaxed": relaxed}


## Out of the palm: the knuckle line crossed with the hand's length.
static func _palm(skeleton: Skeleton3D, side: String) -> Vector3:
	var wrist: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "Hand")).origin
	var index: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "IndexProximal")).origin
	var little: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "LittleProximal")).origin
	var middle: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "MiddleProximal")).origin
	var across: Vector3 = index - little
	var along: Vector3 = middle - wrist
	return (across.cross(along) if side == RigPosing.RIGHT else along.cross(across)).normalized()


static func _curl(skeleton: Skeleton3D, side: String, angles: Dictionary, thumb: Array[float]) -> void:
	var palm: Vector3 = _palm(skeleton, side)
	for finger: String in FINGERS:
		for k: int in PHALANGES.size():
			_bend(skeleton, skeleton.find_bone(side + finger + PHALANGES[k]), palm, angles[finger][k])
	# The thumb comes round toward the palm, its tip across toward the little finger.
	var index: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "IndexProximal")).origin
	var little: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "LittleProximal")).origin
	var across: Vector3 = (little - index).normalized()
	for k: int in THUMB.size():
		var toward: Vector3 = palm if k == 0 else (palm * 0.6 + across).normalized()
		_bend(skeleton, skeleton.find_bone(side + THUMB[k]), toward, thumb[k])


## Turns `bone` by `degrees`, its tip toward `palm`.
static func _bend(skeleton: Skeleton3D, bone: int, palm: Vector3, degrees: float) -> void:
	if bone == -1:
		return
	var children: PackedInt32Array = skeleton.get_bone_children(bone)
	var along: Vector3 = _dir(skeleton, bone, children[0]) if not children.is_empty() else _dir(skeleton, skeleton.get_bone_parent(bone), bone)
	var axis: Vector3 = along.cross(palm)
	if axis.length() < 0.000001:
		return
	_turn(skeleton, bone, Basis(axis.normalized(), deg_to_rad(degrees)))


static func _dir(skeleton: Skeleton3D, from: int, to: int) -> Vector3:
	return (RigPosing.global_pose(skeleton, to).origin - RigPosing.global_pose(skeleton, from).origin).normalized()


## Turns `bone` so its child `child` lies along `toward` (skeleton space).
static func _aim(skeleton: Skeleton3D, bone: int, child: int, toward: Vector3) -> void:
	if bone == -1 or child == -1:
		return
	_turn(skeleton, bone, Basis(Quaternion(_dir(skeleton, bone, child), toward.normalized())))


## Turns `bone` by `turn` in skeleton space, about its own joint.
static func _turn(skeleton: Skeleton3D, bone: int, turn: Basis) -> void:
	_set_global_basis(skeleton, bone, turn * RigPosing.global_pose(skeleton, bone).basis.orthonormalized())


static func _set_global_basis(skeleton: Skeleton3D, bone: int, global: Basis) -> void:
	if bone == -1:
		return
	var parent: int = skeleton.get_bone_parent(bone)
	var above: Basis = RigPosing.global_pose(skeleton, parent).basis.orthonormalized() if parent != -1 else Basis()
	skeleton.set_bone_pose_rotation(bone, (above.inverse() * global.orthonormalized()).get_rotation_quaternion())


static func _finger_names(skeleton: Skeleton3D, side: String) -> Array[String]:
	var names: Array[String] = []
	for finger: String in FINGERS:
		for p: String in PHALANGES:
			names.append(side + finger + p)
	for t: String in THUMB:
		names.append(side + t)
	return names.filter(func(n: String) -> bool: return skeleton.find_bone(n) != -1)


static func _snapshot_fingers(skeleton: Skeleton3D, side: String) -> Dictionary:
	return _read(skeleton, _finger_names(skeleton, side))


static func _read(skeleton: Skeleton3D, names: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	for n: String in names:
		out[n] = _quat(skeleton.get_bone_pose_rotation(skeleton.find_bone(n)))
	return out


static func _write(skeleton: Skeleton3D, bones: Dictionary) -> void:
	for n: String in bones:
		var q: Array = bones[n]
		skeleton.set_bone_pose_rotation(skeleton.find_bone(n), Quaternion(q[0], q[1], q[2], q[3]))


static func _quat(q: Quaternion) -> Array:
	return [snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001), snappedf(q.w, 0.00001)]
