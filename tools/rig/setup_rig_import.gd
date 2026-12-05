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
## Bones are matched by name: the profile's own names (Hips, LeftUpperArm, ...)
## or the Blender names of the rig spec (hips, upper_arm.L, ...). Bones that
## match neither are kept and left alone.

## The rig spec's Blender names to the profile's.
const NAMES: Dictionary[String, String] = {
	"hips": "Hips", "spine_lower": "Spine", "spine_mid": "Chest", "chest": "UpperChest",
	"neck": "Neck", "head": "Head",
	"shoulder.L": "LeftShoulder", "upper_arm.L": "LeftUpperArm", "forearm.L": "LeftLowerArm", "hand.L": "LeftHand",
	"shoulder.R": "RightShoulder", "upper_arm.R": "RightUpperArm", "forearm.R": "RightLowerArm", "hand.R": "RightHand",
	"thigh.L": "LeftUpperLeg", "shin.L": "LeftLowerLeg", "foot.L": "LeftFoot", "toe.L": "LeftToes",
	"thigh.R": "RightUpperLeg", "shin.R": "RightLowerLeg", "foot.R": "RightFoot", "toe.R": "RightToes",
}
## Finger bones of the rig spec: <finger>_<1..3>.<side>, finger one of
## thumb, index, middle, ring, little.
const FINGERS: Dictionary[String, String] = {
	"thumb": "Thumb", "index": "IndexFinger", "middle": "MiddleFinger", "ring": "RingFinger", "little": "LittleFinger",
}
const THUMB_PARTS: Array[String] = ["Metacarpal", "Proximal", "Distal"]
const FINGER_PARTS: Array[String] = ["Proximal", "Intermediate", "Distal"]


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


func _names() -> Dictionary[String, String]:
	var result: Dictionary[String, String] = NAMES.duplicate()
	for finger: String in FINGERS:
		var parts: Array[String] = THUMB_PARTS if finger == "thumb" else FINGER_PARTS
		for i: int in 3:
			for side: String in ["L", "R"]:
				var prefix: String = "Left" if side == "L" else "Right"
				result["%s_%d.%s" % [finger, i + 1, side]] = prefix + FINGERS[finger] + parts[i]
	return result


func _skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child: Node in node.get_children():
		var found: Skeleton3D = _skeleton(child)
		if found != null:
			return found
	return null
