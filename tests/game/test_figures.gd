extends GutTest
## Brief 020: which pose a figure takes, where its items go, and the fallback
## when there is no figure. Public items only.


func _items(ids: Array[StringName]) -> Array[Weapon]:
	var result: Array[Weapon] = []
	for id: StringName in ids:
		result.append(ItemCatalog.standard().get_item(id))
	return result


func _placed(ids: Array[StringName], hands: Array[String]) -> Array[String]:
	var result: Array[String] = []
	result.resize(ids.size())
	for placement: FigureChoice.Placement in FigureChoice.placements(_items(ids), hands):
		result[placement.index] = placement.marker
	return result


func test_the_pose_follows_the_two_handed_weapon() -> void:
	assert_eq(FigureChoice.pose(_items([&"snub_pistol", &"hook_blade"])), FigureChoice.PLAIN)
	assert_eq(FigureChoice.pose(_items([&"snub_pistol", &"great_hammer"])), FigureChoice.MELEE_2H)
	assert_eq(FigureChoice.pose(_items([&"rivet_gun", &"hook_blade"])), FigureChoice.RANGED_2H)
	assert_eq(FigureChoice.pose(_items([&"great_hammer", &"rivet_gun"])), FigureChoice.RANGED_2H)


func test_items_go_to_hands_back_and_hip() -> void:
	var both: Array[String] = ["RightHand", "LeftHand"]
	assert_eq(_placed([&"snub_pistol", &"plank_shield"], both), ["RightHand", "LeftHand"] as Array[String])
	assert_eq(_placed([&"snub_pistol", &"hook_blade"], both), ["RightHand", "LeftHand"] as Array[String])
	assert_eq(_placed([&"hook_blade", &"rivet_gun", &"great_hammer"], both), ["Hip", "RightHand", "Back"] as Array[String])
	# A sculpted weapon fills the right hand.
	assert_eq(_placed([&"rivet_gun"], ["LeftHand"]), ["Back"] as Array[String])


func test_a_missing_figure_falls_back() -> void:
	var library: FigureLibrary = FigureLibrary.new({
		"folder": "res://", "units": {"one": {"plain": "none.tscn"}},
	})
	assert_eq(library.figure_path(&"one", FigureChoice.PLAIN, []), "", "no such scene")
	assert_eq(library.figure_path(&"nobody", FigureChoice.PLAIN, []), "", "not in the mapping")
	assert_eq(FigureLibrary.new().item_path(&"rivet_gun"), "")
	var model: ModelState = ModelState.new(1, 1, Vector3.ZERO, 32)
	assert_null(FigureView.create(model, ItemCatalog.standard(), library, null), "drawn as a cylinder")
