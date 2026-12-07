extends GutTest
## Brief 020d: rigged figures. Stance by drawn set and pins, the weapon in
## its socket, the off hand's IK and its fallback on a small hand-built
## skeleton, and the old static figures for a unit with no rig. No meshes.


func _items(ids: Array[StringName]) -> Array[Weapon]:
	var result: Array[Weapon] = []
	for id: StringName in ids:
		result.append(ItemCatalog.standard().get_item(id))
	return result


func _kinds(items: Array[Weapon]) -> Array[String]:
	var result: Array[String] = []
	for item: Weapon in items:
		result.append(FigureChoice.kind_of(item))
	return result


## The stance for the loadout with `melee` drawn: the hands as placed.
func _stance(ids: Array[StringName], melee: bool, pins: Dictionary = {}) -> String:
	var items: Array[Weapon] = _items(ids)
	var main: int = -1
	var off: int = -1
	for placement: FigureChoice.Placement in FigureChoice.placements(items, ["RightHand", "LeftHand"], melee):
		if placement.slot == "RightHand":
			main = placement.index
		elif placement.slot == "LeftHand":
			off = placement.index
	return StanceChoice.choose(items, _kinds(items), main, off, {}, pins)


func test_stance_follows_the_drawn_set_and_a_pin_wins() -> void:
	var loadout: Array[StringName] = [&"spur_pistol", &"hook_blade", &"plank_shield"]
	assert_eq(_stance(loadout, true), "melee_1h_shield", "a sword and a shield")
	assert_eq(_stance([&"great_hammer", &"spur_pistol"], true), "two_handed")
	assert_eq(_stance([&"great_hammer", &"spur_pistol"], false), "pistol")
	assert_eq(_stance([&"spur_pistol", &"hook_blade"], true), "pistol_melee")
	assert_eq(_stance([], false), "unarmed")
	assert_eq(_stance([&"great_hammer"], true, {"great_hammer": "heavy_hip"}), "heavy_hip", "the pin wins")


func test_the_main_grip_ends_in_the_socket_with_up_along_up() -> void:
	var mark: GripMarks.Hand = GripMarks.Hand.new(Vector3(1, 2, 3), Vector3(0, 0, 1), Vector3(1, 0, 0))
	var sword: GripMarks.Grips = GripMarks.Grips.read({"type": "one", "grip": [0, 0.1, 0], "axis": [0, 1, 0], "front": [0, 0, 1]})
	var t: Transform3D = RigPosing.hold(mark, sword, GripMarks.ONE, 2.0)
	assert_almost_eq(t * Vector3(0, 0.1, 0), mark.at, Vector3.ONE * 0.001, "the grip in the socket")
	assert_almost_eq((t.basis * Vector3(0, 1, 0)).normalized(), mark.pole, Vector3.ONE * 0.001, "the handle along the pole")
	assert_almost_eq((t.basis * Vector3(0, 0, 1)).normalized(), mark.front, Vector3.ONE * 0.001, "up toward the socket's up")
	# A gun: held like a pistol grip, its barrel where the knuckles face.
	var gun: GripMarks.Grips = GripMarks.Grips.read({"type": "ranged", "grip": [0, 0, 0], "barrel": [0, 0.1, 0.3], "second": [0, 0.1, 0.6], "front": [0, 1, 0]})
	var g: Transform3D = RigPosing.hold(mark, gun, GripMarks.RANGED, 1.0)
	assert_almost_eq((g.basis * Vector3(0, 0, 1)).normalized(), mark.front, Vector3.ONE * 0.001)


## Shoulder at (0, 1, 0); upper arm and forearm 0.3 each along +X; the
## socket on the hand's own point.
func _arm() -> Skeleton3D:
	var skeleton: Skeleton3D = Skeleton3D.new()
	var rests: Array[Vector3] = [Vector3(0, 1, 0), Vector3(0.3, 0, 0), Vector3(0.3, 0, 0)]
	var names: Array[String] = ["LeftUpperArm", "LeftLowerArm", "LeftHand"]
	for i: int in names.size():
		skeleton.add_bone(names[i])
		if i > 0:
			skeleton.set_bone_parent(i, i - 1)
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, rests[i]))
	skeleton.reset_bone_poses()
	# A slight bend at rest: too little to say where the elbow goes.
	skeleton.set_bone_pose_rotation(1, Quaternion(Vector3.UP, 0.3))
	return skeleton


func _socket() -> RigPosing.Socket:
	var s: RigPosing.Socket = RigPosing.Socket.new()
	s.bone = "LeftHand"
	s.hand = GripMarks.Hand.new(Vector3.ZERO, Vector3(0, 0, 1), Vector3(1, 0, 0))
	return s


