extends GutTest
## The keyword registry (brief 010): every keyword registered by name,
## keywords read from data in both forms with their values, and anything
## unknown or misplaced refused with a clear error.


func _parse(data: Variant, holder: Keyword.Holder = Keyword.Holder.ITEM, kind: int = Weapon.Kind.RANGED) -> Array:
	var errors: PackedStringArray = PackedStringArray()
	var entries: Array[KeywordEntry] = KeywordRegistry.standard().parse(data, holder, kind, "test", errors)
	return [entries, errors]


func test_every_keyword_of_the_brief_is_registered() -> void:
	var ids: Array[StringName] = KeywordRegistry.standard().ids()
	for id: StringName in [
		&"armour_piercing", &"ignore_armour", &"assault", &"automatic", &"block", &"cleave", &"critical", &"cumbersome",
		&"deadly", &"fire", &"gas", &"shrapnel", &"flamethrower", &"heavy", &"pistol", &"reload", &"risky", &"shotgun",
		&"held", &"strong", &"negate",
	]:
		assert_true(ids.has(id), String(id))
	assert_false(ids.has(&"blast"), "BLAST waits for brief 011")
	assert_false(ids.has(&"scatter"), "SCATTER waits for brief 011")
	for keyword: Keyword in KeywordRegistry.standard().all():
		assert_ne(keyword.label, "")
		assert_ne(keyword.meaning, "", "%s has a meaning for the hover text" % keyword.id)


func test_both_data_forms_and_values() -> void:
	var listed: Array = _parse(["assault", {"automatic": 3}])
	assert_eq(listed[1], PackedStringArray())
	var entries: Array[KeywordEntry] = listed[0]
	assert_eq(entries.size(), 2)
	assert_eq(entries[0].id(), &"assault")
	assert_null(entries[0].value)
	assert_eq(entries[1].value, 3)
	assert_eq(entries[1].text(), "Automatic (3)")
	var object: Array = _parse({"automatic": 2, "reload": true})
	assert_eq(object[1], PackedStringArray())
	assert_eq((object[0] as Array).size(), 2)


func test_unknown_keywords_are_refused() -> void:
	var parsed: Array = _parse(["assault", "laser_sight"])
	assert_eq((parsed[0] as Array).size(), 0)
	assert_eq(parsed[1], PackedStringArray(["test: unknown keyword 'laser_sight'."]))
	assert_string_contains((_parse(["blast"])[1] as PackedStringArray)[0], "unknown keyword 'blast'")


func test_an_unknown_keyword_in_a_weapon_file_refuses_the_weapon() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var weapon: Weapon = Weapon.parse(&"odd", {"name": "Odd", "kind": "melee", "hands": 1, "keywords": ["sharpish"]}, "odd.json", errors)
	assert_null(weapon)
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "unknown keyword 'sharpish'")
	assert_string_contains(errors[0], "odd.json")


func test_an_unknown_model_keyword_refuses_the_model() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var profile: Profile = Profile.parse({
		"profile": {"movement": 6, "ranged": 0, "melee": 0, "armour": 0}, "weapons": [], "keywords": ["mighty"]
	}, "Model 9", errors)
	assert_null(profile)
	assert_string_contains(errors[0], "unknown keyword 'mighty'")


func test_bad_values_and_wrong_places_are_refused() -> void:
	assert_string_contains((_parse({"automatic": 0})[1] as PackedStringArray)[0], "whole number of at least 1")
	assert_string_contains((_parse({"automatic": true})[1] as PackedStringArray)[0], "whole number")
	assert_string_contains((_parse({"assault": 2})[1] as PackedStringArray)[0], "takes no value")
	assert_string_contains((_parse(["strong"])[1] as PackedStringArray)[0], "model keyword")
	assert_string_contains((_parse(["assault"], Keyword.Holder.MODEL)[1] as PackedStringArray)[0], "weapon keyword")
	assert_string_contains((_parse({"cleave": 2}, Keyword.Holder.ITEM, Weapon.Kind.RANGED)[1] as PackedStringArray)[0], "cannot be on a ranged")
	assert_string_contains((_parse(["assault", "assault"])[1] as PackedStringArray)[0], "listed twice")
	assert_string_contains((_parse({"negate": "laser"}, Keyword.Holder.MODEL)[1] as PackedStringArray)[0], "unknown keyword 'laser'")


func test_negate_takes_one_name_or_several() -> void:
	var one: Array = _parse({"negate": "fire"}, Keyword.Holder.MODEL)
	assert_eq(((one[0] as Array)[0] as KeywordEntry).value, [&"fire"] as Array[StringName])
	var several: Array = _parse({"negate": ["fire", "gas"]}, Keyword.Holder.MODEL)
	assert_eq(((several[0] as Array)[0] as KeywordEntry).text(), "Negate (Fire, Gas)")


func test_the_test_weapons_and_the_shield_load() -> void:
	var catalog: WeaponCatalog = WeaponCatalog.standard()
	assert_eq(catalog.errors, PackedStringArray())
	assert_eq(catalog.get_weapon(&"rivet_gun").keyword_ids(), [&"automatic", &"armour_piercing"] as Array[StringName])
	assert_true(catalog.get_weapon(&"trench_shield").is_equipment())
	assert_eq(catalog.get_weapon(&"choke_grenade").kind, Weapon.Kind.GRENADE)
	assert_eq(catalog.get_weapon(&"choke_grenade").hands, 0)
	assert_eq(catalog.get_weapon(&"burst_carbine").shoot_actions, 2)


func test_the_test_table_loadouts_load() -> void:
	var state: GameState = GameState.new(1)
	assert_eq(TableSetup.apply_file(state, "res://data/tables/height_test_table.json"), PackedStringArray())
	assert_true(state.get_model(63).keyword_entry(&"strong") != null, "the STRONG model")
	assert_eq(state.get_model(63).weapons, [&"reaping_axe", &"burr_flail"] as Array[StringName], "a two-handed and a one-handed weapon")
	assert_eq(state.get_model(64).equipment, [&"trench_shield"] as Array[StringName], "the shield bearer")
	assert_eq(state.get_model(66).weapons, [&"hook_blade", &"parry_blade"] as Array[StringName], "two different one-handed blades")
	assert_true(MeleeZone.in_melee(state, state.get_model(61)), "the PISTOL model starts in melee")
	assert_true(state.get_model(60).weapon_in(state.rules.weapons, 0).has_keyword(&"heavy"), "the HEAVY shooter")
