class_name RiggedFigure
extends RefCounted
## Brief 020d: a rigged figure posed to hold what it carries (ruling 4).
## For the drawn set: the stance (StanceChoice), the main weapon in the main
## hand's socket, the off hand reaching its support grip by IK (RigPosing),
## hand poses, the rest sheathed at the back, hip and thigh sockets. When the
## off hand cannot reach within the margin, a two-handed melee weapon is held
## in one hand if the model may (STRONG, Hands) and is otherwise slung, and
## a two-handed gun is slung (the figure then takes its other set's stance).
## Built once per drawn set; the bones are then left alone (no cost per
## frame). Drawing only.

## The figure's height without base (inches) by base size (mm), as brief 020.
const HEIGHTS: Dictionary[int, float] = {25: 1.5, 32: 1.7, 40: 2.0, 50: 2.3, 60: 2.6}

## Sheath slots (FigureChoice) to sockets; a shield sheathed goes on the back.
const SHEATHS: Dictionary[String, String] = {
	FigureChoice.BACK: RigPosing.BACK, FigureChoice.SHIELD_BACK: RigPosing.BACK,
	FigureChoice.LEFT_HIP: RigPosing.HIP_L, FigureChoice.RIGHT_HIP: RigPosing.HIP_R,
}


## How the figure was posed: what the fitting room shows.
class Pose:
	var stance: String = StanceChoice.UNARMED
	## Whether the stance library had it (else the rig's rest pose is shown).
	var stance_found: bool = false
	var melee_drawn: bool = false
	## The items in the main and off hand (indexes, -1: none).
	var main: int = -1
	var off: int = -1
	## The main item held in one hand though two-handed (STRONG).
	var one_handed: bool = false
	## The off hand's reach error to its grip (-1: no reach needed), and per
	## hand the hand pose ("" none).
	var reach_error: float = -1.0
	## The off hand's reach in arm lengths before and after its clavicle
	## turned, and the turn (degrees forward, up).
	var reach_fraction_before: float = 0.0
	var reach_fraction: float = 0.0
	var shoulder_turn: Vector2 = Vector2.ZERO
	var hand_poses: Dictionary[String, String] = {}
	## Items in the hands to the socket holding them.
	var held_by: Dictionary[int, String] = {}
	## Items that could not be held: index to a reason.
	var fallbacks: Dictionary[int, String] = {}
	## Sockets that are still the standard ones made from the bones.
	var standard_sockets: Array[String] = []
	## The time it took to pose (milliseconds, IK not included: it runs once
	## on the first frame).
	var milliseconds: float = 0.0


