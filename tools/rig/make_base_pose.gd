extends SceneTree
## Makes the base pose of a rig sculpted in a T-pose (FigureFits.BASE_FILE):
## a slight stance of the legs and hips (the upper body stays as sculpted),
## and the hands curled to grip (the one hand pose). Bone by bone from the
## rig's own bind pose, so it works for any rig on the humanoid profile.
##
##   godot --headless --path . -s tools/rig/make_base_pose.gd -- <rig key>[=<stance>]...
##
## A rig key is the rigged file's name (Combat-Engineer); the stance one of
## STANCES (default "standing"). The key's entry in the file is replaced; the
## others are kept. Each model should get its own stance, not all the same.

## A stance: the lower body only (the owner poses the arms and body; the
## upper body stays as sculpted, facing the front). In degrees, in the
## figure's own directions:
##   hips_turn       the legs about the vertical, + to the figure's left;
##   hips_tilt       the hips' left side down (weight on the right leg);
##   Right / Left:
##     thigh         [forward, out] from straight down;
##     knee          the knee's bend;
##     toes_down     the foot pitched toes down (on its ball);
##     toe_out       the foot turned out.
##   grip            false: the hands as sculpted (default true: they grip);
##   a side left out keeps that leg as sculpted.
## Keep them small and each model's own (owner: slight, not all the same).
const STANCES: Dictionary = {
	# The legs and hands as sculpted: a rig whose sculpt already stands, its
	# hands sculpted closed or clawed with finger bones that do not follow
	# them (the Anointed, the Chorister, the Death Commando), so curling
	# those bones would only stretch the fingers.
	"sculpted": {"grip": false},
	"standing": {
		"Right": {"thigh": [2.0, 3.0], "knee": 4.0, "toe_out": 8.0},
		"Left": {"thigh": [-2.0, 3.0], "knee": 3.0, "toe_out": 8.0},
	},
	# Combat Engineer: mid-stride, the right foot forward (the owner's photo).
	"stride": {
		"hips_turn": 18.0,
		"Right": {"thigh": [26.0, -2.0], "knee": 28.0, "toes_down": -6.0, "toe_out": 4.0},
		"Left": {"thigh": [-16.0, 5.0], "knee": 18.0, "toes_down": 28.0, "toe_out": 10.0},
	},
	# Combat Medic: a short step, the weight on the left leg (a long dress).
	"tend": {
		"hips_turn": -8.0, "hips_tilt": -3.0,
		"Right": {"thigh": [10.0, 3.0], "knee": 10.0, "toes_down": -4.0, "toe_out": 14.0},
		"Left": {"thigh": [-5.0, 3.0], "knee": 4.0, "toe_out": 10.0},
	},
	# Wretched: stepping in, the left foot leading, the right on its ball.
	"lunge": {
		"hips_turn": -12.0,
		"Right": {"thigh": [-14.0, 6.0], "knee": 18.0, "toes_down": 24.0, "toe_out": 8.0},
		"Left": {"thigh": [22.0, 6.0], "knee": 25.0, "toes_down": -4.0, "toe_out": 14.0},
	},
	# Heretic Priest: the left foot forward on its heel, the weight back.
	"preach": {
		"hips_turn": 10.0, "hips_tilt": 3.0,
		"Right": {"thigh": [-6.0, 4.0], "knee": 3.0, "toe_out": 16.0},
		"Left": {"thigh": [14.0, 7.0], "knee": 6.0, "toes_down": -12.0, "toe_out": 20.0},
	},
	# Heretic Chorister: the weight on the right leg, the left knee loose.
	"rest": {
		"hips_turn": -6.0, "hips_tilt": 5.0,
		"Right": {"thigh": [-3.0, 2.0], "knee": 3.0, "toe_out": 10.0},
		"Left": {"thigh": [8.0, 2.0], "knee": 16.0, "toes_down": 10.0, "toe_out": -4.0},
	},
	# Death Commando: a low step forward on the right foot.
	"stalk": {
		"hips_turn": 14.0,
		"Right": {"thigh": [20.0, 8.0], "knee": 24.0, "toe_out": 6.0},
		"Left": {"thigh": [-10.0, 10.0], "knee": 20.0, "toes_down": 18.0, "toe_out": 14.0},
	},
	# Anointed Heavy Infantry: braced wide, knees a little bent.
	"braced": {
		"hips_turn": 16.0,
		"Right": {"thigh": [14.0, 14.0], "knee": 18.0, "toe_out": 22.0},
		"Left": {"thigh": [-10.0, 15.0], "knee": 14.0, "toe_out": 28.0},
	},
	# Heretic Trooper: advancing, the left foot forward, the right on its ball.
	"advance": {
		"hips_turn": -10.0,
		"Right": {"thigh": [-14.0, 4.0], "knee": 14.0, "toes_down": 24.0, "toe_out": 8.0},
		"Left": {"thigh": [20.0, 3.0], "knee": 18.0, "toes_down": -8.0, "toe_out": 6.0},
	},
}
## The grip (the only hand pose): the spread fingers closed together first,
## then each joint curled round a handle. Degrees, proximal, intermediate,
## distal.
const GRIP: Dictionary = {
	"Index": [48.0, 62.0, 34.0], "Middle": [54.0, 64.0, 34.0],
	"Ring": [58.0, 66.0, 34.0], "Little": [62.0, 66.0, 34.0],
}
## How much of a finger's spread from the middle finger is closed (0..1).
const CLOSE: float = 0.8
const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Little"]
const PHALANGES: Array[String] = ["Proximal", "Intermediate", "Distal"]
const THUMB: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]
## The thumb: how far (0..1) its base turns it from where it points toward
## the curled index finger, then its two joints' bend toward it.
const THUMB_AIM: float = 0.75
const THUMB_BEND: Array[float] = [14.0, 22.0]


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
	var lows: Dictionary = RigPosing.ground_points(skeleton)
	# The hips turned and tilted, the body above them kept as sculpted.
	var hips_frame: Basis = Basis(up, deg_to_rad(stance.get("hips_turn", 0.0)))
	var hips: int = skeleton.find_bone("Hips")
	var spine: int = skeleton.find_bone("Spine")
	var upright: Basis = RigPosing.global_pose(skeleton, spine).basis if spine != -1 else Basis()
	_turn(skeleton, hips, Basis(hips_frame * Vector3.BACK, deg_to_rad(stance.get("hips_tilt", 0.0))) * hips_frame)
	_set_global_basis(skeleton, spine, upright)
	for side: String in [RigPosing.LEFT, RigPosing.RIGHT]:
		var out: float = 1.0 if side == RigPosing.LEFT else -1.0
		if not stance.has(side):
			continue
		var limb: Dictionary = stance[side]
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
	# Down onto the ground: the lowest foot point where it was.
	RigPosing.ground(skeleton, lows)
	var hips_position: Vector3 = skeleton.get_bone_pose_position(hips)
	if stance.get("grip", true):
		for side: String in [RigPosing.LEFT, RigPosing.RIGHT]:
			_grip(skeleton, side)
	var bones: Dictionary = {}
	for bone: int in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(bone)] = _quat(skeleton.get_bone_pose_rotation(bone))
	return {"bones": bones, "hips": [snappedf(hips_position.x, 0.00001), snappedf(hips_position.y, 0.00001), snappedf(hips_position.z, 0.00001)]}