func test_the_off_hand_reaches_by_ik_or_reports_the_gap() -> void:
	var skeleton: Skeleton3D = autofree(_arm())
	var target: GripMarks.Hand = GripMarks.Hand.new(Vector3(0.3, 0.7, 0.2), Vector3(0, 0, 1), Vector3(1, 0, 0))
	var reach: RigPosing.Reach = RigPosing.plan_reach(skeleton, RigPosing.LEFT, _socket(), target)
	assert_eq(reach.error, 0.0, "in reach")
	RigPosing.solve(skeleton, reach)
	assert_almost_eq(RigPosing.global_pose(skeleton, 2).origin, target.at, Vector3.ONE * 0.01, "the hand on its grip")
	var shoulder: Vector3 = Vector3(0, 1, 0)
	var line: Vector3 = (target.at - shoulder).normalized()
	var elbow: Vector3 = RigPosing.global_pose(skeleton, 1).origin - shoulder
	assert_lt((elbow - line * line.dot(elbow)).y, 0.0, "the elbow bends down, not up")
	var far: GripMarks.Hand = GripMarks.Hand.new(Vector3(1.6, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
	# Soft IK: the arm stops at 97% of its 0.6 length.
	assert_almost_eq(RigPosing.plan_reach(skeleton, RigPosing.LEFT, _socket(), far).error, 1.6 - 0.6 * RigPosing.SOFT_MAX, 0.001, "the gap to a far target")


func test_past_a_comfortable_reach_the_clavicle_helps_within_its_limits() -> void:
	var skeleton: Skeleton3D = Skeleton3D.new()
	var names: Array[String] = ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"]
	var rests: Array[Vector3] = [Vector3(0, 1, 0), Vector3(0.1, 0, 0), Vector3(0.3, 0, 0), Vector3(0.3, 0, 0)]
	for i: int in names.size():
		skeleton.add_bone(names[i])
		if i > 0:
			skeleton.set_bone_parent(i, i - 1)
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, rests[i]))
	skeleton.reset_bone_poses()
	skeleton.set_bone_pose_rotation(2, Quaternion(Vector3.UP, 0.3))
	autofree(skeleton)
	# 0.54 from the shoulder: about 90% of the arm, forward.
	var target: GripMarks.Hand = GripMarks.Hand.new(Vector3(0.4, 1.0, 0.45), Vector3(0, 0, 1), Vector3(1, 0, 0))
	var reach: RigPosing.Reach = RigPosing.plan_reach(skeleton, RigPosing.LEFT, _socket(), target, {"comfort": 0.85, "forward": 20.0, "up": 10.0})
	assert_almost_eq(reach.fraction_before, sqrt(0.3 * 0.3 + 0.45 * 0.45) / 0.6, 0.001)
	assert_gt(reach.shoulder_turn.x, 0.0, "the clavicle turned forward")
	assert_lte(reach.shoulder_turn.x, 20.0 + 0.01, "within its limit")
	assert_lt(reach.fraction, reach.fraction_before, "nearer after")
	RigPosing.solve(skeleton, reach)
	assert_almost_eq(RigPosing.global_pose(skeleton, 3).origin, target.at, Vector3.ONE * 0.01, "the hand on its grip")


func test_an_unreachable_two_hander_is_slung_or_held_in_one_hand() -> void:
	var skeleton: Skeleton3D = _arm()
	skeleton.add_bone("RightHand")
	# The main hand three units off: the off hand cannot come near the haft.
	skeleton.set_bone_rest(3, Transform3D(Basis.IDENTITY, Vector3(-3, 1, 0)))
	skeleton.reset_bone_poses()
	var sockets: Dictionary[String, RigPosing.Socket] = {}
	for name_: String in RigPosing.SOCKETS:
		sockets[name_] = RigPosing.standard_socket(skeleton, name_)
	sockets[RigPosing.GRIP_L] = _socket()
	var items: Array[Weapon] = _items([&"reaping_axe"])
	var grips: Array[GripMarks.Grips] = [GripMarks.Grips.read({"type": "two", "grip": [0, 0, 0], "second": [0, 1, 0], "front": [0, 0, 1]})]
	var model: ModelState = ModelState.new(1, 0, Vector3.ZERO, 32)
	var frames: Dictionary[int, Transform3D] = {}
	var placements: Array[FigureChoice.Placement] = []
	var fits: FigureFits = FigureFits.new({"grips": {"margin": 0.3}})
	var pose: RiggedFigure.Pose = RiggedFigure.pose_figure(
		skeleton, model, items, _kinds(items), grips, [], true, fits, sockets, {}, 1.0, frames, placements)
	assert_true(pose.fallbacks.has(0), "cannot hold it two-handed")
	assert_eq(pose.main, -1, "slung")
	assert_eq(placements[0].slot, FigureChoice.BACK)
	model.keywords.append(KeywordEntry.new(KeywordRegistry.standard().get_keyword(&"strong")))
	pose = RiggedFigure.pose_figure(skeleton, model, items, _kinds(items), grips, [], true, fits, sockets, {}, 1.0, frames, placements)
	assert_eq(pose.main, 0, "STRONG: held in one hand")
	assert_true(pose.one_handed)
	assert_eq(pose.stance, StanceChoice.MELEE_1H)
	skeleton.free()


