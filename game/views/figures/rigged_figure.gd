class_name RiggedFigure
extends RefCounted
## Brief 020d: a rigged figure posed to hold what it carries (ruling 4).
## Brief 020e: for the drawn set, the rig's hand-made pose for the main
## item's PoseCategory (FigureFits), the main weapon placed through the
## pose's weapon frame, the hands attached to the category's marker points
## (ArmIK.attach()), a shield on the left
## forearm, a one-handed off item in the left hand (mirrored), the rest sheathed at the
## back, hip and thigh sockets. A two-handed melee weapon the model may hold
## in one hand (STRONG, Hands) always is, in the one-handed pose. A
## category the rig has no pose for shows the figure as sculpted.
## Built once per drawn set; the bones are then left alone (no cost per
## frame). Drawing only.

## The figure's height without base (inches) by base size (mm), as brief 020.
const HEIGHTS: Dictionary[int, float] = {25: 1.5, 32: 1.7, 40: 2.0, 50: 2.3, 60: 2.6}

## Sheath slots (FigureChoice) to sockets; a shield sheathed goes on the back.
const SHEATHS: Dictionary[String, String] = {
	FigureChoice.BACK: RigPosing.BACK, FigureChoice.SHIELD_BACK: RigPosing.BACK,
	FigureChoice.LEFT_HIP: RigPosing.HIP_L, FigureChoice.RIGHT_HIP: RigPosing.HIP_R,
}


## How the figure was posed.
class Pose:
	## The PoseCategory posed ("" unarmed) and whether the rig has that pose.
	var category: String = ""
	var posed: bool = false
	var melee_drawn: bool = false
	## The items in the main and off hand (indexes, -1: none).
	var main: int = -1
	var off: int = -1
	## The main item held in one hand though two-handed (STRONG).
	var one_handed: bool = false
	## How far the left hand is from a two-handed weapon's left marker
	## (inches, -1: none held).
	var reach_error: float = -1.0
	## Items in the hands to the socket holding them.
	var held_by: Dictionary[int, String] = {}
	## Sockets that are still the standard ones made from the bones.
	var standard_sockets: Array[String] = []
	## The time it took to pose (milliseconds).
	var milliseconds: float = 0.0


## The figure of `model` from its rig at `path` (FigureView with `rig` set),
## or null if the scene has no skeleton.
static func create(
	model: ModelState, catalog: ItemCatalog, library: FigureLibrary, rim: Material,
	melee: bool, fits: FigureFits, path: String
) -> FigureView:
	var start: int = Time.get_ticks_usec()
	library = library.for_unit(model.unit.id)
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
	var view: FigureView = FigureView.new()
	view.name = "Figure"
	view.key = FigureLibrary.key_of(path)
	view.body = body
	var scale: float = scale_for(model, fits, view.key, skeleton)
	body.scale = Vector3.ONE * scale
	body.position.y = FigureView.BASE_HEIGHT + fits.rig_lift(view.key) - _sole(skeleton) * scale
	view.add_child(body)
	var sockets: Dictionary[String, RigPosing.Socket] = sockets_for(skeleton, fits, view.key)
	var frames: Dictionary[int, Transform3D] = {}
	var placements: Array[FigureChoice.Placement] = []
	var pose: Pose = pose_figure(skeleton, model, gear, melee, fits, sockets, scale, frames, placements, view.key)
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
	pose.milliseconds = (Time.get_ticks_usec() - start) / 1000.0
	return view


## What a model carries that has a scene: the items, their kinds and grip
## marks (meta "key": the weapon's key), and those carried on the hip.
class Loadout:
	var items: Array[Weapon] = []
	var kinds: Array[String] = []
	var grips: Array[GripMarks.Grips] = []
	var small: Array[int] = []
	## Each item's weapon key (FigureLibrary.weapon_key()) and PoseCategory.
	var keys: Array[String] = []
	var categories: Array[String] = []
	## The category whose weapon each item rides on ("" none: FigureLibrary.item_attach()).
	var attach: Array[String] = []
	## The axis each item is mirrored along in the left hand (FigureLibrary.item_mirror_axis()).
	var mirrored: Array[Vector3] = []
	## A pair's second item (FigureLibrary.item_pair()) to the first's index:
	## in the left hand when the first is held, else not drawn.
	var twins: Dictionary[int, int] = {}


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
		gear.keys.append(library.weapon_key(id))
		gear.categories.append(PoseCategory.of_item(item, library))
		gear.attach.append(library.item_attach(id))
		gear.mirrored.append(library.item_mirror_axis(id))
		if library.item_pair(id):
			gear.twins[gear.items.size()] = gear.items.size() - 1
			for list: Array in [gear.items, gear.kinds, gear.grips, gear.keys, gear.categories, gear.attach, gear.mirrored]:
				list.append(list.back())
	return gear


