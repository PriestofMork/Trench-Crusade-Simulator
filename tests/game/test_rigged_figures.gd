extends GutTest
## Briefs 020d and 020e: rigged figures. The weapon in its socket, the
## fitting room's arm IK, the category frame through the hand markers, a
## stored pose taken for the drawn set (STRONG: the one-handed pose), and the
## old static figures for a unit with no rig. No meshes.


func _items(ids: Array[StringName]) -> Array[Weapon]:
	var result: Array[Weapon] = []
	for id: StringName in ids:
		result.append(ItemCatalog.standard().get_item(id))
	return result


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


func test_arm_ik_puts_the_hand_on_its_target_the_elbow_toward_the_pole() -> void:
	var skeleton: Skeleton3D = autofree(_arm())
	var target: Transform3D = Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.3, 0.7, 0.2))
	ArmIK.solve(skeleton, RigPosing.LEFT, target, Vector3(0.2, 0.5, -1.0))
	assert_almost_eq(RigPosing.global_pose(skeleton, 2).origin, target.origin, Vector3.ONE * 0.001, "the hand on its target")
	assert_almost_eq(RigPosing.global_pose(skeleton, 2).basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion()), 0.0, 0.001, "turned as asked")
	assert_lt(ArmIK.elbow_of(skeleton, RigPosing.LEFT).z, 0.0, "the elbow toward the pole (behind)")
	ArmIK.solve(skeleton, RigPosing.LEFT, target, Vector3(0.2, 0.5, 1.0))
	assert_gt(ArmIK.elbow_of(skeleton, RigPosing.LEFT).z, 0.0, "and in front")


func test_a_kept_frame_comes_back_at_the_right_marker_at_any_size() -> void:
	var fits: FigureFits = FigureFits.new({})
	fits.set_category_marker(PoseCategory.RANGED, PoseCategory.RIGHT, Vector3(0, 0, 1))
	fits.set_category_marker(PoseCategory.RANGED, PoseCategory.LEFT, Vector3(0, 0, 6))
	var points: Array = PoseCategory.points(fits, PoseCategory.RANGED)
	assert_eq(points[1], Vector3(0, 0, 6), "a marker is a point")
	var frame: Transform3D = Transform3D(Basis(Vector3.UP, 0.4) * 0.1, Vector3(1, 2, 3))
	var record: Dictionary = {PoseCategory.WEAPON_KEY: FigureFits.to_matrix(PoseCategory.anchor_of(frame, fits, PoseCategory.RANGED))}
	var back: Transform3D = PoseCategory.frame_of(record, PoseCategory.WEAPON_KEY, fits, PoseCategory.RANGED, 0.1)
	assert_almost_eq(back.origin, frame.origin, Vector3.ONE * 0.0001, "the same frame")
	var bigger: Transform3D = PoseCategory.frame_of(record, PoseCategory.WEAPON_KEY, fits, PoseCategory.RANGED, 0.2)
	assert_almost_eq(bigger * Vector3(0, 0, 1), frame * Vector3(0, 0, 1), Vector3.ONE * 0.0001, "bigger, the right marker where it was")
	assert_eq(PoseCategory.of_kind(FigureChoice.RIFLE), PoseCategory.RANGED)
	assert_eq(PoseCategory.of_kind(FigureChoice.POLEARM), PoseCategory.POLE)
	assert_eq(PoseCategory.of_kind(FigureChoice.PISTOL), PoseCategory.ONE_HANDED)


func test_an_off_hand_item_is_mirrored_through_its_grip() -> void:
	var fits: FigureFits = FigureFits.new({})
	var mirror: Transform3D = PoseCategory.off_mirror(fits, "Sword", Vector3.RIGHT)
	var grip: Vector3 = fits.grips("Sword").grip
	assert_almost_eq(mirror.basis.determinant(), -1.0, 0.0001, "a mirror image")
	assert_true((mirror * grip).is_equal_approx(grip), "the grip stays in the hand")
	assert_eq(PoseCategory.off_mirror(fits, "Sword", Vector3.ZERO), Transform3D.IDENTITY, "unless the item says not to")
	var own: Transform3D = Transform3D(Basis(), Vector3(1, 2, 3))
	fits.set_weapon_fit("Sword" + PoseCategory.MIRRORED, own)
	assert_eq(PoseCategory.left_fit(fits, "Sword", PoseCategory.ONE_HANDED, Vector3.RIGHT), own, "the owner's own mirrored fit")
	assert_eq(PoseCategory.left_fit(fits, "Sword", PoseCategory.ONE_HANDED, Vector3.ZERO), PoseCategory.weapon_fit(fits, "Sword", PoseCategory.ONE_HANDED), "not mirrored: the plain fit")


