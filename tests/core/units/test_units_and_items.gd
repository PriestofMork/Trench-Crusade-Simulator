extends GutTest
## Units and items as data (brief 011), with the invented public examples
## only: the catalogues load (public data, plus a private folder when there is
## one; missing is fine), a model is a unit plus items with its profile from
## the unit, each load error is clear, Armour adds up from unit, armour item
## and shield, and equipment rules and item restrictions are checked.

const ITEMS: String = "res://data/items"
const UNITS: String = "res://data/units"
const TEMP: String = "user://test_units_and_items"

var state: GameState


func before_each() -> void:
	state = GameState.new(1)


func _place(unit_id: StringName, items: Array[StringName], pos: Vector3 = Vector3(10, 0, 10), player: int = 0) -> PlaceModelCommand:
	return PlaceModelCommand.for_unit(player, pos, unit_id, items)


func _error(unit_id: StringName, items: Array[StringName]) -> String:
	return state.execute(_place(unit_id, items))


func _write(folder: String, file: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var out: FileAccess = FileAccess.open(folder.path_join(file), FileAccess.WRITE)
	out.store_string(JSON.stringify(data))
	out.close()


func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))


func after_all() -> void:
	for folder: String in [TEMP.path_join("public"), TEMP.path_join("private")]:
		_clear(folder)


# --- Loading -------------------------------------------------------------------


func test_the_public_units_and_items_load_without_errors() -> void:
	var items: ItemCatalog = ItemCatalog.from_folders(ITEMS)
	assert_eq(items.errors, PackedStringArray())
	var units: UnitCatalog = UnitCatalog.from_folders(UNITS, "", items)
	assert_eq(units.errors, PackedStringArray())
	for id: StringName in [&"drill_trooper", &"drill_veteran", &"spotter", &"lantern_runner", &"ironclad"]:
		assert_true(units.has(id), String(id))
		assert_false(units.is_private(id))
	var runner: Unit = units.get_unit(&"lantern_runner")
	assert_eq(runner.base_mm, 25)
	assert_almost_eq(runner.movement, 7.0, 0.0001)
	assert_eq(runner.movement_type, "infantry")
	assert_eq(runner.factions, PackedStringArray(["TEST LEAGUE"]))
	assert_eq(runner.rank, "TROOPER")
	assert_eq(runner.abilities.map(func(a: Ability) -> StringName: return a.id), [&"agile", &"blessed_stigmata"])
	assert_eq(runner.keywords[0].text(), "Regenerate (2)")
	assert_eq(runner.equipment_rules.size(), 1)
	assert_null(runner.cost, "builder fields may be empty")
	assert_eq(items.get_item(&"padded_coat").kind, Weapon.Kind.ARMOUR)
	assert_eq(items.get_item(&"plank_shield").kind, Weapon.Kind.SHIELD)
	assert_eq((items.get_item(&"plate_harness").restrictions[0] as ModelKeywordRule).keywords, PackedStringArray(["ELITE"]))


func test_a_missing_private_folder_is_fine() -> void:
	var items: ItemCatalog = ItemCatalog.from_folders(ITEMS, "res://data/no_such_private_folder")
	assert_eq(items.errors, PackedStringArray())
	var units: UnitCatalog = UnitCatalog.from_folders(UNITS, "res://data/no_such_private_folder", items)
	assert_eq(units.errors, PackedStringArray())
	assert_true(units.has(&"drill_trooper"))


func test_a_private_folder_adds_units_and_items_and_ids_must_differ() -> void:
	var public: String = TEMP.path_join("public")
	var private: String = TEMP.path_join("private")
	_clear(public)
	_clear(private)
	_write(public, "rusty_knife.json", {"name": "Rusty Knife", "tags": ["MELEE", "1-HANDED"]})
	_write(private, "secret_blade.json", {"name": "Secret Blade", "tags": ["MELEE", "1-HANDED"]})
	_write(private, "rusty_knife.json", {"name": "Second Knife", "tags": ["MELEE", "1-HANDED"]})
	var items: ItemCatalog = ItemCatalog.from_folders(public, private)
	assert_true(items.has(&"secret_blade"))
	assert_true(items.is_private(&"secret_blade"))
	assert_eq(items.get_item(&"rusty_knife").name, "Rusty Knife", "the public one stays")
	assert_eq(items.errors.size(), 1)
	assert_string_contains(items.errors[0], "item id 'rusty_knife' is already taken")


