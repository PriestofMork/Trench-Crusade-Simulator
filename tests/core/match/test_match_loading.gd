extends GutTest
## Brief 012, rulings 1 to 3: warband and scenario files, and their errors.


func _warband(data: Dictionary) -> Array:
	var errors: PackedStringArray = PackedStringArray()
	var made: Warband = Warband.parse(&"test", data, UnitCatalog.standard(), ItemCatalog.standard(), "test", errors)
	return [made, errors]


func _scenario(extra: Dictionary) -> Array:
	var data: Dictionary = {
		"name": "Test", "table": {"width": 48, "depth": 48, "file": "res://data/tables/no_mans_land.json"},
		"zones": [{"name": "West", "rect": [0, 0, 12, 48]}, {"name": "East", "rect": [36, 0, 48, 48]}],
		"turns": 4,
	}
	data.merge(extra, true)
	var errors: PackedStringArray = PackedStringArray()
	return [Scenario.parse(&"test", data, "test", errors), errors]


func test_the_example_warbands_load() -> void:
	var files: PackedStringArray = Warband.files()
	for id: String in ["ash_wardens", "iron_vanguard", "skirmish_pair"]:
		assert_true(files.has("res://data/warbands/%s.json" % id), id)
	for path: String in Warband.files(Warband.FOLDER, ""):
		var errors: PackedStringArray = PackedStringArray()
		var warband: Warband = Warband.load_file(path, UnitCatalog.standard(), ItemCatalog.standard(), errors)
		assert_not_null(warband, path)
		assert_eq(errors, PackedStringArray(), path)
		assert_false(warband.private, "public: %s" % path)
		assert_gt(warband.size(), 0)


func test_a_warband_is_a_name_and_units_with_items() -> void:
	var result: Array = _warband({"name": "Pair", "models": [
		{"unit": "drill_trooper", "items": ["bolt_carbine", "hook_blade"]}, {"unit": "field_captain", "name": "Captain Hale"},
	]})
	var warband: Warband = result[0]
	assert_eq(result[1], PackedStringArray())
	assert_eq(warband.name, "Pair")
	assert_eq(warband.size(), 2)
	assert_eq(warband.entries[0].unit_id, &"drill_trooper")
	assert_eq(warband.entries[0].items, [&"bolt_carbine", &"hook_blade"] as Array[StringName])
	assert_eq(warband.entry_text(0, UnitCatalog.standard(), ItemCatalog.standard()), "Drill Trooper (Bolt Carbine, Hook Blade)")
	assert_eq(warband.entry_text(1, UnitCatalog.standard(), ItemCatalog.standard()), "Captain Hale")


func test_warband_errors() -> void:
	var cases: Array = [
		[{"models": [{"unit": "drill_trooper"}]}, "needs a \"name\""],
		[{"name": "X", "models": []}, "at least one model"],
		[{"name": "X"}, "at least one model"],
		[{"name": "X", "models": [{"unit": "no_such_unit"}]}, "unknown unit 'no_such_unit'"],
		[{"name": "X", "models": [{"items": []}]}, "has no \"unit\""],
		[{"name": "X", "models": [{"unit": "drill_trooper", "at": [1, 0, 1]}]}, "a unit and its items only"],
		[{"name": "X", "models": [{"unit": "drill_trooper", "items": ["no_such_item"]}]}, "no_such_item"],
		[{"name": "X", "models": [{"unit": "drill_trooper", "items": "bolt_carbine"}]}, "must be a list"],
		[{"name": "X", "models": ["drill_trooper"]}, "must be an object"],
	]
	for case: Array in cases:
		var result: Array = _warband(case[0])
		assert_null(result[0], str(case[0]))
		assert_true(", ".join(result[1]).contains(case[1]), "%s: %s" % [case[1], ", ".join(result[1])])


func test_a_missing_warband_file_is_an_error() -> void:
	var errors: PackedStringArray = PackedStringArray()
	assert_null(Warband.load_file("res://data/warbands/none.json", UnitCatalog.standard(), ItemCatalog.standard(), errors))
	assert_true(", ".join(errors).contains("no such warband file"))


