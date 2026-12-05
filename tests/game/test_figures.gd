extends GutTest
## Briefs 020 and 020b: which pose a figure takes, where its items go, which
## set is drawn, the placement fallback, and the fallback when there is no
## figure. Public items only.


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


func test_the_pose_follows_the_drawn_set() -> void:
	var rifle_and_hammer: Array[Weapon] = _items([&"rivet_gun", &"great_hammer"])
	assert_eq(FigureChoice.pose(rifle_and_hammer), FigureChoice.RANGED_2H, "ranged by default")
	assert_eq(FigureChoice.pose(rifle_and_hammer, true), FigureChoice.MELEE_2H)
	assert_eq(FigureChoice.pose(_items([&"snub_pistol", &"great_hammer"])), FigureChoice.PLAIN)
	assert_eq(FigureChoice.pose(_items([&"rivet_gun"]), true), FigureChoice.RANGED_2H, "no melee set: keeps the rifle")


func test_one_set_drawn_the_other_sheathed() -> void:
	var both: Array[String] = ["RightHand", "LeftHand"]
	var loadout: Array[StringName] = [&"hook_blade", &"rivet_gun", &"great_hammer"]
	assert_eq(_placed(loadout, both), ["LeftHip", "RightHand", "Back"] as Array[String])
	assert_eq(_placed(loadout, both, true), ["LeftHip", "Back", "RightHand"] as Array[String])
	# A PISTOL weapon counts for the set drawn: the off hand in melee.
	assert_eq(_placed([&"spur_pistol", &"hook_blade"], both), ["RightHand", "LeftHip"] as Array[String])
	assert_eq(_placed([&"spur_pistol", &"hook_blade"], both, true), ["LeftHand", "RightHand"] as Array[String])
	assert_eq(_placed([&"snub_pistol", &"plank_shield"], both), ["RightHand", "LeftHand"] as Array[String])
	# A sculpted weapon fills the right hand.
	assert_eq(_placed([&"rivet_gun"], ["LeftHand"]), ["Back"] as Array[String])
	assert_eq(_placed([&"great_hammer"], ["LeftHand"], true), ["LeftHand"] as Array[String], "two-handed melee in one hand")
	assert_eq(_placed([&"hook_blade", &"plank_shield"], ["LeftHand"], true), ["LeftHip", "LeftHand"] as Array[String], "the shield keeps the hand")


func test_shoot_charge_and_leaving_melee_switch_the_set() -> void:
	var shoot: GameEvent = GameEvent.new(GameEvent.Kind.ACTION_STARTED, 0, 1, {"action_id": &"shoot"})
	var charge: GameEvent = GameEvent.new(GameEvent.Kind.ACTION_STARTED, 0, 1, {"action_id": &"charge"})
	assert_true(DrawnSet.after_event(false, charge))
	assert_false(DrawnSet.after_event(true, shoot))
	assert_true(DrawnSet.after_melee(false, false, true), "in melee")
	assert_false(DrawnSet.after_melee(true, true, false), "left melee")
	assert_true(DrawnSet.after_melee(true, false, false), "charged, not in melee yet")


func test_placements_fall_back_item_then_kind_then_marker() -> void:
	var fits: FigureFits = FigureFits.new()
	var by_kind: Transform3D = Transform3D(Basis(), Vector3(1, 0, 0))
	var by_item: Transform3D = Transform3D(Basis(), Vector3(0, 2, 0))
	var source: Array = [""]
	assert_null(fits.placement("Fig", &"rivet_gun", FigureChoice.RIFLE, "RightHand", source))
	assert_eq(source[0], FigureFits.MARKER)
	fits.set_placement("Fig", FigureFits.KIND, FigureChoice.RIFLE, "RightHand", by_kind)
	assert_eq(fits.placement("Fig", &"bolt_carbine", FigureChoice.RIFLE, "RightHand"), by_kind, "the kind fits every rifle")
	fits.set_placement("Fig", FigureFits.ITEM, "rivet_gun", "RightHand", by_item)
	assert_eq(fits.placement("Fig", &"rivet_gun", FigureChoice.RIFLE, "RightHand", source), by_item)
	assert_eq(source[0], FigureFits.ITEM)
	assert_null(fits.placement("Fig", &"rivet_gun", FigureChoice.RIFLE, "Back"), "other slot")
	assert_null(fits.placement("Other", &"rivet_gun", FigureChoice.RIFLE, "RightHand"), "other figure")


func test_a_missing_figure_falls_back() -> void:
	var library: FigureLibrary = FigureLibrary.new({
		"folder": "res://", "units": {"one": {"plain": "none.tscn"}},
	})
	assert_eq(library.figure_path(&"one", FigureChoice.PLAIN, []), "", "no such scene")
	assert_eq(library.figure_path(&"nobody", FigureChoice.PLAIN, []), "", "not in the mapping")
	assert_eq(FigureLibrary.new().item_path(&"rivet_gun"), "")
	var model: ModelState = ModelState.new(1, 1, Vector3.ZERO, 32)
	assert_null(FigureView.create(model, ItemCatalog.standard(), library, null), "drawn as a cylinder")
	assert_eq(FigureFits.new().grip(&"rivet_gun"), Transform3D.IDENTITY, "no fits file")


func test_a_weapon_the_pose_cannot_hold_stays_sheathed() -> void:
	var items: Array[Weapon] = _items([&"rivet_gun", &"hook_blade"])
	var unheld: Array[int] = [0]
	var slots: Array[String] = []
	for placement: FigureChoice.Placement in FigureChoice.placements(items, ["RightHand", "LeftHand"], false, [], {}, unheld):
		slots.append(placement.slot)
	assert_eq(slots, ["Back", "RightHand"] as Array[String], "ranged drawn, but the blade is held")
	assert_eq(FigureChoice.pose(items, false, unheld), FigureChoice.PLAIN)
	var fits: FigureFits = FigureFits.new({"figures": {"Fig": {"unheld": ["heavy gun"]}}})
	assert_true(fits.is_unheld("Fig", &"mortar_tube", FigureChoice.HEAVY_GUN))
	assert_false(fits.is_unheld("Fig", &"rivet_gun", FigureChoice.RIFLE))


func test_a_held_weapon_can_ask_for_another_pose() -> void:
	var fits: FigureFits = FigureFits.new({"figures": {"Fig-2h-melee": {"poses": {"polearm": "2h-ranged", "great_hammer": "plain"}}}})
	assert_eq(fits.pose_for("Fig-2h-melee", &"long_pike", FigureChoice.POLEARM), "2h-ranged")
	assert_eq(fits.pose_for("Fig-2h-melee", &"great_hammer", FigureChoice.TWO_HANDED_MELEE), "plain", "the item before its kind")
	assert_eq(fits.pose_for("Fig", &"long_pike", FigureChoice.POLEARM), "")
	assert_eq(FigureChoice.main_weapon(_items([&"hook_blade", &"rivet_gun"]), true), 0)