func test_unit_load_errors_are_clear() -> void:
	var cases: Array = [
		[{"tags": ["levitate"]}, "unknown tag 'levitate'"],
		[{"tags": ["HEAVY"]}, "a weapon keyword"],
		[{"tags": ["MELEE"]}, "an item's tag"],
		[{"tags": ["ELITE", "TROOPER"]}, "two ranks"],
		[{"keywords": ["tough"]}, "are its \"tags\""],
		[{"base": 33}, "unknown base size 33 mm"],
		[{"equipment_rules": [{"categories": ["ranged"], "only": ["laser"]}]}, "unknown item 'laser'"],
		[{"equipment_rules": [{"categories": ["lasers"], "only": []}]}, "unknown category \"lasers\""],
		[{"equipment_rules": [{"categories": ["ranged"], "only": [], "refused": []}]}, "\"only\" or \"refused\""],
		[{"pre_equipped": ["laser"]}, "pre-equipped item 'laser' is unknown"],
		[{"tags": ["Aim", "Aim"]}, "listed twice"],
	]
	for case: Array in cases:
		var errors: PackedStringArray = PackedStringArray()
		assert_null(AttackHelper.unit(case[0], errors), str(case[0]))
		assert_eq(errors.size(), 1, str(case[0]))
		if errors.size() == 1:
			assert_string_contains(errors[0], case[1])


func test_item_load_errors_are_clear() -> void:
	var cases: Array = [
		[{"name": "Coat", "tags": ["ARMOUR"]}, "needs a number: ARMOUR(X)"],
		[{"name": "Coat", "tags": ["ARMOUR(0)"]}, "of at least 1"],
		[{"name": "Blade", "tags": ["MELEE", "1-HANDED", "ARMOUR(1)"]}, "exactly one type"],
		[{"name": "Board", "tags": ["SHIELD", "ARMOUR(1)"]}, "must be HELD"],
		[{"name": "Coat", "tags": ["ARMOUR(1)", "1-HANDED"]}, "only MELEE and RANGED weapons take hands"],
		[{"name": "Coat", "category": "armour", "tags": ["ARMOUR(1)"]}, "has \"category\""],
		[{"name": "Coat", "tags": ["ARMOUR(1)"], "restrictions": {"elite": true}}, "unknown restriction"],
		[{"name": "Coat", "tags": ["ARMOUR(1)"], "cost": "lots"}, "\"cost\""],
	]
	for case: Array in cases:
		var errors: PackedStringArray = PackedStringArray()
		assert_null(Weapon.parse(&"x", case[0], "x.json", errors), str(case[0]))
		assert_eq(errors.size(), 1, str(case[0]))
		if errors.size() == 1:
			assert_string_contains(errors[0], case[1])


# --- A model is a unit plus items ---------------------------------------------


func test_the_profile_comes_from_the_unit() -> void:
	var place: PlaceModelCommand = _place(&"spotter", [&"snub_pistol"] as Array[StringName])
	assert_eq(state.execute(place), "")
	var model: ModelState = state.get_model(place.placed_model_id)
	assert_eq(model.unit, state.rules.units.get_unit(&"spotter"))
	assert_eq(model.unit_name(), "Spotter")
	assert_eq(model.base_mm, 25, "the base from the unit")
	assert_almost_eq(model.movement, 6.0, 0.0001)
	assert_eq(model.ranged, 1)
	assert_eq(model.weapons, [&"snub_pistol"] as Array[StringName])
	assert_true(model.has_ability(&"aim"))
	assert_false(model.has_ability(&"agile"))


func test_unknown_unit_and_unknown_item_are_refused() -> void:
	assert_eq(_error(&"dragon", []), "Unknown unit 'dragon'.")
	assert_eq(_error(&"drill_trooper", [&"laser"] as Array[StringName]), "Drill Trooper: Unknown item 'laser'.")


func test_too_many_hands_are_refused() -> void:
	assert_string_contains(_error(&"drill_trooper", [&"trench_maul", &"hook_blade"] as Array[StringName]), "3 melee hands")


func test_two_armour_items_are_refused() -> void:
	assert_eq(
		_error(&"drill_veteran", [&"padded_coat", &"plate_harness"] as Array[StringName]),
		"Drill Veteran: A model wears at most one armour item, not Padded Coat and Plate Harness."
	)


func test_an_elite_only_item_is_refused_on_a_trooper() -> void:
	assert_eq(
		_error(&"drill_trooper", [&"plate_harness"] as Array[StringName]),
		"Drill Trooper: Plate Harness is ELITE only; Drill Trooper is not."
	)
	assert_eq(_error(&"drill_veteran", [&"plate_harness"] as Array[StringName]), "", "an ELITE unit may")


func test_a_restricted_ranged_list_is_refused() -> void:
	var error: String = _error(&"lantern_runner", [&"bolt_carbine"] as Array[StringName])
	assert_string_contains(error, "Lantern Runner may take ranged weapons and grenades only from: Snub Pistol, Chatter Pistol, Flare Bomb; not Bolt Carbine.")
	assert_string_contains(_error(&"lantern_runner", [&"choke_grenade"] as Array[StringName]), "not Choke Grenade", "grenades too")
	assert_eq(_error(&"lantern_runner", [&"chatter_pistol", &"flare_bomb", &"hook_blade", &"padded_coat"] as Array[StringName]), "", "the rest is unrestricted")


