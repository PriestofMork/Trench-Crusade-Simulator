extends GutTest
## Tags (brief 013b): one parser for NAME, NAME(X) and +X NAME in any case;
## an item and a unit read from tags; overrides adding and removing tags.


func _tag(text: String) -> DataTag:
	return DataTag.parse(text, "test", PackedStringArray())


func test_the_parser_reads_plain_valued_and_signed_tags_in_any_case() -> void:
	var plain: DataTag = _tag(" armour piercing ")
	assert_eq(plain.form, DataTag.Form.PLAIN)
	assert_eq(plain.key, "ARMOUR PIERCING")
	var valued: DataTag = _tag("Automatic (3)")
	assert_eq(valued.form, DataTag.Form.VALUED)
	assert_eq(valued.key, "AUTOMATIC")
	assert_eq(valued.whole_number(), 3)
	assert_almost_eq(float(_tag("RANGED(7.5)").value), 7.5, 0.0001)
	assert_eq(_tag("BLAST(2\")").whole_number(), 2, "an inch mark is dropped")
	assert_eq(_tag("negate(fire, gas)").value, ["FIRE", "GAS"])
	var signed: DataTag = _tag("-1 injury dice")
	assert_eq(signed.form, DataTag.Form.SIGNED)
	assert_eq(signed.key, "INJURY DICE")
	assert_eq(signed.value, -1)
	assert_eq(_tag("1-handed").form, DataTag.Form.PLAIN, "a leading digit without a sign is part of the name")
	assert_null(DataTag.parse("RANGED(12", "test", PackedStringArray()))


func test_an_item_from_tags_has_the_same_properties_as_before() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var shield: Weapon = Weapon.parse(&"s", {"name": "S", "tags": ["SHIELD", "ARMOUR(1)", "HELD"]}, "test", errors)
	assert_eq(shield.kind, Weapon.Kind.SHIELD)
	assert_eq(shield.armour, 1)
	assert_eq(shield.hands, 0)
	var flag: Weapon = Weapon.parse(&"f", {"name": "F", "tags": ["EQUIPMENT", "HELD", "LEADER", "Treat"]}, "test", errors)
	assert_eq(flag.keyword_ids(), [&"held"] as Array[StringName])
	assert_eq(flag.model_keywords[0].id(), &"leader", "a model keyword on an item goes to its model")
	assert_eq(flag.abilities[0].id, &"treat")
	assert_eq(errors, PackedStringArray())
	var rivet: Weapon = ItemCatalog.standard().get_item(&"rivet_gun")
	assert_eq(rivet.kind, Weapon.Kind.RANGED)
	assert_eq(rivet.hands, 2)
	assert_almost_eq(rivet.range_inches, 18.0, 0.0001)
	assert_eq(rivet.keyword_ids(), [&"automatic", &"armour_piercing"] as Array[StringName])


func test_a_unit_from_tags_tells_keywords_and_abilities_apart() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var unit: Unit = AttackHelper.unit({"tags": ["NEW ANTIOCH", "elite", "TOUGH", "REGENERATE(1)", "Aim", "bulls_eye"]}, errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(unit.factions, PackedStringArray(["NEW ANTIOCH"]))
	assert_eq(unit.rank, "ELITE")
	assert_eq(unit.keywords.map(func(e: KeywordEntry) -> StringName: return e.id()), [&"tough", &"regenerate"])
	assert_eq(unit.abilities.map(func(a: Ability) -> StringName: return a.id), [&"aim", &"bulls_eye"])
	assert_eq(unit.tag_texts(), PackedStringArray(["NEW ANTIOCH", "ELITE", "TOUGH", "REGENERATE(1)", "Aim", "Bull's Eye"]))


func test_an_unknown_tag_is_refused() -> void:
	var errors: PackedStringArray = PackedStringArray()
	assert_null(Weapon.parse(&"x", {"name": "X", "tags": ["MELEE", "1-HANDED", "SPIKY"]}, "x.json", errors))
	assert_string_contains(errors[0], "unknown tag 'SPIKY'")
	assert_null(AttackHelper.unit({"tags": ["FLYING"]}, errors))
	assert_string_contains(errors[1], "unknown tag 'FLYING'")


func test_overrides_add_and_remove_tags() -> void:
	var overrides: TagOverrides = TagOverrides.new()
	overrides.read({"items": {
		"shovel": {"remove": ["EQUIPMENT"], "add": ["MELEE", "2-HANDED"]},
		"gun": {"remove": ["AUTOMATIC"], "add": ["ARMOUR PIERCING", "RANGED(30)"]},
	}}, "test")
	assert_eq(overrides.errors, PackedStringArray())
	var errors: PackedStringArray = PackedStringArray()
	assert_eq(overrides.apply(TagOverrides.ITEMS, &"shovel", ["EQUIPMENT"], errors), ["MELEE", "2-HANDED"])
	assert_eq(
		overrides.apply(TagOverrides.ITEMS, &"gun", ["RANGED(24)", "2-HANDED", "AUTOMATIC(2)"], errors),
		["RANGED(30)", "2-HANDED", "ARMOUR PIERCING"], "removed by name; RANGED(30) replaces RANGED(24)"
	)
	assert_eq(overrides.apply(TagOverrides.ITEMS, &"other", ["MELEE"], errors), ["MELEE"], "no entry: unchanged")
	assert_eq(errors, PackedStringArray())
	overrides.read({"items": {"x": {"replace": []}}}, "bad.json")
	assert_eq(overrides.errors.size(), 1)
