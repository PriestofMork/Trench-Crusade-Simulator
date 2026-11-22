extends GutTest
## Equipment rules as a data-driven list (brief 013): each kind on a unit or
## an item, on the public invented items.

var items: ItemCatalog


func before_each() -> void:
	items = AttackHelper.catalog_with([
		AttackHelper.weapon(&"t_badge", {"name": "T Badge", "category": "equipment", "cost": 20,
			"restrictions": [{"rule": "model_keyword", "keywords": ["ELITE"], "units": ["test_unit"]}]}),
		AttackHelper.weapon(&"t_lens", {"name": "T Lens", "category": "equipment", "cost": 5,
			"restrictions": [{"rule": "needs_item", "items": ["bolt_carbine"]}]}),
	] as Array[Weapon])


func _unit(rules: Array) -> Unit:
	var errors: PackedStringArray = PackedStringArray()
	var unit: Unit = AttackHelper.unit({"equipment_rules": rules}, errors, items)
	assert_eq(errors, PackedStringArray())
	return unit


func _error(unit: Unit, ids: Array[StringName], costs: Dictionary = {}) -> String:
	return unit.loadout_error(ids, items, costs)


func test_no_category() -> void:
	var unit: Unit = _unit([{"rule": "no_category", "categories": ["ranged"]}])
	assert_ne(_error(unit, [&"bolt_carbine"] as Array[StringName]), "")
	assert_eq(_error(unit, [&"hook_blade"] as Array[StringName]), "")


func test_only_items_and_the_old_shape() -> void:
	var unit: Unit = _unit([{"categories": ["melee"], "only": ["hook_blade"]}])
	assert_eq(_error(unit, [&"hook_blade"] as Array[StringName]), "")
	assert_ne(_error(unit, [&"trench_maul"] as Array[StringName]), "")


func test_max_cost_uses_the_faction_cost_when_given() -> void:
	var unit: Unit = _unit([{"rule": "max_cost", "ducats": 10}])
	assert_ne(_error(unit, [&"t_badge"] as Array[StringName]), "", "its own cost, 20")
	assert_eq(_error(unit, [&"t_badge"] as Array[StringName], {&"t_badge": 8}), "", "the faction's cost, 8")


func test_model_keyword_or_named_unit_and_needs_item() -> void:
	var unit: Unit = _unit([])
	assert_eq(_error(unit, [&"t_badge"] as Array[StringName]), "", "the named unit")
	assert_ne(_error(unit, [&"t_lens"] as Array[StringName]), "")
	assert_eq(_error(unit, [&"bolt_carbine", &"t_lens"] as Array[StringName]), "")


func test_an_unknown_kind_is_refused() -> void:
	var errors: PackedStringArray = PackedStringArray()
	assert_null(AttackHelper.unit({"equipment_rules": [{"rule": "no_hats"}]}, errors, items))
	assert_string_contains(errors[0], "unknown equipment rule")