func test_pre_equipped_items_come_first_and_are_not_checked() -> void:
	var items: ItemCatalog = ItemCatalog.standard()
	var errors: PackedStringArray = PackedStringArray()
	var unit: Unit = AttackHelper.unit({
		"pre_equipped": ["bolt_carbine"], "equipment_rules": [{"categories": ["ranged"], "only": ["snub_pistol"]}],
	}, errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(unit.loadout_error([&"hook_blade"] as Array[StringName], items), "")
	assert_eq(unit.profile([&"hook_blade"] as Array[StringName], items).weapons, [&"bolt_carbine", &"hook_blade"] as Array[StringName])


# --- Armour --------------------------------------------------------------------


func _armour(unit_id: StringName, items: Array[StringName]) -> int:
	var place: PlaceModelCommand = _place(unit_id, items)
	assert_eq(state.execute(place), "")
	return state.get_model(place.placed_model_id).total_armour(state.rules.items)


func test_armour_from_unit_armour_item_and_shield() -> void:
	assert_eq(_armour(&"drill_trooper", [&"hook_blade"] as Array[StringName]), 0)
	state = GameState.new(1)
	assert_eq(_armour(&"ironclad", [&"hook_blade"] as Array[StringName]), 1, "the unit's own")
	state = GameState.new(1)
	assert_eq(_armour(&"drill_trooper", [&"padded_coat"] as Array[StringName]), 1, "an armour item")
	state = GameState.new(1)
	assert_eq(_armour(&"drill_trooper", [&"plank_shield"] as Array[StringName]), 1, "a shield")
	state = GameState.new(1)
	assert_eq(_armour(&"ironclad", [&"padded_coat", &"plank_shield", &"hook_blade"] as Array[StringName]), 3, "all three together")


func test_total_armour_goes_through_keywords_and_the_cap() -> void:
	var units: UnitCatalog = UnitCatalog.new()
	var errors: PackedStringArray = PackedStringArray()
	var tank: Unit = AttackHelper.unit({"armour": 2, "tags": ["ELITE"]}, errors)
	units.add(tank)
	units.add(state.rules.units.get_unit(&"drill_trooper"))
	state.rules.units = units
	var target: PlaceModelCommand = _place(&"test_unit", [&"plate_harness", &"plank_shield"] as Array[StringName], Vector3(20, 0, 10), 1)
	assert_eq(state.execute(target), "")
	var shooter: PlaceModelCommand = _place(&"drill_trooper", [&"rivet_gun"] as Array[StringName])
	assert_eq(state.execute(shooter), "")
	assert_eq(state.get_model(target.placed_model_id).total_armour(state.rules.items), 5)
	var request: RollRequest = RollRequest.injury(0, shooter.placed_model_id, target.placed_model_id)
	request.weapon_id = &"rivet_gun"
	request.context = {Attacks.ATTACK_KIND: Attacks.RANGED}
	var modifiers: Array[RollModifier] = RollPipeline.modifiers_for(state, request)
	var armour: RollModifier = AttackHelper.modifier(modifiers, &"armour")
	assert_eq(armour.label, "Armour 5 (at most 3)")
	assert_eq(armour.total, -3)
	var pierce: RollModifier = AttackHelper.modifier(modifiers, &"armour_piercing")
	assert_eq(pierce.label, "Armour Piercing: Armour 5 → 4", "keywords apply to the total")
	assert_eq(pierce.total, 0, "still at the cap")


# --- The table -----------------------------------------------------------------


func test_the_test_table_is_units_and_items_only() -> void:
	var data: Dictionary = TableSetup.load_file("res://data/tables/height_test_table.json")
	for entry: Dictionary in data["models"]:
		assert_true(entry.has("unit"), String(entry.get("name", "")))
		for key: String in ["profile", "base", "weapons", "equipment", "keywords"]:
			assert_false(entry.has(key), "%s has no %s" % [entry.get("name", ""), key])
	assert_eq(TableSetup.apply_file(state, "res://data/tables/height_test_table.json"), PackedStringArray())
	for model: ModelState in state.models:
		assert_not_null(model.unit, "model %d is a unit" % model.id)
		assert_false(state.rules.units.is_private(model.unit.id), "tests see public units only")
	assert_eq(state.get_model(64).total_armour(state.rules.items), 1, "the shield bearer")


func test_private_models_are_left_out_unless_asked_for() -> void:
	var data: Dictionary = {"models": [
		{"name": "public", "player": 0, "at": [10, 0, 10], "unit": "drill_trooper", "items": []},
		{"name": "secret", "player": 1, "at": [20, 0, 10], "unit": "not_in_this_clone", "items": [], "private": true},
	]}
	var errors: PackedStringArray = PackedStringArray()
	assert_eq(TableSetup.commands(data, true, errors).size(), 1, "not asked for")
	assert_eq(TableSetup.commands(data, true, errors, true).size(), 1, "asked for, but the unit is missing: skipped")
	assert_eq(errors, PackedStringArray(), "a warning, not an error")
	data["models"][1]["private"] = false
	TableSetup.commands(data, true, errors, true)
	assert_eq(errors, PackedStringArray(["Model 2 (secret): unknown unit 'not_in_this_clone'."]), "an unknown public unit is an error")