## The figure of `model` from its rig at `path` (FigureView with `rig` set),
## or null if the scene has no skeleton.
static func create(
	model: ModelState, catalog: ItemCatalog, library: FigureLibrary, rim: Material,
	melee: bool, fits: FigureFits, path: String
) -> FigureView:
	var start: int = Time.get_ticks_usec()
	var scene: PackedScene = load(path) as PackedScene
	var body: Node3D = scene.instantiate() as Node3D if scene != null else null
	var skeleton: Skeleton3D = RigPosing.skeleton_of(body) if body != null else null
	if skeleton == null:
		if body != null:
			body.free()
		return null
	var gear: Loadout = loadout(model, catalog, library, fits)
	var items: Array[Weapon] = gear.items
	var kinds: Array[String] = gear.kinds
	var grips: Array[GripMarks.Grips] = gear.grips
	var view: FigureView = FigureView.new()
	view.name = "Figure"
	view.key = FigureLibrary.key_of(path)
	view.body = body
	var scale: float = scale_for(model, fits, view.key, skeleton)
	body.scale = Vector3.ONE * scale
	body.position.y = FigureView.BASE_HEIGHT + fits.rig_lift(view.key) + RigPosing.ground_offset(skeleton) * scale
	view.add_child(body)
	var sockets: Dictionary[String, RigPosing.Socket] = sockets_for(skeleton, fits, view.key)
	var library_stances: Dictionary = library.pose_library()
	var frames: Dictionary[int, Transform3D] = {}
	var placements: Array[FigureChoice.Placement] = []
	var reach: RigPosing.Reach = null
	var pose: Pose = pose_figure(
		skeleton, model, items, kinds, grips, gear.small, melee, fits, sockets, library_stances, scale, frames, placements, view.key)
	reach = pose.get_meta("reach") if pose.has_meta("reach") else null
	view.rig = pose
	view.rig_sockets = sockets
	view._collect(body)
	var body_meshes: Array[MeshInstance3D] = view._meshes.duplicate()
	for placement: FigureChoice.Placement in placements:
		var i: int = placement.index
		if not frames.has(i):
			continue
		var item_scene: PackedScene = load(library.item_path(items[i].id)) as PackedScene
		if item_scene == null:
			continue
		var part: FigureView.Part = FigureView.Part.new()
		part.id = items[i].id
		part.kind = kinds[i]
		part.slot = placement.slot
		part.drawn = placement.drawn
		part.weapon = library.weapon_key(items[i].id)
		part.gap = pose.reach_error if i == pose.main and pose.reach_error >= 0.0 else -1.0
		part.main_hand = FigureChoice.RIGHT_HAND if i == pose.main else ""
		var bone_name: String = _bone_of(placement, i, pose, sockets)
		var bone: int = skeleton.find_bone(bone_name)
		var attachment: BoneAttachment3D = BoneAttachment3D.new()
		attachment.name = "Item_%s" % items[i].id
		skeleton.add_child(attachment)
		attachment.bone_name = bone_name
		var bone_pose: Transform3D = RigPosing.global_pose(skeleton, bone) if bone != -1 else Transform3D.IDENTITY
		part.frame = Node3D.new()
		part.frame.name = "Frame"
		part.frame.transform = bone_pose.affine_inverse() * frames[i]
		attachment.add_child(part.frame)
		# Placed by hand once: the attachment follows its bone, which does
		# not move again.
		attachment.transform = bone_pose
		part.grip = Node3D.new()
		part.grip.name = "Grip"
		part.grip.add_child(item_scene.instantiate())
		part.frame.add_child(part.grip)
		view.parts.append(part)
	view._collect(view)
	for mesh_instance: MeshInstance3D in body_meshes:
		_add_skinned_shadow(mesh_instance)
	view._add_base(model.base_radius_inches(), rim)
	if reach != null:
		RigPosing.bend(skeleton, reach)
	pose.milliseconds = (Time.get_ticks_usec() - start) / 1000.0
	return view


## What a model carries that has a scene: the items, their kinds and grip
## marks (meta "key": the weapon's key), and those carried on the hip.
class Loadout:
	var items: Array[Weapon] = []
	var kinds: Array[String] = []
	var grips: Array[GripMarks.Grips] = []
	var small: Array[int] = []


static func loadout(model: ModelState, catalog: ItemCatalog, library: FigureLibrary, fits: FigureFits) -> Loadout:
	var gear: Loadout = Loadout.new()
	for id: StringName in model.weapons + model.equipment:
		var item: Weapon = catalog.get_item(id)
		if item == null or library.item_path(id) == "":
			continue
		if library.carried_on_hip(id):
			gear.small.append(gear.items.size())
		gear.items.append(item)
		gear.kinds.append(FigureChoice.kind_of(item, library.item_kind(id)))
		gear.grips.append(fits.grips(library.weapon_key(id)))
		gear.grips[-1].set_meta("key", library.weapon_key(id))
	return gear


## Inches per rig unit for `model` on the rig `key`.
static func scale_for(model: ModelState, fits: FigureFits, key: String, skeleton: Skeleton3D) -> float:
	return _height(model) * fits.rig_size(key) / _rig_height(skeleton)


## The rig's sockets: the owner's where set, else the standard ones.
static func sockets_for(skeleton: Skeleton3D, fits: FigureFits, key: String) -> Dictionary[String, RigPosing.Socket]:
	var sockets: Dictionary[String, RigPosing.Socket] = {}
	for name_: String in RigPosing.SOCKETS:
		sockets[name_] = RigPosing.socket(skeleton, name_, fits.socket_record(key, name_))
	return sockets


## How `model` would be posed on the rig `key` (its `skeleton`, which is
## left posed) with `melee` drawn, without building a figure: the fitting
## room's list of loadouts that cannot be held.
static func check(
	skeleton: Skeleton3D, key: String, model: ModelState, catalog: ItemCatalog, library: FigureLibrary,
	fits: FigureFits, melee: bool
) -> Pose:
	var gear: Loadout = loadout(model, catalog, library, fits)
	var frames: Dictionary[int, Transform3D] = {}
	var placements: Array[FigureChoice.Placement] = []
	return pose_figure(
		skeleton, model, gear.items, gear.kinds, gear.grips, gear.small, melee, fits, sockets_for(skeleton, fits, key),
		library.pose_library(), scale_for(model, fits, key, skeleton), frames, placements, key)