func test_both_scenarios_load() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var claim: Scenario = Scenario.load_file(MatchHelper.CLAIM, errors)
	var dummy: Scenario = Scenario.load_file(MatchHelper.DUMMY, errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(claim.name, "Claim No Man's Land")
	assert_eq([claim.table_width, claim.table_depth], [48.0, 48.0])
	assert_eq(claim.turns, 4)
	assert_true(claim.zone_roll_off, "a roll-off decides who picks a zone")
	assert_false(claim.infiltrators_last, "INFILTRATOR models deploy normally")
	assert_eq(claim.objectives.size(), 5)
	assert_eq(claim.deeds().size(), 7, "seven glorious deeds")
	assert_eq(claim.vp_sources[0].id, &"objective_control")
	assert_eq((claim.vp_sources[0] as ObjectiveControlVp).vp, 2)
	assert_eq(dummy.turns, 4)
	assert_false(dummy.zone_roll_off)
	assert_true(dummy.infiltrators_last, "the default deployment")
	assert_eq(dummy.vp_sources.size(), 0, "no VP")
	assert_eq(dummy.objectives.size(), 0)
	assert_eq(claim.table_file, dummy.table_file, "the same table")


func test_the_objectives_stand_at_the_five_locations() -> void:
	var claim: Scenario = MatchHelper.scenario(MatchHelper.CLAIM)
	var locations: Array[Vector2] = [Vector2(24, 24), Vector2(18, 6), Vector2(30, 6), Vector2(18, 42), Vector2(30, 42)]
	var terrain: Array = claim.table["terrain"]
	for location: Vector2 in locations:
		var covered: bool = false
		for objective: Scenario.Objective in claim.objectives:
			for index: int in objective.piece_indices:
				var centre: Array = terrain[index]["center"]
				if Vector2(centre[0], centre[1]).distance_to(location) <= 3.5:
					covered = true
		assert_true(covered, "an objective piece at %s" % location)


func test_only_low_cover_inside_the_zones() -> void:
	var claim: Scenario = MatchHelper.scenario(MatchHelper.CLAIM)
	for entry: Dictionary in claim.table["terrain"]:
		var centre: Array = entry["center"]
		var size: Array = entry["size"]
		for zone: DeploymentZone in claim.zones:
			if zone.contains_point(Vector2(centre[0], centre[1])):
				assert_lte(float(size[1]) + float(entry.get("base", 0.0)), 1.0, "%s in %s is low cover" % [entry["name"], zone.name])


func test_scenario_errors() -> void:
	var cases: Array = [
		[{"name": ""}, "needs a \"name\""],
		[{"table": {"width": 48}}, "\"table\" must be"],
		[{"table": {"file": "res://data/tables/none.json"}}, "does not exist"],
		[{"zones": [{"name": "West", "rect": [0, 0, 12, 48]}]}, "two deployment zones"],
		[{"zones": [{"name": "West", "rect": [0, 0, 12]}, {"name": "East", "rect": [36, 0, 48, 48]}]}, "\"rect\" must be"],
		[{"zones": [{"rect": [0, 0, 12, 48]}, {"name": "East", "rect": [36, 0, 48, 48]}]}, "needs a \"name\""],
		[{"turns": 0}, "\"turns\" must be"],
		[{"objectives": [{"name": "X", "pieces": ["no such piece"]}]}, "no terrain piece named 'no such piece'"],
		[{"vp": [{"source": "no_such_source"}]}, "unknown VP source 'no_such_source'"],
		[{"vp": [{"source": "objective_control", "vp": -1}]}, "\"vp\" must be"],
		[{"vp": ["sniper"]}, "must be {\"source\""],
	]
	for case: Array in cases:
		var result: Array = _scenario(case[0])
		assert_null(result[0], str(case[0]))
		assert_true(", ".join(result[1]).contains(case[1]), "%s: %s" % [case[1], ", ".join(result[1])])


func test_a_polygon_zone_and_wholly_within() -> void:
	var errors: PackedStringArray = PackedStringArray()
	var zone: DeploymentZone = DeploymentZone.parse({"name": "Corner", "polygon": [[0, 0], [12, 0], [0, 12]]}, "test", errors)
	assert_eq(errors, PackedStringArray())
	assert_true(zone.contains_base(Vector2(2, 2), 0.5))
	assert_false(zone.contains_base(Vector2(5.8, 5.8), 0.5), "the base crosses the diagonal edge")
	assert_false(zone.contains_base(Vector2(0.3, 5), 0.5), "the base crosses the table edge side")
	assert_false(zone.contains_base(Vector2(20, 20), 0.5))


func test_every_vp_source_is_registered() -> void:
	var registry: VpRegistry = VpRegistry.standard()
	for id: StringName in [
		&"objective_control", &"sniper", &"lord_of_war", &"cast_them_down", &"bloodletting", &"hold_your_ground",
		&"suicidal_bravery", &"resist_and_bite",
	]:
		assert_true(registry.has(id), String(id))
		var source: VpSource = registry.create(id)
		assert_eq(source.id, id)
		assert_ne(source.label, "")
		assert_ne(source.meaning, "")
	assert_null(registry.create(&"nothing"))


func test_leader_and_infiltrator_are_model_keywords() -> void:
	for id: StringName in [&"leader", &"infiltrator"]:
		var keyword: Keyword = KeywordRegistry.standard().get_keyword(id)
		assert_not_null(keyword, String(id))
		assert_eq(keyword.holder, Keyword.Holder.MODEL)
	assert_true(KeywordRegistry.standard().get_keyword(&"infiltrator").deploys_last(null))
	assert_false(KeywordRegistry.standard().get_keyword(&"leader").deploys_last(null))
	assert_not_null(UnitCatalog.standard().get_unit(&"field_captain").keywords[0], "the invented Field Captain is a LEADER")