func test_the_drawn_set_takes_its_category_pose_strong_the_one_handed() -> void:
	var skeleton: Skeleton3D = _arm()
	skeleton.add_bone("RightHand")
	skeleton.set_bone_rest(3, Transform3D(Basis.IDENTITY, Vector3(-0.6, 1, 0)))
	skeleton.reset_bone_poses()
	var sockets: Dictionary[String, RigPosing.Socket] = {}
	for name_: String in RigPosing.SOCKETS:
		sockets[name_] = RigPosing.standard_socket(skeleton, name_)
	sockets[RigPosing.GRIP_L] = _socket()
	var gear: RiggedFigure.Loadout = RiggedFigure.Loadout.new()
	gear.items = _items([&"reaping_axe"])
	gear.kinds.assign([FigureChoice.TWO_HANDED_MELEE])
	gear.grips.assign([GripMarks.Grips.read({"type": "two", "grip": [0, 0, 0], "second": [0, 1, 0], "front": [0, 0, 1]})])
	gear.keys.assign(["Axe"])
	gear.categories.assign([PoseCategory.BLADE])
	var turn: Quaternion = Quaternion(Vector3.FORWARD, 0.7)
	var fits: FigureFits = FigureFits.new({"rigged": {"figures": {"Rig": {"poses": {
		PoseCategory.BLADE: {"bones": {"RightHand": [turn.x, turn.y, turn.z, turn.w]}}}}}}})
	var model: ModelState = ModelState.new(1, 0, Vector3.ZERO, 32)
	var frames: Dictionary[int, Transform3D] = {}
	var placements: Array[FigureChoice.Placement] = []
	var pose: RiggedFigure.Pose = RiggedFigure.pose_figure(skeleton, model, gear, true, fits, sockets, 1.0, frames, placements, "Rig")
	assert_eq(pose.category, PoseCategory.BLADE)
	assert_true(pose.posed, "the rig has that pose")
	assert_true(skeleton.get_bone_pose_rotation(3).is_equal_approx(turn), "its bones set")
	assert_true(frames.has(0), "the axe placed")
	assert_gte(pose.reach_error, 0.0, "the left hand's gap measured")
	model.keywords.append(KeywordEntry.new(KeywordRegistry.standard().get_keyword(&"strong")))
	pose = RiggedFigure.pose_figure(skeleton, model, gear, true, fits, sockets, 1.0, frames, placements, "Rig")
	assert_eq(pose.category, PoseCategory.ONE_HANDED, "STRONG: the one-handed pose")
	assert_true(pose.one_handed)
	assert_false(pose.posed, "not posed yet: as sculpted")
	skeleton.free()


func test_a_models_own_marker_keeps_its_offset_when_the_shared_one_moves() -> void:
	var fits: FigureFits = FigureFits.new({})
	fits.set_category_marker(PoseCategory.RANGED, PoseCategory.LEFT, Vector3(0, 0, 2))
	var record: Dictionary = {}
	PoseCategory.set_marker_offset(record, PoseCategory.LEFT, Vector3(0.5, 0, 0))
	assert_eq(PoseCategory.points(fits, PoseCategory.RANGED, record)[1], Vector3(0.5, 0, 2))
	fits.set_category_marker(PoseCategory.RANGED, PoseCategory.LEFT, Vector3(0, 1, 2))
	assert_eq(PoseCategory.points(fits, PoseCategory.RANGED, record)[1], Vector3(0.5, 1, 2))


func test_a_bayonet_rides_on_its_rifle_where_the_category_puts_it() -> void:
	var skeleton: Skeleton3D = _arm()
	skeleton.add_bone("RightHand")
	skeleton.set_bone_rest(3, Transform3D(Basis.IDENTITY, Vector3(-0.6, 1, 0)))
	skeleton.reset_bone_poses()
	var sockets: Dictionary[String, RigPosing.Socket] = {}
	for name_: String in RigPosing.SOCKETS:
		sockets[name_] = RigPosing.standard_socket(skeleton, name_)
	var gear: RiggedFigure.Loadout = RiggedFigure.Loadout.new()
	gear.items = _items([&"bolt_action_rifle", &"bayonet"])
	gear.kinds.assign([FigureChoice.RIFLE, FigureChoice.ONE_HANDED_MELEE])
	gear.grips.assign([GripMarks.Grips.new(), GripMarks.Grips.new()])
	gear.keys.assign(["Rifle", "Knife"])
	gear.categories.assign([PoseCategory.RANGED, PoseCategory.ONE_HANDED])
	gear.attach.assign(["", PoseCategory.RANGED])
	var fits: FigureFits = FigureFits.new({})
	var on: Transform3D = Transform3D(Basis(Vector3.UP, 0.3), Vector3(0, 0.1, 0.5))
	fits.set_attach_fit(PoseCategory.RANGED, "bayonet", on)
	var frames: Dictionary[int, Transform3D] = {}
	var placements: Array[FigureChoice.Placement] = []
	RiggedFigure.pose_figure(skeleton, ModelState.new(1, 0, Vector3.ZERO, 25), gear, true, fits, sockets, 1.0, frames, placements, "Rig")
	assert_true(frames.has(0) and frames.has(1), "in melee the rifle is held, the bayonet on it")
	var category_frame: Transform3D = frames[0] * PoseCategory.weapon_fit(fits, "Rifle", PoseCategory.RANGED).affine_inverse()
	assert_almost_eq(frames[1].origin, (category_frame * on).origin, Vector3.ONE * 0.0001)
	assert_eq(placements[1].slot, placements[0].slot, "it goes where the rifle goes")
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
