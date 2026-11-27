extends GutTest
## The keyword registry (brief 010): every keyword registered by name,
## keywords read from tags (brief 013b) with their values, and anything
## unknown or misplaced refused with a clear error.


## The keyword entries of tags `tags` on a ranged weapon (or, with
## `on_model`, a unit), and the errors.
func _parse(tags: Array, on_model: bool = false, type_tags: Array = ["RANGED(12)", "1-HANDED"]) -> Array:
	var errors: PackedStringArray = PackedStringArray()
	if on_model:
		var unit: Unit = AttackHelper.unit({"tags": tags}, errors)
		return [unit.keywords if unit != null else [], errors]
	var weapon: Weapon = Weapon.parse(&"test", {"name": "Test", "tags": type_tags + tags}, "test", errors)
	return [weapon.keywords if weapon != null else [], errors]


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


func test_keywords_and_their_values_from_tags() -> void:
	var listed: Array = _parse(["assault", "AUTOMATIC (3)"])
	assert_eq(listed[1], PackedStringArray())
	var entries: Array[KeywordEntry] = listed[0]
	assert_eq(entries.size(), 2)
	assert_eq(entries[0].id(), &"assault")
	assert_null(entries[0].value)
	assert_eq(entries[1].value, 3)
	assert_eq(entries[1].text(), "Automatic (3)")
	assert_eq(entries[1].tag_text(), "AUTOMATIC(3)")


func test_unknown_tags_are_refused() -> void:
	var parsed: Array = _parse(["ASSAULT", "LASER SIGHT"])
	assert_eq((parsed[0] as Array).size(), 0)
	assert_eq(parsed[1], PackedStringArray(["test: item 'test': unknown tag 'LASER SIGHT'."]))
	assert_string_contains((_parse(["BLAST(2)"])[1] as PackedStringArray)[0], "unknown tag 'BLAST(2)'")


func test_an_unknown_keyword_in_a_weapon_file_refuses_the_weapon() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var weapon: Weapon = Weapon.parse(&"odd", {"name": "Odd", "tags": ["MELEE", "1-HANDED", "SHARPISH"]}, "odd.json", errors)
	assert_null(weapon)
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "unknown tag 'SHARPISH'")
	assert_string_contains(errors[0], "odd.json")


func test_an_unknown_model_keyword_refuses_the_model() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var profile: Unit = AttackHelper.unit({"tags": ["MIGHTY"]}, errors)
	assert_null(profile)
	assert_string_contains(errors[0], "unknown tag 'MIGHTY'")


func test_bad_values_and_wrong_places_are_refused() -> void:
	assert_string_contains((_parse(["AUTOMATIC(0)"])[1] as PackedStringArray)[0], "whole number")
	assert_string_contains((_parse(["AUTOMATIC"])[1] as PackedStringArray)[0], "whole number")
	assert_string_contains((_parse(["+2 AUTOMATIC"])[1] as PackedStringArray)[0], "whole number")
	assert_string_contains((_parse(["ASSAULT(2)"])[1] as PackedStringArray)[0], "takes no value")
	assert_string_contains((_parse(["ASSAULT"], true)[1] as PackedStringArray)[0], "weapon keyword")
	assert_string_contains((_parse(["CLEAVE(2)"])[1] as PackedStringArray)[0], "cannot be on a ranged")
	assert_string_contains((_parse(["ASSAULT", "assault"])[1] as PackedStringArray)[0], "listed twice")
	assert_string_contains((_parse(["NEGATE(LASER)"], true)[1] as PackedStringArray)[0], "unknown keyword 'LASER'")


func test_negate_takes_one_name_or_several() -> void:
	var one: Array = _parse(["NEGATE(FIRE)"], true)
	assert_eq(((one[0] as Array)[0] as KeywordEntry).value, [&"fire"] as Array[StringName])
	var several: Array = _parse(["Negate (Fire, gas)"], true)
	assert_eq(((several[0] as Array)[0] as KeywordEntry).text(), "Negate (Fire, Gas)")
	assert_eq(((several[0] as Array)[0] as KeywordEntry).tag_text(), "NEGATE(FIRE, GAS)")


func test_the_test_weapons_and_the_shield_load() -> void:
	var catalog: ItemCatalog = ItemCatalog.standard()
	assert_eq(catalog.errors, PackedStringArray())
	assert_eq(catalog.get_item(&"rivet_gun").keyword_ids(), [&"automatic", &"armour_piercing"] as Array[StringName])
	assert_true(catalog.get_item(&"plank_shield").is_equipment())
	assert_eq(catalog.get_item(&"choke_grenade").kind, Weapon.Kind.GRENADE)
	assert_eq(catalog.get_item(&"choke_grenade").hands, 0)
	assert_eq(catalog.get_item(&"burst_carbine").shoot_actions, 2)


func test_the_test_table_loadouts_load() -> void:
	var state: GameState = GameState.new(1)
	assert_eq(TableSetup.apply_file(state, "res://data/tables/height_test_table.json"), PackedStringArray())
	assert_true(state.get_model(63).keyword_entry(&"strong") != null, "the STRONG model")
	assert_eq(state.get_model(63).weapons, [&"reaping_axe", &"burr_flail"] as Array[StringName], "a two-handed and a one-handed weapon")
	assert_eq(state.get_model(64).equipment, [&"plank_shield"] as Array[StringName], "the shield bearer")
	assert_eq(state.get_model(66).weapons, [&"hook_blade", &"parry_blade"] as Array[StringName], "two different one-handed blades")
	assert_true(MeleeZone.in_melee(state, state.get_model(61)), "the PISTOL model starts in melee")
	assert_true(state.get_model(60).weapon_in(state.rules.items, 0).has_keyword(&"heavy"), "the HEAVY shooter")
