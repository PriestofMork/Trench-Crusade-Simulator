extends GutTest
## Profiles and weapons from data (rulings 1 and 2 of brief 009): the item
## files, a model's profile from its unit (brief 011), missing fields refused
## with a clear error, and the simple hands check.


func _parse(data: Dictionary) -> Array:
	var errors: PackedStringArray = PackedStringArray()
	var weapon: Weapon = Weapon.parse(&"test", data, "test.json", errors)
	return [weapon, errors]


func test_the_standard_weapons_include_the_four_plain_test_weapons() -> void:
	var catalog: ItemCatalog = ItemCatalog.standard()
	assert_eq(catalog.errors, PackedStringArray())
	for id: StringName in [&"bolt_carbine", &"hook_blade", &"snub_pistol", &"trench_maul"]:
		assert_true(catalog.has(id), String(id))
	var pistol: Weapon = catalog.get_item(&"snub_pistol")
	assert_true(pistol.is_ranged())
	assert_eq(pistol.hands, 1)
	assert_almost_eq(pistol.range_inches, 10.0, 0.0001)
	var carbine: Weapon = catalog.get_item(&"bolt_carbine")
	assert_eq(carbine.hands, 2)
	assert_eq(carbine.tag_texts(), PackedStringArray(["RANGED(22)", "2-HANDED", "+1 DICE"]))
	var blade: Weapon = catalog.get_item(&"hook_blade")
	assert_true(blade.is_melee())
	assert_eq(blade.hands, 1)
	var maul: Weapon = catalog.get_item(&"trench_maul")
	assert_eq(maul.hands, 2)
	assert_eq(maul.tag_texts(), PackedStringArray(["MELEE", "2-HANDED", "+1 INJURY DICE"]))
	for id: StringName in [&"hook_blade", &"snub_pistol"]:
		assert_eq(catalog.get_item(id).keyword_ids(), [] as Array[StringName], "the plain weapons have no keywords")


func test_a_weapon_reads_every_tag() -> void:
	var parsed: Array = _parse({"name": "Gun", "tags": ["ranged (18)", "2-handed", "-1 Dice", "+2 INJURY DICE", "DEADLY", "AUTOMATIC(2)", "SHOOT ACTIONS(2)"]})
	var weapon: Weapon = parsed[0]
	assert_eq(parsed[1], PackedStringArray())
	assert_eq(weapon.name, "Gun")
	assert_eq(weapon.kind, Weapon.Kind.RANGED)
	assert_almost_eq(weapon.range_inches, 18.0, 0.0001)
	assert_eq(weapon.hands, 2)
	assert_eq(weapon.shoot_actions, 2)
	assert_eq(weapon.keyword_ids(), [&"dice", &"injury_dice", &"deadly", &"automatic"] as Array[StringName])
	assert_eq(weapon.keywords[0].value, -1)
	assert_eq(weapon.keywords[3].value, 2)
	assert_eq(weapon.tag_texts(), PackedStringArray(["RANGED(18)", "2-HANDED", "SHOOT ACTIONS(2)", "-1 DICE", "+2 INJURY DICE", "DEADLY", "AUTOMATIC(2)"]))


func test_an_item_may_be_a_melee_and_a_ranged_weapon() -> void:
	var parsed: Array = _parse({"name": "Gun Axe", "tags": ["MELEE", "RANGED(10)", "1-HANDED"]})
	assert_eq(parsed[1], PackedStringArray())
	var weapon: Weapon = parsed[0]
	assert_true(weapon.is_melee())
	assert_true(weapon.is_ranged())
	assert_eq(Hands.of_item(weapon, ModelState.new(0, 0, Vector3.ZERO, 32)), Vector2i(1, 1), "a hand of each kind")


func test_bad_items_are_refused_with_a_clear_error() -> void:
	for case: Array in [
		[{"tags": ["RANGED(10)", "1-HANDED"]}, "has no \"name\""],
		[{"name": "Gun"}, "needs \"tags\""],
		[{"name": "Gun", "tags": ["RANGED(10)"], "hands": 1}, "has \"hands\""],
		[{"name": "Gun", "tags": ["RANGED(10)"]}, "needs 1-HANDED or 2-HANDED"],
		[{"name": "Gun", "tags": ["1-HANDED"]}, "needs one type"],
		[{"name": "Gun", "tags": ["RANGED(0)", "1-HANDED"]}, "range of more than 0"],
		[{"name": "Gun", "tags": ["MELEE", "3-HANDED"]}, "unknown tag '3-HANDED'"],
		[{"name": "Gun", "tags": ["MELEE", "1-HANDED", "2-HANDED"]}, "both"],
		[{"name": "Gun", "tags": ["MELEE", "1-HANDED", "TEST LEAGUE"]}, "a unit's tag"],
	]:
		var parsed: Array = _parse(case[0])
		assert_null(parsed[0], str(case[0]))
		assert_string_contains(", ".join(parsed[1] as PackedStringArray), case[1])