static var _extents: Dictionary[String, AABB] = {}


## The box round an item scene's meshes, in the scene's space (read once).
static func extent_of(path: String) -> AABB:
	if _extents.has(path):
		return _extents[path]
	var box: AABB = AABB()
	var scene: PackedScene = load(path) as PackedScene if path != "" else null
	if scene != null:
		var root: Node = scene.instantiate()
		var first: bool = true
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = node
			if mesh.mesh == null:
				continue
			var to_root: Transform3D = Transform3D.IDENTITY
			var at: Node = mesh
			while at != root and at is Node3D:
				to_root = (at as Node3D).transform * to_root
				at = at.get_parent()
			var part: AABB = to_root * mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
		root.free()
	_extents[path] = box
	return box


## Inches per rig unit for `model` on the rig `key`.
static func scale_for(model: ModelState, fits: FigureFits, key: String, skeleton: Skeleton3D) -> float:
	return scale_for_base(model.base_mm, fits, key, skeleton)


## The same for a figure on a base of `mm`.
static func scale_for_base(mm: int, fits: FigureFits, key: String, skeleton: Skeleton3D) -> float:
	return height_for(mm) * fits.rig_size(key) / _rig_height(skeleton)


## The rig's sockets: the owner's where set, else the standard ones (made
## on its base pose, where it is left).
static func sockets_for(skeleton: Skeleton3D, fits: FigureFits, key: String) -> Dictionary[String, RigPosing.Socket]:
	var sockets: Dictionary[String, RigPosing.Socket] = {}
	RigPosing.base_pose(skeleton, fits.base_record(key))
	for name_: String in RigPosing.SOCKETS:
		sockets[name_] = RigPosing.socket(skeleton, name_, fits.socket_record(key, name_))
	return sockets


