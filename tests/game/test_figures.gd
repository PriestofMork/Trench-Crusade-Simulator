extends GutTest
## Briefs 020, 020b and 020c: where a figure's items go, which set is drawn,
## the fallback when there is no figure, and clipping weapons into hands by
## grip marks (hand-built marks, no meshes). Public items only.


func _items(ids: Array[StringName]) -> Array[Weapon]:
	var result: Array[Weapon] = []
	for id: StringName in ids:
		result.append(ItemCatalog.standard().get_item(id))
	return result


func _placed(ids: Array[StringName], hands: Array[String], melee: bool = false) -> Array[String]:
	var result: Array[String] = []
	result.resize(ids.size())
	for placement: FigureChoice.Placement in FigureChoice.placements(_items(ids), hands, melee):
		result[placement.index] = placement.slot
	return result


## A two-handed weapon: the grip at 0.2 up Y, the second point `reach` further.
func _two(reach: float) -> GripMarks.Grips:
	return GripMarks.Grips.read({"type": "two", "grip": [0, 0.2, 0], "second": [0, 0.2 + reach, 0], "front": [0, 0, 1]})


func test_one_set_drawn_the_other_sheathed() -> void:
	var both: Array[String] = ["RightHand", "LeftHand"]
	var loadout: Array[StringName] = [&"hook_blade", &"rivet_gun", &"great_hammer"]
	assert_eq(_placed(loadout, both), ["LeftHip", "RightHand", "Back"] as Array[String])
	assert_eq(_placed(loadout, both, true), ["LeftHip", "Back", "RightHand"] as Array[String])
	# A PISTOL weapon counts for the set drawn: the off hand in melee.
	assert_eq(_placed([&"spur_pistol", &"hook_blade"], both), ["RightHand", "LeftHip"] as Array[String])
	assert_eq(_placed([&"spur_pistol", &"hook_blade"], both, true), ["LeftHand", "RightHand"] as Array[String])
	assert_eq(_placed([&"snub_pistol", &"plank_shield"], both), ["RightHand", "LeftHand"] as Array[String])
	assert_eq(_placed([&"great_hammer", &"plank_shield"], both, true), ["RightHand", "ShieldBack"] as Array[String], "both hands on the hammer")
	# An unmarked right hand (a sculpted weapon there).
	assert_eq(_placed([&"great_hammer"], ["LeftHand"], true), ["Back"] as Array[String], "two-handed needs both hands")
	assert_eq(_placed([&"hook_blade", &"plank_shield"], ["LeftHand"], true), ["LeftHip", "LeftHand"] as Array[String], "the shield keeps the hand")


func test_shoot_charge_and_leaving_melee_switch_the_set() -> void:
	var shoot: GameEvent = GameEvent.new(GameEvent.Kind.ACTION_STARTED, 0, 1, {"action_id": &"shoot"})
	var charge: GameEvent = GameEvent.new(GameEvent.Kind.ACTION_STARTED, 0, 1, {"action_id": &"charge"})
	assert_true(DrawnSet.after_event(false, charge))
	assert_false(DrawnSet.after_event(true, shoot))
	assert_true(DrawnSet.after_melee(false, false, true), "in melee")
	assert_false(DrawnSet.after_melee(true, true, false), "left melee")
	assert_true(DrawnSet.after_melee(true, false, false), "charged, not in melee yet")


func test_a_missing_figure_falls_back() -> void:
	var library: FigureLibrary = FigureLibrary.new({
		"folder": "res://", "units": {"one": {"plain": "none.tscn"}},
	})
	assert_eq(library.figure_path(&"one", FigureChoice.PLAIN, []), "", "no such scene")
	assert_eq(library.figure_path(&"nobody", FigureChoice.PLAIN, []), "", "not in the mapping")
	assert_eq(FigureLibrary.new().item_path(&"rivet_gun"), "")
	var model: ModelState = ModelState.new(1, 1, Vector3.ZERO, 32)
	assert_null(FigureView.create(model, ItemCatalog.standard(), library, null), "drawn as a cylinder")