## Poses `skeleton` for the loadout (stance, hands, fallbacks); `frames`
## gets each placed item's transform in the skeleton's space, `placements`
## where each item goes. Plain enough to run without the tree: the IK it
## plans (meta "reach" on the result) is bent later (RigPosing.bend()).
static func pose_figure(
	skeleton: Skeleton3D, model: ModelState, items: Array[Weapon], kinds: Array[String], grips: Array[GripMarks.Grips],
	small: Array[int], melee: bool, fits: FigureFits, sockets: Dictionary[String, RigPosing.Socket],
	library: Dictionary, scale: float, frames: Dictionary[int, Transform3D], placements: Array[FigureChoice.Placement],
	rig: String = ""
) -> Pose:
	var pose: Pose = Pose.new()
	for name_: String in sockets:
		if sockets[name_].standard:
			pose.standard_sockets.append(name_)
	var unheld: Array[int] = []
	var one_handed: int = -1
	var hands: Array[String] = [FigureChoice.RIGHT_HAND, FigureChoice.LEFT_HAND]
	var reach: RigPosing.Reach = null
	for attempt: int in items.size() + 1:
		frames.clear()
		placements.assign(FigureChoice.placements(items, hands, melee, small, unheld))
		pose.melee_drawn = FigureChoice.drawn_melee(items, melee, unheld)
		pose.main = -1
		pose.off = -1
		for placement: FigureChoice.Placement in placements:
			if placement.slot == FigureChoice.RIGHT_HAND:
				pose.main = placement.index
			elif placement.slot == FigureChoice.LEFT_HAND:
				pose.off = placement.index
		pose.one_handed = pose.main != -1 and pose.main == one_handed
		pose.stance = StanceChoice.choose(items, kinds, pose.main, pose.off, fits.stance_table(), fits.stance_pins(), pose.one_handed)
		skeleton.reset_bone_poses()
		pose.stance_found = library.has(pose.stance)
		RigPosing.apply(skeleton, library.get(pose.stance))
		reach = null
		pose.reach_error = -1.0
		pose.hand_poses.clear()
		pose.held_by.clear()
		if pose.main == -1:
			break
		var i: int = pose.main
		var kind: String = _kind(items[i], grips[i])
		var mark: GripMarks.Hand = RigPosing.posed(skeleton, sockets[RigPosing.GRIP_R])
		if mark == null:
			break
		frames[i] = RigPosing.hold(mark, grips[i], kind, grips[i].size / scale)
		pose.held_by[i] = RigPosing.GRIP_R
		pose.hand_poses[RigPosing.RIGHT] = _hand_pose(fits, grips, i, kinds[i], kind, "main_pose")
		if items[i].hands < 2 or items[i].is_equipment() or kind == GripMarks.ONE or pose.one_handed:
			break
		var near: GripMarks.Hand = RigPosing.posed(skeleton, sockets[RigPosing.GRIP_L])
		var limits: Dictionary = fits.shoulder_limits(rig, pose.stance)
		var target: GripMarks.Hand = RigPosing.comfortable_support(
			skeleton, RigPosing.LEFT, frames[i], grips[i], kind, near.at if near != null else frames[i].origin, float(limits["comfort"]))
		if target == null:
			break
		reach = RigPosing.plan_reach(skeleton, RigPosing.LEFT, sockets[RigPosing.GRIP_L], target, limits)
		pose.reach_fraction_before = reach.fraction_before
		pose.reach_fraction = reach.fraction
		pose.shoulder_turn = reach.shoulder_turn
		# The margin is in inches on the table; the rig is `scale` inches a unit.
		if reach.error * scale <= fits.margin():
			pose.reach_error = reach.error * scale
			pose.hand_poses[RigPosing.LEFT] = _hand_pose(fits, grips, i, kinds[i], kind, "support_pose")
			break
		var why: String = "the off hand is %.2f\" short of its grip" % (reach.error * scale)
		reach = null
		if not items[i].is_ranged() and Hands.one_handed_allowed(items[i], model):
			pose.fallbacks[i] = why + "; held in one hand"
			one_handed = i
		else:
			pose.fallbacks[i] = why + "; slung"
			unheld.append(i)
	if pose.off != -1:
		var i: int = pose.off
		var shield: bool = items[i].kind == Weapon.Kind.SHIELD
		var mark: GripMarks.Hand = RigPosing.posed(skeleton, sockets[RigPosing.SHIELD if shield else RigPosing.GRIP_L])
		if mark != null:
			frames[i] = RigPosing.hold(mark, grips[i], GripMarks.ONE, grips[i].size / scale)
			pose.held_by[i] = RigPosing.SHIELD if shield else RigPosing.GRIP_L
			pose.hand_poses[RigPosing.LEFT] = RigPosing.STRAP if shield else _hand_pose(fits, grips, i, kinds[i], GripMarks.ONE, "main_pose")
	for side: String in pose.hand_poses:
		RigPosing.apply_hand_pose(skeleton, side, pose.hand_poses[side], library)
	_sheathe(skeleton, items, grips, sockets, scale, frames, placements)
	if reach != null:
		pose.set_meta("reach", reach)
	return pose