## Poses `skeleton` for the loadout: its own base pose (RigPosing.base_pose():
## legs, body and head as sculpted), then the rig's pose for the drawn main
## item's category and the items placed. `frames` gets each placed item's
## transform in the skeleton's space, `placements` where each item goes.
## Plain
## enough to run without the tree.
static func pose_figure(
	skeleton: Skeleton3D, model: ModelState, gear: Loadout, melee: bool, fits: FigureFits,
	sockets: Dictionary[String, RigPosing.Socket], scale: float, frames: Dictionary[int, Transform3D],
	placements: Array[FigureChoice.Placement], rig: String = ""
) -> Pose:
	var pose: Pose = Pose.new()
	var items: Array[Weapon] = gear.items
	for name_: String in sockets:
		if sockets[name_].standard:
			pose.standard_sockets.append(name_)
	var base: Dictionary = fits.base_record(rig)
	RigPosing.base_pose(skeleton, base)
	# A model that may wield a two-handed melee weapon in one hand (STRONG)
	# does (owner feedback).
	var one_handed: int = -1
	for k: int in items.size():
		if items[k].hands >= 2 and not items[k].is_ranged() and not items[k].is_equipment() and Hands.one_handed_allowed(items[k], model):
			one_handed = k
			break
	frames.clear()
	# An item riding on another's weapon (a bayonet on a rifle) is never held
	# or sheathed by itself.
	var riders: Dictionary[int, int] = _riders(gear)
	var unheld: Array[int] = riders.keys()
	unheld.append_array(gear.twins.keys())
	placements.assign(FigureChoice.placements(items, [FigureChoice.RIGHT_HAND, FigureChoice.LEFT_HAND], melee, gear.small, unheld))
	pose.melee_drawn = FigureChoice.drawn_melee(items, melee, unheld)
	for placement: FigureChoice.Placement in placements:
		if placement.slot == FigureChoice.RIGHT_HAND:
			pose.main = placement.index
		elif placement.slot == FigureChoice.LEFT_HAND:
			pose.off = placement.index
	pose.one_handed = pose.main != -1 and pose.main == one_handed
	# A pair held: its twin in the left hand.
	for twin: int in gear.twins:
		if gear.twins[twin] == pose.main and pose.off == -1:
			pose.off = twin
			for placement: FigureChoice.Placement in placements:
				if placement.index == twin:
					placement.slot = FigureChoice.LEFT_HAND
					placement.drawn = true
	if pose.main != -1:
		var two: bool = items[pose.main].hands >= 2 and not items[pose.main].is_equipment() and not pose.one_handed
		pose.category = gear.categories[pose.main] if two else PoseCategory.ONE_HANDED
	elif pose.off != -1:
		pose.category = PoseCategory.ONE_HANDED
	var record: Dictionary = fits.pose_record(rig, pose.category) if pose.category != "" else {}
	pose.posed = not record.is_empty()
	apply_pose(skeleton, record, base)
	var k: float = fits.item_scale(rig) / scale
	var right_hand: GripMarks.Hand = RigPosing.posed(skeleton, sockets[RigPosing.GRIP_R])
	var left_hand: GripMarks.Hand = RigPosing.posed(skeleton, sockets[RigPosing.GRIP_L])
	# The pose's own size for its category's weapons (the fitting room's).
	var held_k: float = k * float(record.get("scale", 1.0))
	if pose.main != -1 and right_hand != null:
		var i: int = pose.main
		var own: String = gear.categories[i]
		var two: bool = pose.category != PoseCategory.ONE_HANDED
		var item_k: float = held_k if own == pose.category else k
		var stored: Variant = PoseCategory.frame_of(record, PoseCategory.WEAPON_KEY, fits, own, item_k) if own == pose.category else null
		var frame: Transform3D = stored if stored is Transform3D else PoseCategory.default_frame(fits, own, right_hand, left_hand if two else null, item_k)
		var nudge: Transform3D = PoseCategory.nudge(record, PoseCategory.WEAPON_KEY) if own == pose.category else Transform3D.IDENTITY
		frames[i] = frame * nudge * PoseCategory.weapon_fit(fits, gear.keys[i], own)
		pose.held_by[i] = RigPosing.GRIP_R
		var left_point: Variant = PoseCategory.points(fits, own, record if own == pose.category else {})[1] if two else null
		if left_point is Vector3 and left_hand != null:
			# The left hand attaches to its marker wherever the markers now are.
			if pose.posed:
				ArmIK.attach(skeleton, RigPosing.LEFT, sockets[RigPosing.GRIP_L], frame * Vector3(left_point))
			pose.reach_error = RigPosing.posed(skeleton, sockets[RigPosing.GRIP_L]).at.distance_to(frame * Vector3(left_point)) * scale
	if pose.off != -1:
		var i: int = pose.off
		if items[i].kind == Weapon.Kind.SHIELD:
			var shield: Transform3D = PoseCategory.shield_frame(skeleton, sockets[RigPosing.SHIELD], fits, record, k)
			frames[i] = shield * PoseCategory.weapon_fit(fits, gear.keys[i], PoseCategory.SHIELD)
			pose.held_by[i] = RigPosing.SHIELD
		elif left_hand != null:
			var own: String = gear.categories[i]
			var item_k: float = held_k if own == pose.category else k
			var stored: Variant = PoseCategory.frame_of(record, PoseCategory.OFF_KEY, fits, own, item_k) if own == pose.category else null
			var frame: Transform3D = stored if stored is Transform3D else PoseCategory.default_frame(fits, own, left_hand, null, item_k)
			var nudge: Transform3D = PoseCategory.nudge(record, PoseCategory.OFF_KEY) if own == pose.category else Transform3D.IDENTITY
			var axis: Vector3 = gear.mirrored[i] if gear.mirrored.size() > i else Vector3.ZERO
			frames[i] = frame * nudge * PoseCategory.left_fit(fits, gear.keys[i], own, axis)
			pose.held_by[i] = RigPosing.GRIP_L
			if stored is Transform3D and pose.posed:
				ArmIK.attach(skeleton, RigPosing.LEFT, sockets[RigPosing.GRIP_L], frame * Vector3(PoseCategory.points(fits, own)[0]))
	_sheathe(skeleton, items, gear.grips, sockets, scale, frames, placements, fits.item_scale(rig))
	for twin: int in gear.twins:
		if twin != pose.off:
			frames.erase(twin)
	# A bayonet goes where its weapon is, held or slung: on the category's
	# frame as fitted there (PoseCategory.attach_fit()).
	for i: int in riders:
		var host: int = riders[i]
		frames.erase(i)
		if not frames.has(host):
			continue
		var category_frame: Transform3D = frames[host] * PoseCategory.weapon_fit(fits, gear.keys[host], gear.categories[host]).affine_inverse()
		frames[i] = category_frame * PoseCategory.attach_fit(fits, gear.attach[i], String(items[i].id), gear.keys[i])
		if pose.held_by.has(host):
			pose.held_by[i] = pose.held_by[host]
		for placement: FigureChoice.Placement in placements:
			if placement.index == i:
				for other: FigureChoice.Placement in placements:
					if other.index == host:
						placement.slot = other.slot
						placement.drawn = other.drawn
						placement.count = other.count
	return pose