func test_one_hand_lays_the_axis_along_the_hand() -> void:
	var hand: GripMarks.Hand = GripMarks.Hand.new(Vector3(1, 2, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
	var grips: GripMarks.Grips = GripMarks.Grips.read({"type": "one", "grip": [0, 0.1, 0], "axis": [0, 1, 0], "front": [1, 0, 0]})
	var t: Transform3D = GripMarks.one_hand(hand, grips).transform
	assert_almost_eq(t * Vector3(0, 0.1, 0), hand.at, Vector3.ONE * 0.001, "the grip in the hand")
	assert_almost_eq(t.basis * Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3.ONE * 0.001, "along the hand's vector")
	assert_almost_eq(t.basis * Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3.ONE * 0.001, "front to front")


func test_two_handed_runs_through_the_other_hand() -> void:
	var right: GripMarks.Hand = GripMarks.Hand.new(Vector3(0, 1, 0), Vector3.UP, Vector3(0, 0, 1))
	var left: GripMarks.Hand = GripMarks.Hand.new(Vector3(0, 1.3, 0.4), Vector3.UP, Vector3(0, 1, 0))
	var clip: GripMarks.Clip = GripMarks.both_hands(right, left, _two(0.5))
	assert_eq(clip.main_hand, GripMarks.RIGHT_HAND)
	assert_almost_eq(clip.transform * Vector3(0, 0.2, 0), right.at, Vector3.ONE * 0.001, "the grip in the main hand")
	assert_almost_eq(clip.transform * Vector3(0, 0.7, 0), left.at, Vector3.ONE * 0.001, "the second point in the other")
	assert_almost_eq(clip.gap, 0.0, 0.001)
	# The other hand beyond the second point: the gap.
	var fits: FigureFits = FigureFits.new()
	var marks: Dictionary = {GripMarks.RIGHT_HAND: right, GripMarks.LEFT_HAND: left}
	var items: Array[Weapon] = _items([&"rivet_gun"])
	assert_eq(GripFitting.fit(fits, "Fig", marks, items, ["rifle"], [_two(0.4)]).held, 1, "0.1\" off: within the margin")
	var far: GripFitting.Result = GripFitting.fit(fits, "Fig", marks, items, ["rifle"], [_two(0.1)])
	assert_eq(far.held, 0)
	assert_almost_eq(far.unheld[0], 0.4, 0.001, "cannot hold, with its gap")


func test_a_ranged_barrel_runs_through_the_other_hand() -> void:
	var right: GripMarks.Hand = GripMarks.Hand.new(Vector3(0, 1, 0), Vector3.UP, Vector3(0, 1, 0))
	var left: GripMarks.Hand = GripMarks.Hand.new(Vector3(0, 1, 0.5), Vector3.UP, Vector3(0, 1, 0))
	var grips: GripMarks.Grips = GripMarks.Grips.read({"type": "ranged", "grip": [0, 0, 0], "barrel": [0, 0.1, 0.2], "second": [0, 0.1, 0.6], "front": [0, 1, 0]})
	var clip: GripMarks.Clip = GripMarks.both_hands(right, left, grips, GripMarks.RANGED)
	var t: Transform3D = clip.transform
	assert_almost_eq(t * Vector3.ZERO, right.at, Vector3.ONE * 0.001, "the pistol grip in the main hand")
	var on_barrel: Vector3 = Geometry3D.get_closest_point_to_segment(left.at, t * Vector3(0, 0.1, 0.2), t * Vector3(0, 0.1, 0.6))
	assert_almost_eq(on_barrel, left.at, Vector3.ONE * 0.001, "the barrel through the other hand")
	assert_gt((t.basis * Vector3.UP).dot(right.front), 0.0, "front up")
	assert_almost_eq(clip.gap, 0.0, 0.001)


func test_a_pin_wins_then_the_most_held() -> void:
	var fits: FigureFits = FigureFits.new()
	var right: GripMarks.Hand = GripMarks.Hand.new(Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	var near: Dictionary = {GripMarks.RIGHT_HAND: right, GripMarks.LEFT_HAND: GripMarks.Hand.new(Vector3(0, 1.5, 0))}
	var apart: Dictionary = {GripMarks.RIGHT_HAND: right, GripMarks.LEFT_HAND: GripMarks.Hand.new(Vector3(0, 1, 2))}
	var items: Array[Weapon] = _items([&"rivet_gun"])
	var keys: Array[String] = ["Apart", "Near"]
	var kinds: Array[String] = ["rifle"]
	var grips: Array[GripMarks.Grips] = [_two(0.5)]
	assert_eq(GripFitting.choose(fits, keys, [apart, near], items, kinds, grips).key, "Near", "holds the rifle")
	# A blade held from the other set does not beat the drawn set's rifle.
	var blade: Array[Weapon] = _items([&"rivet_gun", &"hook_blade"])
	var blade_grips: Array[GripMarks.Grips] = [_two(0.5), GripMarks.Grips.new()]
	assert_eq(GripFitting.choose(fits, keys, [apart, near], blade, ["rifle", "one-handed melee"], blade_grips).key, "Near")
	fits.set_listed("Apart", "pins", "rifle", true)
	assert_eq(GripFitting.choose(fits, keys, [apart, near], items, kinds, grips).key, "Apart", "pinned")


func test_the_old_file_still_loads() -> void:
	var fits: FigureFits = FigureFits.new({"figures": {"Fig": {"size": 1.2, "kinds": {"rifle": {"at": {"RightHand": {
		"position": [0, 1, 0], "rotation": [0, 0, 0], "scale": 1.0,
	}}}}}}})
	assert_almost_eq(fits.size("Fig"), 1.2, 0.0001)
	assert_false(fits.has_figure("Fig"), "no marks: its placements are not read")
	assert_false(fits.has_grips("Rifle"))
	assert_almost_eq(fits.margin(), GripMarks.MARGIN, 0.0001)
