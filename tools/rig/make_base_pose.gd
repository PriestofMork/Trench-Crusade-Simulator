extends SceneTree
## Makes the base pose of a rig sculpted in a T-pose (FigureFits.BASE_FILE):
## a stance (legs, hips, body, head and arms: the legs are never posed by
## hand, so the stance is what they show), the hands curled to grip, and the
## relaxed fingers of an empty hand. Bone by bone from the rig's own bind
## pose, so it works for any rig on the humanoid profile.
##
##   godot --headless --path . -s tools/rig/make_base_pose.gd -- <rig key>[=<stance>]...
##
## A rig key is the rigged file's name (Combat-Engineer); the stance one of
## STANCES (default "standing"). The key's entry in the file is replaced; the
## others are kept. Each model should get its own stance, not all the same.

## A stance, in degrees and in the figure's own directions (x out from the
## body on that side, y up, z forward):
##   hips_turn       the hips about the vertical, + to the figure's left;
##   lean            the body forward; lean_left to the figure's left;
##   chest_turn      the chest against the hips, + to the figure's left;
##   head            [turn to its left, nod down, tilt to its left];
##   Right / Left:
##     arm           the upper arm's direction (in the chest's frame);
##     elbow, bend   the elbow's bend and the direction the forearm folds to;
##     thigh         [forward, out] from straight down (in the hips' frame);
##     knee          the knee's bend;
##     toes_down     the foot pitched toes down (on the ball: 20-35);
##     toe_out       the foot turned out.
const STANCES: Dictionary = {
	"standing": {
		"Right": {"arm": [0.31, -0.95, 0.1], "elbow": 14.0, "bend": [0, 0, 1], "thigh": [2.0, 3.0], "knee": 4.0, "toe_out": 8.0},
		"Left": {"arm": [0.31, -0.95, 0.1], "elbow": 14.0, "bend": [0, 0, 1], "thigh": [2.0, 3.0], "knee": 4.0, "toe_out": 8.0},
	},
	# Mid-stride, the right foot forward, the right hand raised to signal (the
	# owner's Combat Engineer photo).
	"stride": {
		"hips_turn": 18.0, "lean": 6.0, "lean_left": 3.0, "chest_turn": -10.0, "head": [-14.0, 4.0, -8.0],
		"Right": {"arm": [0.8, -0.2, 0.55], "elbow": 105.0, "bend": [0, 1, 0.3], "thigh": [26.0, -2.0], "knee": 28.0, "toes_down": -6.0, "toe_out": 4.0},
		"Left": {"arm": [0.25, -0.95, -0.12], "elbow": 16.0, "bend": [0, 0, 1], "thigh": [-16.0, 5.0], "knee": 18.0, "toes_down": 28.0, "toe_out": 10.0},
	},
}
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
const SPINE: Array[String] = ["Spine", "Chest", "UpperChest"]


func _init() -> void:
	var file: String = ProjectSettings.globalize_path(FigureFits.BASE_FILE)
	var all: Dictionary = {}
	if FileAccess.file_exists(FigureFits.BASE_FILE):
		all = JSON.parse_string(FileAccess.get_file_as_string(FigureFits.BASE_FILE))
	for arg: String in OS.get_cmdline_user_args():
		var key: String = arg.get_slice("=", 0)
		var stance: String = arg.get_slice("=", 1) if arg.contains("=") else "standing"
		var scene: PackedScene = load("res://assets/glbModels/rigged/%s.glb" % key)
		if scene == null or not STANCES.has(stance):
			push_error("No rig %s or no stance %s" % [key, stance])
			continue
		var body: Node3D = scene.instantiate()
		get_root().add_child(body)
		var skeleton: Skeleton3D = RigPosing.skeleton_of(body)
		all[key] = make(skeleton, STANCES[stance])
		all[key]["stance"] = stance
		print("make_base_pose: ", key, " ", stance)
		body.free()
	var out: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	out.store_string(JSON.stringify(all, "\t", true) + "\n")
	out.close()
	quit()