## Sets a saved pose (FigureFits.pose_record()) on `skeleton`, from its base
## pose: its bones (the hands as sculpted, or the base pose's grip). {}: the
## base pose alone. `base`: FigureFits.base_record().
static func apply_pose(skeleton: Skeleton3D, record: Dictionary, base: Dictionary = {}) -> void:
	RigPosing.base_pose(skeleton, base)
	ArmIK.write_bones(skeleton, record.get("bones", {}))


## Items riding on another's weapon (index to the host's index): an item
## whose "attach" names a category, on the first item of that category.
static func _riders(gear: Loadout) -> Dictionary[int, int]:
	var result: Dictionary[int, int] = {}
	for i: int in gear.items.size():
		if gear.attach.size() <= i or gear.attach[i] == "":
			continue
		var host: int = gear.categories.find(gear.attach[i])
		if host != -1 and host != i:
			result[i] = host
	return result


## The sheathed items at their sockets (the second on the back crossing the
## first, GripFitting.sheath_mark()); a pistol on the right hip goes to the
## thigh holster when the rig has one set.
static func _sheathe(
	skeleton: Skeleton3D, items: Array[Weapon], grips: Array[GripMarks.Grips], sockets: Dictionary[String, RigPosing.Socket],
	scale: float, frames: Dictionary[int, Transform3D], placements: Array[FigureChoice.Placement], item_scale: float = 1.0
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
			frames[i] = GripMarks.sheathed(mark, grips[i], grips[i].size * item_scale / scale).transform


## The bone an item's attachment follows.
static func _bone_of(placement: FigureChoice.Placement, i: int, pose: Pose, sockets: Dictionary[String, RigPosing.Socket]) -> String:
	if pose.held_by.has(i):
		return sockets[pose.held_by[i]].bone
	if placement.slot == FigureChoice.RIGHT_HIP and not sockets[RigPosing.THIGH].standard:
		return sockets[RigPosing.THIGH].bone
	return sockets[SHEATHS.get(placement.slot, RigPosing.BACK)].bone


## The figure's height for its base (inches).
static func _height(model: ModelState) -> float:
	return height_for(model.base_mm)


## The height of a figure on a base of `mm` (inches).
static func height_for(mm: int) -> float:
	if HEIGHTS.has(mm):
		return HEIGHTS[mm]
	return clampf(1.5 + (mm - 25) * 0.2 / 7.0, 1.2, 3.0)


## How high the soles are in the skeleton's space at the base pose: the
## lowest point of the skinned meshes as sculpted (the base pose puts them
## where they were made).
static func _sole(skeleton: Skeleton3D) -> float:
	var low: float = INF
	for mesh: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		low = minf(low, (mesh as MeshInstance3D).get_aabb().position.y)
	return low if low < INF else 0.0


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