func test_a_unit_without_a_rig_keeps_its_static_figure() -> void:
	var folder: String = "user://test_rigged_figures/"
	DirAccess.make_dir_recursive_absolute(folder)
	var root: Node3D = Node3D.new()
	var hand: Marker3D = Marker3D.new()
	hand.name = "RightHand"
	root.add_child(hand)
	hand.owner = root
	var scene: PackedScene = PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, folder + "Static.tscn")
	root.free()
	var library: FigureLibrary = FigureLibrary.new({
		"folder": folder, "units": {"yeoman": {"plain": "Static.tscn"}},
		"rigged": {"folder": folder, "units": {"captain": "None.glb"}},
	})
	assert_eq(library.rig_path(&"captain"), "", "no rig file: none")
	assert_eq(library.rig_path(&"yeoman"), "")
	var model: ModelState = ModelState.new(1, 0, Vector3.ZERO, 25)
	model.unit = Unit.new()
	model.unit.id = &"yeoman"
	var view: FigureView = autofree(FigureView.create(model, ItemCatalog.standard(), library, null, false, FigureFits.new()))
	assert_not_null(view, "the static figure")
	assert_null(view.rig if view != null else null, "not rigged")


## A hand with an index and a middle finger on each side (profile names).
func _fingers() -> Skeleton3D:
	var skeleton: Skeleton3D = Skeleton3D.new()
	for side: String in ["Right", "Left"]:
		var hand: int = skeleton.get_bone_count()
		skeleton.add_bone(side + "Hand")
		skeleton.set_bone_rest(hand, Transform3D(Basis(Vector3.FORWARD, PI / 2 if side == "Left" else -PI / 2), Vector3(0.5 if side == "Left" else -0.5, 1, 0)))
		for finger: int in 2:
			skeleton.add_bone(side + ["IndexProximal", "MiddleProximal"][finger])
			skeleton.set_bone_parent(hand + 1 + finger, hand)
			skeleton.set_bone_rest(hand + 1 + finger, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)))
	skeleton.reset_bone_poses()
	return skeleton


func test_hand_poses_use_each_side_or_mirror_the_right() -> void:
	var skeleton: Skeleton3D = _fingers()
	var curl: Quaternion = Quaternion(Vector3.RIGHT, 1.0)
	var animation: Animation = Animation.new()
	var track: int = animation.add_track(Animation.TYPE_ROTATION_3D)
	animation.track_set_path(track, NodePath("%GeneralSkeleton:RightIndexProximal"))
	animation.rotation_track_insert_key(track, 0.0, curl)
	var library: Dictionary = {"hand_fist": animation}
	assert_true(RigPosing.apply_hand_pose(skeleton, RigPosing.LEFT, RigPosing.FIST, library))
	assert_eq(skeleton.get_bone_pose_rotation(4), Quaternion(curl.x, -curl.y, -curl.z, curl.w), "the right hand mirrored")
	var own: Quaternion = Quaternion(Vector3.RIGHT, 0.4)
	var left: int = animation.add_track(Animation.TYPE_ROTATION_3D)
	animation.track_set_path(left, NodePath("%GeneralSkeleton:LeftIndexProximal"))
	animation.rotation_track_insert_key(left, 0.0, own)
	RigPosing.apply_hand_pose(skeleton, RigPosing.LEFT, RigPosing.FIST, library)
	assert_eq(skeleton.get_bone_pose_rotation(4), own, "the left hand's own track")
	# The standard grip of a hand with fingers lies short of the knuckle and below it.
	var grip: RigPosing.Socket = RigPosing.standard_socket(skeleton, RigPosing.GRIP_L)
	var at: Vector3 = RigPosing.global_rest(skeleton, 3) * grip.hand.at
	assert_almost_eq(at, Vector3(0.5 + 0.1 * RigPosing.GRIP_ALONG, 1.0 - 0.1 * RigPosing.GRIP_DOWN, 0), Vector3.ONE * 0.001)
	skeleton.free()