func test_a_profile_comes_from_the_unit() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var unit: Unit = AttackHelper.unit({"movement": 5, "ranged": 1, "melee": -1, "armour": 2}, errors)
	assert_eq(errors, PackedStringArray())
	var profile: Profile = unit.profile([&"snub_pistol", &"hook_blade"], ItemCatalog.standard())
	assert_almost_eq(profile.movement, 5.0, 0.0001)
	assert_eq(profile.ranged, 1)
	assert_eq(profile.melee, -1)
	assert_eq(profile.armour, 2)
	assert_eq(profile.weapons, [&"snub_pistol", &"hook_blade"] as Array[StringName])
	assert_eq(profile.unit, unit)


func test_missing_unit_fields_are_refused_with_a_clear_error() -> void:
	for missing: String in ["name", "base", "movement", "ranged", "melee", "armour"]:
		var data: Dictionary = {"name": "U", "base": 32, "movement": 6, "ranged": 0, "melee": 0, "armour": 0}
		data.erase(missing)
		var errors: PackedStringArray = PackedStringArray()
		assert_null(Unit.parse(&"u", data, ItemCatalog.standard(), "u.json", errors))
		assert_eq(errors, PackedStringArray(["u.json: unit 'u' has no \"%s\"." % missing]))


func test_a_table_model_giving_its_own_profile_is_refused() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var commands: Array[Command] = TableSetup.commands({"models": [
		{"name": "fine", "player": 0, "at": [10, 0, 10], "unit": "drill_trooper", "items": []},
		{"name": "old style", "player": 0, "at": [20, 0, 10], "base": 32, "profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}, "weapons": []},
		{"name": "no unit", "player": 0, "at": [30, 0, 10], "items": []},
	]}, true, errors)
	assert_eq(commands.size(), 1)
	assert_eq(errors.size(), 2)
	assert_string_contains(errors[0], "Model 2 (old style) has \"profile\"")
	assert_string_contains(errors[0], "come from its unit")
	assert_eq(errors[1], "Model 3 (no unit) has no \"unit\".")


func test_the_test_table_gives_every_model_a_profile_and_weapons() -> void:
	var state: GameState = GameState.new(1)
	assert_eq(TableSetup.apply_file(state, "res://data/tables/height_test_table.json"), PackedStringArray())
	for model: ModelState in state.models:
		assert_false(model.weapons.is_empty(), "model %d has weapons" % model.id)
	var shooter: ModelState = state.get_model(44)
	assert_eq(shooter.ranged, 1)
	assert_eq(state.get_model(45).armour, 0, "its unit's own Armour")
	assert_eq(state.get_model(45).total_armour(state.rules.items), 1, "with its Padded Coat")
	assert_eq(state.get_model(54).total_armour(state.rules.items), 1, "the Ironclad's own Armour")
	assert_eq(state.get_model(56).total_armour(state.rules.items), 2, "a Plate Harness")
	assert_eq(state.get_model(53).weapons, [&"snub_pistol", &"hook_blade", &"hook_blade"] as Array[StringName])
	assert_eq(state.get_model(54).weapons, [&"trench_maul"] as Array[StringName])
	assert_eq(state.terrain[state.terrain.size() - 2].cover_max_base_mm, 40, "the narrow post covers 40 mm bases only")


func test_unknown_weapons_and_too_many_hands_are_refused() -> void:
	var state: GameState = GameState.new(1)
	var unknown: PlaceModelCommand = PlaceModelCommand.new(0, Vector3(10, 0, 10), 32, 6.0, Profile.new(6.0, 0, 0, 0, [&"laser"]))
	assert_eq(state.execute(unknown), "Unknown item 'laser'.")
	var melee: PlaceModelCommand = PlaceModelCommand.new(0, Vector3(10, 0, 10), 32, 6.0, Profile.new(6.0, 0, 0, 0, [&"trench_maul", &"hook_blade"]))
	assert_string_contains(state.execute(melee), "take 3 melee hands")
	var ranged: PlaceModelCommand = PlaceModelCommand.new(0, Vector3(10, 0, 10), 32, 6.0, Profile.new(6.0, 0, 0, 0, [&"bolt_carbine", &"snub_pistol"]))
	assert_string_contains(state.execute(ranged), "take 3 ranged hands")
	var both: PlaceModelCommand = PlaceModelCommand.new(0, Vector3(10, 0, 10), 32, 6.0, Profile.new(6.0, 0, 0, 0, [&"bolt_carbine", &"trench_maul"]))
	assert_eq(state.execute(both), "", "two hands of each kind")
	var placed: ModelState = state.get_model(both.placed_model_id)
	assert_eq(placed.weapons, [&"bolt_carbine", &"trench_maul"] as Array[StringName])


func test_a_cover_width_tag_must_be_40_50_or_60() -> void:
	var state: GameState = GameState.new(1)
	var bad: PlaceTerrainCommand = PlaceTerrainCommand.new(Vector2(10, 10), Vector3(1, 1, 1))
	bad.cover_max_base_mm = 45
	assert_string_contains(state.execute(bad), "cover width tag")
	var data: Dictionary = {"terrain": [{"center": [10, 10], "size": [1, 1, 1], "cover_max_base_mm": 50}, {"center": [20, 10], "size": [1, 1, 1]}]}
	for command: Command in TableSetup.commands(data):
		assert_eq(state.execute(command), "")
	assert_eq(state.terrain[0].cover_max_base_mm, 50)
	assert_true(state.terrain[1].covers_base(60), "no tag: every base size")
	assert_false(state.terrain[0].covers_base(60))
	assert_true(state.terrain[0].covers_base(50))
