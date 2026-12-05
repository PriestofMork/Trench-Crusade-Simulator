extends GutTest
## Brief 022, ruling 1: the warband check (costs, roster, item limits,
## restrictions, budget) and the budget in the file. Invented public data only.

var units: UnitCatalog
var items: ItemCatalog = ItemCatalog.standard()
var faction: Faction


func before_each() -> void:
	units = UnitCatalog.new()
	for id: StringName in [&"field_captain", &"drill_trooper", &"drill_veteran"]:
		units.add(UnitCatalog.standard().get_unit(id))
	units.add(AttackHelper.unit({"name": "Porter", "tags": ["TEST LEAGUE", "TROOPER"], "pre_equipped": ["hook_blade"]}))
	var errors: PackedStringArray = PackedStringArray()
	faction = Faction.parse(&"test_league", {"name": "Test League", "units": {
		"field_captain": {"cost": 60, "min": 1, "max": 1},
		"drill_trooper": {"cost": 20, "max": 2, "item_costs": {"bolt_carbine": 5}},
		"drill_veteran": {"cost": 30},
		"test_unit": {"cost": 40},
	}, "items": {
		"bolt_carbine": {"cost": 10}, "hook_blade": {"cost": 2}, "burst_carbine": {"cost": 25, "limit": 1},
		"plate_harness": {"cost": 15}, "padded_coat": {"cost": 5}, "chatter_pistol": {"cost": 1, "cost_type": "glory"},
	}}, "test", errors)
	assert_eq(errors, PackedStringArray())


func _warband(models: Array) -> Warband:
	var warband: Warband = Warband.new()
	warband.name = "Test"
	warband.faction = faction
	for model: Array in models:
		var entry: Warband.Entry = Warband.Entry.new()
		entry.unit_id = model[0]
		for id: Variant in model[1]:
			entry.items.append(StringName(id))
		warband.entries.append(entry)
	return warband


func _problems(warband: Warband) -> String:
	return " ".join(WarbandCheck.run(warband, units, items).all_problems())


func test_cost_is_unit_plus_items_with_per_unit_prices_and_free_pre_equipped() -> void:
	var check: WarbandCheck = WarbandCheck.run(_warband([
		[&"field_captain", ["bolt_carbine", "hook_blade"]], [&"drill_trooper", ["bolt_carbine"]], [&"test_unit", ["chatter_pistol"]],
	]), units, items)
	assert_eq(check.models[0].ducats, 72)
	assert_eq(check.models[1].ducats, 25, "the trooper's own price for a Bolt Carbine")
	assert_eq(check.models[2].ducats, 40, "its pre-equipped Hook Blade costs nothing")
	assert_eq(check.models[2].glory, 1)
	assert_eq([check.ducats, check.glory], [137, 1])
	assert_eq(check.all_problems(), PackedStringArray(["Glory: at most 0, you have spent 1."]))


func test_budget_exceeded() -> void:
	var warband: Warband = _warband([[&"field_captain", ["bolt_carbine", "hook_blade"]]])
	warband.budget_ducats = 50
	assert_eq(_problems(warband), "Ducats: at most 50, you have spent 72.")


func test_unit_max() -> void:
	var models: Array = [[&"field_captain", []]]
	for i: int in 3:
		models.append([&"drill_trooper", []])
	assert_eq(_problems(_warband(models)), "Drill Trooper: at most 2 per warband, you have 3.")


func test_unit_min() -> void:
	assert_eq(_problems(_warband([[&"drill_trooper", []]])), "Field Captain: at least 1 per warband, you have 0.")


func test_item_warband_limit() -> void:
	var warband: Warband = _warband([[&"field_captain", ["burst_carbine"]], [&"drill_veteran", ["burst_carbine"]]])
	assert_eq(_problems(warband), "Burst Carbine: at most 1 per warband, you have 2.")


func test_elite_only_item_on_a_trooper() -> void:
	var warband: Warband = _warband([[&"field_captain", []], [&"drill_trooper", ["plate_harness"]]])
	assert_eq(_problems(warband), "Model 2: Plate Harness is ELITE only; Drill Trooper is not.")
	var fine: Warband = _warband([[&"field_captain", []], [&"drill_trooper", []]])
	var check: WarbandCheck = WarbandCheck.run(fine, units, items)
	assert_eq(WarbandCheck.item_refusal(fine, check, 1, &"plate_harness", units, items), "Plate Harness is ELITE only; Drill Trooper is not.", "greyed out in the builder")


func test_a_second_armour_item() -> void:
	var warband: Warband = _warband([[&"field_captain", ["padded_coat", "plate_harness"]]])
	assert_eq(_problems(warband), "Model 1: A model wears at most one armour item, not Padded Coat and Plate Harness.")


func test_a_built_warband_round_trips_and_an_old_file_gets_the_default_budget() -> void:
	var warband: Warband = _warband([[&"field_captain", ["bolt_carbine"]], [&"drill_trooper", ["hook_blade"]]])
	warband.entries[1].name = "Hale"
	warband.budget_ducats = 650
	warband.budget_glory = 2
	warband.faction = null
	var text: String = JSON.stringify(warband.to_data())
	var errors: PackedStringArray = PackedStringArray()
	var back: Warband = Warband.parse(&"back", JSON.parse_string(text), units, items, "test", errors)
	assert_eq(errors, PackedStringArray())
	assert_eq(JSON.stringify(back.to_data()), text)
	assert_eq([back.budget_ducats, back.budget_glory], [650, 2])
	var old: Warband = Warband.parse(&"old", {"name": "Old", "models": [{"unit": "drill_trooper"}]}, units, items, "test", errors)
	assert_eq([old.budget_ducats, old.budget_glory], [700, 0])