## The sheathed items at their sockets (the second on the back crossing the
## first, GripFitting.sheath_mark()); a pistol on the right hip goes to the
## thigh holster when the rig has one set.
static func _sheathe(
	skeleton: Skeleton3D, items: Array[Weapon], grips: Array[GripMarks.Grips], sockets: Dictionary[String, RigPosing.Socket],
	scale: float, frames: Dictionary[int, Transform3D], placements: Array[FigureChoice.Placement]
) -> void:
	var marks: Dictionary = {}
	for slot: String in SHEATHS:
		var mark: GripMarks.Hand = RigPosing.posed(skeleton, sockets[SHEATHS[slot]])
		if mark != null:
			marks[slot] = mark
	for placement: FigureChoice.Placement in placements:
		if placement.drawn:
			continue
		var i: int = placement.index
		var mark: GripMarks.Hand = null
		if placement.slot == FigureChoice.RIGHT_HIP and not sockets[RigPosing.THIGH].standard:
			mark = RigPosing.posed(skeleton, sockets[RigPosing.THIGH])
		if mark == null:
			mark = GripFitting.sheath_mark(marks, placement.slot, placement.count)
		if mark != null:
			frames[i] = GripMarks.sheathed(mark, grips[i], grips[i].size / scale).transform


## The bone an item's attachment follows.
static func _bone_of(placement: FigureChoice.Placement, i: int, pose: Pose, sockets: Dictionary[String, RigPosing.Socket]) -> String:
	if pose.held_by.has(i):
		return sockets[pose.held_by[i]].bone
	if placement.slot == FigureChoice.RIGHT_HIP and not sockets[RigPosing.THIGH].standard:
		return sockets[RigPosing.THIGH].bone
	return sockets[SHEATHS.get(placement.slot, RigPosing.BACK)].bone


static func _kind(item: Weapon, grips: GripMarks.Grips) -> String:
	return grips.type_for(item.hands, item.is_ranged())


## A grip's hand pose: the weapon's own, else by kind (a pistol grip for
## pistols and guns, a palm under a barrel, a fist for the rest).
static func _hand_pose(fits: FigureFits, grips: Array[GripMarks.Grips], i: int, kind_name: String, kind: String, grip: String) -> String:
	var own: String = fits.hand_pose(grips[i].get_meta("key", ""), grip) if grips[i].has_meta("key") else ""
	if RigPosing.HAND_POSES.has(own):
		return own
	if grip == "support_pose":
		return RigPosing.SUPPORT_PALM if kind == GripMarks.RANGED else RigPosing.FIST
	if kind_name == FigureChoice.SHIELD:
		return RigPosing.STRAP
	return RigPosing.PISTOL_GRIP if kind == GripMarks.RANGED or kind_name == FigureChoice.PISTOL else RigPosing.FIST


## The figure's height for its base (inches).
static func _height(model: ModelState) -> float:
	var mm: int = model.base_mm
	if HEIGHTS.has(mm):
		return HEIGHTS[mm]
	return clampf(1.5 + (mm - 25) * 0.2 / 7.0, 1.2, 3.0)


## The rig's height in its own units (its skinned meshes' bounds at bind).
static func _rig_height(skeleton: Skeleton3D) -> float:
	var top: float = 0.0
	for mesh: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mesh as MeshInstance3D).get_aabb()
		top = maxf(top, box.size.y)
	return top if top > 0.001 else 1.0


## A copy of a skinned mesh that only casts the shadow, coarse and bent the
## same way.
static func _add_skinned_shadow(body: MeshInstance3D) -> void:
	var shadow: MeshInstance3D = MeshInstance3D.new()
	shadow.name = "Shadow"
	shadow.mesh = body.mesh
	shadow.skin = body.skin
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.lod_bias = FigureView.SHADOW_LOD_BIAS
	body.add_child(shadow)
	shadow.skeleton = NodePath("../" + String(body.skeleton)) if String(body.skeleton) != "" else NodePath("../..")
