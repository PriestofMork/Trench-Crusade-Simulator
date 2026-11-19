extends GutTest
## Profiles and weapons from data (rulings 1 and 2 of brief 009): the weapon
## files, a model's profile in table data, missing fields refused with a
## clear error, and the simple hands check.


func _parse(data: Dictionary) -> Array:
	var errors: PackedStringArray = PackedStringArray()
	var weapon: Weapon = Weapon.parse(&"test", data, "test.json", errors)
	return [weapon, errors]


func test_the_standard_weapons_include_the_four_plain_test_weapons() -> void:
	var catalog: WeaponCatalog = WeaponCatalog.standard()
	assert_eq(catalog.errors, PackedStringArray())
	for id: StringName in [&"bolt_carbine", &"hook_blade", &"snub_pistol", &"trench_maul"]:
		assert_true(catalog.has(id), String(id))
	var pistol: Weapon = catalog.get_weapon(&"snub_pistol")
	assert_true(pistol.is_ranged())
	assert_eq(pistol.hands, 1)
	assert_almost_eq(pistol.range_inches, 10.0, 0.0001)
	var carbine: Weapon = catalog.get_weapon(&"bolt_carbine")
	assert_eq(carbine.hands, 2)
	assert_eq(carbine.attack_dice, 1)
	var blade: Weapon = catalog.get_weapon(&"hook_blade")
	assert_true(blade.is_melee())
	assert_eq(blade.hands, 1)
	var maul: Weapon = catalog.get_weapon(&"trench_maul")
	assert_eq(maul.hands, 2)
	assert_eq(maul.injury_dice, 1)
	for id: StringName in [&"bolt_carbine", &"hook_blade", &"snub_pistol", &"trench_maul"]:
		assert_eq(catalog.get_weapon(id).keyword_ids(), [] as Array[StringName], "the plain weapons have no keywords")


func test_a_weapon_reads_every_field() -> void:
	var parsed: Array = _parse({"name": "Gun", "kind": "ranged", "hands": 2, "range": 18, "attack_dice": -1, "injury_dice": 2, "keywords": ["deadly", {"automatic": 2}]})
	var weapon: Weapon = parsed[0]
	assert_eq(weapon.name, "Gun")
	assert_eq(weapon.attack_dice, -1)
	assert_eq(weapon.injury_dice, 2)
	assert_eq(weapon.keyword_ids(), [&"deadly", &"automatic"] as Array[StringName])
	assert_eq(weapon.keywords[1].value, 2)


func test_missing_weapon_fields_are_refused_with_a_clear_error() -> void:
	for missing: String in ["name", "kind", "hands"]:
		var data: Dictionary = {"name": "Gun", "kind": "ranged", "hands": 1, "range": 10}
		data.erase(missing)
		var parsed: Array = _parse(data)
		assert_null(parsed[0])
		assert_string_contains((parsed[1] as PackedStringArray)[0], "has no \"%s\"" % missing)
	var no_range: Array = _parse({"name": "Gun", "kind": "ranged", "hands": 1})
	assert_null(no_range[0])
	assert_string_contains((no_range[1] as PackedStringArray)[0], "no \"range\"")
	assert_null(_parse({"name": "Gun", "kind": "thrown", "hands": 1})[0], "kind must be ranged or melee")
	assert_null(_parse({"name": "Gun", "kind": "melee", "hands": 3})[0], "1 or 2 hands")
	assert_null(_parse({"name": "Blade", "kind": "melee", "hands": 1, "range": 2})[0], "a melee weapon has no range")


func test_a_profile_is_read_from_table_data() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var profile: Profile = Profile.parse({
		"profile": {"movement": 5, "ranged": 1, "melee": -1, "armour": 2}, "weapons": ["snub_pistol", "hook_blade"]
	}, "model", errors)
	assert_eq(errors, PackedStringArray())
	assert_almost_eq(profile.movement, 5.0, 0.0001)
	assert_eq(profile.ranged, 1)
	assert_eq(profile.melee, -1)
	assert_eq(profile.armour, 2)
	assert_eq(profile.weapons, [&"snub_pistol", &"hook_blade"] as Array[StringName])


func test_missing_profile_fields_are_refused_with_a_clear_error() -> void:
	for missing: String in ["movement", "ranged", "melee", "armour"]:
		var fields: Dictionary = {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}
		fields.erase(missing)
		var errors: PackedStringArray = PackedStringArray()
		assert_null(Profile.parse({"profile": fields, "weapons": []}, "Model 3", errors))
		assert_eq(errors, PackedStringArray(["Model 3: the profile has no \"%s\"." % missing]))
	var no_weapons: PackedStringArray = PackedStringArray()
	assert_null(Profile.parse({"profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}}, "Model 3", no_weapons))
	assert_string_contains(no_weapons[0], "no \"weapons\"")
	var no_profile: PackedStringArray = PackedStringArray()
	assert_null(Profile.parse({"weapons": []}, "Model 3", no_profile))
	assert_string_contains(no_profile[0], "no \"profile\"")


func test_a_table_model_without_a_profile_is_left_out_with_the_reason() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var commands: Array[Command] = TableSetup.commands({"models": [
		{"name": "fine", "player": 0, "at": [10, 0, 10], "base": 32, "profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}, "weapons": []},
		{"name": "old style", "player": 0, "at": [20, 0, 10], "base": 32, "movement": 6},
	]}, true, errors)
	assert_eq(commands.size(), 1)
	assert_eq(errors, PackedStringArray(["Model 2 (old style) has no \"profile\"."]))


func test_the_test_table_gives_every_model_a_profile_and_weapons() -> void:
	var state: GameState = GameState.new(1)
	assert_eq(TableSetup.apply_file(state, "res://data/tables/height_test_table.json"), PackedStringArray())
	for model: ModelState in state.models:
		assert_false(model.weapons.is_empty(), "model %d has weapons" % model.id)
	var shooter: ModelState = state.get_model(44)
	assert_eq(shooter.ranged, 1)
	assert_eq(state.get_model(45).armour, 1)
	assert_eq(state.get_model(53).weapons, [&"snub_pistol", &"hook_blade", &"hook_blade"] as Array[StringName])
	assert_eq(state.get_model(54).weapons, [&"trench_maul"] as Array[StringName])
	assert_eq(state.terrain[state.terrain.size() - 2].cover_max_base_mm, 40, "the narrow post covers 40 mm bases only")


func test_unknown_weapons_and_too_many_hands_are_refused() -> void:
	var state: GameState = GameState.new(1)
	var unknown: PlaceModelCommand = PlaceModelCommand.new(0, Vector3(10, 0, 10), 32, 6.0, Profile.new(6.0, 0, 0, 0, [&"laser"]))
	assert_eq(state.execute(unknown), "Unknown weapon 'laser'.")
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