static func make(skeleton: Skeleton3D, stance: Dictionary) -> Dictionary:
	RigPosing.base_pose(skeleton)
	var up: Vector3 = Vector3.UP
	var lows: Dictionary = _lows(skeleton)
	# Hips, then the body above them.
	var hips_frame: Basis = Basis(up, deg_to_rad(stance.get("hips_turn", 0.0)))
	var hips: int = skeleton.find_bone("Hips")
	_turn(skeleton, hips, hips_frame)
	var chest_frame: Basis = Basis(up, deg_to_rad(stance.get("chest_turn", 0.0))) * hips_frame
	var spine: Array[int] = []
	for n: String in SPINE:
		if skeleton.find_bone(n) != -1:
			spine.append(skeleton.find_bone(n))
	var share: float = 1.0 / maxf(spine.size(), 1)
	for bone: int in spine:
		var lean: Basis = Basis(hips_frame * Vector3.RIGHT, deg_to_rad(stance.get("lean", 0.0)) * share)
		var side: Basis = Basis(hips_frame * Vector3.BACK, -deg_to_rad(stance.get("lean_left", 0.0)) * share)
		var twist: Basis = Basis(up, deg_to_rad(stance.get("chest_turn", 0.0)) * share)
		_turn(skeleton, bone, side * lean * twist)
	for side: String in [RigPosing.LEFT, RigPosing.RIGHT]:
		var out: float = 1.0 if side == RigPosing.LEFT else -1.0
		var limb: Dictionary = stance.get(side, {})
		# The arm: the upper arm's direction, the forearm folded at the elbow.
		var upper: int = skeleton.find_bone(side + "UpperArm")
		var lower: int = skeleton.find_bone(side + "LowerArm")
		var hand: int = skeleton.find_bone(side + "Hand")
		_aim(skeleton, upper, lower, chest_frame * _side(limb.get("arm", [0.31, -0.95, 0.1]), out))
		var fore: Vector3 = _dir(skeleton, lower, hand)
		var toward: Vector3 = chest_frame * _side(limb.get("bend", [0, 0, 1]), out)
		toward = (toward - fore * toward.dot(fore))
		if toward.length() > 0.000001:
			_turn(skeleton, lower, Basis(fore.cross(toward.normalized()).normalized(), deg_to_rad(limb.get("elbow", 0.0))))
		# The leg: the thigh's direction, the knee bent back, the foot flat
		# (or on its ball), turned out.
		var thigh: int = skeleton.find_bone(side + "UpperLeg")
		var shin: int = skeleton.find_bone(side + "LowerLeg")
		var foot: int = skeleton.find_bone(side + "Foot")
		var sole: Basis = RigPosing.global_pose(skeleton, foot).basis
		var angles: Array = limb.get("thigh", [0.0, 0.0])
		var f: float = deg_to_rad(angles[0])
		var o: float = deg_to_rad(angles[1])
		_aim(skeleton, thigh, shin, hips_frame * Vector3(out * sin(o), -cos(f) * cos(o), sin(f)).normalized())
		var leg: Vector3 = _dir(skeleton, thigh, shin)
		var forward: Vector3 = hips_frame * Vector3.BACK
		var knee_axis: Vector3 = leg.cross(forward).normalized()
		_turn(skeleton, shin, Basis(knee_axis, -deg_to_rad(limb.get("knee", 0.0))))
		var pitch: Basis = Basis(hips_frame * Vector3.RIGHT, deg_to_rad(limb.get("toes_down", 0.0)))
		_set_global_basis(skeleton, foot, Basis(up, out * deg_to_rad(limb.get("toe_out", 0.0))) * pitch * hips_frame * sole)
	# The head.
	var head: int = skeleton.find_bone("Head")
	var h: Array = stance.get("head", [0.0, 0.0, 0.0])
	_turn(skeleton, head, Basis(chest_frame * Vector3.BACK, -deg_to_rad(h[2])) * Basis(chest_frame * Vector3.RIGHT, deg_to_rad(h[1])) * Basis(up, deg_to_rad(h[0])))
	# Down onto the ground: the lowest foot point where it was.
	var drop: float = INF
	for bone: int in lows:
		drop = minf(drop, RigPosing.global_pose(skeleton, bone).origin.y - float(lows[bone]))
	var hips_position: Vector3 = skeleton.get_bone_pose_position(hips)
	var parent: int = skeleton.get_bone_parent(hips)
	var above: Basis = RigPosing.global_pose(skeleton, parent).basis if parent != -1 else Basis()
	hips_position -= above.inverse() * Vector3(0, drop, 0)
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
	return {"bones": bones, "relaxed": relaxed, "hips": [snappedf(hips_position.x, 0.00001), snappedf(hips_position.y, 0.00001), snappedf(hips_position.z, 0.00001)]}


## A limb direction given for its own side ([out, up, forward]) in skeleton space.
static func _side(v: Array, out: float) -> Vector3:
	return Vector3(float(v[0]) * out, float(v[1]), float(v[2])).normalized()


## The feet's and toes' heights as sculpted (the ground they stand on).
static func _lows(skeleton: Skeleton3D) -> Dictionary:
	var lows: Dictionary = {}
	for side: String in [RigPosing.LEFT, RigPosing.RIGHT]:
		for part: String in ["Foot", "Toes"]:
			var bone: int = skeleton.find_bone(side + part)
			if bone != -1:
				lows[bone] = RigPosing.global_pose(skeleton, bone).origin.y
	return lows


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
