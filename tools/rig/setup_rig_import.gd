extends SceneTree
## Brief 020d: sets a rigged GLB up to import onto Godot's standard humanoid
## skeleton (SkeletonProfileHumanoid): writes a BoneMap next to it and puts
## it, with the rest fixer's "overwrite axis", into the file's import
## settings. Run it once per rig (and for the stance library), then let
## Godot re-import:
##
##   Godot_console.exe --headless --path . -s tools/rig/setup_rig_import.gd -- res://assets/glbModels/rigged/Lieutenant.glb
##   Godot_console.exe --headless --path . --import
##
## The stance library is imported the same way (a fixed silhouette, so the
## stances fit every rig whatever its rest pose).
##
## Bones are matched by name. The standard skeleton is the UE5 Mannequin's
## (what the modeller delivers): STANDARD maps its names to the profile's.
## The first rig's own names (LEGACY, the Lieutenant) are read as their
## standard names first, and the profile's own names are taken as they are.
## Bones that match nothing (spine_02, neck_02, metacarpals, twist bones)
## are kept and left alone.

## The standard (UE5 Mannequin) names to the profile's.
const STANDARD: Dictionary[String, String] = {
	"root": "Root", "pelvis": "Hips", "spine_01": "Spine", "spine_03": "Chest", "spine_05": "UpperChest",
	"neck_01": "Neck", "head": "Head",
	"clavicle_l": "LeftShoulder", "upperarm_l": "LeftUpperArm", "lowerarm_l": "LeftLowerArm", "hand_l": "LeftHand",
	"clavicle_r": "RightShoulder", "upperarm_r": "RightUpperArm", "lowerarm_r": "RightLowerArm", "hand_r": "RightHand",
	"thigh_l": "LeftUpperLeg", "calf_l": "LeftLowerLeg", "foot_l": "LeftFoot", "ball_l": "LeftToes",
	"thigh_r": "RightUpperLeg", "calf_r": "RightLowerLeg", "foot_r": "RightFoot", "ball_r": "RightToes",
}
## Finger bones: <finger>_<01..03>_<side>; the thumb's 01 is its metacarpal.
const FINGERS: Dictionary[String, String] = {
	"thumb": "Thumb", "index": "Index", "middle": "Middle", "ring": "Ring", "pinky": "Little",
}
const THUMB_PARTS: Array[String] = ["Metacarpal", "Proximal", "Distal"]
const FINGER_PARTS: Array[String] = ["Proximal", "Intermediate", "Distal"]
## The Lieutenant's names to the standard ones.
const LEGACY: Dictionary[String, String] = {
	"hips": "pelvis", "spine_lower": "spine_01", "spine_mid": "spine_03", "chest": "spine_05",
	"neck": "neck_01", "head": "head",
	"shoulder.L": "clavicle_l", "upper_arm.L": "upperarm_l", "forearm.L": "lowerarm_l", "hand.L": "hand_l",
	"shoulder.R": "clavicle_r", "upper_arm.R": "upperarm_r", "forearm.R": "lowerarm_r", "hand.R": "hand_r",
	"thigh.L": "thigh_l", "shin.L": "calf_l", "foot.L": "foot_l", "toe.L": "ball_l",
	"thigh.R": "thigh_r", "shin.R": "calf_r", "foot.R": "foot_r", "toe.R": "ball_r",
}


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("setup_rig_import: give the GLB's res:// path.")
		quit(1)
		return
	for path: String in args:
		_setup(path)
	quit()


func _setup(path: String) -> void:
	# The file as it is, before any import settings (bone names as made).
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		printerr("setup_rig_import: cannot read %s." % path)
		return
	var root: Node = document.generate_scene(state)
	var skeleton: Skeleton3D = _skeleton(root)
	if skeleton == null:
		printerr("setup_rig_import: %s has no skeleton." % path)
		root.free()
		return
	var skeleton_path: String = str(root.get_path_to(skeleton))
	var profile: SkeletonProfileHumanoid = SkeletonProfileHumanoid.new()
	var map: BoneMap = BoneMap.new()
	map.profile = profile
	var names: Dictionary[String, String] = _names()
	var mapped: int = 0
	for i: int in skeleton.get_bone_count():
		var bone: String = skeleton.get_bone_name(i)
		var target: String = names.get(bone, bone)
		if profile.find_bone(target) != -1:
			map.set_skeleton_bone_name(target, bone)
			mapped += 1
	root.free()
	var map_path: String = path.get_basename() + "_bone_map.tres"
	ResourceSaver.save(map, map_path)
	map = load(map_path) as BoneMap
	var config: ConfigFile = ConfigFile.new()
	if config.load(path + ".import") != OK:
		printerr("setup_rig_import: no import file for %s." % path)
		return
	var sub: Dictionary = config.get_value("params", "_subresources", {})
	var nodes: Dictionary = sub.get_or_add("nodes", {})
	for key: String in nodes.keys():
		if (nodes[key] as Dictionary).has("retarget/bone_map"):
			nodes.erase(key)
	nodes["PATH:" + skeleton_path] = {
		"retarget/bone_map": map,
		"retarget/bone_renamer/rename_bones": true,
		"retarget/bone_renamer/unique_node/make_unique": true,
		"retarget/bone_renamer/unique_node/skeleton_name": "GeneralSkeleton",
		"retarget/rest_fixer/apply_node_transforms": true,
		"retarget/rest_fixer/normalize_position_tracks": true,
		"retarget/rest_fixer/overwrite_axis": true,
		"retarget/rest_fixer/fix_silhouette/enable": true,
	}
	config.set_value("params", "_subresources", sub)
	config.save(path + ".import")
	print("setup_rig_import: %s: %d bones mapped (%s)." % [path, mapped, map_path])


## Every name read (standard and legacy) to the profile's.
func _names() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = STANDARD.duplicate()
	for finger: String in FINGERS:
		var parts: Array[String] = THUMB_PARTS if finger == "thumb" else FINGER_PARTS
		for i: int in 3:
			for side: String in ["l", "r"]:
				var prefix: String = "Left" if side == "l" else "Right"
				result["%s_%02d_%s" % [finger, i + 1, side]] = prefix + FINGERS[finger] + parts[i]
	for legacy: String in LEGACY:
		result[legacy] = result[LEGACY[legacy]]
	return result


func _skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child: Node in node.get_children():
		var found: Skeleton3D = _skeleton(child)
		if found != null:
			return found
	return null