## Closes `side`'s fingers together, curls them round a handle, and brings
## the thumb over them: its tip at the curled index finger's middle joint,
## on the outside (where it rests on a gripped handle).
static func _grip(skeleton: Skeleton3D, side: String) -> void:
	var middle: int = skeleton.find_bone(side + "MiddleProximal")
	if middle == -1:
		return
	var palm: Vector3 = _palm(skeleton, side)
	var middle_dir: Vector3 = _dir(skeleton, middle, skeleton.get_bone_children(middle)[0])
	for finger: String in ["Index", "Ring", "Little"]:
		var bone: int = skeleton.find_bone(side + finger + "Proximal")
		if bone == -1 or skeleton.get_bone_children(bone).is_empty():
			continue
		var d: Vector3 = _dir(skeleton, bone, skeleton.get_bone_children(bone)[0])
		var flat: Vector3 = middle_dir - palm * middle_dir.dot(palm)
		_turn(skeleton, bone, Basis(Quaternion(d, (d.slerp(flat.normalized(), CLOSE)).normalized())))
	for finger: String in FINGERS:
		for k: int in PHALANGES.size():
			_bend(skeleton, skeleton.find_bone(side + finger + PHALANGES[k]), palm, GRIP[finger][k])
	# The thumb.
	var chain: Array[int] = []
	for t: String in THUMB:
		if skeleton.find_bone(side + t) != -1:
			chain.append(skeleton.find_bone(side + t))
	var index_mid: int = skeleton.find_bone(side + "IndexIntermediate")
	if chain.size() < 2 or index_mid == -1:
		return
	var index_len: float = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "IndexProximal")).origin.distance_to(RigPosing.global_pose(skeleton, index_mid).origin)
	var target: Vector3 = RigPosing.global_pose(skeleton, index_mid).origin + palm * index_len * 0.35
	var base: Vector3 = RigPosing.global_pose(skeleton, chain[0]).origin
	var tip: Vector3 = _tip(skeleton, chain)
	var turn: Quaternion = Quaternion((tip - base).normalized(), (target - base).normalized())
	_turn(skeleton, chain[0], Basis(Quaternion.IDENTITY.slerp(turn, THUMB_AIM)))
	for k: int in range(1, chain.size()):
		var at: Vector3 = RigPosing.global_pose(skeleton, chain[k]).origin
		var along: Vector3 = (_tip(skeleton, chain) - at).normalized()
		var axis: Vector3 = along.cross((target - at).normalized())
		if axis.length() > 0.000001:
			_turn(skeleton, chain[k], Basis(axis.normalized(), deg_to_rad(THUMB_BEND[mini(k - 1, THUMB_BEND.size() - 1)])))


## Where the thumb's tip is: past its last joint by its last segment's length.
static func _tip(skeleton: Skeleton3D, chain: Array[int]) -> Vector3:
	var last: Vector3 = RigPosing.global_pose(skeleton, chain[-1]).origin
	var before: Vector3 = RigPosing.global_pose(skeleton, chain[-2]).origin
	var kids: PackedInt32Array = skeleton.get_bone_children(chain[-1])
	if not kids.is_empty():
		return RigPosing.global_pose(skeleton, kids[0]).origin
	return last + (last - before) * 0.8


## Out of the palm: the knuckle line crossed with the hand's length.
static func _palm(skeleton: Skeleton3D, side: String) -> Vector3:
	var wrist: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "Hand")).origin
	var index: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "IndexProximal")).origin
	var little: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "LittleProximal")).origin
	var middle: Vector3 = RigPosing.global_pose(skeleton, skeleton.find_bone(side + "MiddleProximal")).origin
	var across: Vector3 = index - little
	var along: Vector3 = middle - wrist
	return (across.cross(along) if side == RigPosing.RIGHT else along.cross(across)).normalized()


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


static func _quat(q: Quaternion) -> Array:
	return [snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001), snappedf(q.w, 0.00001)]
